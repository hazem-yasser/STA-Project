// regfile.v (common, all versions) - 32 x 32-bit register file.
// Two asynchronous reads, one write on the rising edge (when we & ce).
// No reset on purpose: this lets Vivado build it from LUTRAM (RAM32M).
// x0 always reads 0 (read-side mux), writes to x0 are dropped.
`timescale 1ns/1ps
module regfile (
    input  wire        clk,
    input  wire        ce,
    input  wire        we,
    input  wire [4:0]  ra1, ra2, wa,
    input  wire [31:0] wd,
    output wire [31:0] rd1, rd2
);
    reg [31:0] rf [0:31];
    always @(posedge clk)
        if (we && ce && wa != 5'd0) rf[wa] <= wd;
    assign rd1 = (ra1 == 5'd0) ? 32'd0 : rf[ra1];
    assign rd2 = (ra2 == 5'd0) ? 32'd0 : rf[ra2];
endmodule
