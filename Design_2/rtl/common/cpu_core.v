// cpu_core.v (common, all versions) - single-cycle RV32I-subset CPU.
// Every instruction finishes in ONE clock: fetch -> decode -> register read ->
// ALU -> data memory -> write-back all happen between two rising edges.
// So the clock period must fit the SLOWEST instruction (LW: imem -> regfile ->
// ALU add -> dmem read -> write-back mux -> regfile).
// ce = clock enable: the CPU state (PC, registers, stores) moves only when ce = 1.
// The data memory and I/O sit outside the core (top.v), so v1 and v2 can use
// different memories with the same core.
`timescale 1ns/1ps
module cpu_core #(parameter HEX = "sw/demo.hex") (
    input  wire        clk,
    input  wire        rst,
    input  wire        ce,
    // data bus to dmem / IO (in top)
    output wire [31:0] d_addr,
    output wire [31:0] d_wdata,
    output wire        d_we,
    input  wire [31:0] d_rdata,
    // visible state, for the LED view, the ILA and the testbench
    output reg  [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_y,
    output wire [31:0] wb_data,
    output wire        rf_we
);
    // ---- fetch
    imem #(.HEX(HEX)) u_imem (.addr(pc[9:2]), .instr(instr));

    // ---- decode
    wire [1:0] a_sel, wb_sel;
    wire       b_imm, mem_we, is_branch, is_jal, is_jalr;
    wire [3:0] alu_op;
    control u_ctrl (.instr(instr), .rf_we(rf_we), .a_sel(a_sel), .b_imm(b_imm), .alu_op(alu_op),
                    .wb_sel(wb_sel), .mem_we(mem_we), .is_branch(is_branch), .is_jal(is_jal), .is_jalr(is_jalr));
    wire [31:0] imm;
    imm_gen u_imm (.instr(instr), .imm(imm));

    // ---- register read
    wire [31:0] rs1_v, rs2_v;
    regfile u_rf (.clk(clk), .ce(ce), .we(rf_we), .ra1(instr[19:15]), .ra2(instr[24:20]),
                  .wa(instr[11:7]), .wd(wb_data), .rd1(rs1_v), .rd2(rs2_v));

    // ---- execute
    wire [31:0] a = (a_sel == 2'd1) ? pc : (a_sel == 2'd2) ? 32'd0 : rs1_v;
    wire [31:0] b = b_imm ? imm : rs2_v;
    alu u_alu (.op(alu_op), .a(a), .b(b), .y(alu_y));

    // branch compare: own comparator, in parallel with the ALU
    wire [2:0] f3 = instr[14:12];
    reg take;
    always @* begin
        case (f3)
            3'b000:  take = (rs1_v == rs2_v);                    // BEQ
            3'b001:  take = (rs1_v != rs2_v);                    // BNE
            3'b100:  take = ($signed(rs1_v) <  $signed(rs2_v));  // BLT
            3'b101:  take = ($signed(rs1_v) >= $signed(rs2_v));  // BGE
            3'b110:  take = (rs1_v <  rs2_v);                    // BLTU
            3'b111:  take = (rs1_v >= rs2_v);                    // BGEU
            default: take = 1'b0;
        endcase
    end

    // ---- data memory (outside) + write-back
    assign d_addr  = alu_y;
    assign d_wdata = rs2_v;
    assign d_we    = mem_we;

    wire [31:0] pc4 = pc + 32'd4;
    assign wb_data = (wb_sel == 2'd1) ? d_rdata : (wb_sel == 2'd2) ? pc4 : alu_y;

    // ---- next PC
    wire [31:0] pc_imm = pc + imm;
    wire [31:0] pc_next = is_jalr                   ? {alu_y[31:1], 1'b0} :
                          (is_jal | (is_branch & take)) ? pc_imm : pc4;

    always @(posedge clk or posedge rst) begin
        if (rst)     pc <= 32'd0;
        else if (ce) pc <= pc_next;
    end
endmodule
