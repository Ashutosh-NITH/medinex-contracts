module MediNex::ReportAccessContract {

    use std::signer;
    use std::timestamp;
    use std::string::String;
    use std::table;
    use std::vector;
    use MediNex::PatientRegistryContract;
    use MediNex::DoctorRegistryContract;

    // ── Error codes ────────────────────────────────────────────────────────
    const ERROR_PATIENT_NOT_EXIST:      u64 = 0;
    const ERROR_REQUESTER_NOT_EXIST:    u64 = 1; // requester not registered (patient or doctor)
    const ERROR_REQUEST_ALREADY_EXISTS: u64 = 2;
    const ERROR_REQUEST_NOT_FOUND:      u64 = 3;
    const ERROR_ALREADY_GRANTED:        u64 = 4;
    const ERROR_NOT_PATIENT:            u64 = 5;
    const ERROR_ACCESS_NOT_GRANTED:     u64 = 6;
    const ERROR_REPORT_NOT_OWNED:       u64 = 7;

    // ── Status constants ───────────────────────────────────────────────────
    const STATUS_PENDING: u8 = 0;
    const STATUS_GRANTED: u8 = 1;
    const STATUS_REVOKED: u8 = 2;

    // ── Structs ────────────────────────────────────────────────────────────

    struct AccessRequest has store, copy, drop {
        doctor_address:       address,
        report_id:            u64,
        doctor_crypto_pubkey: String,
        requested_at:         u64,
        status:               u8,
    }

    struct PatientAccessStore has key {
        requests:                   table::Table<u64, vector<AccessRequest>>,
        report_ids_with_requests:   vector<u64>,
    }

    struct DoctorAccessStore has key {
        granted_keys:       table::Table<u64, String>,
        granted_report_ids: vector<u64>,
    }

    // ── Internal helpers ───────────────────────────────────────────────────

    fun ensure_patient_store(patient: &signer) {
        let addr = signer::address_of(patient);
        if (!exists<PatientAccessStore>(addr)) {
            move_to(patient, PatientAccessStore {
                requests:                 table::new<u64, vector<AccessRequest>>(),
                report_ids_with_requests: vector::empty<u64>(),
            });
        }
    }

    fun ensure_doctor_store(doctor: &signer) {
        let addr = signer::address_of(doctor);
        if (!exists<DoctorAccessStore>(addr)) {
            move_to(doctor, DoctorAccessStore {
                granted_keys:       table::new<u64, String>(),
                granted_report_ids: vector::empty<u64>(),
            });
        }
    }

    // ── Entry functions ────────────────────────────────────────────────────

    /// Called by ANYONE (patient or doctor) to request access to a report.
    /// The signer must be a registered patient OR doctor.
    /// requester_crypto_pubkey: base64-encoded X25519 public key of the requester.
    public entry fun requestAccess(
        requester:               &signer,
        patient_address:         address,
        report_id:               u64,
        requester_crypto_pubkey: String,
    ) {
        let requester_address = signer::address_of(requester);

        // Requester must be registered as either a patient or a doctor
        let is_patient = PatientRegistryContract::isPatientRegistered(requester_address);
        let is_doctor  = DoctorRegistryContract::isDoctorRegistered(requester_address);
        assert!(is_patient || is_doctor, ERROR_REQUESTER_NOT_EXIST);

        // Report owner must be a registered patient
        assert!(PatientRegistryContract::isPatientRegistered(patient_address), ERROR_PATIENT_NOT_EXIST);

        // Patient access store must already exist (initialised at registration)
        assert!(exists<PatientAccessStore>(patient_address), ERROR_PATIENT_NOT_EXIST);

        let store = borrow_global_mut<PatientAccessStore>(patient_address);
        let current_time = timestamp::now_seconds();

        if (!table::contains(&store.requests, report_id)) {
            table::add(&mut store.requests, report_id, vector::empty<AccessRequest>());
            vector::push_back(&mut store.report_ids_with_requests, report_id);
        };

        let requests_for_report = table::borrow_mut(&mut store.requests, report_id);

        // Prevent duplicate requests from the same requester
        let i = 0;
        let len = vector::length(requests_for_report);
        while (i < len) {
            let req = vector::borrow(requests_for_report, i);
            assert!(req.doctor_address != requester_address, ERROR_REQUEST_ALREADY_EXISTS);
            i = i + 1;
        };

        vector::push_back(requests_for_report, AccessRequest {
            doctor_address:       requester_address,
            report_id:            report_id,
            doctor_crypto_pubkey: requester_crypto_pubkey,
            requested_at:         current_time,
            status:               STATUS_PENDING,
        });
    }

    /// Called by PATIENT at registration to initialise their access store.
    public entry fun initAccessStore(patient: &signer) {
        ensure_patient_store(patient);
    }

    /// Called by DOCTOR/REQUESTER once to initialise their access store.
    public entry fun initDoctorAccessStore(doctor: &signer) {
        ensure_doctor_store(doctor);
    }

    /// Called by PATIENT to grant access to a specific requester for a report.
    public entry fun grantAccess(
        patient:                      &signer,
        report_id:                    u64,
        doctor_address:               address,
        encrypted_aes_key_for_doctor: String,
    ) {
        let patient_address = signer::address_of(patient);

        assert!(PatientRegistryContract::isPatientRegistered(patient_address), ERROR_PATIENT_NOT_EXIST);
        assert!(exists<PatientAccessStore>(patient_address), ERROR_PATIENT_NOT_EXIST);

        let store = borrow_global_mut<PatientAccessStore>(patient_address);
        assert!(table::contains(&store.requests, report_id), ERROR_REQUEST_NOT_FOUND);

        let requests_for_report = table::borrow_mut(&mut store.requests, report_id);

        let i = 0;
        let len = vector::length(requests_for_report);
        let found = false;
        while (i < len) {
            let req = vector::borrow_mut(requests_for_report, i);
            if (req.doctor_address == doctor_address) {
                assert!(req.status != STATUS_GRANTED, ERROR_ALREADY_GRANTED);
                req.status = STATUS_GRANTED;
                found = true;
                break
            };
            i = i + 1;
        };
        assert!(found, ERROR_REQUEST_NOT_FOUND);

        // Store encrypted key under requester's DoctorAccessStore
        assert!(exists<DoctorAccessStore>(doctor_address), ERROR_ACCESS_NOT_GRANTED);
        let doctor_store = borrow_global_mut<DoctorAccessStore>(doctor_address);
        if (table::contains(&doctor_store.granted_keys, report_id)) {
            let key_ref = table::borrow_mut(&mut doctor_store.granted_keys, report_id);
            *key_ref = encrypted_aes_key_for_doctor;
        } else {
            table::add(&mut doctor_store.granted_keys, report_id, encrypted_aes_key_for_doctor);
            vector::push_back(&mut doctor_store.granted_report_ids, report_id);
        };
    }

    /// Called by PATIENT to revoke a previously granted access.
    public entry fun revokeAccess(
        patient:        &signer,
        report_id:      u64,
        doctor_address: address,
    ) {
        let patient_address = signer::address_of(patient);

        assert!(exists<PatientAccessStore>(patient_address), ERROR_PATIENT_NOT_EXIST);
        let store = borrow_global_mut<PatientAccessStore>(patient_address);
        assert!(table::contains(&store.requests, report_id), ERROR_REQUEST_NOT_FOUND);

        let requests_for_report = table::borrow_mut(&mut store.requests, report_id);

        let i = 0;
        let len = vector::length(requests_for_report);
        let found = false;
        while (i < len) {
            let req = vector::borrow_mut(requests_for_report, i);
            if (req.doctor_address == doctor_address) {
                req.status = STATUS_REVOKED;
                found = true;
                break
            };
            i = i + 1;
        };
        assert!(found, ERROR_REQUEST_NOT_FOUND);

        if (exists<DoctorAccessStore>(doctor_address)) {
            let doctor_store = borrow_global_mut<DoctorAccessStore>(doctor_address);
            if (table::contains(&doctor_store.granted_keys, report_id)) {
                table::remove(&mut doctor_store.granted_keys, report_id);
                let ids = &mut doctor_store.granted_report_ids;
                let j = 0;
                let id_len = vector::length(ids);
                while (j < id_len) {
                    if (*vector::borrow(ids, j) == report_id) {
                        vector::remove(ids, j);
                        break
                    };
                    j = j + 1;
                };
            };
        };
    }

    // ── View functions ─────────────────────────────────────────────────────

    #[view]
    public fun getAllRequests(patient_address: address): vector<AccessRequest> {
        if (!exists<PatientAccessStore>(patient_address)) {
            return vector::empty<AccessRequest>()
        };
        let store = borrow_global<PatientAccessStore>(patient_address);
        let all: vector<AccessRequest> = vector::empty();
        let report_ids = &store.report_ids_with_requests;
        let i = 0;
        let len = vector::length(report_ids);
        while (i < len) {
            let rid = *vector::borrow(report_ids, i);
            let reqs = table::borrow(&store.requests, rid);
            let j = 0;
            let rlen = vector::length(reqs);
            while (j < rlen) {
                vector::push_back(&mut all, *vector::borrow(reqs, j));
                j = j + 1;
            };
            i = i + 1;
        };
        all
    }

    #[view]
    public fun getPendingRequests(patient_address: address): vector<AccessRequest> {
        if (!exists<PatientAccessStore>(patient_address)) {
            return vector::empty<AccessRequest>()
        };
        let store = borrow_global<PatientAccessStore>(patient_address);
        let pending: vector<AccessRequest> = vector::empty();
        let report_ids = &store.report_ids_with_requests;
        let i = 0;
        let len = vector::length(report_ids);
        while (i < len) {
            let rid = *vector::borrow(report_ids, i);
            let reqs = table::borrow(&store.requests, rid);
            let j = 0;
            let rlen = vector::length(reqs);
            while (j < rlen) {
                let req = vector::borrow(reqs, j);
                if (req.status == STATUS_PENDING) {
                    vector::push_back(&mut pending, *req);
                };
                j = j + 1;
            };
            i = i + 1;
        };
        pending
    }

    #[view]
    public fun getRequestsForReport(
        patient_address: address,
        report_id: u64,
    ): vector<AccessRequest> {
        if (!exists<PatientAccessStore>(patient_address)) {
            return vector::empty<AccessRequest>()
        };
        let store = borrow_global<PatientAccessStore>(patient_address);
        if (!table::contains(&store.requests, report_id)) {
            return vector::empty<AccessRequest>()
        };
        *table::borrow(&store.requests, report_id)
    }

    #[view]
    public fun getEncryptedKey(doctor_address: address, report_id: u64): String {
        assert!(exists<DoctorAccessStore>(doctor_address), ERROR_ACCESS_NOT_GRANTED);
        let store = borrow_global<DoctorAccessStore>(doctor_address);
        assert!(table::contains(&store.granted_keys, report_id), ERROR_ACCESS_NOT_GRANTED);
        *table::borrow(&store.granted_keys, report_id)
    }

    #[view]
    public fun isDoctorGranted(doctor_address: address, report_id: u64): bool {
        if (!exists<DoctorAccessStore>(doctor_address)) return false;
        let store = borrow_global<DoctorAccessStore>(doctor_address);
        table::contains(&store.granted_keys, report_id)
    }

    #[view]
    public fun getDoctorGrantedReports(doctor_address: address): vector<u64> {
        if (!exists<DoctorAccessStore>(doctor_address)) {
            return vector::empty<u64>()
        };
        *&borrow_global<DoctorAccessStore>(doctor_address).granted_report_ids
    }
}
