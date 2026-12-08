// imem.v (common, all versions) - instruction memory, 256 x 32 bit (1 KB) ROM.
// Asynchronous read (distributed ROM in LUTs), so the instruction is ready
// in the same cycle as the PC. Loaded from the hex file written by sw/rvasm.py.
// The path is relative to Design_2/, where Vivado and the simulator run.
`timescale 1ns/1ps
module imem #(parameter HEX = "sw/demo.hex") (
    input  wire [7:0]  addr,     // word address = pc[9:2]
    output wire [31:0] instr
);
    (* rom_style = "distributed" *) reg [31:0] mem [0:255];
    initial $readmemh(HEX, mem);
    assign instr = mem[addr];
endmodule
