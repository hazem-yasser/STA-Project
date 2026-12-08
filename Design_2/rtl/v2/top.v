// top.v (RTL v2) - ZedBoard single-cycle RISC-V, timing-clean version
// Changes vs v1:
//   problem 1: CPU clock from an MMCM at a frequency chosen from STA (clk_rst)
//   problem 2: clock enable instead of a gated clock (as v1.1)
//   problem 3: LUTRAM data memory, no falling edge (dmem)
//   problem 4: reset bridge (clk_rst)
//   problem 5: 2-FF synchronisers (in_sync) + debounce on the step button
//   problem 6: LED register in the I/O block (cp3.xdc) + I/O constraints
// pc, instr, alu_y, wb_data, rf_we and ce are marked for the ILA.
`timescale 1ns/1ps
module top #(parameter real DIV = 20.0, parameter DB_N = 19) (
    input  wire       clk_100,
    input  wire       btn_rst,
    input  wire       btn_step,
    input  wire [7:0] sw,
    output reg  [7:0] led
);
    wire clk, rst;
    clk_rst #(.DIV(DIV)) u_clk (.clk_100(clk_100), .btn_rst(btn_rst), .clk(clk), .rst(rst));

    wire [7:0] sw_s;
    wire       btn_s, step_pulse;
    in_sync #(8) u_sync (.clk(clk), .d(sw), .q(sw_s));
    in_sync #(1) u_bsync(.clk(clk), .d(btn_step), .q(btn_s));
    debounce #(.N(DB_N)) u_db (.clk(clk), .rst(rst), .in(btn_s), .pulse(step_pulse));

    (* mark_debug = "true" *) wire ce = sw_s[7] | step_pulse;

    wire [31:0] d_addr, d_wdata, d_rdata, mem_rd;
    wire        d_we;
    (* mark_debug = "true" *) wire [31:0] pc, instr, alu_y, wb_data;
    (* mark_debug = "true" *) wire        rf_we;
    cpu_core u_cpu (.clk(clk), .rst(rst), .ce(ce), .d_addr(d_addr), .d_wdata(d_wdata),
                    .d_we(d_we), .d_rdata(d_rdata), .pc(pc), .instr(instr), .alu_y(alu_y),
                    .wb_data(wb_data), .rf_we(rf_we));

    wire io = d_addr[31];
    dmem u_dmem (.clk(clk), .ce(ce), .we(d_we & ~io), .addr(d_addr[9:2]), .wd(d_wdata), .rd(mem_rd));

    reg [7:0] io_led;
    always @(posedge clk or posedge rst)
        if (rst) io_led <= 8'd0;
        else if (ce && d_we && io && !d_addr[2]) io_led <= d_wdata[7:0];

    assign d_rdata = !io ? mem_rd : d_addr[2] ? {24'd0, sw_s} : {24'd0, io_led};

    reg [7:0] view;
    always @* case (sw_s[6:5])
        2'b00: view = io_led;
        2'b01: view = pc[9:2];
        2'b10: view = alu_y[7:0];
        default: view = instr[31:24];
    endcase
    always @(posedge clk or posedge rst)
        if (rst) led <= 8'd0; else led <= view;
endmodule
