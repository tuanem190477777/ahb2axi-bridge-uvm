// Passive: only the monitor, for a real AXI subordinate
class axi_agent extends uvm_agent;

    `uvm_component_utils(axi_agent)

    axi_subordinate subordinate;
    axi_monitor     monitor;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        monitor = axi_monitor::type_id::create("monitor", this);
        if (get_is_active() == UVM_ACTIVE)
            subordinate = axi_subordinate::type_id::create("subordinate", this);
    endfunction

endclass
