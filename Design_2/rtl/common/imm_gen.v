// imm_gen.v (common, all versions) - immediate of every RV32I format (I, S, B, U, J).
`timescale 1ns/1ps
module imm_gen (
    input  wire [31:0] instr,
    output reg  [31:0] imm
);
    always @* begin
        case (instr[6:0])
            7'b0100011: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};                         // S  (store)
            7'b1100011: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}; // B  (branch)
            7'b0110111,
            7'b0010111: imm = {instr[31:12], 12'd0};                                                // U  (lui, auipc)
            7'b1101111: imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}; // J (jal)
            default:    imm = {{20{instr[31]}}, instr[31:20]};                                      // I  (op-imm, load, jalr)
        endcase
    end
endmodule
