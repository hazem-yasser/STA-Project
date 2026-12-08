// top.v (RTL v1) - ZedBoard single-cycle RISC-V
//   SW7 run(1)/step(0)   SW6:SW5 LED view   SW4:SW0 program input n
//   BTNC step            BTND reset          LD7:LD0 view output
//   LED view: 00 program LED register, 01 PC[9:2], 10 ALU result[7:0], 11 instr[31:24]
// PROBLEM 2 (v1): run/step is done by GATING the clock in a LUT:
//   cpu_clk = clk & (run | btn_step). The CPU clock now goes through logic
//   (extra delay and skew), and a bouncing button makes many clock pulses.
// PROBLEM 5 (v1): buttons and switches go straight into the logic.
`timescale 1ns/1ps
module top (
    input  wire       clk_100,
    input  wire       btn_rst,
    input  wire       btn_step,
    input  wire [7:0] sw,
    output reg  [7:0] led
);
    wire clk, rst;
    clk_rst u_clk (.clk_100(clk_100), .btn_rst(btn_rst), .clk(clk), .rst(rst));

    wire cpu_clk = clk & (sw[7] | btn_step);      // BAD: gated clock

    wire [31:0] d_addr, d_wdata, d_rdata, pc, instr, alu_y, wb_data, mem_rd;
    wire        d_we, rf_we;
    cpu_core u_cpu (.clk(cpu_clk), .rst(rst), .ce(1'b1), .d_addr(d_addr), .d_wdata(d_wdata),
                    .d_we(d_we), .d_rdata(d_rdata), .pc(pc), .instr(instr), .alu_y(alu_y),
                    .wb_data(wb_data), .rf_we(rf_we));

    // memory map: bit 31 = 1 -> IO (0x8000_0000 LED register, 0x8000_0004 switches)
    wire io = d_addr[31];
    dmem u_dmem (.clk(cpu_clk), .ce(1'b1), .we(d_we & ~io), .addr(d_addr[9:2]), .wd(d_wdata), .rd(mem_rd));

    reg [7:0] io_led;
    always @(posedge cpu_clk or posedge rst)
        if (rst) io_led <= 8'd0;
        else if (d_we && io && !d_addr[2]) io_led <= d_wdata[7:0];

    assign d_rdata = !io ? mem_rd : d_addr[2] ? {24'd0, sw} : {24'd0, io_led};

    // LED view, registered on the free-running clock
    reg [7:0] view;
    always @* case (sw[6:5])
        2'b00: view = io_led;
        2'b01: view = pc[9:2];
        2'b10: view = alu_y[7:0];
        default: view = instr[31:24];
    endcase
    always @(posedge clk or posedge rst)
        if (rst) led <= 8'd0; else led <= view;
endmodule
