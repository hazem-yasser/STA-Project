// clk_rst.v (RTL v2) - MMCM 100 -> 200 MHz + RESET BRIDGE (fix for problem 4)
// Asynchronous assert, synchronous release:
//   * pressing BTND (or MMCM not locked) clears rst_sync at once (async)
//   * on release, a 0 shifts through 2 flip-flops on clk_200, so every
//     register leaves reset on the same clock edge (recovery/removal timed).
`timescale 1ns/1ps
module clk_rst (
    input  wire clk_100,
    input  wire btn_rst,
    output wire clk_200,
    output wire rst
);
    wire clkfb, clk_200_unbuf, locked;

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

    wire rst_async = btn_rst | ~locked;

    (* ASYNC_REG = "TRUE" *) reg [1:0] rst_sync;
    always @(posedge clk_200 or posedge rst_async) begin
        if (rst_async) rst_sync <= 2'b11;
        else           rst_sync <= {rst_sync[0], 1'b0};
    end

    assign rst = rst_sync[1];
endmodule
