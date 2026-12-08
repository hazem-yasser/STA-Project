// dmem.v (RTL v1 and v1.1) - data memory 256 x 32 bit in a BLOCK RAM on the FALLING edge
// PROBLEM 3 (v1): a block RAM always reads on a clock edge. To keep the CPU
// single-cycle, this memory is clocked on the falling edge (a common trick):
//   rising edge -> address must be ready by the FALLING edge (half a period)
//   falling edge -> read data must reach the register file by the next RISING edge
// The cycle is split in two halves, and each half gets only T/2 in STA.
`timescale 1ns/1ps
module dmem (
    input  wire        clk,
    input  wire        ce,
    input  wire        we,
    input  wire [7:0]  addr,     // word address = d_addr[9:2]
    input  wire [31:0] wd,
    output reg  [31:0] rd
);
    (* ram_style = "block" *) reg [31:0] mem [0:255];
    always @(negedge clk) begin
        if (we && ce) mem[addr] <= wd;
        rd <= mem[addr];
    end
endmodule
