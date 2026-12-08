#!/usr/bin/env python3
"""rvasm.py - tiny assembler for the Design_2 RV32I subset (31 instructions).

    python3 sw/rvasm.py sw/demo.s sw/demo.hex

Syntax: one instruction per line, labels end with ':', comments start with '#'.
Pseudo-instructions: nop, li rd, imm, mv rd, rs, j label.
Output: 256 lines of 8 hex digits (unused words = nop), ready for $readmemh.
"""
import re, sys

ABI = "zero ra sp gp tp t0 t1 t2 s0 s1 a0 a1 a2 a3 a4 a5 a6 a7 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 t3 t4 t5 t6".split()
REG = {**{f"x{i}": i for i in range(32)}, **{n: i for i, n in enumerate(ABI)}, "fp": 8}
R = {"add": (0, 0), "sub": (0, 0x20), "sll": (1, 0), "slt": (2, 0), "sltu": (3, 0),
     "xor": (4, 0), "srl": (5, 0), "sra": (5, 0x20), "or": (6, 0), "and": (7, 0)}
I = {"addi": 0, "slti": 2, "sltiu": 3, "xori": 4, "ori": 6, "andi": 7}
SH = {"slli": (1, 0), "srli": (5, 0), "srai": (5, 0x20)}
B = {"beq": 0, "bne": 1, "blt": 4, "bge": 5, "bltu": 6, "bgeu": 7}


def num(s):
    return int(s, 0)


def reg(s):
    s = s.strip()
    if s not in REG:
        raise ValueError(f"bad register '{s}'")
    return REG[s]


def memop(s):                       # "off(rs1)"
    m = re.fullmatch(r"\s*(-?\w*)\s*\(\s*(\w+)\s*\)\s*", s)
    if not m:
        raise ValueError(f"bad memory operand '{s}'")
    return num(m.group(1) or "0"), reg(m.group(2))


def fits(v, bits):
    return -(1 << (bits - 1)) <= v < (1 << (bits - 1))


def expand(op, a):
    """pseudo -> list of (op, args); sizes must be known in pass 1."""
    if op == "nop":
        return [("addi", ["x0", "x0", "0"])]
    if op == "mv":
        return [("addi", [a[0], a[1], "0"])]
    if op == "j":
        return [("jal", ["x0", a[0]])]
    if op == "li":
        v = num(a[1]) & 0xFFFFFFFF
        sv = v - (1 << 32) if v & 0x80000000 else v
        if fits(sv, 12):
            return [("addi", [a[0], "x0", str(sv)])]
        lo = sv & 0xFFF
        lo = lo - 0x1000 if lo & 0x800 else lo
        hi = ((v - lo) >> 12) & 0xFFFFF
        out = [("lui", [a[0], str(hi)])]
        if lo:
            out.append(("addi", [a[0], a[0], str(lo)]))
        return out
    return [(op, a)]


def encode(op, a, pc, labels):
    def target(s):
        return (labels[s] if s in labels else num(s)) - pc
    if op in R:
        f3, f7 = R[op]
        return f7 << 25 | reg(a[2]) << 20 | reg(a[1]) << 15 | f3 << 12 | reg(a[0]) << 7 | 0x33
    if op in I:
        v = num(a[2]); assert fits(v, 12), f"imm out of range: {v}"
        return (v & 0xFFF) << 20 | reg(a[1]) << 15 | I[op] << 12 | reg(a[0]) << 7 | 0x13
    if op in SH:
        f3, f7 = SH[op]; v = num(a[2]); assert 0 <= v < 32
        return f7 << 25 | v << 20 | reg(a[1]) << 15 | f3 << 12 | reg(a[0]) << 7 | 0x13
    if op == "lw":
        v, rs1 = memop(a[1]); assert fits(v, 12)
        return (v & 0xFFF) << 20 | rs1 << 15 | 2 << 12 | reg(a[0]) << 7 | 0x03
    if op == "sw":
        v, rs1 = memop(a[1]); assert fits(v, 12); v &= 0xFFF
        return (v >> 5) << 25 | reg(a[0]) << 20 | rs1 << 15 | 2 << 12 | (v & 0x1F) << 7 | 0x23
    if op in B:
        v = target(a[2]); assert fits(v, 13) and v % 2 == 0; v &= 0x1FFF
        return ((v >> 12) & 1) << 31 | ((v >> 5) & 0x3F) << 25 | reg(a[1]) << 20 | reg(a[0]) << 15 | \
            B[op] << 12 | ((v >> 1) & 0xF) << 8 | ((v >> 11) & 1) << 7 | 0x63
    if op == "jal":
        v = target(a[1]); assert fits(v, 21) and v % 2 == 0; v &= 0x1FFFFF
        return ((v >> 20) & 1) << 31 | ((v >> 1) & 0x3FF) << 21 | ((v >> 11) & 1) << 20 | \
            ((v >> 12) & 0xFF) << 12 | reg(a[0]) << 7 | 0x6F
    if op == "jalr":
        v, rs1 = memop(a[1]); assert fits(v, 12)
        return (v & 0xFFF) << 20 | rs1 << 15 | reg(a[0]) << 7 | 0x67
    if op in ("lui", "auipc"):
        v = num(a[1]) & 0xFFFFF
        return v << 12 | reg(a[0]) << 7 | (0x37 if op == "lui" else 0x17)
    raise ValueError(f"unknown instruction '{op}'")


def assemble(text):
    prog, labels, pc = [], {}, 0
    for n, line in enumerate(text.splitlines(), 1):
        line = line.split("#")[0].strip()
        while ":" in line:
            lab, line = line.split(":", 1)
            labels[lab.strip()] = pc
            line = line.strip()
        if not line:
            continue
        op, _, rest = line.partition(" ")
        args = [x.strip() for x in re.split(r",(?![^(]*\))", rest)] if rest.strip() else []
        for o, aa in expand(op.lower(), args):
            prog.append((n, o, aa, pc)); pc += 4
    words = []
    for n, o, aa, p in prog:
        try:
            words.append(encode(o, aa, p, labels))
        except Exception as e:
            sys.exit(f"line {n}: {o} {aa}: {e}")
    if len(words) > 256:
        sys.exit("program larger than 256 words")
    return words + [0x13] * (256 - len(words)), len(words)


if __name__ == "__main__":
    words, used = assemble(open(sys.argv[1]).read())
    open(sys.argv[2], "w").write("".join(f"{w:08x}\n" for w in words))
    print(f"{sys.argv[2]}: {used} instructions")
