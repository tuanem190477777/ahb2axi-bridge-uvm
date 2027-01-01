`timescale 1ns/1ps

interface reset_if (input logic clk);

    logic rst_n = 1'b0;

    // Asserted between two edges, released after an edge as the specification requires
    task apply(int unsigned clocks);
        @(negedge clk);
        rst_n = 1'b0;
        repeat (clocks)
            @(posedge clk);
        #1ns rst_n = 1'b1;
    endtask

endinterface
