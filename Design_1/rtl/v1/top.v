// top.v (RTL v1 and v1.1) - ZedBoard Signal Filter
//   SW1:SW0 filter mode   SW4:SW2 noise level   SW7:SW5 spare
//   BTND reset            LD7:LD0 level bar
// PROBLEM 5 (v1): switches go straight into the logic, no synchroniser.
`timescale 1ns/1ps
module top (
    input  wire       clk_100,
    input  wire       btn_rst,
    input  wire [7:0] sw,
    output wire [7:0] led
);
    wire               clk_200, rst;
    wire signed [7:0]  sample;
    wire signed [12:0] y;
    wire        [31:0] acc;

    clk_rst     u_clk  (.clk_100(clk_100), .btn_rst(btn_rst), .clk_200(clk_200), .rst(rst));
    sig_gen     u_gen  (.clk(clk_200), .rst(rst), .noise_lvl(sw[4:2]), .sample(sample));
    fir8        u_fir  (.clk(clk_200), .rst(rst), .mode(sw[1:0]), .x_in(sample), .y_out(y));
    level_meter u_meter(.clk(clk_200), .rst(rst), .y_in(y), .acc_reg(acc));
    led_bar     u_led  (.clk(clk_200), .rst(rst), .acc(acc), .led(led));
endmodule
