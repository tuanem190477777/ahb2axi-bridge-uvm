// Pipelined AHB manager: the next address phase overlaps the current data phase
class ahb_driver extends uvm_driver #(ahb_burst_item);

    `uvm_component_utils(ahb_driver)

    virtual ahb_if vif;

    protected ahb_xfer phases[$];
    protected ahb_xfer addr_phase;
    protected ahb_xfer data_phase;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual ahb_if)::get(this, "", "vif", vif))
            `uvm_fatal("AHB_DRV", "virtual interface not set")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            clear();
            wait (vif.rst_n === 1'b1);
            fork
                drive();
                @(negedge vif.rst_n);
            join_any
            disable fork;
        end
    endtask

    function void clear();
        phases.delete();
        addr_phase     = null;
        data_phase     = null;
        vif.hsel      <= 1'b0;
        vif.burst_end <= 1'b0;
        vif.htrans    <= TR_IDLE;
        vif.haddr     <= '0;
        vif.hwrite    <= 1'b0;
        vif.hsize     <= '0;
        vif.hburst    <= '0;
        vif.hprot     <= '0;
        vif.hnonsec   <= 1'b0;
        vif.hmastlock <= 1'b0;
        vif.hwdata    <= '0;
        vif.hwstrb    <= '0;
    endfunction

    task drive();
        forever begin
            @(vif.drv_cb);
            if (vif.drv_cb.hready === 1'b1) begin
                data_phase = addr_phase;
                get_phase();
                drive_addr();
                drive_data();
            end else begin
                vif.drv_cb.burst_end <= 1'b0;
                // First ERROR cycle: the manager may cancel the rest of the burst
                if (vif.drv_cb.hresp === 1'b1 && data_phase != null &&
                    data_phase.stop_on_error && !data_phase.last) begin
                    phases.delete();
                    addr_phase = null;
                    drive_addr();
                end
            end
        end
    endtask

    task get_phase();
        addr_phase = null;
        if (phases.size() == 0) begin
            seq_item_port.try_next_item(req);
            if (req != null) begin
                `uvm_info("AHB_DRV", req.convert2string(), UVM_HIGH)
                req.expand(phases);
                seq_item_port.item_done();
            end
        end
        if (phases.size() != 0)
            addr_phase = phases.pop_front();
    endtask

    function void drive_addr();
        if (addr_phase == null) begin
            vif.drv_cb.htrans <= TR_IDLE;
            return;
        end
        vif.drv_cb.hsel      <= addr_phase.sel;
        vif.drv_cb.htrans    <= addr_phase.trans;
        vif.drv_cb.hwrite    <= addr_phase.write;
        vif.drv_cb.hsize     <= addr_phase.size;
        vif.drv_cb.hburst    <= addr_phase.burst;
        vif.drv_cb.haddr     <= addr_phase.addr;
        vif.drv_cb.hprot     <= addr_phase.prot;
        vif.drv_cb.hnonsec   <= addr_phase.nonsec;
        vif.drv_cb.hmastlock <= addr_phase.lock;
    endfunction

    function void drive_data();
        bit write = (data_phase != null) && data_phase.is_transfer() && data_phase.write;
        vif.drv_cb.hwdata    <= write ? data_phase.data : $urandom();
        vif.drv_cb.hwstrb    <= write ? data_phase.strb : 4'($urandom());
        vif.drv_cb.burst_end <= (data_phase != null) && data_phase.burst_end;
    endfunction

    // Returns when everything that was accepted from the sequencer is finished
    task wait_idle();
        do @(vif.mon_cb);
        while (phases.size() != 0 || addr_phase != null || data_phase != null);
    endtask

endclass
