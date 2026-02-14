module MediNex::PatientRegistryContract{
    use std::signer;
    use std::timestamp;
    use std::string::String;
    

    /// Patient already registered on network
    const ERROR_PATIENT_ALREADY_REGISTERED : u64 = 0;

    /// Patient do not exist 
    const ERROR_PATIENT_INCORRECT : u64 = 1 ;


    struct Patient has key{
        owner : address,
        patient_metadata : PatientMetadataV2
    }

    struct PatientMetadataV2 has store {

        //immuatable
        registered_at : u64,

        //can be updated
        updated_at : u64,
        profile_hash_encrypted : String,
        ai_consent : bool

    }

    public entry fun registerPatient(profile_account : &signer, profile_hash : String ) {

        let profile_address = signer::address_of(profile_account);

        assert!(!exists<Patient>(profile_address) , ERROR_PATIENT_ALREADY_REGISTERED);

        let current_timestamp = timestamp::now_seconds();

        move_to(profile_account ,  Patient{
            owner : profile_address,
            patient_metadata : PatientMetadataV2{
                        registered_at : current_timestamp,
                        updated_at : current_timestamp,
                        ai_consent : false,
                        profile_hash_encrypted : profile_hash
            }
        });

    }
    
    public entry fun updateProfile(profile_account :  &signer, profile_hash : String){

        let profile_address:address = signer::address_of(profile_account);

        assert!( exists<Patient>(profile_address), ERROR_PATIENT_INCORRECT );

        let current_timestamp:u64 = timestamp::now_seconds();

        let metadata = borrow_global_mut<Patient>(profile_address);

        metadata.patient_metadata.profile_hash_encrypted = profile_hash;
        metadata.patient_metadata.updated_at = current_timestamp;

    }

    public entry fun updateAIconsent(profile_account : &signer , profile_hash : String , consent : bool){

        let profile_address:address = signer::address_of(profile_account);
        assert!( exists<Patient>(profile_address), ERROR_PATIENT_INCORRECT );

        let current_timestamp:u64 = timestamp::now_seconds();

        let metadata = borrow_global_mut<Patient>(profile_address);

        metadata.patient_metadata.ai_consent = consent;
        metadata.patient_metadata.profile_hash_encrypted = profile_hash;
        metadata.patient_metadata.updated_at = current_timestamp;

    }

    #[view]
    public fun getPatientData(patient_address: address):  (address ,u64, u64, String, bool){

        assert!( exists<Patient>(patient_address) , ERROR_PATIENT_INCORRECT);

        let pat = borrow_global<Patient>(patient_address);
        let patient_meta = &pat.patient_metadata;

        (
        patient_address ,
        patient_meta.registered_at,
        patient_meta.updated_at,
        patient_meta.profile_hash_encrypted,
        patient_meta.ai_consent
        )

    }

    #[view]
    public fun isPatientRegistered(patient_address: address): bool{
        exists<Patient>(patient_address)
    }

    

}