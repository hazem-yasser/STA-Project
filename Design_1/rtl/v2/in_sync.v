// in_sync.v (RTL v2) - 2-flip-flop synchroniser (fix for problem 5)
// Each switch is an independent, slow, single-bit signal, so a 2-FF
// synchroniser per bit is safe. ASYNC_REG keeps both FFs in one slice and
// tells Vivado (and report_cdc) this is a synchroniser.
`timescale 1ns/1ps
module in_sync #(parameter W = 8) (
    input  wire         clk,
    input  wire [W-1:0] d,
    output wire [W-1:0] q
);
    (* ASYNC_REG = "TRUE" *) reg [W-1:0] s1;
    (* ASYNC_REG = "TRUE" *) reg [W-1:0] s2;
    always @(posedge clk) begin
        s1 <= d;
        s2 <= s1;
    end
    assign q = s2;
endmodule
