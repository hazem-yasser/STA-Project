// clk_rst.v (RTL v1) - MMCM 100 -> 200 MHz, RAW reset
// PROBLEM 4 (v1): the BTND pin drives the async clear of every flip-flop
// directly. Release of reset is not aligned to clk_200 (recovery/removal).
`timescale 1ns/1ps
module clk_rst (
    input  wire clk_100,   // ZedBoard GCLK, Y9
    input  wire btn_rst,   // BTND, active high
    output wire clk_200,
    output wire rst
);
    wire clkfb, clk_200_unbuf, locked;

    // VCO = 100 MHz x 10 = 1000 MHz (legal 600-1200 MHz on -1); /5 = 200 MHz
    MMCME2_BASE #(
        .CLKIN1_PERIOD   (10.0),
        .DIVCLK_DIVIDE   (1),
        .CLKFBOUT_MULT_F (10.0),
        .CLKOUT0_DIVIDE_F(5.0)
    ) u_mmcm (
        .CLKIN1  (clk_100),
        .CLKFBIN (clkfb),
        .CLKFBOUT(clkfb),
        .CLKOUT0 (clk_200_unbuf),
        .LOCKED  (locked),
        .RST     (1'b0),
        .PWRDWN  (1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(),
        .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );

    BUFG u_bufg (.I(clk_200_unbuf), .O(clk_200));

    assign rst = btn_rst;   // v1: raw, unsynchronised reset
endmodule
