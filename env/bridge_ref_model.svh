// Written from the specification of the bridge. Turns AHB events into the AXI
// handshakes that must follow. It never looks inside the design.
class bridge_ref_model extends uvm_object;

    `uvm_object_utils(bridge_ref_model)

    axi_event exp_aw[$];
    axi_event exp_w[$];
    axi_event exp_ar[$];
    bridge_op op;           // operation of the current data phase

    protected ahb_xfer burst[$];   // beats of the buffered burst
    protected bit      buffering;
    protected int      burst_beats;

    function new(string name = "bridge_ref_model");
        super.new(name);
    endfunction

    function void reset();
        exp_aw.delete();
        exp_w.delete();
        exp_ar.delete();
        burst.delete();
        buffering = 1'b0;
        op        = null;
    endfunction

    function bit is_busy();
        return exp_aw.size() != 0 || exp_w.size() != 0 || exp_ar.size() != 0 || buffering;
    endfunction

    // Address phase
    function void accept(ahb_xfer x, longint cycle);
        bit bad = (x.bad_reason() != BAD_NONE);

        op   = bridge_op::type_id::create("op");
        op.x = x;
        if (buffering && !(x.trans == TR_SEQ && x.write))
            `uvm_error("REF", "testbench broke the rules: a buffered burst stopped without burst_end")

        if (buffering) begin
            op.in_burst = 1'b1;
            if (bad) begin
                op.kind  = OP_WR_REJECT;
                op.beats = burst.size() + 1;
                write_singles(-1);
            end else begin
                burst.push_back(x);
                op.kind = OP_WR_POSTED;
                if (burst.size() == burst_beats)
                    op.kind = is_uniform(op.varied) ? OP_WR_BURST : OP_WR_VARIED;
            end
        end else if (bad)
            op.kind = OP_REFUSED;
        else if (!x.write) begin
            op.kind   = OP_READ;
            op.r_left = 1'b1;
            exp_ar.push_back(address(x, 0, AXI_INCR, cycle));
        end else if (x.trans == TR_NONSEQ && ahb_fixed_beats(x.burst) > 1 && ahb_mem_type(x.prot) == MEM_WRITE_BACK) begin
            op.kind     = OP_WR_POSTED;
            op.in_burst = 1'b1;
            buffering   = 1'b1;
            burst_beats = ahb_fixed_beats(x.burst);
            burst       = '{x};
        end else begin
            op.kind   = OP_WR_SINGLE;
            op.b_left = 1;
            exp_aw.push_back(address(x, 0, AXI_INCR, cycle));
        end
        op.segments = op.b_left;
    endfunction

    // First cycle of a write data phase
    function void data(longint cycle);
        case (op.kind)
            OP_WR_SINGLE: exp_w.push_back(beat(op.x, 1'b1));
            OP_WR_BURST: begin
                op.beats = burst.size();
                write_bursts(cycle);
            end
            OP_WR_VARIED: begin
                op.beats = burst.size();
                write_singles(cycle);
            end
            default: ;
        endcase
        op.segments = op.b_left;
    endfunction

    // burst_end matters only while a buffered beat that is not the last one is pending
    function bit burst_end(longint cycle);
        if (op == null || op.kind != OP_WR_POSTED)
            return 1'b0;
        op.kind     = OP_WR_ENDED;
        op.beats    = burst.size();
        write_singles(cycle);
        op.segments = op.b_left;
        return 1'b1;
    endfunction

    function void done();
        op = null;
    endfunction

    // start < 0: no limit for the latency
    protected function void write_singles(longint start);
        foreach (burst[i]) begin
            exp_aw.push_back(address(burst[i], 0, AXI_INCR, (i == 0) ? start : -1));
            exp_w.push_back(beat(burst[i], 1'b1));
        end
        op.b_left = burst.size();
        burst.delete();
        buffering = 1'b0;
    endfunction

    // One AXI burst, or two when the addresses cross a 4 KiB boundary
    protected function void write_bursts(longint start);
        int first;
        for (int i = 0; i < burst.size(); i++) begin
            bit last = (i == burst.size() - 1) || (burst[i + 1].addr[31:12] != burst[i].addr[31:12]);
            exp_w.push_back(beat(burst[i], last));
            if (last) begin
                exp_aw.push_back(address(burst[first], i - first, ahb_is_wrap(burst[0].burst) ? AXI_WRAP : AXI_INCR,
                                         (first == 0) ? start : -1));
                op.b_left++;
                first = i + 1;
            end
        end
        burst.delete();
        buffering = 1'b0;
    endfunction

    // All attributes that go to AXI must be the same for an AXI burst
    protected function bit is_uniform(output ahb_vary_e varied);
        varied = VARY_NONE;
        foreach (burst[i]) begin
            if (burst[i].prot[5] != burst[0].prot[5]) varied = VARY_ALLOC;
            if (burst[i].prot[1] != burst[0].prot[1]) varied = VARY_PRIV;
            if (burst[i].prot[0] != burst[0].prot[0]) varied = VARY_DATA;
            if (burst[i].nonsec  != burst[0].nonsec)  varied = VARY_NONSEC;
        end
        return varied == VARY_NONE;
    endfunction

    protected function axi_event address(ahb_xfer x, int len, axi_burst_e kind, longint start);
        axi_event e = axi_event::type_id::create("exp");
        e.channel     = x.write ? CH_AW : CH_AR;
        e.addr        = x.addr;
        e.len         = 8'(len);
        e.size        = x.size;
        e.burst       = kind;
        e.cache[0]    = x.prot[2];
        e.cache[1]    = x.prot[3];
        e.cache[2]    = x.prot[4] & (x.write ? ~x.prot[5] :  x.prot[5]);
        e.cache[3]    = x.prot[4] & (x.write ?  x.prot[5] : ~x.prot[5]);
        e.prot        = {~x.prot[0], x.nonsec, x.prot[1]};
        e.valid_cycle = start;
        return e;
    endfunction

    protected function axi_event beat(ahb_xfer x, bit last);
        axi_event e = axi_event::type_id::create("exp");
        e.channel = CH_W;
        e.data    = x.data;
        e.strb    = x.strb;
        e.last    = last;
        return e;
    endfunction

endclass
