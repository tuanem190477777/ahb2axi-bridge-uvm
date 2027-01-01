class bridge_env extends uvm_env;

    `uvm_component_utils(bridge_env)

    ahb_agent         ahb;
    axi_agent         axi;
    bridge_scoreboard scoreboard;
    bridge_coverage   coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ahb        = ahb_agent::type_id::create("ahb", this);
        axi        = axi_agent::type_id::create("axi", this);
        scoreboard = bridge_scoreboard::type_id::create("scoreboard", this);
        coverage   = bridge_coverage::type_id::create("coverage", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        ahb.monitor.ap.connect(scoreboard.ahb_imp);
        axi.monitor.ap.connect(scoreboard.axi_imp);
        axi.monitor.ap.connect(coverage.axi_imp);
        scoreboard.ap.connect(coverage.analysis_export);
    endfunction

endclass
