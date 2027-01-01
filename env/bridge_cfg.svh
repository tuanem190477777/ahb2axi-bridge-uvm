class bridge_cfg extends uvm_object;

    `uvm_object_utils(bridge_cfg)

    int unsigned rd_id_count = 1;  // parameters of the design
    int unsigned wr_id_count = 1;
    int unsigned max_latency = 6;  // AHB address to AXI address, in clocks

    function new(string name = "bridge_cfg");
        super.new(name);
    endfunction

endclass
