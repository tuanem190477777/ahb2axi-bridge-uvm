class bridge_access_test extends bridge_base_test;
    `uvm_component_utils(bridge_access_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_access();
    endtask
endclass

class bridge_end_test extends bridge_base_test;
    `uvm_component_utils(bridge_end_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_end();
    endtask
endclass

// One burst that ends early: +BURST=<HBURST> +LAST=<beat> +BUSY=<cycles>
class bridge_late_end_test extends bridge_base_test;
    `uvm_component_utils(bridge_late_end_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        bridge_late_end_seq seq = bridge_late_end_seq::type_id::create("late_end_seq");
        int value;
        if ($value$plusargs("BURST=%d", value))
            seq.kind = ahb_burst_e'(value);
        void'($value$plusargs("LAST=%d", seq.last));
        void'($value$plusargs("BUSY=%d", seq.busies));
        axi.set_fast();
        axi.error_percent = 0;
        run_seq(seq);
    endtask
endclass

class bridge_refuse_test extends bridge_base_test;
    `uvm_component_utils(bridge_refuse_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_refuse();
    endtask
endclass

class bridge_random_test extends bridge_base_test;
    `uvm_component_utils(bridge_random_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_random();
    endtask
endclass

// Reset at random times while random traffic is running
class bridge_reset_test extends bridge_base_test;
    `uvm_component_utils(bridge_reset_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_resets(30);
    endtask

    task run_resets(int count);
        bit running = 1'b1;
        fork
            begin
                run_random();
                running = 1'b0;
            end
            repeat (count) begin
                #($urandom_range(3000, 200) * 1ns);
                if (running)
                    rst_vif.apply($urandom_range(5, 1));
            end
        join
    endtask
endclass

class bridge_full_test extends bridge_reset_test;
    `uvm_component_utils(bridge_full_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_access();
        run_end();
        run_refuse();
        run_pairs();
        run_random();
        run_resets(20);
    endtask
endclass
