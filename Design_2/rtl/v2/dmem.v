// dmem.v (RTL v2) - FIX for problem 3: data memory in LUTRAM, asynchronous read
// Write on the rising edge (when we & ce), read with no clock at all.
// No falling edge any more: the load path gets the FULL period again.
// 256 x 32 bit fits easily in distributed RAM (about 128 LUTs).
`timescale 1ns/1ps
module dmem (
    input  wire        clk,
    input  wire        ce,
    input  wire        we,
    input  wire [7:0]  addr,
    input  wire [31:0] wd,
    output wire [31:0] rd
);
    (* ram_style = "distributed" *) reg [31:0] mem [0:255];
    always @(posedge clk)
        if (we && ce) mem[addr] <= wd;
    assign rd = mem[addr];
endmodule
