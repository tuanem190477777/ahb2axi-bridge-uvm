`timescale 1ns/1ps

// AXI4 pins between the bridge and the memory
interface axi_if (input logic clk, input logic rst_n);

    logic [2:0]  awid;
    logic [31:0] awaddr;
    logic [7:0]  awlen;
    logic [2:0]  awsize;
    logic [1:0]  awburst;
    logic        awlock;
    logic [3:0]  awcache;
    logic [2:0]  awprot;
    logic        awvalid;
    logic        awready;

    logic [31:0] wdata;
    logic [3:0]  wstrb;
    logic        wlast;
    logic        wvalid;
    logic        wready;

    logic [2:0]  bid;
    logic [1:0]  bresp;
    logic        bvalid;
    logic        bready;

    logic [2:0]  arid;
    logic [31:0] araddr;
    logic [7:0]  arlen;
    logic [2:0]  arsize;
    logic [1:0]  arburst;
    logic        arlock;
    logic [3:0]  arcache;
    logic [2:0]  arprot;
    logic        arvalid;
    logic        arready;

    logic [2:0]  rid;
    logic [31:0] rdata;
    logic [1:0]  rresp;
    logic        rlast;
    logic        rvalid;
    logic        rready;

    clocking drv_cb @(posedge clk);
        default input #1step output #1ns;
        input  awid, awaddr, awlen, awsize, awburst, awvalid;
        input  wdata, wstrb, wlast, wvalid, bready;
        input  arid, araddr, arvalid, rready;
        output awready, wready, arready;
        output bid, bresp, bvalid, rid, rdata, rresp, rlast, rvalid;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step;
        input rst_n;
        input awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awvalid, awready;
        input wdata, wstrb, wlast, wvalid, wready;
        input bid, bresp, bvalid, bready;
        input arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arvalid, arready;
        input rid, rdata, rresp, rlast, rvalid, rready;
    endclocking

endinterface
