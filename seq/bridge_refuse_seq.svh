// Illegal transfers: alone, in bursts, and inside a buffered burst
class bridge_refuse_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_refuse_seq)

    function new(string name = "bridge_refuse_seq");
        super.new(name);
    endfunction

    virtual task body();
        ahb_burst_item item;

        for (int b = 0; b < 8; b++)
            for (int w = 0; w < 2; w++)
                for (int reason = 1; reason <= 5; reason++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == w; burst == ahb_burst_e'(b); bad == ahb_bad_e'(reason);
                        length <= 16;
                        disable soft stop_on_error;
                        stop_on_error dist {0 := 1, 1 := 1};
                    });
                    send(item);
                end

        // First, second and last beat of a buffered burst
        foreach (FIXED[b])
            for (int reason = 1; reason <= 5; reason++)
                for (int where = 0; where < 3; where++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == 1; mem == MEM_WRITE_BACK; burst == FIXED[b]; bad == ahb_bad_e'(reason);
                        bad_beat == ((where == 2) ? length - 1 : where);
                        disable soft stop_on_error;
                        stop_on_error dist {0 := 1, 1 := 1};
                        disable soft busy_percent;
                        busy_percent dist {0 := 2, 40 := 1};
                    });
                    send(item);
                end
    endtask

endclass
