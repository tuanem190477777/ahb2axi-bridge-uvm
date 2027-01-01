`timescale 1ns/1ps

// Protocol rules on both sides of the bridge, checked on the pins only
module bridge_sva (ahb_if ahb, axi_if axi);

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    wire clk   = ahb.clk;
    wire rst_n = ahb.rst_n;

    `define CHECK(NAME, PROP, TEXT) \
        NAME: assert property (@(posedge clk) disable iff (!rst_n) PROP) \
            else `uvm_error("SVA", {`"NAME: `", TEXT});

    // ---------------------------------------------------------- AXI, bridge side

    wire [55:0] aw = {axi.awid, axi.awaddr, axi.awlen, axi.awsize, axi.awburst, axi.awlock, axi.awcache, axi.awprot};
    wire [55:0] ar = {axi.arid, axi.araddr, axi.arlen, axi.arsize, axi.arburst, axi.arlock, axi.arcache, axi.arprot};
    wire [36:0] w  = {axi.wdata, axi.wstrb, axi.wlast};

    `CHECK(a_aw_stable, (axi.awvalid && !axi.awready) |=> (axi.awvalid && $stable(aw)), "AW changed before AWREADY")
    `CHECK(a_ar_stable, (axi.arvalid && !axi.arready) |=> (axi.arvalid && $stable(ar)), "AR changed before ARREADY")
    `CHECK(a_w_stable,  (axi.wvalid && !axi.wready) |=> (axi.wvalid && $stable(w)), "W changed before WREADY")

    `CHECK(a_known, !$isunknown({axi.awvalid, axi.wvalid, axi.arvalid, axi.bready, axi.rready, ahb.hreadyout, ahb.hresp}),
           "unknown control output")
    `CHECK(a_aw_known, axi.awvalid |-> !$isunknown(aw), "unknown AW payload")
    `CHECK(a_ar_known, axi.arvalid |-> !$isunknown(ar), "unknown AR payload")
    `CHECK(a_w_known,  axi.wvalid  |-> !$isunknown(w),  "unknown W payload")

    `CHECK(a_ar_single, axi.arvalid |-> (axi.arlen == 0 && axi.arburst == 2'b01), "read is not a single INCR beat")
    `CHECK(a_no_lock, (axi.awvalid |-> !axi.awlock) and (axi.arvalid |-> !axi.arlock), "exclusive access")
    `CHECK(a_aw_page, (axi.awvalid && axi.awburst == 2'b01) |->
           ((axi.awaddr[11:0] + ((axi.awlen + 32'd1) << axi.awsize)) <= 32'd4096), "burst crosses 4 KiB")
    `CHECK(a_aw_wrap, (axi.awvalid && axi.awburst == 2'b10) |->
           (axi.awlen inside {8'd3, 8'd7, 8'd15}), "wrong length of a wrapping burst")

    // ---------------------------------------------------------- AHB, bridge side

    logic pending;  // the bridge owns the data phase
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n)
            pending <= 1'b0;
        else if (ahb.hready)
            pending <= ahb.hsel && ahb.htrans[1];

    `CHECK(a_error_first,  (ahb.hresp && !ahb.hreadyout) |=> (ahb.hresp && ahb.hreadyout), "ERROR has no second cycle")
    `CHECK(a_error_second, (ahb.hresp && ahb.hreadyout) |-> $past(ahb.hresp && !ahb.hreadyout), "ERROR has no first cycle")
    `CHECK(a_idle_okay, !pending |-> !ahb.hresp, "ERROR without a transfer")
    `CHECK(a_idle_ready, (!pending && !(ahb.hsel && ahb.htrans[1])) |-> ahb.hreadyout, "wait state without a transfer")

    // Reset values. Reset is asynchronous, so they are checked while it is active
    a_reset: assert property (@(posedge clk) !rst_n |->
            (ahb.hreadyout && !ahb.hresp && !axi.awvalid && !axi.wvalid && !axi.arvalid && !axi.bready && !axi.rready))
        else `uvm_error("SVA", "a_reset: wrong outputs during reset")

    // ---------------------------------------------- Rules for the testbench itself

    wire [51:0] address = {ahb.hsel, ahb.haddr, ahb.hwrite, ahb.hsize, ahb.hburst, ahb.hprot, ahb.hnonsec, ahb.hmastlock, ahb.htrans};

    `CHECK(t_addr_stable, (ahb.htrans != 0 && !ahb.hready && !ahb.hresp) |=> $stable(address), "testbench: address phase changed")
    `CHECK(t_data_stable, (pending && !ahb.hready) |=> $stable({ahb.hwdata, ahb.hwstrb}), "testbench: write data changed")
    `CHECK(t_b_stable, (axi.bvalid && !axi.bready) |=> (axi.bvalid && $stable({axi.bid, axi.bresp})), "testbench: B changed")
    `CHECK(t_r_stable, (axi.rvalid && !axi.rready) |=> (axi.rvalid && $stable({axi.rid, axi.rdata, axi.rresp, axi.rlast})), "testbench: R changed")

    `undef CHECK

    // ------------------------------------------------- The rules were really tried

    c_aw_wait:  cover property (@(posedge clk) disable iff (!rst_n) (axi.awvalid && !axi.awready)[*3]);
    c_w_wait:   cover property (@(posedge clk) disable iff (!rst_n) (axi.wvalid && !axi.wready)[*3]);
    c_ar_wait:  cover property (@(posedge clk) disable iff (!rst_n) (axi.arvalid && !axi.arready)[*3]);
    c_error:    cover property (@(posedge clk) disable iff (!rst_n) ahb.hresp && !ahb.hreadyout);
    c_other:    cover property (@(posedge clk) disable iff (!rst_n) ahb.hsel && ahb.htrans[1] && !ahb.hready && !pending);
    c_back2back: cover property (@(posedge clk) disable iff (!rst_n) (ahb.hready && pending && ahb.hsel && ahb.htrans == 2'b11)[*3]);

endmodule
