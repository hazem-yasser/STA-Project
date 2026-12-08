// control.v (common, all versions) - main decoder of the single-cycle CPU.
// Supported: LUI AUIPC JAL JALR BEQ BNE BLT BGE BLTU BGEU LW SW
//            ADDI SLTI SLTIU XORI ORI ANDI SLLI SRLI SRAI
//            ADD SUB SLL SLT SLTU XOR SRL SRA OR AND        (31 instructions)
// Not supported (on purpose): LB/LH/LBU/LHU/SB/SH, FENCE, ECALL/EBREAK, CSR.
`timescale 1ns/1ps
module control (
    input  wire [31:0] instr,
    output reg         rf_we,     // write the register file
    output reg  [1:0]  a_sel,     // ALU a: 0 = rs1, 1 = pc, 2 = zero
    output reg         b_imm,     // ALU b: 1 = immediate, 0 = rs2
    output reg  [3:0]  alu_op,
    output reg  [1:0]  wb_sel,    // 0 = ALU, 1 = load data, 2 = pc + 4
    output reg         mem_we,    // store
    output reg         is_branch,
    output reg         is_jal,
    output reg         is_jalr
);
    wire [6:0] opc = instr[6:0];
    wire [2:0] f3  = instr[14:12];
    wire       f7b = instr[30];

    always @* begin
        rf_we = 1'b0; a_sel = 2'd0; b_imm = 1'b1; alu_op = 4'b0000; wb_sel = 2'd0;
        mem_we = 1'b0; is_branch = 1'b0; is_jal = 1'b0; is_jalr = 1'b0;
        case (opc)
            7'b0110111: begin rf_we = 1'b1; a_sel = 2'd2; end                      // LUI   rd = 0 + imm
            7'b0010111: begin rf_we = 1'b1; a_sel = 2'd1; end                      // AUIPC rd = pc + imm
            7'b1101111: begin rf_we = 1'b1; wb_sel = 2'd2; is_jal = 1'b1; end      // JAL
            7'b1100111: begin rf_we = 1'b1; wb_sel = 2'd2; is_jalr = 1'b1; end     // JALR  target = rs1 + imm
            7'b1100011: begin b_imm = 1'b0; is_branch = 1'b1; end                  // branches (own comparator)
            7'b0000011: begin rf_we = 1'b1; wb_sel = 2'd1; end                     // LW    addr = rs1 + imm
            7'b0100011: begin mem_we = 1'b1; end                                   // SW    addr = rs1 + imm
            7'b0010011: begin rf_we = 1'b1; alu_op = {(f3 == 3'b101) & f7b, f3}; end // OP-IMM
            7'b0110011: begin rf_we = 1'b1; b_imm = 1'b0; alu_op = {f7b, f3}; end  // OP
            default: ;                                                             // unknown = nop
        endcase
    end
endmodule
