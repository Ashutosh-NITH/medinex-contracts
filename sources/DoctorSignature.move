module MediNex::ReportSignatureContract {

    use std::signer;
    use std::timestamp;
    use std::string::String;
    use std::table;
    use std::vector;
    use MediNex::DoctorRegistryContract;
    use MediNex::PatientRegistryContract;
    use MediNex::PatientReportsContract;

    // ── Error codes ────────────────────────────────────────────────────────
    const ERROR_NOT_DOCTOR:             u64 = 0;
    const ERROR_REPORT_NOT_FOUND:       u64 = 1;
    const ERROR_ALREADY_SIGNED:         u64 = 2;
    const ERROR_SIGNATURE_NOT_FOUND:    u64 = 3;
    const ERROR_NOT_PATIENT:            u64 = 4;
    const ERROR_REQUEST_ALREADY_EXISTS: u64 = 5;
    const ERROR_REQUEST_NOT_FOUND:      u64 = 6;

    // ── Status ─────────────────────────────────────────────────────────────
    const STATUS_PENDING:  u8 = 0;
    const STATUS_SIGNED:   u8 = 1;
    const STATUS_DECLINED: u8 = 2;

    // ── Structs ────────────────────────────────────────────────────────────

    struct ReportSignature has store, copy, drop {
        doctor_address: address,
        doctor_pubkey:  String,   // base64 Ed25519 pubkey
        signature:      String,   // base64 Ed25519 signature of SHA256(cid)
        report_cid:     String,   // what was signed
        signed_at:      u64,
    }

    struct SignatureRequest has store, copy, drop {
        patient_address: address,
        doctor_address:  address,
        report_id:       u64,
        requested_at:    u64,
        status:          u8,
    }

    // Global store — lives at contract deployer address
    struct SignatureStore has key {
        // report_id → vector of signatures (multiple doctors can sign)
        signatures: table::Table<u64, vector<ReportSignature>>,
        // report_id → vector of requests
        requests:   table::Table<u64, vector<SignatureRequest>>,
        // track which report_ids have signatures
        signed_report_ids:    vector<u64>,
        // track which report_ids have requests
        requested_report_ids: vector<u64>,
    }

    // ── Init ───────────────────────────────────────────────────────────────

    public entry fun initSignatureStore(admin: &signer) {
        assert!(
            !exists<SignatureStore>(signer::address_of(admin)),
            100
        );
        move_to(admin, SignatureStore {
            signatures:           table::new<u64, vector<ReportSignature>>(),
            requests:             table::new<u64, vector<SignatureRequest>>(),
            signed_report_ids:    vector::empty<u64>(),
            requested_report_ids: vector::empty<u64>(),
        });
    }

    // ── Patient requests signature from a doctor ───────────────────────────

    public entry fun requestSignature(
        patient:         &signer,
        doctor_address:  address,
        report_id:       u64,
        store_owner:     address,
    ) {
        let patient_address = signer::address_of(patient);

        // Must be a registered patient
        assert!(
            PatientRegistryContract::isPatientRegistered(patient_address),
            ERROR_NOT_PATIENT
        );

        // Doctor must be registered
        assert!(
            DoctorRegistryContract::isDoctorRegistered(doctor_address),
            ERROR_NOT_DOCTOR
        );

        let store = borrow_global_mut<SignatureStore>(store_owner);
        let current_time = timestamp::now_seconds();

        if (!table::contains(&store.requests, report_id)) {
            table::add(
                &mut store.requests,
                report_id,
                vector::empty<SignatureRequest>()
            );
            vector::push_back(&mut store.requested_report_ids, report_id);
        };

        let reqs = table::borrow_mut(&mut store.requests, report_id);

        // Prevent duplicate request for same doctor + report
        let i = 0;
        let len = vector::length(reqs);
        while (i < len) {
            let req = vector::borrow(reqs, i);
            assert!(
                !(req.doctor_address == doctor_address &&
                  req.patient_address == patient_address),
                ERROR_REQUEST_ALREADY_EXISTS
            );
            i = i + 1;
        };

        vector::push_back(reqs, SignatureRequest {
            patient_address,
            doctor_address,
            report_id,
            requested_at: current_time,
            status: STATUS_PENDING,
        });
    }

    // ── Doctor signs a report ──────────────────────────────────────────────

    public entry fun signReport(
        doctor:         &signer,
        report_id:      u64,
        report_cid:     String,
        signature:      String,   // base64 Ed25519 signature of SHA256(cid)
        doctor_pubkey:  String,   // base64 Ed25519 pubkey
        store_owner:    address,
    ) {
        let doctor_address = signer::address_of(doctor);

        // Must be a registered doctor
        assert!(
            DoctorRegistryContract::isDoctorRegistered(doctor_address),
            ERROR_NOT_DOCTOR
        );

        let store = borrow_global_mut<SignatureStore>(store_owner);
        let current_time = timestamp::now_seconds();

        // Check not already signed by this doctor
        if (table::contains(&store.signatures, report_id)) {
            let sigs = table::borrow(&store.signatures, report_id);
            let i = 0;
            let len = vector::length(sigs);
            while (i < len) {
                let sig = vector::borrow(sigs, i);
                assert!(
                    sig.doctor_address != doctor_address,
                    ERROR_ALREADY_SIGNED
                );
                i = i + 1;
            };
        };

        // Add signature
        if (!table::contains(&store.signatures, report_id)) {
            table::add(
                &mut store.signatures,
                report_id,
                vector::empty<ReportSignature>()
            );
            vector::push_back(&mut store.signed_report_ids, report_id);
        };

        let sigs = table::borrow_mut(&mut store.signatures, report_id);
        vector::push_back(sigs, ReportSignature {
            doctor_address,
            doctor_pubkey,
            signature,
            report_cid,
            signed_at: current_time,
        });

        // Update request status to SIGNED if exists
        if (table::contains(&store.requests, report_id)) {
            let reqs = table::borrow_mut(&mut store.requests, report_id);
            let i = 0;
            let len = vector::length(reqs);
            while (i < len) {
                let req = vector::borrow_mut(reqs, i);
                if (req.doctor_address == doctor_address &&
                    req.status == STATUS_PENDING) {
                    req.status = STATUS_SIGNED;
                    break
                };
                i = i + 1;
            };
        };
    }

    // ── Doctor declines a signature request ────────────────────────────────

    public entry fun declineSignature(
        doctor:      &signer,
        report_id:   u64,
        patient_address: address,
        store_owner: address,
    ) {
        let doctor_address = signer::address_of(doctor);
        let store = borrow_global_mut<SignatureStore>(store_owner);

        assert!(table::contains(&store.requests, report_id), ERROR_REQUEST_NOT_FOUND);

        let reqs = table::borrow_mut(&mut store.requests, report_id);
        let i = 0;
        let len = vector::length(reqs);
        let found = false;
        while (i < len) {
            let req = vector::borrow_mut(reqs, i);
            if (req.doctor_address == doctor_address &&
                req.patient_address == patient_address) {
                req.status = STATUS_DECLINED;
                found = true;
                break
            };
            i = i + 1;
        };
        assert!(found, ERROR_REQUEST_NOT_FOUND);
    }

    // ── View functions ─────────────────────────────────────────────────────

    #[view]
    public fun getSignatures(
        report_id:   u64,
        store_owner: address,
    ): vector<ReportSignature> {
        if (!exists<SignatureStore>(store_owner)) {
            return vector::empty<ReportSignature>()
        };
        let store = borrow_global<SignatureStore>(store_owner);
        if (!table::contains(&store.signatures, report_id)) {
            return vector::empty<ReportSignature>()
        };
        *table::borrow(&store.signatures, report_id)
    }

    #[view]
    public fun isReportSigned(
        report_id:   u64,
        store_owner: address,
    ): bool {
        if (!exists<SignatureStore>(store_owner)) return false;
        let store = borrow_global<SignatureStore>(store_owner);
        if (!table::contains(&store.signatures, report_id)) return false;
        let sigs = table::borrow(&store.signatures, report_id);
        vector::length(sigs) > 0
    }

    #[view]
    public fun isSignedByDoctor(
        report_id:      u64,
        doctor_address: address,
        store_owner:    address,
    ): bool {
        if (!exists<SignatureStore>(store_owner)) return false;
        let store = borrow_global<SignatureStore>(store_owner);
        if (!table::contains(&store.signatures, report_id)) return false;
        let sigs = table::borrow(&store.signatures, report_id);
        let i = 0;
        let len = vector::length(sigs);
        while (i < len) {
            if (vector::borrow(sigs, i).doctor_address == doctor_address) {
                return true
            };
            i = i + 1;
        };
        false
    }

    #[view]
    public fun getPendingRequestsForDoctor(
        doctor_address: address,
        store_owner:    address,
    ): vector<SignatureRequest> {
        if (!exists<SignatureStore>(store_owner)) {
            return vector::empty<SignatureRequest>()
        };
        let store = borrow_global<SignatureStore>(store_owner);
        let pending: vector<SignatureRequest> = vector::empty();
        let report_ids = &store.requested_report_ids;
        let i = 0;
        let len = vector::length(report_ids);
        while (i < len) {
            let rid = *vector::borrow(report_ids, i);
            let reqs = table::borrow(&store.requests, rid);
            let j = 0;
            let rlen = vector::length(reqs);
            while (j < rlen) {
                let req = vector::borrow(reqs, j);
                if (req.doctor_address == doctor_address &&
                    req.status == STATUS_PENDING) {
                    vector::push_back(&mut pending, *req);
                };
                j = j + 1;
            };
            i = i + 1;
        };
        pending
    }

    #[view]
    public fun getRequestsForPatient(
        patient_address: address,
        store_owner:     address,
    ): vector<SignatureRequest> {
        if (!exists<SignatureStore>(store_owner)) {
            return vector::empty<SignatureRequest>()
        };
        let store = borrow_global<SignatureStore>(store_owner);
        let result: vector<SignatureRequest> = vector::empty();
        let report_ids = &store.requested_report_ids;
        let i = 0;
        let len = vector::length(report_ids);
        while (i < len) {
            let rid = *vector::borrow(report_ids, i);
            let reqs = table::borrow(&store.requests, rid);
            let j = 0;
            let rlen = vector::length(reqs);
            while (j < rlen) {
                let req = vector::borrow(reqs, j);
                if (req.patient_address == patient_address) {
                    vector::push_back(&mut result, *req);
                };
                j = j + 1;
            };
            i = i + 1;
        };
        result
    }
}