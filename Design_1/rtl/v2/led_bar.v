// led_bar.v (RTL v2) - same as v1.1 (clock-enable LED bar, fix for problem 1)
// The counter no longer makes a clock. It makes a one-cycle "tick" (clock
// enable). The LED register runs on the clean global clk_200.
`timescale 1ns/1ps
module led_bar (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] acc,
    output reg  [7:0]  led
);
    `include "bar_func.vh"

    reg [1:0] div_reg;
    reg       tick;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            div_reg <= 2'd0;
            tick    <= 1'b0;
        end else begin
            div_reg <= div_reg + 2'd1;
            tick    <= (div_reg == 2'd3);   // 1 cycle in 4
        end
    end

    always @(posedge clk or posedge rst) begin
        if (rst)       led <= 8'd0;
        else if (tick) led <= bar(acc);
    end
endmodule
