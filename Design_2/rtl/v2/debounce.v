// debounce.v (RTL v2) - FIX for problem 5 (button bounce)
// The (already synchronised) button must stay at a new level for 2^N clocks
// before it is accepted. N = 19 at 50 MHz = about 10 ms.
// pulse = one clock cycle when the clean button goes from 0 to 1.
`timescale 1ns/1ps
module debounce #(parameter N = 19) (
    input  wire clk,
    input  wire rst,
    input  wire in,
    output wire pulse
);
    reg [N-1:0] cnt;
    reg         stable, stable_d;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cnt <= 0; stable <= 1'b0; stable_d <= 1'b0;
        end else begin
            stable_d <= stable;
            if (in == stable)        cnt <= 0;
            else if (&cnt) begin     cnt <= 0; stable <= in; end
            else                     cnt <= cnt + 1'b1;
        end
    end
    assign pulse = stable & ~stable_d;
endmodule
