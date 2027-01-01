// All burst types, sizes and memory types, legal traffic only
class bridge_access_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_access_seq)

    function new(string name = "bridge_access_seq");
        super.new(name);
    endfunction

    virtual task body();
        ahb_burst_item item, back;

        // Write, then read the same addresses
        for (int b = 0; b < 8; b++)
            for (int s = 0; s < 3; s++)
                for (int m = 0; m < 5; m++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == 1; burst == ahb_burst_e'(b); size == s; mem == ahb_mem_e'(m);
                        disable soft busy_percent;
                        busy_percent dist {0 := 2, 30 := 1};
                    });
                    send(item);
                    back = new_item();
                    must(back.randomize() with {
                        write == 0; burst == ahb_burst_e'(b); size == s; mem == ahb_mem_e'(m);
                        length == item.length; addr == item.addr;
                        disable soft busy_percent;
                        busy_percent dist {0 := 2, 30 := 1};
                    });
                    send(back);
                end

        // Every attribute bit, for reads and writes
        for (int i = 0; i < 64; i++) begin
            item = new_item();
            must(item.randomize() with {
                {write, mem == MEM_WRITE_BACK, alloc, data_access, nonsec, priv} == 6'(i);
                mem inside {MEM_WRITE_BACK, MEM_WRITE_THROUGH};
                length <= 4;
            });
            send(item);
        end
    endtask

endclass
