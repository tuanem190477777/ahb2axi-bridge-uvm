// One buffered burst that ends early, with BUSY cycles before its last beat.
// Then the same words are read back.
class bridge_late_end_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_late_end_seq)

    ahb_burst_e  kind   = BU_INCR8;
    int unsigned last   = 2;    // beat that gets burst_end
    int unsigned busies = 1;    // BUSY cycles before this beat

    function new(string name = "bridge_late_end_seq");
        super.new(name);
    endfunction

    virtual task body();
        ahb_burst_item item = new_item();
        must(item.randomize() with {
            write == 1; mem == MEM_WRITE_BACK; burst == kind; size == 2; addr == 32'h40;
            early_end == 1; end_beat == last; end_gap == busies; end_busy == 0; idle_after == 0;
        });
        send(item);
        item = new_item();
        must(item.randomize() with {
            write == 0; burst == BU_INCR; size == 2; addr == 32'h40; length == last + 1;
        });
        send(item);
    endtask

endclass
