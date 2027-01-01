// Every two kinds of operation in a row, without a pause between them
class bridge_pair_seq extends bridge_base_seq;

    `uvm_object_utils(bridge_pair_seq)

    const bridge_op_e KINDS[7] = '{OP_READ, OP_WR_SINGLE, OP_WR_BURST, OP_WR_VARIED,
                                   OP_WR_ENDED, OP_WR_REJECT, OP_REFUSED};

    function new(string name = "bridge_pair_seq");
        super.new(name);
    endfunction

    virtual task body();
        foreach (KINDS[i])
            foreach (KINDS[j]) begin
                send_kind(KINDS[i]);
                send_kind(KINDS[j]);
            end
    endtask

    task send_kind(bridge_op_e kind);
        ahb_burst_item item = new_item();
        must(item.randomize() with {
            idle_after == 0;
            end_busy   == 0;
            write == !(kind inside {OP_READ, OP_REFUSED});
            if (kind inside {OP_READ, OP_WR_SINGLE, OP_REFUSED})
                burst == BU_SINGLE;
            else {
                burst inside {BU_WRAP4, BU_INCR4};
                mem == MEM_WRITE_BACK;
            }
            kind == OP_REFUSED   -> bad == BAD_LOCK;
            kind == OP_WR_VARIED -> vary == VARY_PRIV;
            kind == OP_WR_ENDED  -> early_end == 1;
            kind == OP_WR_REJECT -> bad == BAD_SHAREABLE && bad_beat == length - 1;
        });
        send(item);
    endtask

endclass
