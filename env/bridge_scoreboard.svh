`uvm_analysis_imp_decl(_ahb)
`uvm_analysis_imp_decl(_axi)

class bridge_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(bridge_scoreboard)

    uvm_analysis_imp_ahb #(ahb_event, bridge_scoreboard) ahb_imp;
    uvm_analysis_imp_axi #(axi_event, bridge_scoreboard) axi_imp;
    uvm_analysis_port #(bridge_op) ap;  // finished operations, for coverage

    bridge_cfg       cfg;
    bridge_ref_model model;
    axi_mem          mem;               // what the memory must hold, built from AHB

    int num_xfers, num_aw, num_ar, num_bursts, num_errors, num_ignored_ends;
    int worst_latency;

    protected bit [2:0] wr_id, rd_id;
    protected bit       aw_open, ar_open;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ahb_imp = new("ahb_imp", this);
        axi_imp = new("axi_imp", this);
        ap      = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(bridge_cfg)::get(this, "", "bridge_cfg", cfg))
            `uvm_fatal("SCB", "configuration not set")
        model = bridge_ref_model::type_id::create("model");
        mem   = axi_mem::type_id::create("mem");
    endfunction

    // ---------------------------------------------------------------- AHB side

    virtual function void write_ahb(ahb_event e);
        case (e.kind)
            EV_RESET: begin
                model.reset();
                mem.clear();
                wr_id   = '0;
                rd_id   = '0;
                aw_open = 1'b0;
                ar_open = 1'b0;
            end
            EV_ADDR: model.accept(e.x, e.cycle);
            EV_DATA: begin
                if (e.x.bad_reason() == BAD_NONE)
                    mem.write(e.x.addr, e.x.data, e.x.strb);
                model.data(e.cycle);
            end
            EV_BURST_END:
                if (!model.burst_end(e.cycle))
                    num_ignored_ends++;
            EV_DONE: check_done(model.op);
        endcase
    endfunction

    function void check_done(bridge_op op);
        num_xfers++;
        if (op.kind != OP_WR_POSTED && (model.is_busy() || op.b_left != 0 || op.r_left))
            `uvm_error("SCB_EARLY", {op.kind.name(), " answered before the AXI transfer was finished: ", op.x.convert2string()})

        if (op.x.resp != op.expected_resp())
            `uvm_error("SCB_RESP", $sformatf("%s HRESP=%0b, expected %0b: %s",
                                             op.kind.name(), op.x.resp, op.expected_resp(), op.x.convert2string()))
        num_errors += op.x.resp;

        if (op.kind == OP_READ && !op.error) begin
            if (op.x.rdata !== op.rdata)
                `uvm_error("SCB_RDATA", $sformatf("HRDATA is not RDATA=%08h: %s", op.rdata, op.x.convert2string()))
            if (op.x.rdata !== mem.read(op.x.addr))
                `uvm_error("SCB_MEM", $sformatf("read does not return the written data %08h: %s",
                                                mem.read(op.x.addr), op.x.convert2string()))
        end
        ap.write(op);
        model.done();
    endfunction

    // ---------------------------------------------------------------- AXI side

    virtual function void write_axi(axi_event e);
        case (e.channel)
            CH_AW: begin
                num_aw++;
                num_bursts += (e.len != 0);
                check_address(e, model.exp_aw, wr_id, aw_open);
                aw_open = 1'b1;
            end
            CH_AR: begin
                num_ar++;
                check_address(e, model.exp_ar, rd_id, ar_open);
                ar_open = 1'b1;
            end
            CH_W: check_data(e);
            CH_B: begin
                aw_open = 1'b0;
                wr_id   = next_id(wr_id, cfg.wr_id_count);
                if (model.op == null || model.op.b_left == 0)
                    `uvm_error("SCB_B", "write response was taken without a pending write")
                else
                    model.op.b_left--;
                note_resp(e);
            end
            CH_R: begin
                ar_open = 1'b0;
                rd_id   = next_id(rd_id, cfg.rd_id_count);
                if (model.op == null || !model.op.r_left)
                    `uvm_error("SCB_R", "read response was taken without a pending read")
                else begin
                    model.op.r_left = 1'b0;
                    model.op.rdata  = e.data;
                end
                note_resp(e);
            end
        endcase
    endfunction

    function void check_address(axi_event e, ref axi_event expected[$], input bit [2:0] id, bit open);
        axi_event x;
        if (expected.size() == 0) begin
            `uvm_error("SCB_ADDR", {"unexpected request: ", e.convert2string()})
            return;
        end
        x    = expected.pop_front();
        x.id = id;
        if ({e.id, e.addr, e.len, e.size, e.burst, e.lock, e.cache, e.prot} !=
            {x.id, x.addr, x.len, x.size, x.burst, x.lock, x.cache, x.prot})
            `uvm_error("SCB_ADDR", {"got ", e.convert2string(), ", expected ", x.convert2string()})
        if (open)
            `uvm_error("SCB_OPEN", {"second request before the response: ", e.convert2string()})
        if (x.valid_cycle >= 0) begin
            int latency = int'(e.valid_cycle - x.valid_cycle);
            if (latency > worst_latency)
                worst_latency = latency;
            if (latency > cfg.max_latency)
                `uvm_error("SCB_LATENCY", $sformatf("request after %0d clocks: %s", latency, e.convert2string()))
        end
    endfunction

    function void check_data(axi_event e);
        axi_event x;
        if (model.exp_w.size() == 0) begin
            `uvm_error("SCB_WDATA", {"unexpected data: ", e.convert2string()})
            return;
        end
        x = model.exp_w.pop_front();
        if ({e.data, e.strb, e.last} != {x.data, x.strb, x.last})
            `uvm_error("SCB_WDATA", {"got ", e.convert2string(), ", expected ", x.convert2string()})
    endfunction

    function void note_resp(axi_event e);
        if (model.op != null && e.resp != RESP_OKAY) begin
            model.op.error = 1'b1;
            model.op.resp  = e.resp;
        end
    endfunction

    function bit [2:0] next_id(bit [2:0] id, int unsigned count);
        return (id == count - 1) ? 3'd0 : id + 3'd1;
    endfunction

    // -------------------------------------------------------------- End of test

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (model.op != null || model.is_busy())
            `uvm_error("SCB_END", "transfers are not finished at the end of the test")
        if (num_xfers == 0)
            `uvm_error("SCB_END", "no transfer was checked")
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCB", $sformatf("AHB transfers=%0d (ERROR=%0d), AXI writes=%0d (bursts=%0d), AXI reads=%0d, worst latency=%0d, ignored burst_end=%0d",
                                   num_xfers, num_errors, num_aw, num_bursts, num_ar, worst_latency, num_ignored_ends), UVM_NONE)
    endfunction

endclass
