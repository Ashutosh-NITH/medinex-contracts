module MediNex::DoctorRegistryContract{
    use std::signer;
    use std::timestamp;  
    use std::string::String;
    use std::table;

    /// Doctor already exists 
    const ERROR_DOCTOR_ALREADY_EXISTS:u64 = 0 ;

    /// No such Doctor exists 
    const ERROR_NO_DOCTOR_EXISTS:u64 = 1 ;

    /// Incorrect doctor 
    const ERROR_INCORRECT_DOCTOR:u64 = 2 ;

    struct Doctor has key {
        owner : address,
        doctor_metadata : DoctorMetadataV2
    }

    struct DoctorRegister has key{
        nmrid_address : table::Table<String , address>
    }

  
    struct DoctorMetadataV2 has store{

        //immuatable
        registration_number :u64,
        registered_at : u64,
        nmr_id : String,
        state_medical_council : String,
        year_of_registration :  String,
        year_of_qualification : String,

        //mutable 
        profile_hash_encrypted : String,
        updated_at : u64

    }

    public entry fun initRegistry(admin: &signer) {
    assert!(
        !exists<DoctorRegister>(signer::address_of(admin)),
        100
    );

    move_to(
        admin,
        DoctorRegister {
            nmrid_address: table::new<String, address>()
        }
    );
    }


public entry fun registerDoctor(
    doctor_account: &signer,
    reg_num: u64,
    nmr: String,
    state_medical: String,
    reg_yr: String,
    qualify_yr: String,
    profile_hash: String,
    registry_owner: address
) {
    let doctor_address = signer::address_of(doctor_account);
    assert!(!exists<Doctor>(doctor_address), ERROR_DOCTOR_ALREADY_EXISTS);

    let registry = borrow_global_mut<DoctorRegister>(registry_owner);

    // ❗ prevent duplicate NMR ID
    assert!(

        registry.nmrid_address.contains(nmr),
        ERROR_INCORRECT_DOCTOR
    );

    let current_timestamp = timestamp::now_seconds();


    registry.nmrid_address.add( nmr, doctor_address);

    move_to(
        doctor_account,
        Doctor {
            owner: doctor_address,
            doctor_metadata: DoctorMetadataV2 {
                registration_number: reg_num,
                registered_at: current_timestamp,
                nmr_id: nmr,
                state_medical_council: state_medical,
                year_of_registration: reg_yr,
                year_of_qualification: qualify_yr,
                profile_hash_encrypted: profile_hash,
                updated_at: current_timestamp
            }
        }
    );
}


    public entry fun updateProfile( doctor_account: &signer, profile_hash: String){
        let doctor_address:address = signer::address_of(doctor_account);
        assert!( exists<Doctor>(doctor_address) , ERROR_NO_DOCTOR_EXISTS );

        let current_timestamp = timestamp::now_seconds();
        let metadata = borrow_global_mut<Doctor>(doctor_address);

        metadata.doctor_metadata.profile_hash_encrypted = profile_hash;
        metadata.doctor_metadata.updated_at = current_timestamp;
    }

    public fun getDoctorData(doctor_address: address): ( address , u64,  u64 , String , String , String , String , String , u64){

        assert!(exists<Doctor>(doctor_address) , ERROR_NO_DOCTOR_EXISTS);

        let doc = borrow_global<Doctor>(doctor_address);
        let doc_meta = &doc.doctor_metadata;

        (   
            doctor_address,
            doc_meta.registration_number , 
            doc_meta.registered_at,
            doc_meta.nmr_id,
            doc_meta.state_medical_council,
            doc_meta.year_of_registration,
            doc_meta.year_of_qualification,
            doc_meta.profile_hash_encrypted,
            doc_meta.updated_at

        )

    }

    public fun isNMRIDRegister(
        registry_owner: address,
        nmr: String
    ): bool {
        if (!exists<DoctorRegister>(registry_owner)) {
            false
        } else {
            let registry = borrow_global<DoctorRegister>(registry_owner);
            registry.nmrid_address.contains(nmr)
        }
    }



    public fun getDoctorByNMR(
    registry_owner: address,
    nmr: String
    ): address {
        let registry = borrow_global<DoctorRegister>(registry_owner);
        assert!(
                    registry.nmrid_address.contains(nmr),
            ERROR_NO_DOCTOR_EXISTS
        );
        *registry.nmrid_address.borrow(nmr)  
    }

    public fun isDoctorRegistered(doctor_address: address): bool{
        exists<Doctor>(doctor_address)
    }
    
}