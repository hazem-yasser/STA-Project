#!/usr/bin/env python3
"""iss.py - instruction-set simulator for the Design_2 RV32I subset (the reference model).

    python3 sw/iss.py sw/demo.hex <cycles> <switches> > trace.txt

Prints one line per register write  'R pc instr rd value'
and one line per store              'S addr value'   (same format as sim/tb_cpu.v).
Memory map as the hardware: imem 256 words, dmem 256 words (addr[9:2]),
0x8000_0000 LED register, 0x8000_0004 switches.
"""
import sys

M = 0xFFFFFFFF


def sx(v, bits):
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v


def s32(v):
    return sx(v, 32)


def run(imem, cycles, sw, out):
    x, dmem, pc, led = [0] * 32, [0] * 256, 0, 0
    for _ in range(cycles):
        ins = imem[(pc >> 2) & 0xFF]
        op, rd, f3 = ins & 0x7F, (ins >> 7) & 31, (ins >> 12) & 7
        rs1, rs2, f7 = x[(ins >> 15) & 31], x[(ins >> 20) & 31], ins >> 25
        iimm = sx(ins >> 20, 12)
        simm = sx(((ins >> 25) << 5) | ((ins >> 7) & 31), 12)
        bimm = sx(((ins >> 31) << 12) | (((ins >> 7) & 1) << 11) | (((ins >> 25) & 0x3F) << 5) | (((ins >> 8) & 0xF) << 1), 13)
        jimm = sx(((ins >> 31) << 20) | (((ins >> 12) & 0xFF) << 12) | (((ins >> 20) & 1) << 11) | (((ins >> 21) & 0x3FF) << 1), 21)
        npc, wv = (pc + 4) & M, None

        def alu(f3, a, b, alt):
            if f3 == 0: return (a - b if alt else a + b) & M
            if f3 == 1: return (a << (b & 31)) & M
            if f3 == 2: return int(s32(a) < s32(b))
            if f3 == 3: return int(a < b)
            if f3 == 4: return a ^ b
            if f3 == 5: return (s32(a) >> (b & 31)) & M if alt else a >> (b & 31)
            if f3 == 6: return a | b
            return a & b

        if op == 0x37: wv = (ins & 0xFFFFF000)
        elif op == 0x17: wv = (pc + (ins & 0xFFFFF000)) & M
        elif op == 0x6F: wv, npc = (pc + 4) & M, (pc + jimm) & M
        elif op == 0x67: wv, npc = (pc + 4) & M, (rs1 + iimm) & M & ~1
        elif op == 0x63:
            t = {0: rs1 == rs2, 1: rs1 != rs2, 4: s32(rs1) < s32(rs2), 5: s32(rs1) >= s32(rs2),
                 6: rs1 < rs2, 7: rs1 >= rs2}.get(f3, False)
            if t: npc = (pc + bimm) & M
        elif op == 0x03:
            a = (rs1 + iimm) & M
            wv = (sw if a & 4 else led) if a >> 31 else dmem[(a >> 2) & 0xFF]
        elif op == 0x23:
            a = (rs1 + simm) & M
            if a >> 31:
                if not a & 4: led = rs2 & 0xFF
            else:
                dmem[(a >> 2) & 0xFF] = rs2
            out.append(f"S {a:08x} {rs2:08x}")
        elif op == 0x13: wv = alu(f3, rs1, iimm & M, f3 == 5 and (f7 >> 5) & 1)
        elif op == 0x33: wv = alu(f3, rs1, rs2, (f7 >> 5) & 1)
        if wv is not None and rd:
            x[rd] = wv & M
            out.append(f"R {pc:08x} {ins:08x} {rd:02d} {wv & M:08x}")
        pc = npc
    return out


if __name__ == "__main__":
    imem = [int(l, 16) for l in open(sys.argv[1]).read().split()]
    print("\n".join(run(imem, int(sys.argv[2]), int(sys.argv[3], 0), [])))
