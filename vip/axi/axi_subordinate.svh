// AXI4 memory. Answers one write and one read at a time, in order.
class axi_subordinate extends uvm_component;

    `uvm_component_utils(axi_subordinate)

    virtual axi_if vif;
    axi_cfg        cfg;
    axi_mem        mem;

    protected axi_event aw_q[$];
    protected axi_event w_q[$];
    protected axi_event ar_q[$];
    protected int       bursts_in;  // complete write data bursts in w_q
    protected bit       awready, wready, arready, bvalid, rvalid;
    protected int       b_wait, r_wait;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual axi_if)::get(this, "", "vif", vif))
            `uvm_fatal("AXI_SUB", "virtual interface not set")
        if (!uvm_config_db #(axi_cfg)::get(this, "", "cfg", cfg))
            `uvm_fatal("AXI_SUB", "configuration not set")
        mem = axi_mem::type_id::create("mem");
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            clear();
            wait (vif.rst_n === 1'b1);
            fork
                respond();
                @(negedge vif.rst_n);
            join_any
            disable fork;
        end
    endtask

    function void clear();
        aw_q.delete();
        w_q.delete();
        ar_q.delete();
        bursts_in = 0;
        {awready, wready, arready, bvalid, rvalid} = '0;
        vif.awready <= 1'b0;
        vif.wready  <= 1'b0;
        vif.arready <= 1'b0;
        vif.bvalid  <= 1'b0;
        vif.bid     <= '0;
        vif.bresp   <= '0;
        vif.rvalid  <= 1'b0;
        vif.rid     <= '0;
        vif.rdata   <= '0;
        vif.rresp   <= '0;
        vif.rlast   <= 1'b0;
        mem.clear();
    endfunction

    task respond();
        forever begin
            @(vif.drv_cb);
            take_requests();
            write_response();
            read_response();
            drive_ready();
        end
    endtask

    function void take_requests();
        axi_event e;
        if (awready && vif.drv_cb.awvalid === 1'b1) begin
            e = axi_event::type_id::create("aw");
            e.id    = vif.drv_cb.awid;
            e.addr  = vif.drv_cb.awaddr;
            e.len   = vif.drv_cb.awlen;
            e.size  = vif.drv_cb.awsize;
            e.burst = vif.drv_cb.awburst;
            aw_q.push_back(e);
            b_wait = $urandom_range(cfg.b_delay);
        end
        if (wready && vif.drv_cb.wvalid === 1'b1) begin
            e = axi_event::type_id::create("w");
            e.data = vif.drv_cb.wdata;
            e.strb = vif.drv_cb.wstrb;
            e.last = vif.drv_cb.wlast;
            w_q.push_back(e);
            if (e.last)
                bursts_in++;
        end
        if (arready && vif.drv_cb.arvalid === 1'b1) begin
            e = axi_event::type_id::create("ar");
            e.id   = vif.drv_cb.arid;
            e.addr = vif.drv_cb.araddr;
            ar_q.push_back(e);
            r_wait = $urandom_range(cfg.r_delay);
        end
    endfunction

    function void write_response();
        if (bvalid) begin
            if (vif.drv_cb.bready !== 1'b1)
                return;
            bvalid = 1'b0;
        end else if (aw_q.size() != 0 && bursts_in != 0) begin
            if (b_wait > 0)
                b_wait--;
            else begin
                axi_event aw = aw_q.pop_front();
                store(aw);
                bursts_in--;
                bvalid = 1'b1;
                vif.drv_cb.bid   <= aw.id;
                vif.drv_cb.bresp <= cfg.pick_resp();
            end
        end
        vif.drv_cb.bvalid <= bvalid;
    endfunction

    function void store(axi_event aw);
        bit [31:0] bytes = (aw.len + 1) << aw.size;
        bit [31:0] addr;
        axi_event  w;
        for (int i = 0; i <= aw.len; i++) begin
            addr = aw.addr + (i << aw.size);
            if (aw.burst == AXI_WRAP)
                addr = (aw.addr & ~(bytes - 1)) | (addr & (bytes - 1));
            if (w_q.size() == 0) begin
                `uvm_error("AXI_SUB", "WLAST came before all beats of the burst")
                return;
            end
            w = w_q.pop_front();
            mem.write(addr, w.data, w.strb);
            if (w.last)
                break;
        end
    endfunction

    function void read_response();
        if (rvalid) begin
            if (vif.drv_cb.rready !== 1'b1)
                return;
            rvalid = 1'b0;
        end else if (ar_q.size() != 0) begin
            if (r_wait > 0)
                r_wait--;
            else begin
                axi_event ar = ar_q.pop_front();
                rvalid = 1'b1;
                vif.drv_cb.rid   <= ar.id;
                vif.drv_cb.rdata <= mem.read(ar.addr);
                vif.drv_cb.rresp <= cfg.pick_resp();
                vif.drv_cb.rlast <= 1'b1;
            end
        end
        vif.drv_cb.rvalid <= rvalid;
    endfunction

    function void drive_ready();
        bit aw_ok = 1'b1;
        bit w_ok  = 1'b1;
        if (cfg.order == ORDER_AW_WAITS_W)
            aw_ok = (vif.drv_cb.wvalid === 1'b1) || w_q.size() != 0;
        if (cfg.order == ORDER_W_WAITS_AW)
            w_ok = aw_q.size() != 0 && bursts_in == 0;
        awready = aw_ok && $urandom_range(99) < cfg.aw_percent;
        wready  = w_ok && $urandom_range(99) < cfg.w_percent;
        arready = $urandom_range(99) < cfg.ar_percent;
        vif.drv_cb.awready <= awready;
        vif.drv_cb.wready  <= wready;
        vif.drv_cb.arready <= arready;
    endfunction

endclass
