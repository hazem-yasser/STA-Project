// top.v (RTL v2) - ZedBoard Signal Filter, timing-clean version
// Changes vs v1: reset bridge (clk_rst), pipelined fir8, switch
// synchronisers (in_sync), clock-enable LED bar (v1.1 led_bar).
// sample and y are marked for the ILA (watch noisy vs filtered wave).
`timescale 1ns/1ps
module top (
    input  wire       clk_100,
    input  wire       btn_rst,
    input  wire [7:0] sw,
    output wire [7:0] led
);
    wire        clk_200, rst;
    wire [7:0]  sw_s;
    (* mark_debug = "true" *) wire signed [7:0]  sample;
    (* mark_debug = "true" *) wire signed [12:0] y;
    wire [31:0] acc;

    clk_rst     u_clk  (.clk_100(clk_100), .btn_rst(btn_rst), .clk_200(clk_200), .rst(rst));
    in_sync #(8) u_sync(.clk(clk_200), .d(sw), .q(sw_s));
    sig_gen     u_gen  (.clk(clk_200), .rst(rst), .noise_lvl(sw_s[4:2]), .sample(sample));
    fir8        u_fir  (.clk(clk_200), .rst(rst), .mode(sw_s[1:0]), .x_in(sample), .y_out(y));
    level_meter u_meter(.clk(clk_200), .rst(rst), .y_in(y), .acc_reg(acc));
    led_bar     u_led  (.clk(clk_200), .rst(rst), .acc(acc), .led(led));
endmodule
