# test_all.s - runs every one of the 31 supported instructions at least once,
# including edge cases. sim/run_sim.sh compares the hardware trace with sw/iss.py.
        li   x1, 0x12345678       # lui + addi
        li   x2, -5               # addi negative
        li   x3, 0x80000000       # lui only
        addi x0, x1, 1            # write to x0 must be ignored
        add  x4, x1, x2
        sub  x5, x2, x1
        sll  x6, x1, x2           # shift amount = low 5 bits of -5 = 27
        slt  x7, x2, x1           # -5 < pos  -> 1
        sltu x8, x2, x1           # big unsigned -> 0
        xor  x9, x1, x2
        srl  x10, x3, x2
        sra  x11, x3, x2          # arithmetic: sign bits shift in
        or   x12, x1, x2
        and  x13, x1, x2
        slti x14, x2, -4          # 1
        sltiu x15, x2, 3          # 0
        xori x16, x1, -1          # not
        ori  x17, x0, 0x7FF
        andi x18, x1, 0x0F0
        slli x19, x1, 4
        srli x20, x3, 31
        srai x21, x3, 31
        auipc x22, 1              # pc + 0x1000
        lui  x23, 0xFFFFF
        sw   x1, 0(x0)            # data memory word 0
        sw   x2, 4(x0)
        sw   x3, 1020(x0)         # last word
        lw   x24, 0(x0)
        lw   x25, 4(x0)
        lw   x26, 1020(x0)
        li   x27, 0x80000000      # IO base
        sw   x1, 0(x27)           # LED register = 0x78
        lw   x28, 0(x27)          # read LED register back
        lw   x29, 4(x27)          # switches
        addi x30, x0, 0           # branch counter
        beq  x1, x1, b1           # taken
        addi x30, x30, 100        # skipped
b1:     bne  x1, x1, b2           # not taken
        addi x30, x30, 1
b2:     blt  x2, x1, b3           # -5 < pos taken
        addi x30, x30, 100
b3:     bge  x2, x1, b4           # not taken
        addi x30, x30, 2
b4:     bltu x1, x2, b5           # unsigned: pos < 0xFFFFFFFB taken
        addi x30, x30, 100
b5:     bgeu x1, x2, b6           # not taken
        addi x30, x30, 4
b6:     jal  x31, f1              # call
        addi x30, x30, 8          # runs after return
        auipc x5, 0
        jalr x6, 17(x5)           # odd target 0x..d9: bit 0 cleared -> skips 2 instructions
        addi x30, x30, 100        # skipped
        addi x30, x30, 100        # skipped
        addi x30, x30, 16         # landed here
end:    j    end
f1:     addi x30, x30, 32
        jalr x0, 0(x31)           # return
