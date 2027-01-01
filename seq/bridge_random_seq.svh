class bridge_random_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_random_seq)

    int unsigned num_items = 600;

    function new(string name = "bridge_random_seq");
        super.new(name);
    endfunction

    virtual task body();
        ahb_burst_item item;
        for (int i = 0; i < num_items; i++) begin
            // New behaviour of the memory from time to time
            if (i % 25 == 0) begin
                axi.set_random();
                axi.error_percent = $urandom_range(1) ? 0 : 20;
            end
            item = new_item();
            must(item.randomize() with {
                disable soft sel;
                sel       dist {1 := 15, 0 := 1};
                mem       dist {MEM_WRITE_BACK := 6, MEM_DEVICE_NE := 1, MEM_DEVICE_E := 1,
                                MEM_NON_CACHEABLE := 1, MEM_WRITE_THROUGH := 1};
                write     dist {1 := 2, 0 := 1};
                disable soft bad;
                bad       dist {BAD_NONE := 20, [BAD_LOCK:BAD_ALIGN] :/ 3};
                disable soft vary;
                vary      dist {VARY_NONE := 12, [VARY_ALLOC:VARY_NONSEC] :/ 2};
                disable soft early_end;
                early_end dist {0 := 5, 1 := 1};
                disable soft cross_4k;
                cross_4k  dist {0 := 20, 1 := 1};
                disable soft stray_end;
                stray_end dist {0 := 10, 1 := 1};
                disable soft stop_on_error;
                stop_on_error dist {0 := 1, 1 := 1};
                disable soft busy_percent;
                busy_percent  dist {0 := 3, 15 := 1, 50 := 1};
            });
            send(item);
        end
    endtask

endclass
