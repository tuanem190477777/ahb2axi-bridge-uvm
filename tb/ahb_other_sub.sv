`timescale 1ns/1ps

// A second AHB subordinate. It only adds random wait states, so that HREADY is
// sometimes low while the bridge is already selected for the next transfer.
module ahb_other_sub (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       hsel,
    input  logic       hready,
    input  logic [1:0] htrans,
    output logic       hreadyout
);

    logic [1:0] waits;

    assign hreadyout = (waits == 0);

    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n)
            waits <= '0;
        else if (hready && hsel && htrans[1])
            waits <= 2'($urandom());
        else if (waits != 0)
            waits <= waits - 2'd1;

endmodule
