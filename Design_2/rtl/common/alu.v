// alu.v (common, all versions) - 32-bit ALU of the single-cycle RISC-V.
// op = {funct7[5], funct3} for R-type, the same idea for I-type, 0000 (ADD) otherwise.
//   000 ADD / SUB(op[3])   001 SLL   010 SLT   011 SLTU
//   100 XOR   101 SRL / SRA(op[3])   110 OR    111 AND
`timescale 1ns/1ps
module alu (
    input  wire [3:0]  op,
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg  [31:0] y
);
    always @* begin
        case (op[2:0])
            3'b000: y = op[3] ? a - b : a + b;
            3'b001: y = a << b[4:0];
            3'b010: y = {31'd0, $signed(a) < $signed(b)};
            3'b011: y = {31'd0, a < b};
            3'b100: y = a ^ b;
            3'b101: y = op[3] ? $unsigned($signed(a) >>> b[4:0]) : a >> b[4:0];
            3'b110: y = a | b;
            default: y = a & b;
        endcase
    end
endmodule
