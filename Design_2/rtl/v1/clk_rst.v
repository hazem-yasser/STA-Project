// clk_rst.v (RTL v1 and v1.1) - NO clock generator, RAW reset
// PROBLEM 1 (v1): the CPU runs straight on the 100 MHz crystal (10 ns), much
//   too fast for a single-cycle CPU whose load instruction needs far longer.
// PROBLEM 4 (v1): the BTND pin drives the asynchronous reset directly.
`timescale 1ns/1ps
module clk_rst (
    input  wire clk_100,
    input  wire btn_rst,
    output wire clk,
    output wire rst
);
    assign clk = clk_100;   // v1: no MMCM
    assign rst = btn_rst;   // v1: raw, unsynchronised reset
endmodule
