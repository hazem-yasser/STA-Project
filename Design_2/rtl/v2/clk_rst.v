// clk_rst.v (RTL v2) - MMCM CPU clock + RESET BRIDGE (fixes for problems 1 and 4)
// CPU clock = 100 MHz x 10 / DIV  (VCO 1000 MHz). DIV = 20 -> 50 MHz.
// The frequency is chosen from STA results, not guessed: see docs/REPORT.md.
// Reset: asynchronous assert, synchronous release through 2 flip-flops.
`timescale 1ns/1ps
module clk_rst #(parameter real DIV = 20.0) (
    input  wire clk_100,
    input  wire btn_rst,
    output wire clk,
    output wire rst
);
    wire clkfb, clk_unbuf, locked;

    MMCME2_BASE #(
        .CLKIN1_PERIOD   (10.0),
        .DIVCLK_DIVIDE   (1),
        .CLKFBOUT_MULT_F (10.0),
        .CLKOUT0_DIVIDE_F(DIV)
    ) u_mmcm (
        .CLKIN1  (clk_100),
        .CLKFBIN (clkfb),
        .CLKFBOUT(clkfb),
        .CLKOUT0 (clk_unbuf),
        .LOCKED  (locked),
        .RST     (1'b0),
        .PWRDWN  (1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(),
        .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );

    BUFG u_bufg (.I(clk_unbuf), .O(clk));

    wire rst_async = btn_rst | ~locked;
    (* ASYNC_REG = "TRUE" *) reg [1:0] rst_sync;
    always @(posedge clk or posedge rst_async) begin
        if (rst_async) rst_sync <= 2'b11;
        else           rst_sync <= {rst_sync[0], 1'b0};
    end
    assign rst = rst_sync[1];
endmodule
