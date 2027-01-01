// Coverage of finished operations, and of the order of the AXI write channels
class bridge_coverage extends uvm_subscriber #(bridge_op);

    `uvm_component_utils(bridge_coverage)

    uvm_analysis_imp_axi #(axi_event, bridge_coverage) axi_imp;
    bridge_cfg cfg;

    bridge_op  op;
    ahb_bad_e  bad;
    ahb_mem_e  mem;
    int        beats;
    axi_event  aw, w_first, b, r, ar;
    int        order;      // address minus first data, in clocks
    int        aw_wait, b_wait, r_wait;
    bridge_op_e last_kind;
    bit        last_valid;

    // Which transfers were sent
    covergroup cg_xfer;
        cp_write: coverpoint op.x.write { bins rd = {0}; bins wr = {1}; }
        cp_burst: coverpoint ahb_burst_e'(op.x.burst);
        cp_size:  coverpoint op.x.size { bins b8 = {0}; bins b16 = {1}; bins b32 = {2}; }
        cp_mem:   coverpoint mem { ignore_bins illegal = {MEM_ILLEGAL}; }
        x_burst:  cross cp_write, cp_burst, cp_size;
        x_mem:    cross cp_write, cp_mem, cp_burst;
    endgroup

    // Attribute translation
    covergroup cg_attr with function sample(bit write, bit alloc, bit priv, bit data_access, bit nonsec, bit cacheable);
        cp_write: coverpoint write;
        cp_alloc: coverpoint alloc iff (cacheable);
        cp_prot:  coverpoint {data_access, nonsec, priv};
        x_alloc:  cross cp_write, cp_alloc;
        x_prot:   cross cp_write, cp_prot;
    endgroup

    // How a buffered write burst ended
    covergroup cg_buffered;
        cp_kind:  coverpoint op.kind {
            bins burst = {OP_WR_BURST}; bins varied = {OP_WR_VARIED};
            bins ended = {OP_WR_ENDED}; bins reject = {OP_WR_REJECT};
        }
        cp_burst: coverpoint ahb_burst_e'(op.x.burst) {
            bins fixed[] = {BU_WRAP4, BU_INCR4, BU_WRAP8, BU_INCR8, BU_WRAP16, BU_INCR16};
        }
        cp_resp:  coverpoint op.error;
        x_kind:   cross cp_kind, cp_burst;
        x_resp:   cross cp_kind, cp_resp;
    endgroup

    covergroup cg_ended;
        cp_beats: coverpoint op.beats { bins one = {1}; bins two = {2}; bins mid = {[3:14]}; bins fifteen = {15}; }
    endgroup

    covergroup cg_varied;
        cp_what: coverpoint op.varied { ignore_bins none = {VARY_NONE}; }
    endgroup

    covergroup cg_split;
        cp_segments: coverpoint op.segments { bins one = {1}; bins two = {2}; }
        cp_burst:    coverpoint op.x.burst { bins incr4 = {BU_INCR4}; bins incr8 = {BU_INCR8}; bins incr16 = {BU_INCR16}; }
        x_split:     cross cp_segments, cp_burst;
    endgroup

    // Refused transfers
    covergroup cg_refused;
        cp_bad:   coverpoint bad { ignore_bins none = {BAD_NONE}; }
        cp_where: coverpoint {op.x.write, op.in_burst} {
            bins read = {2'b00}; bins write = {2'b10}; bins buffered = {2'b11};
        }
        x_bad:    cross cp_bad, cp_where;
    endgroup

    covergroup cg_resp;
        cp_kind: coverpoint op.kind { ignore_bins none = {OP_WR_POSTED, OP_REFUSED}; }
        cp_resp: coverpoint op.resp;
        x_resp:  cross cp_kind, cp_resp;
    endgroup

    // Two operations in a row
    covergroup cg_pair;
        cp_first:  coverpoint last_kind { ignore_bins none = {OP_WR_POSTED}; }
        cp_second: coverpoint op.kind   { ignore_bins none = {OP_WR_POSTED}; }
        x_pair:    cross cp_first, cp_second;
    endgroup

    covergroup cg_axi_write;
        cp_len:   coverpoint aw.len { bins single = {0}; bins burst = {[1:15]}; }
        cp_order: coverpoint order { bins addr_first = {[$:-1]}; bins together = {0}; bins data_first = {[1:$]}; }
        cp_aw:    coverpoint aw_wait { bins none = {0}; bins some = {[1:4]}; bins many = {[5:$]}; }
        cp_b:     coverpoint b_wait  { bins quick = {[0:2]}; bins slow = {[3:$]}; }
        x_order:  cross cp_len, cp_order;
    endgroup

    covergroup cg_axi_read;
        cp_r: coverpoint r_wait { bins quick = {[0:2]}; bins slow = {[3:$]}; }
    endgroup

    covergroup cg_id(int rd_last, int wr_last) with function sample(bit write, int id);
        cp_rd: coverpoint id iff (!write) { bins id[] = {[0:rd_last]}; }
        cp_wr: coverpoint id iff (write)  { bins id[] = {[0:wr_last]}; }
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        axi_imp      = new("axi_imp", this);
        if (!uvm_config_db #(bridge_cfg)::get(this, "", "bridge_cfg", cfg))
            `uvm_fatal("COV", "configuration not set")
        cg_xfer      = new();
        cg_attr      = new();
        cg_buffered  = new();
        cg_ended     = new();
        cg_varied    = new();
        cg_split     = new();
        cg_refused   = new();
        cg_resp      = new();
        cg_pair      = new();
        cg_axi_write = new();
        cg_axi_read  = new();
        cg_id        = new(cfg.rd_id_count - 1, cfg.wr_id_count - 1);
    endfunction

    virtual function void write(bridge_op t);
        op  = t;
        bad = op.x.bad_reason();
        mem = ahb_mem_type(op.x.prot);

        if (bad == BAD_NONE) begin
            cg_xfer.sample();
            cg_attr.sample(op.x.write, op.x.prot[5], op.x.prot[1], op.x.prot[0], op.x.nonsec, op.x.prot[4]);
        end else
            cg_refused.sample();

        if (op.kind inside {OP_WR_BURST, OP_WR_VARIED, OP_WR_ENDED, OP_WR_REJECT})
            cg_buffered.sample();
        if (op.kind == OP_WR_ENDED)
            cg_ended.sample();
        if (op.kind == OP_WR_VARIED)
            cg_varied.sample();
        if (op.kind == OP_WR_BURST)
            cg_split.sample();
        if (op.kind != OP_WR_POSTED) begin
            cg_resp.sample();
            if (last_valid)
                cg_pair.sample();
            last_kind  = op.kind;
            last_valid = 1'b1;
        end
    endfunction

    virtual function void write_axi(axi_event e);
        case (e.channel)
            CH_AW: aw = e;
            CH_W:  if (w_first == null) w_first = e;
            CH_B:
                if (aw != null && w_first != null) begin
                    order   = int'(aw.cycle - w_first.cycle);
                    aw_wait = int'(aw.cycle - aw.valid_cycle);
                    b_wait  = int'(e.valid_cycle - aw.cycle);
                    cg_axi_write.sample();
                    cg_id.sample(1'b1, aw.id);
                    w_first = null;
                end
            CH_AR: ar = e;
            CH_R:
                if (ar != null) begin
                    r_wait = int'(e.valid_cycle - ar.cycle);
                    cg_axi_read.sample();
                    cg_id.sample(1'b0, ar.id);
                end
        endcase
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV", $sformatf("xfer=%.1f attr=%.1f buffered=%.1f ended=%.1f varied=%.1f split=%.1f refused=%.1f resp=%.1f pair=%.1f axi_write=%.1f axi_read=%.1f id=%.1f",
                                   cg_xfer.get_coverage(), cg_attr.get_coverage(), cg_buffered.get_coverage(), cg_ended.get_coverage(),
                                   cg_varied.get_coverage(), cg_split.get_coverage(), cg_refused.get_coverage(), cg_resp.get_coverage(),
                                   cg_pair.get_coverage(), cg_axi_write.get_coverage(), cg_axi_read.get_coverage(), cg_id.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("functional coverage = %.2f%%",
                                   (cg_xfer.get_coverage() + cg_attr.get_coverage() + cg_buffered.get_coverage() + cg_ended.get_coverage() +
                                    cg_varied.get_coverage() + cg_split.get_coverage() + cg_refused.get_coverage() + cg_resp.get_coverage() +
                                    cg_pair.get_coverage() + cg_axi_write.get_coverage() + cg_axi_read.get_coverage() + cg_id.get_coverage()) / 12.0), UVM_NONE)
    endfunction

endclass
