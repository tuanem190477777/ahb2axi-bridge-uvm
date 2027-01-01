class bridge_base_seq extends uvm_sequence #(ahb_burst_item);

    `uvm_object_utils(bridge_base_seq)

    axi_cfg axi;   // behaviour of the memory, set by the test

    const ahb_burst_e FIXED[6] = '{BU_WRAP4, BU_INCR4, BU_WRAP8, BU_INCR8, BU_WRAP16, BU_INCR16};

    function new(string name = "bridge_base_seq");
        super.new(name);
    endfunction

    function ahb_burst_item new_item();
        return ahb_burst_item::type_id::create("item");
    endfunction

    task send(ahb_burst_item item);
        start_item(item);
        finish_item(item);
    endtask

    function void must(bit ok);
        if (!ok)
            `uvm_fatal("SEQ", "randomization failed")
    endfunction

endclass
