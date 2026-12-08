// fir8.v (RTL v1) - 8-tap FIR, ALL math in ONE clock cycle
// PROBLEM 2 (v1): tap registers -> 8 multipliers -> 3-level adder tree ->
// y_out in a single 5 ns cycle. Setup fails at 200 MHz.
//   mode 0: bypass (x * 64 / 64)
//   mode 1: smooth (low-pass, triangular window, gain 1)
//   mode 2: sharp  (high-pass, DC gain 0)
//   mode 3: bypass
`timescale 1ns/1ps
module fir8 (
    input  wire               clk,
    input  wire               rst,
    input  wire [1:0]         mode,
    input  wire signed [7:0]  x_in,
    output reg  signed [12:0] y_out
);
    function signed [7:0] cval(input [1:0] m, input [2:0] k);
        case (m)
            2'd1:    case (k) 3'd0,3'd7: cval = 2;   3'd1,3'd6: cval = 6;
                              3'd2,3'd5: cval = 10;  default:   cval = 14; endcase
            2'd2:    case (k) 3'd0: cval = -4;  3'd1: cval = -8;  3'd2: cval = -12;
                              3'd3: cval = 48;  3'd4: cval = -12; 3'd5: cval = -8;
                              3'd6: cval = -4;  default: cval = 0; endcase
            default: cval = (k == 3'd0) ? 8'sd64 : 8'sd0;
        endcase
    endfunction

    reg signed [7:0] tap  [0:7];
    reg signed [7:0] coef [0:7];
    integer k;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (k = 0; k < 8; k = k + 1) begin tap[k] <= 8'sd0; coef[k] <= 8'sd0; end
        end else begin
            tap[0] <= x_in;
            for (k = 1; k < 8; k = k + 1) tap[k] <= tap[k-1];
            for (k = 0; k < 8; k = k + 1) coef[k] <= cval(mode, k);
        end
    end

    // 8 multiplies + adder tree, all combinational
    wire signed [15:0] p0 = tap[0]*coef[0], p1 = tap[1]*coef[1],
                       p2 = tap[2]*coef[2], p3 = tap[3]*coef[3],
                       p4 = tap[4]*coef[4], p5 = tap[5]*coef[5],
                       p6 = tap[6]*coef[6], p7 = tap[7]*coef[7];
    wire signed [16:0] s01 = p0 + p1, s23 = p2 + p3, s45 = p4 + p5, s67 = p6 + p7;
    wire signed [17:0] s03 = s01 + s23, s47 = s45 + s67;
    wire signed [18:0] sum = s03 + s47;

    always @(posedge clk or posedge rst) begin
        if (rst) y_out <= 13'sd0;
        else     y_out <= sum[18:6];          // divide by 64
    end
endmodule
