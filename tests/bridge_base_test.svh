class bridge_base_test extends uvm_test;

    `uvm_component_utils(bridge_base_test)

    bridge_env env;
    bridge_cfg cfg;
    axi_cfg    axi;
    virtual reset_if rst_vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        cfg = bridge_cfg::type_id::create("cfg");
        axi = axi_cfg::type_id::create("axi");
        if (!uvm_config_db #(virtual reset_if)::get(this, "", "rst_vif", rst_vif))
            `uvm_fatal("TEST", "reset interface not set")
        if (!uvm_config_db #(int unsigned)::get(this, "", "rd_id_count", cfg.rd_id_count) ||
            !uvm_config_db #(int unsigned)::get(this, "", "wr_id_count", cfg.wr_id_count))
            `uvm_fatal("TEST", "parameters of the design not set")
        uvm_config_db #(bridge_cfg)::set(this, "*", "bridge_cfg", cfg);
        uvm_config_db #(axi_cfg)::set(this, "*", "cfg", axi);
        env = bridge_env::type_id::create("env", this);
        uvm_root::get().set_timeout(50ms);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        rst_vif.apply(5);
        run_sequences();
        env.ahb.driver.wait_idle();
        #200ns;
        phase.drop_objection(this);
    endtask

    virtual task run_sequences();
    endtask

    task run_seq(bridge_base_seq seq);
        `uvm_info("TEST", {"start ", seq.get_name()}, UVM_LOW)
        seq.axi = axi;
        seq.start(env.ahb.sequencer);
        env.ahb.driver.wait_idle();
    endtask

    // Fast memory without errors, then a slow one with errors
    task run_access();
        bridge_access_seq seq = bridge_access_seq::type_id::create("access_seq");
        axi.set_fast();
        axi.error_percent = 0;
        run_seq(seq);
        slow_memory();
        run_seq(seq);
    endtask

    task run_end();
        bridge_end_seq seq = bridge_end_seq::type_id::create("end_seq");
        axi.set_fast();
        axi.error_percent = 0;
        run_seq(seq);
        slow_memory();
        run_seq(seq);
    endtask

    task run_refuse();
        bridge_refuse_seq seq = bridge_refuse_seq::type_id::create("refuse_seq");
        axi.set_fast();
        axi.error_percent = 0;
        run_seq(seq);
        slow_memory();
        run_seq(seq);
    endtask

    task run_pairs();
        bridge_pair_seq seq = bridge_pair_seq::type_id::create("pair_seq");
        slow_memory();
        run_seq(seq);
    endtask

    task run_random();
        bridge_random_seq seq = bridge_random_seq::type_id::create("random_seq");
        void'($value$plusargs("NUM_ITEMS=%d", seq.num_items));
        run_seq(seq);
    endtask

    function void slow_memory();
        axi.set_random();
        axi.aw_percent    = 40;
        axi.w_percent     = 40;
        axi.error_percent = 30;
    endfunction

    virtual function void report_phase(uvm_phase phase);
        uvm_report_server server = uvm_report_server::get_server();
        super.report_phase(phase);
        if (server.get_severity_count(UVM_ERROR) + server.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("TEST", $sformatf("TEST PASSED (ID counts %0d/%0d)", cfg.rd_id_count, cfg.wr_id_count), UVM_NONE)
        else
            `uvm_info("TEST", $sformatf("TEST FAILED (ID counts %0d/%0d)", cfg.rd_id_count, cfg.wr_id_count), UVM_NONE)
    endfunction

endclass
