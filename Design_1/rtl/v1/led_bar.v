// led_bar.v (RTL v1) - level bar on 8 LEDs, clocked by a COUNTER output
// PROBLEM 1 (v1): div_reg[1] (200/4 = 50 MHz) is used as a clock.
// Vivado does not know it is a clock -> its registers are untimed (no_clock).
`timescale 1ns/1ps
module led_bar (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] acc,
    output reg  [7:0]  led
);
    `include "bar_func.vh"

    reg [1:0] div_reg;
    always @(posedge clk or posedge rst) begin
        if (rst) div_reg <= 2'd0;
        else     div_reg <= div_reg + 2'd1;
    end

    wire clk_led = div_reg[1];   // BAD: logic-generated clock

    always @(posedge clk_led or posedge rst) begin
        if (rst) led <= 8'd0;
        else     led <= bar(acc);
    end
endmodule
