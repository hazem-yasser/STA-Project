// cpu_mem.v - CP4a wrapper: CPU core + data memory only, for out-of-context timing.
// Without the memory, d_rdata would be an unconstrained input port and the load
// path (the slowest instruction) would not be timed at all.
// No MMIO, no I/O: only the core-to-memory loop that sets the CPU clock.
`timescale 1ns/1ps
module cpu_mem (
    input  wire        clk,
    input  wire        rst,
    input  wire        ce,
    output wire [31:0] pc,
    output wire [31:0] d_addr,
    output wire [31:0] d_wdata,
    output wire        d_we
);
    wire [31:0] rd, instr, alu_y, wb_data;
    wire rf_we;
    cpu_core u_cpu (.clk(clk), .rst(rst), .ce(ce), .d_addr(d_addr), .d_wdata(d_wdata), .d_we(d_we),
                    .d_rdata(rd), .pc(pc), .instr(instr), .alu_y(alu_y), .wb_data(wb_data), .rf_we(rf_we));
    dmem u_dmem (.clk(clk), .ce(ce), .we(d_we), .addr(d_addr[9:2]), .wd(d_wdata), .rd(rd));
endmodule
