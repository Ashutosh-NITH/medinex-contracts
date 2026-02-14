module MediNex::PatientReportsContract{
    use std::timestamp;
    use std::signer;
    use std::table;
    use std::vector;
    use std::string::String;
    use MediNex::ReportIDRegister;
    use MediNex::PatientRegistryContract;
    

    const MODULE_ADDRESS:address = @MediNex;

    /// Patient do not exists
    const ERROR_PATIENT_NOT_EXIST:u64 = 0;

    /// Incorrect Record register address
    const ERROR_INCORRECT_RECORD_REGISTER : u64 = 1;

    struct PatientReports has key{
        owner : address,
        all_report_ids : vector<u64>,
        reports: table::Table<u64 , ReportMetadata>, // report id - reportmetdata
        reports_access : table::Table<u64 , vector<address>> // report id - address of doctors granted 
    }
 
    struct ReportMetadata has store {
        report_CID_hash :  String,
        uploaded_at : u64
    }

    #[view]
    public fun getnextID(patient_address: address): u64{ 

        let id:u64 = ReportIDRegister::getNextReportID(patient_address,  MODULE_ADDRESS);
        id
    }

    public entry fun uploadReport(patient: &signer,  report_hash : String){

        let patient_address:address = signer::address_of(patient);
        
        assert!( PatientRegistryContract::isPatientRegistered(patient_address)
        , ERROR_PATIENT_NOT_EXIST);

        let id:u64 = getnextID(patient_address);

        let current_timestamp = timestamp::now_seconds();

        if (!exists<PatientReports>(patient_address)){

            move_to(patient, PatientReports{
                owner : patient_address,
                all_report_ids : vector::empty<u64>(),
                reports : table::new<u64, ReportMetadata>(),
                reports_access : table::new<u64, vector<address>>()
            })
        };

        let reports_store = borrow_global_mut<PatientReports>(patient_address);

        reports_store.all_report_ids.push_back(id);

        reports_store.reports.add(
        id , 
        ReportMetadata{
               report_CID_hash: report_hash,
               uploaded_at: current_timestamp
            })

        
    }

    #[view]
    public fun getReportbyID(id: u64): (address , u64 , String, u64 ){

        let patient_address:address = ReportIDRegister::getPatientbyReportID(id,  MODULE_ADDRESS);

        let ref = borrow_global<PatientReports>(patient_address);

        let report = ref.reports.borrow(id);


        // ( patient_address , id, *ref.reports.borrow_mut(id) )

        (
        patient_address ,
        id ,
        report.report_CID_hash,
        report.uploaded_at
        )
    }

    #[view]
    public fun getAllReportsID(patient_address: address): vector<u64>{

        assert!( PatientRegistryContract::isPatientRegistered(patient_address), ERROR_PATIENT_NOT_EXIST);

        let ref = borrow_global<PatientReports>(patient_address).all_report_ids;

        ref
        
    }




}