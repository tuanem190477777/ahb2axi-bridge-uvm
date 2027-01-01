// Behaviour of the AXI subordinate. May be changed while the test runs.
class axi_cfg extends uvm_object;

    `uvm_object_utils(axi_cfg)

    int unsigned aw_percent = 100;  // chance of READY in a clock
    int unsigned w_percent  = 100;
    int unsigned ar_percent = 100;
    int unsigned b_delay    = 0;    // highest number of extra clocks
    int unsigned r_delay    = 0;
    int unsigned error_percent = 0;
    axi_order_e  order      = ORDER_FREE;

    function new(string name = "axi_cfg");
        super.new(name);
    endfunction

    function void set_fast();
        aw_percent = 100;
        w_percent  = 100;
        ar_percent = 100;
        b_delay    = 0;
        r_delay    = 0;
        order      = ORDER_FREE;
    endfunction

    function void set_random();
        int unsigned chance[4] = '{100, 60, 30, 10};
        aw_percent = chance[$urandom_range(3)];
        w_percent  = chance[$urandom_range(3)];
        ar_percent = chance[$urandom_range(3)];
        b_delay    = $urandom_range(1) ? 0 : $urandom_range(12);
        r_delay    = $urandom_range(1) ? 0 : $urandom_range(12);
        order      = axi_order_e'($urandom_range(2));
    endfunction

    function axi_resp_e pick_resp();
        if ($urandom_range(99) < error_percent)
            return axi_resp_e'($urandom_range(3, 1));
        return RESP_OKAY;
    endfunction

endclass
