// fir8.v (RTL v2) - 8-tap FIR, PIPELINED (fix for problem 2)
//   stage 1: p_reg  = tap * coef      (fits the DSP48 multiplier + MREG)
//   stage 2: s1_reg = pairs of products
//   stage 3: s2_reg = pairs of pairs
//   output : y_out  = final add
// Same function as v1, 3 cycles more latency, still one result per cycle.
// Datapath registers have NO reset so Vivado may pack them into DSP48
// internal registers (async reset would prevent that).
// use_dsp: CP3 attempt 1 failed by 0.147 ns because Vivado built the 8x8
// multipliers from LUTs + carry chains. Forcing DSP48 blocks fixes it
// (CP3 final: WNS +0.281 ns, SYNTH-9 gone).
`timescale 1ns/1ps
(* use_dsp = "yes" *)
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

    reg signed [7:0]  tap  [0:7];
    reg signed [7:0]  coef [0:7];
    reg signed [15:0] p_reg  [0:7];
    reg signed [16:0] s1_reg [0:3];
    reg signed [17:0] s2_reg [0:1];
    integer k;

    always @(posedge clk) begin
        tap[0] <= x_in;
        for (k = 1; k < 8; k = k + 1) tap[k]   <= tap[k-1];
        for (k = 0; k < 8; k = k + 1) coef[k]  <= cval(mode, k);
        for (k = 0; k < 8; k = k + 1) p_reg[k] <= tap[k] * coef[k];
        for (k = 0; k < 4; k = k + 1) s1_reg[k] <= p_reg[2*k] + p_reg[2*k+1];
        for (k = 0; k < 2; k = k + 1) s2_reg[k] <= s1_reg[2*k] + s1_reg[2*k+1];
    end

    wire signed [18:0] sum = s2_reg[0] + s2_reg[1];

    always @(posedge clk or posedge rst) begin
        if (rst) y_out <= 13'sd0;
        else     y_out <= sum[18:6];
    end
endmodule
