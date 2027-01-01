`timescale 1ns/1ps

// Parameters of the design, changed with +define+
`ifndef RD_IDS
`define RD_IDS 1
`endif
`ifndef WR_IDS
`define WR_IDS 1
`endif

module tb_top;

    import uvm_pkg::*;
    import ahb_pkg::*;
    import axi_pkg::*;
    import bridge_test_pkg::*;

    logic clk = 1'b0;
    always #5ns clk = ~clk;

    reset_if rst (.clk(clk));
    ahb_if   ahb (.clk(clk), .rst_n(rst.rst_n));
    axi_if   axi (.clk(clk), .rst_n(rst.rst_n));

    // HREADY comes from the subordinate that owns the data phase
    logic other_ready;
    logic bridge_owns;

    always_ff @(posedge clk or negedge rst.rst_n)
        if (!rst.rst_n)
            bridge_owns <= 1'b1;
        else if (ahb.hready)
            bridge_owns <= ahb.hsel;

    assign ahb.hready = bridge_owns ? ahb.hreadyout : other_ready;

    ahb_other_sub u_other (
        .clk       (clk),
        .rst_n     (rst.rst_n),
        .hsel      (!ahb.hsel),
        .hready    (ahb.hready),
        .htrans    (ahb.htrans),
        .hreadyout (other_ready)
    );

    m_ahb2axi_top #(
        .PARA_RD_ID_COUNT (`RD_IDS),
        .PARA_WR_ID_COUNT (`WR_IDS)
    ) dut (
        .i_clk_core      (clk),
        .i_rst_n_core    (rst.rst_n),
        .i_ahb_hsel      (ahb.hsel),
        .i_ahb_hready    (ahb.hready),
        .i_ahb_burst_end (ahb.burst_end),
        .i_ahb_haddr     (ahb.haddr),
        .i_ahb_htrans    (ahb.htrans),
        .i_ahb_hwrite    (ahb.hwrite),
        .i_ahb_hsize     (ahb.hsize),
        .i_ahb_hburst    (ahb.hburst),
        .i_ahb_hprot     (ahb.hprot),
        .i_ahb_hnonsec   (ahb.hnonsec),
        .i_ahb_hmastlock (ahb.hmastlock),
        .i_ahb_hwdata    (ahb.hwdata),
        .i_ahb_hwstrb    (ahb.hwstrb),
        .o_ahb_hreadyout (ahb.hreadyout),
        .o_ahb_hresp     (ahb.hresp),
        .o_ahb_hrdata    (ahb.hrdata),
        .o_axi_awid      (axi.awid),
        .o_axi_awaddr    (axi.awaddr),
        .o_axi_awlen     (axi.awlen),
        .o_axi_awsize    (axi.awsize),
        .o_axi_awburst   (axi.awburst),
        .o_axi_awlock    (axi.awlock),
        .o_axi_awcache   (axi.awcache),
        .o_axi_awprot    (axi.awprot),
        .o_axi_awvalid   (axi.awvalid),
        .i_axi_awready   (axi.awready),
        .o_axi_wdata     (axi.wdata),
        .o_axi_wstrb     (axi.wstrb),
        .o_axi_wlast     (axi.wlast),
        .o_axi_wvalid    (axi.wvalid),
        .i_axi_wready    (axi.wready),
        .i_axi_bid       (axi.bid),
        .i_axi_bresp     (axi.bresp),
        .i_axi_bvalid    (axi.bvalid),
        .o_axi_bready    (axi.bready),
        .o_axi_arid      (axi.arid),
        .o_axi_araddr    (axi.araddr),
        .o_axi_arlen     (axi.arlen),
        .o_axi_arsize    (axi.arsize),
        .o_axi_arburst   (axi.arburst),
        .o_axi_arlock    (axi.arlock),
        .o_axi_arcache   (axi.arcache),
        .o_axi_arprot    (axi.arprot),
        .o_axi_arvalid   (axi.arvalid),
        .i_axi_arready   (axi.arready),
        .i_axi_rid       (axi.rid),
        .i_axi_rdata     (axi.rdata),
        .i_axi_rresp     (axi.rresp),
        .i_axi_rlast     (axi.rlast),
        .i_axi_rvalid    (axi.rvalid),
        .o_axi_rready    (axi.rready)
    );

    bridge_sva u_sva (.ahb(ahb), .axi(axi));

    initial begin
        uvm_config_db #(virtual ahb_if)::set(null, "uvm_test_top.env.ahb.*", "vif", ahb);
        uvm_config_db #(virtual axi_if)::set(null, "uvm_test_top.env.axi.*", "vif", axi);
        uvm_config_db #(virtual reset_if)::set(null, "uvm_test_top", "rst_vif", rst);
        uvm_config_db #(int unsigned)::set(null, "uvm_test_top", "rd_id_count", `RD_IDS);
        uvm_config_db #(int unsigned)::set(null, "uvm_test_top", "wr_id_count", `WR_IDS);
        run_test("bridge_full_test");
    end

endmodule
