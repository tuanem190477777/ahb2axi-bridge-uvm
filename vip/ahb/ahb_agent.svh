typedef uvm_sequencer #(ahb_burst_item) ahb_sequencer;

class ahb_agent extends uvm_agent;

    `uvm_component_utils(ahb_agent)

    ahb_sequencer sequencer;
    ahb_driver    driver;
    ahb_monitor   monitor;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        monitor = ahb_monitor::type_id::create("monitor", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = ahb_sequencer::type_id::create("sequencer", this);
            driver    = ahb_driver::type_id::create("driver", this);
        end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction

endclass
