class ahb_monitor extends uvm_monitor;

    `uvm_component_utils(ahb_monitor)

    virtual ahb_if vif;
    uvm_analysis_port #(ahb_event) ap;

    longint cycle;

    localparam int MAX_WAITS = 5000;  // far above any delay of the memory

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual ahb_if)::get(this, "", "vif", vif))
            `uvm_fatal("AHB_MON", "virtual interface not set")
    endfunction

    virtual task run_phase(uvm_phase phase);
        ahb_xfer x;
        bit      first;
        bit      in_reset;

        forever begin
            @(vif.mon_cb);
            cycle++;

            if (vif.mon_cb.rst_n !== 1'b1) begin
                if (!in_reset)
                    send(EV_RESET, null);
                in_reset = 1'b1;
                x = null;
                continue;
            end
            in_reset = 1'b0;

            // Data phase
            if (x != null && first && x.write) begin
                x.data = vif.mon_cb.hwdata;
                x.strb = vif.mon_cb.hwstrb;
                send(EV_DATA, x);
            end
            first = 1'b0;
            if (vif.mon_cb.burst_end === 1'b1)
                send(EV_BURST_END, x);
            if (x != null) begin
                if (vif.mon_cb.hready === 1'b1) begin
                    x.resp  = vif.mon_cb.hresp;
                    x.rdata = vif.mon_cb.hrdata;
                    send(EV_DONE, x);
                    x = null;
                end else begin
                    x.waits++;
                    if (x.waits == MAX_WAITS)
                        `uvm_fatal("AHB_MON", {"no answer: ", x.convert2string()})
                end
            end

            // Address phase
            if (vif.mon_cb.hready === 1'b1 && vif.mon_cb.hsel === 1'b1 && vif.mon_cb.htrans[1] === 1'b1) begin
                x     = collect();
                first = 1'b1;
                send(EV_ADDR, x);
            end
        end
    endtask

    function ahb_xfer collect();
        ahb_xfer x = ahb_xfer::type_id::create("x");
        x.sel    = 1'b1;
        x.trans  = ahb_trans_e'(vif.mon_cb.htrans);
        x.write  = vif.mon_cb.hwrite;
        x.size   = vif.mon_cb.hsize;
        x.burst  = vif.mon_cb.hburst;
        x.addr   = vif.mon_cb.haddr;
        x.prot   = vif.mon_cb.hprot;
        x.nonsec = vif.mon_cb.hnonsec;
        x.lock   = vif.mon_cb.hmastlock;
        return x;
    endfunction

    function void send(ahb_event_e kind, ahb_xfer x);
        ahb_event e = ahb_event::type_id::create("e");
        e.kind  = kind;
        e.x     = x;
        e.cycle = cycle;
        if (kind == EV_DONE)
            `uvm_info("AHB_MON", x.convert2string(), UVM_HIGH)
        ap.write(e);
    endfunction

endclass
