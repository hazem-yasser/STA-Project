// xilinx_prims_sim.v - tiny behavioural stand-ins for the two Xilinx
// primitives the design uses, so iverilog/yosys can run without Vivado's
// UNISIM library. SIMULATION / CI ONLY - never read by Vivado.
//   BUFG        : wire
//   MMCME2_BASE : CLKOUT0 = CLKIN1 (frequency is not modelled), LOCKED after 16 cycles
`timescale 1ns/1ps
module BUFG (input wire I, output wire O);
    assign O = I;
endmodule

module MMCME2_BASE #(
    parameter real    CLKIN1_PERIOD    = 10.0,
    parameter integer DIVCLK_DIVIDE    = 1,
    parameter real    CLKFBOUT_MULT_F  = 5.0,
    parameter real    CLKOUT0_DIVIDE_F = 1.0
) (
    input  wire CLKIN1, CLKFBIN, RST, PWRDWN,
    output wire CLKFBOUT, CLKFBOUTB,
    output wire CLKOUT0, CLKOUT0B, CLKOUT1, CLKOUT1B, CLKOUT2, CLKOUT2B,
    output wire CLKOUT3, CLKOUT3B, CLKOUT4, CLKOUT5, CLKOUT6,
    output reg  LOCKED
);
    reg [4:0] cnt;
    initial begin cnt = 0; LOCKED = 1'b0; end
    always @(posedge CLKIN1) begin
        if (RST) begin cnt <= 0; LOCKED <= 1'b0; end
        else if (cnt != 5'd16) cnt <= cnt + 5'd1;
        else LOCKED <= 1'b1;
    end
    assign CLKFBOUT = CLKIN1;
    assign CLKOUT0  = CLKIN1;
    assign {CLKFBOUTB, CLKOUT0B, CLKOUT1, CLKOUT1B, CLKOUT2, CLKOUT2B,
            CLKOUT3, CLKOUT3B, CLKOUT4, CLKOUT5, CLKOUT6} = 11'd0;
endmodule
