// tb_cpu.v - runs cpu_core + the dmem of one version + the IO map for CYCLES clocks
// and prints a trace in the same format as sw/iss.py:
//   R pc instr rd value   (every register write)
//   S addr value          (every store)
// sim/run_sim.sh compares the two traces line by line.
`timescale 1ns/1ps
module tb_cpu;
    parameter HEX    = "sw/test_all.hex";
    parameter CYCLES = 200;
    parameter SW     = 8'h9a;
    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    wire [31:0] d_addr, d_wdata, d_rdata, pc, instr, alu_y, wb_data, mem_rd;
    wire        d_we, rf_we;
    cpu_core #(.HEX(HEX)) u_cpu (.clk(clk), .rst(rst), .ce(1'b1), .d_addr(d_addr), .d_wdata(d_wdata),
        .d_we(d_we), .d_rdata(d_rdata), .pc(pc), .instr(instr), .alu_y(alu_y), .wb_data(wb_data), .rf_we(rf_we));
    wire io = d_addr[31];
    dmem u_dmem (.clk(clk), .ce(1'b1), .we(d_we & ~io), .addr(d_addr[9:2]), .wd(d_wdata), .rd(mem_rd));
    reg [7:0] led_reg = 0;
    always @(posedge clk) if (d_we && io && !d_addr[2]) led_reg <= d_wdata[7:0];
    assign d_rdata = !io ? mem_rd : d_addr[2] ? {24'd0, SW} : {24'd0, led_reg};

    integer n = 0;
    always @(posedge clk) if (!rst) begin
        if (rf_we && instr[11:7] != 0) $display("R %08x %08x %02d %08x", pc, instr, instr[11:7], wb_data);
        if (d_we) $display("S %08x %08x", d_addr, d_wdata);
        n = n + 1;
        if (n == CYCLES) $finish;
    end
    initial begin
        #12 rst = 0;   // release between edges
    end
endmodule
