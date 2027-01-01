`timescale 1ns/1ps

// AHB5 pins between the manager and the bridge.
// hready comes from the multiplexer in tb_top, hreadyout from the bridge.
interface ahb_if (input logic clk, input logic rst_n);

    logic        hsel;
    logic        hready;
    logic        burst_end;
    logic [31:0] haddr;
    logic [1:0]  htrans;
    logic        hwrite;
    logic [2:0]  hsize;
    logic [2:0]  hburst;
    logic [6:0]  hprot;
    logic        hnonsec;
    logic        hmastlock;
    logic [31:0] hwdata;
    logic [3:0]  hwstrb;
    logic        hreadyout;
    logic        hresp;
    logic [31:0] hrdata;

    clocking drv_cb @(posedge clk);
        default input #1step output #1ns;
        input  hready, hresp;
        output hsel, burst_end, haddr, htrans, hwrite, hsize, hburst;
        output hprot, hnonsec, hmastlock, hwdata, hwstrb;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step;
        input rst_n, hsel, hready, burst_end, haddr, htrans, hwrite, hsize, hburst;
        input hprot, hnonsec, hmastlock, hwdata, hwstrb, hresp, hrdata;
    endclocking

endinterface
