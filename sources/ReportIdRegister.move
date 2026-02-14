module MediNex::ReportIDRegister{
    use std::table;
    use std::signer;

    const MODULE_ADDRESS:address = @MediNex;

    /// register already initialised 
    const ERROR_REGISTER_ALREADY_EXISTS:u64 = 0;

    /// Incorrect Record register address
    const ERROR_INCORRECT_RECORD_REGISTER:u64 = 1;

    struct ReportIDCounter has key {
        next_report_ID : u64,
        reportID_to_patient : table::Table<u64 , address>    
    }

    public entry fun init(deployer : &signer){

        let deployer_address = signer::address_of(deployer);
        assert!(!exists<ReportIDCounter>(deployer_address) , ERROR_REGISTER_ALREADY_EXISTS);

        move_to(deployer , ReportIDCounter{
            next_report_ID : 1,
            reportID_to_patient : table::new<u64,address>()
        });

    }

    public fun getNextReportID(patient_address: address , register_address: address): (u64){

        assert!(MODULE_ADDRESS==register_address, ERROR_INCORRECT_RECORD_REGISTER);

        let register    =   borrow_global_mut<ReportIDCounter>(register_address);
        
        let report_id = register.next_report_ID;

        register.next_report_ID = report_id + 1;

        // table::add(&mut register.reportID_to_patient , report_id, patient_address);
        register.reportID_to_patient.add(report_id, patient_address);

        report_id

    }

    #[view]
    public fun getPatientbyReportID(reportid : u64 , register_address: address): (address){

        let register = borrow_global_mut<ReportIDCounter>(register_address);

        // *table::borrow(&register.reportID_to_patient , reportid)
        *register.reportID_to_patient.borrow(reportid)
    }



}