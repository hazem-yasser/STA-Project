// sig_gen.v - "fake sensor": triangle wave + pseudo-random noise
// Produces a NEW signed 8-bit sample on EVERY clock edge, so the filter
// after it is a true single-cycle path (a multicycle exception is illegal).
//   noise_lvl = 0 -> clean triangle, 7 -> maximum noise
`timescale 1ns/1ps
module sig_gen (
    input  wire              clk,
    input  wire              rst,        // async, active high
    input  wire [2:0]        noise_lvl,
    output reg  signed [7:0] sample
);
    // Triangle: counts 0..127..0
    reg [6:0] tri_cnt;
    reg       tri_up;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            tri_cnt <= 7'd0;
            tri_up  <= 1'b1;
        end else if (tri_up) begin
            tri_cnt <= tri_cnt + 7'd1;
            if (tri_cnt == 7'd126) tri_up <= 1'b0;
        end else begin
            tri_cnt <= tri_cnt - 7'd1;
            if (tri_cnt == 7'd1) tri_up <= 1'b1;
        end
    end

    // 16-bit maximal-length LFSR (taps 16,14,13,11)
    reg [15:0] lfsr;
    always @(posedge clk or posedge rst) begin
        if (rst) lfsr <= 16'hACE1;
        else     lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
    end

    // Noise amplitude 0..127, scaled by the switches
    wire [6:0] noise = lfsr[6:0] >> (3'd7 - noise_lvl);
    wire [7:0] sum   = {1'b0, tri_cnt} + {1'b0, noise};   // 0..254

    // Convert to signed (subtract 128 = flip MSB)
    always @(posedge clk or posedge rst) begin
        if (rst) sample <= 8'sd0;
        else     sample <= {~sum[7], sum[6:0]};
    end
endmodule
