// Buffered bursts that do not stay one AXI burst
class bridge_end_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_end_seq)

    function new(string name = "bridge_end_seq");
        super.new(name);
    endfunction

    virtual task body();
        early_ends();
        varied_attributes();
        page_crossings();
        ignored_ends();
    endtask

    // burst_end at every beat; then IDLE, BUSY, or the next burst at once
    task early_ends();
        ahb_burst_item item;
        foreach (FIXED[b])
            for (int n = 0; n < ahb_fixed_beats(FIXED[b]) - 1; n++)
                for (int after = 0; after < 4; after++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == 1; mem == MEM_WRITE_BACK; burst == FIXED[b];
                        early_end == 1; end_beat == n;
                        end_busy   == (after == 1);
                        idle_after == ((after == 0) ? 2 : 0);
                        disable soft busy_percent;
                        busy_percent dist {0 := 2, 40 := 1};
                    });
                    send(item);
                    if (after >= 2) begin
                        item = new_item();
                        must(item.randomize() with { sel == (after == 2); length <= 4; });
                        send(item);
                    end
                end
    endtask

    task varied_attributes();
        ahb_burst_item item;
        foreach (FIXED[b])
            for (int v = 1; v <= 4; v++)
                for (int where = 0; where < 2; where++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == 1; mem == MEM_WRITE_BACK; burst == FIXED[b];
                        vary == ahb_vary_e'(v);
                        where == 1 -> vary_beat == length - 1;
                    });
                    send(item);
                end
    endtask

    // Illegal in AHB, but the bridge must keep the AXI bursts inside 4 KiB
    task page_crossings();
        ahb_burst_item item;
        for (int b = 3; b < 8; b += 2)
            for (int s = 0; s < 3; s++)
                for (int n = 1; n < ahb_fixed_beats(3'(b)); n++) begin
                    item = new_item();
                    must(item.randomize() with {
                        write == 1; mem == MEM_WRITE_BACK; burst == ahb_burst_e'(b); size == s;
                        cross_4k == 1; (4096 - (addr % 4096)) == (n << s);
                    });
                    send(item);
                end
        // Together with an early end or a changed attribute there is no burst to split
        repeat (20) begin
            item = new_item();
            must(item.randomize() with {
                write == 1; mem == MEM_WRITE_BACK; cross_4k == 1;
                early_end == (vary == VARY_NONE);
                disable soft vary;
                vary dist {VARY_NONE := 1, VARY_PRIV := 1};
            });
            send(item);
        end
    endtask

    // burst_end during reads, single writes, last beats, BUSY and IDLE
    task ignored_ends();
        ahb_burst_item item;
        repeat (80) begin
            item = new_item();
            must(item.randomize() with { stray_end == 1; busy_percent == 20; length <= 8; });
            send(item);
        end
    endtask

endclass
