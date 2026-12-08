// level_meter.v - signal power meter, updated once every 4 clock cycles
//   x_reg   <= y_in                       (only when ce4 = 1)
//   acc_reg <= acc - acc/16 + x_reg^2     (only when ce4 = 1)  leaky average
// Both the launch (x_reg, acc_reg) and capture (acc_reg) registers load only
// on ce4, so x_reg/acc_reg -> acc_reg is a TRUE 4-cycle path:
//   set_multicycle_path -setup 4  and  -hold 3   (see the multicycle section of xdc/cp2a.xdc, cp2b.xdc, cp3.xdc)
`timescale 1ns/1ps
module level_meter (
    input  wire               clk,
    input  wire               rst,
    input  wire signed [12:0] y_in,
    output reg         [31:0] acc_reg
);
    // ce4: one-cycle pulse every 4th clock
    reg [1:0] cnt;
    reg       ce4;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cnt <= 2'd0;
            ce4 <= 1'b0;
        end else begin
            cnt <= cnt + 2'd1;
            ce4 <= (cnt == 2'd3);
        end
    end

    // Kept as a fabric register so the multicycle "-from" point is stable
    (* dont_touch = "true" *) reg signed [12:0] x_reg;
    always @(posedge clk or posedge rst) begin
        if (rst)      x_reg <= 13'sd0;
        else if (ce4) x_reg <= y_in;
    end

    wire signed [25:0] pwr      = x_reg * x_reg;               // >= 0, < 2^24
    wire        [31:0] acc_next = acc_reg - (acc_reg >> 4) + {7'd0, pwr[24:0]};

    always @(posedge clk or posedge rst) begin
        if (rst)      acc_reg <= 32'd0;
        else if (ce4) acc_reg <= acc_next;
    end
endmodule
