# Design_2: Single-Cycle RISC-V on the ZedBoard (STA project)

A small RV32I-subset CPU (31 instructions) that finishes every instruction in **one clock cycle**,
built with six timing problems planted on purpose and then fixed checkpoint by checkpoint, like Design_1.

- **Plan:** [`docs/PLAN.md`](docs/PLAN.md). The fast track was done first; the full runs come later.
- **Results:** [`docs/REPORT.md`](docs/REPORT.md) and [`docs/STA_Dashboard.html`](docs/STA_Dashboard.html)
- **No CI/CD on purpose.** Verification is a local simulation against a Python reference model.

## Folders

| Folder | What is inside |
|---|---|
| `rtl/common/` | the CPU itself, the same in every version: `cpu_core`, `alu`, `regfile`, `imm_gen`, `control`, `imem` |
| `rtl/v1/` | the version with the problems: no MMCM (100 MHz), raw reset, gated clock in `top`, falling-edge BRAM `dmem` |
| `rtl/v1_1/` | `top.v` only: clock enable instead of the gated clock |
| `rtl/v2/` | the fixed version: MMCM + reset bridge, synchronisers + debounce, LUTRAM `dmem`, ILA marks |
| `sw/` | `rvasm.py` (assembler), `iss.py` (Python reference CPU), `demo.s` (board program), `test_all.s` (every instruction) |
| `sim/` | `tb_cpu.v` + `run_sim.sh`: RTL trace vs ISS trace, result in `sim_result.txt` |
| `xdc/` | `board.xdc` (pins + 100 MHz) and one stage file per checkpoint: `cp1/cp2a/cp2b/cp3.xdc` |
| `scripts/` | `cfg.tcl` (all runs) → `flow.tcl` → `reports.tcl` (+ instruction-class paths), `ila.tcl`, `vm.sh` |
| `cp1/ cp2/ cp3/ cp4/` | one folder per Vivado run: `metrics.csv`, `instr_paths.csv`, `reports/` |
| `docs/` | plan, report, dashboard |

## How to run

```bash
bash sim/run_sim.sh
```

```bash
./scripts/vm.sh push
```

```bash
./scripts/vm.sh run cp1 Default
```

```bash
./scripts/vm.sh run cp3 20
```

```bash
./scripts/vm.sh pull
```

`run_sim.sh` must report 0 mismatches before any Vivado run. `cp3 20` means MMCM 1000 MHz / 20 = 50 MHz.

## Board controls

| Control | Function |
|---|---|
| SW7 | run (1) / step (0) |
| BTNC | one instruction per press, in step mode |
| SW6:SW5 | LED view: 00 program output, 01 PC[9:2], 10 ALU result, 11 instruction[31:24] |
| SW4:SW0 | `n` for the Fibonacci program |
| BTND | reset |
