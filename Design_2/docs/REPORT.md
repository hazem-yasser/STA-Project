# Design_2: Single-Cycle RISC-V on the ZedBoard (STA report, fast-track edition)

**Device:** `xc7z020clg484-1` (ZedBoard). **Tool:** Vivado 2019.1, non-project batch flow on VM 1.
**Status (8 Dec 2026):** **15 runs measured** (see section 6). CP4b is not implemented yet. Values that come from a formula instead of a run are **estimates, labelled as such**.

## 1. The design in one paragraph

This is a small RISC-V CPU (31 RV32I instructions) that finishes **every instruction in one clock cycle**: fetch, decode, register read, ALU, data memory and write-back, all between two rising edges. It runs `sw/demo.s`:
1. Read `n` from SW4..SW0.
2. Compute Fibonacci numbers up to fib(n), keeping the table in data memory.
3. Load fib(n) back.
4. Show it on the LEDs.

**Controls:**
- **SW7:** run or step. In step mode, BTNC moves the CPU one instruction per press.
- **SW6..SW5:** choose what the LEDs show: the program output, the PC, the ALU result, or the top instruction bits.
- **BTND:** reset.

Because the whole instruction must fit in one period, **the slowest instruction sets the clock for all of them**. That is the main STA lesson of a single-cycle CPU.

## 2. The six planted problems (RTL v1)

| # | Problem | File | Fixed in |
|---|---|---|---|
| 1 | CPU clocked straight from the 100 MHz crystal (10 ns) | `rtl/v1/clk_rst.v` | v2: MMCM at a frequency chosen from STA |
| 2 | Run/step by **gating the clock** in a LUT: `cpu_clk = clk & (sw[7] \| btn_step)` | `rtl/v1/top.v` | v1.1: clock enable |
| 3 | Data memory = block RAM on the **falling edge** | `rtl/v1/dmem.v` | v2: LUTRAM with asynchronous read |
| 4 | Raw asynchronous reset | `rtl/v1/clk_rst.v` | v2: reset bridge |
| 5 | Buttons/switches unsynchronised, button not debounced | `rtl/v1/top.v` | v2: `in_sync` + `debounce` |
| 6 | No I/O timing | `xdc/cp1.xdc` (empty) | `cp2a.xdc` / `cp3.xdc` |

## 3. Verification (no CI on purpose)

`bash sim/run_sim.sh` runs the CPU RTL in iverilog and compares every register write and every store, line by line, with a Python reference model (`sw/iss.py`). Both v1 (falling-edge BRAM) and v2 (LUTRAM) are checked, on `test_all.s` (all 31 instructions plus edge cases) and on `demo.s`. Result ([`sim/sim_result.txt`](../sim/sim_result.txt)):

```text
v1   dmem  test_all    120 cycles     44 trace lines  PASS
v1   dmem  demo       3000 cycles   1558 trace lines  PASS
v2   dmem  test_all    120 cycles     44 trace lines  PASS
v2   dmem  demo       3000 cycles   1558 trace lines  PASS
ALL PASS: 0 mismatches
```

## 4. CP1: baseline (measured)

RTL v1, `board.xdc` only, 100 MHz, Default strategy. Reports: [`cp1/default/reports/`](../cp1/default/reports/).

| WNS | TNS | Failing endpoints | WHS | WPWS | LUTs / FFs / LUTRAM / BRAM |
|---|---|---|---|---|---|
| **-6.162 ns** | -275.900 ns | 172 of 757 | +0.266 ns | +3.750 ns | 729 / 57 / 48 / 1 RAMB18 |

### Which instruction sets the clock

From [`cp1/default/instr_paths.csv`](../cp1/default/instr_paths.csv):

| Class | Worst path | Requirement | Data path (logic / net) | Levels | Slack |
|---|---|---|---|---|---|
| Store: address into the falling-edge BRAM | `pc_reg` → `u_dmem/mem_reg/ADDRBWRADDR` | **5.000 ns** (rise → fall) | 9.014 (1.572 / 7.442) | 9 | **-6.162** |
| Write-back: ALU result into the register file | `pc_reg` → `u_rf/.../RAMA/I` | 10.000 ns | 11.563 (2.398 / 9.165) | 10 | -1.777 |
| Branch/jump: next PC | `pc_reg` → `pc_reg` | 10.000 ns | 11.535 (2.542 / 8.993) | 12 | -1.673 |
| Load: BRAM read data into the register file | `u_dmem/mem_reg/CLKARDCLK` → `u_rf` | **5.000 ns** (fall → rise) | 5.660 (2.702 / 2.958) | 2 | -0.803 |

What this shows:
- **Problem 3 is the worst problem.** The falling-edge BRAM cuts every load and store into two **half-period** paths. The report says it directly:

  ```text
  Requirement:            5.000ns  (clk_100 fall@5.000ns - clk_100 rise@0.000ns)
  Data Path Delay:        9.014ns  (logic 1.572ns (17.439%)  route 7.442ns (82.561%))
  ```

- **Problem 1:** even full-cycle instructions need about 11.5 ns. 10 ns is too fast for a single-cycle CPU at any memory choice.
- **The paths are mostly routing** (about 80% net delay). The CPU is spread over many LUTs: PC → instruction ROM → register file (`RAMD32`) → ALU → memory.

### What Vivado says about the other problems

- **Problem 2 (gated clock):**
  - `report_methodology` gives the Critical Warning **TIMING-14 "LUT on the clock tree"** (×2).
  - `report_clock_networks` lists **`btn_step` and `sw[7]` as unconstrained clocks**, each driving 147 clock pins. Gating a clock with a button turns the button into a clock source.
- **Problem 4 (raw reset):** `timing_recovery_removal.rpt` says *"No timing paths found"*. The reset release is not checked at all.
- **Problem 6 (no I/O timing):** `check_timing` reports *"9 input ports with no input delay"* and *"8 ports with no output delay"* (HIGH).
- **Methodology also reports:** TIMING-16 "Large setup violation" ×86, TIMING-18 "Missing input or output delay" ×17, and SYNTH-6 "Timing of a block RAM might be sub-optimal" ×1.

### Can an implementation strategy save v1? (measured)

The same v1 RTL and XDC at 100 MHz, three strategies:

| Strategy | WNS | TNS | Failing EP | Store (half-cycle) | Write-back | Branch | Load | Run time |
|---|---|---|---|---|---|---|---|---|
| Default | -6.162 | -275.900 | 172 | -6.162 | -1.777 | -1.673 | -0.803 | 116 s |
| Performance_Explore | -5.894 | -289.601 | 170 | -5.894 | -1.883 | -1.965 | -0.927 | 496 s |
| Performance_ExplorePostRoutePhysOpt | **-5.788** | -278.063 | 169 | -5.788 | -1.883 | -1.825 | -0.927 | 553 s |

The best strategy gains **0.37 ns** on a **6 ns** violation, and TNS even gets worse with Explore. The full-cycle classes get slightly worse while the worst path improves. **A tool setting cannot fix an architecture problem**: the half-cycle BRAM path and the 10 ns clock must be fixed in the RTL.

## 4b. CP2: constraints first, then the clock enable (measured)

Two small runs, both at 100 MHz on the falling-edge BRAM, to separate what the **XDC** can fix from what only the **RTL** can fix.

| Run | Change | WNS | TNS | Failing EP | WHS | TIMING-14 | Unconstrained clocks |
|---|---|---|---|---|---|---|---|
| CP1 | baseline | -6.162 | -275.900 | 172 | +0.266 | 2 (Critical) | `btn_step`, `sw[7]` |
| **CP2a** | + `cp2a.xdc` (virtual clock, input delays, LED false path) | **-6.162** | -275.900 | 172 | +0.266 | **2** (still) | **still both** |
| **CP2b** | v1.1 RTL: clock enable instead of gated clock, + same XDC | **-4.718** | -193.824 | 156 | +0.249 | **0** | **none** |

What this shows:
- **CP2a:** the I/O constraints clean up `check_timing` (TIMING-18 is gone; only the expected MEDIUM line *"8 ports with no output delay but user has a false path constraint"* is left), but **no timing number moves** and the gated clock is still there. **No XDC can fix a clock built from a button.**
- **CP2b:** the clock enable removes TIMING-14 and both unconstrained clocks. The CPU now sits on one real clock. WNS improves by 1.4 ns because the gating LUT is no longer in the clock path, but the run **still fails**: the worst path is still the store into the falling-edge BRAM (`pc_reg[9]` → `u_dmem/mem_reg/WEBWE[1]`, 9.061 ns against **5 ns**). Problems 1 and 3 need v2.

CP2b instruction classes ([`cp2/cp2b/instr_paths.csv`](../cp2/cp2b/instr_paths.csv)):

| Class | Requirement | Data path | Levels | Slack |
|---|---|---|---|---|
| Store (into the falling-edge BRAM) | 5.000 ns | 9.061 | 15 | **-4.718** |
| Write-back | 10.000 ns | 11.420 | 10 | -1.840 |
| Branch/jump | 10.000 ns | 11.257 | 12 | -1.489 |
| Load (BRAM out → register file) | 5.000 ns | 5.857 | 2 | -1.225 |

## 5. CP3: timing-clean design at 50 MHz (measured)

RTL v2 + `cp3.xdc`, MMCM 1000 MHz / 20 = **50 MHz (20 ns)**, Default strategy, ILA on `pc`, `instr`, `alu_y`, `wb_data`, `rf_we` and `ce`. A bitstream was written. Reports: [`cp3/div20/reports/`](../cp3/div20/reports/).

**What is new in RTL v2:**

| File | Change | Problem |
|---|---|---|
| `rtl/v2/clk_rst.v` | MMCM CPU clock (`DIV` parameter) + reset bridge (async assert, 2-FF sync release) | 1, 4 |
| `rtl/v2/top.v` | clock enable `ce = SW7 \| step_pulse` instead of a gated clock; `mark_debug` for the ILA | 2 |
| `rtl/v2/dmem.v` | LUTRAM, write on the rising edge, **asynchronous read**: no falling edge | 3 |
| `rtl/v2/in_sync.v`, `debounce.v` | 2-FF synchronisers on all switches and BTNC, 10 ms debounce, one-cycle step pulse | 5 |

**What is new in `cp3.xdc`:**
- clock name `clk_cpu`;
- virtual clock with input delays;
- async clock groups;
- LED false path;
- `IOB TRUE` on the LED register;
- false path into the reset bridge.

There is **no multicycle path**, because every CPU path really is one cycle.

| WNS | TNS | WHS | THS | WPWS | Setup endpoints |
|---|---|---|---|---|---|
| **+4.544 ns** | 0 | **+0.057 ns** | 0 | **+3.000 ns** | 7133 |

```text
All user specified timing constraints are met.
```

### Which instruction sets the clock now

From [`cp3/div20/instr_paths.csv`](../cp3/div20/instr_paths.csv):

| Class | Requirement | Data path (logic / net) | Levels | Slack |
|---|---|---|---|---|
| **Load** (PC → ROM → registers → ALU → LUTRAM read → write-back → register file) | 20.000 ns | **15.165** (3.178 / 11.987) | 14 | +4.548 |
| Store (into the data LUTRAM write enable) | 20.000 ns | 13.220 (2.717 / 10.503) | 11 | +6.164 |
| Branch/jump (next PC) | 20.000 ns | 11.394 (2.747 / 8.647) | 11 | +8.487 |

- **The load is the slowest instruction**, exactly as a single-cycle CPU should behave. It now uses the full period, because nothing in the path waits for a falling edge any more.
- The worst path overall (15.322 ns, slack +4.544) is the same load path ending in the ILA capture register, since `wb_data` is probed.
- About **79% of the delay is routing**. The CPU is a long chain of small LUT stages spread over the chip.

### The other fixes, in the reports

| Check | CP1 (v1) | CP3 (v2) |
|---|---|---|
| TIMING-14 "LUT on the clock tree" (gated clock) | 2, Critical Warning | **0** |
| Unconstrained clocks in `report_clock_networks` | `btn_step`, `sw[7]` (147 pins each) | **none** (one clock: `clk_cpu`) |
| Recovery / removal (reset release) | *"No timing paths found"* | **+13.475 / +0.351 ns** over 160 endpoints |
| Inputs without input delay / outputs without output delay | 9 / 8 (HIGH) | 0 / 0. Only the expected MEDIUM line remains: *"8 ports with no output delay but user has a false path constraint"* |
| Half-cycle paths (`rise - fall`) | yes, worst -6.162 ns | **none** |

### Methodology warnings that remain

- **PDRC-190 ×10:** all inside the ILA debug hub (`dbg_hub`).
- **LUTAR-1 ×6:** 5 are inside `dbg_hub`. The other one is ours: `btn_rst | ~locked` in a LUT drives the reset bridge's asynchronous *set*. That is the intended asynchronous **assert**; the **release** still goes through the two flip-flops and is timed.

### Utilisation

| Total | CPU core | Data memory | ILA + debug hub |
|---|---|---|---|
| 2321 LUTs (399 as memory), 2583 FFs, 4 RAMB36, 1 MMCM, 0 DSP | 711 LUTs (48 LUTRAM = register file), 32 FFs (the PC) | 129 LUTs (128 LUTRAM) | 1433 LUTs, 2502 FFs, 4 RAMB36 |

The CPU itself is small: 711 + 129 LUTs and only 32 flip-flops. In a single-cycle CPU almost all of the state is in the memories.

### A constraint we removed

`cp3.xdc` first also had `set_false_path -from [get_pins u_clk/u_mmcm/LOCKED] ...`. Vivado rejected it with **CRITICAL WARNING 18-513 "no valid startpoints"**: the MMCM `LOCKED` output is not a timing startpoint, so that path is never timed and needs no constraint. The line had no effect on the run, and it is now a comment in `cp3.xdc`.

## 5b. CP4a: the CPU alone, speed grade -1 vs -3 (measured)

Out of context, 10 ns clock on a port, ExplorePostRoutePhysOpt. Top = `rtl/v2/cpu_mem.v`: the CPU core **plus the data memory**, so the load loop is inside the block and is timed. No ILA, no MMCM, no I/O. (The first CP4a setup used `cpu_core` alone; the load path would have ended at an untimed port, so it was fixed before the runs started.)

| Part | WNS | TNS | Failing EP | WHS | LUTs / FFs | Run time |
|---|---|---|---|---|---|---|
| `xc7z020clg484-1` | **-1.101** | -44.814 | 92 | +0.254 | 907 / 47 | 341 s |
| `xc7z020clg484-3` | **+0.128** | 0 | 0 | +0.251 | 839 / 32 | 71 s |

| Class | -1: data path / slack | -3: data path / slack |
|---|---|---|
| **Load** (= write-back path) | 10.759 / -1.101 (11 levels) | 9.612 / +0.128 (13 levels) |
| Branch/jump | 10.547 / -0.698 | 7.691 / +2.272 |
| Store | 8.523 / +0.886 | 7.788 / +2.129 |

What this shows:
- **The load is the slowest instruction again**, now with no falling edge and no ILA in the way.
- **The CPU alone on a -1 part closes at 11.5 ns (≈ 87 MHz, measured, see 5d).** The estimate from the 10 ns run alone was 11.1 ns; the 11 ns run still failed (-0.245 ns), so that estimate was slightly optimistic. The full board design closes at 16 ns (62.5 MHz, see 5c). The gap is the ILA, the I/O muxing and the placement on the whole chip.
- **The fastest speed grade (-3) closes 100 MHz** with +0.128 ns, about 11% faster on the same RTL. The ZedBoard has a -1 part, so this is a "what if", not an option for the board.
- -1 has 47 FFs instead of 32: the extra 15 are replicated PC bits made by physical optimisation to cut fan-out (see the run log).

## 5c. CP3 at 62.5 MHz (measured)

Same RTL v2 and `cp3.xdc`, MMCM 1000 MHz / **16** = **62.5 MHz (16 ns)**, Default strategy, ILA and bitstream. This is the highest MMCM setting below the 64.7 MHz estimate from the 50 MHz run. Reports: [`cp3/div16/reports/`](../cp3/div16/reports/).

| WNS | TNS | Failing EP | WHS | WPWS |
|---|---|---|---|---|
| **+1.234 ns** | 0 | 0 | +0.057 ns | +3.000 ns |

| Class | Data path (logic / net) | Levels | Slack |
|---|---|---|---|
| **Load / write-back** | **14.390** (3.687 / 10.703) | 14 | +1.234 |
| Store | 12.984 (2.850 / 10.134) | 10 | +2.402 |
| Branch/jump | 11.561 (2.419 / 9.142) | 11 | +4.323 |

- **25 % faster than CP3 at 50 MHz with no RTL change**, and the load is still the slowest instruction.
- The load path got shorter (15.165 → 14.390 ns): with a tighter clock, Vivado places the chain closer together. This is why every estimate must be checked with a run.
- The next MMCM step is / 15 = 66.7 MHz (15 ns). From this run, T_min ≈ 16 − 1.234 = 14.77 ns, only 0.23 ns below 15 ns. **Not run.**

## 5d. CP4a sweep: CPU core Fmax, and v1 vs v2 core (measured)

Same out-of-context setup as 5b (`cpu_mem`, ExplorePostRoutePhysOpt).

| Core | Part | 9 ns | 10 ns | 11 ns | 11.5 ns | 12 ns |
|---|---|---|---|---|---|---|
| v2 (LUTRAM) | -1 | | -1.101 | -0.245 | **+0.020** | +0.311 |
| v2 (LUTRAM) | -3 | **+0.241** | +0.128 | | | |
| v1 (falling-edge BRAM) | -1 | | **-3.618** | | | |
| v1 (falling-edge BRAM) | -3 | | **-1.538** | | | |

- **v2 core on the ZedBoard part (-1): Fmax ≈ 87 MHz** (11.5 ns passes, 11 ns fails). On -3 it passes even at 9 ns (≈ 111 MHz); its lowest passing period was not searched.
- **v1 core at 10 ns:** the worst path is still the store into the falling-edge BRAM (7.793 ns against 5 ns on -1, 5.908 ns on -3). Even the fastest speed grade cannot save the half-cycle path, while the v2 core passes on -3 at the same period. **The architecture fix is worth more than the speed grade.**

## 6. Estimates and all runs

### How fast could each version go? (estimates, clearly not measured)

For a normal full-period path, the shortest period that would pass is **T_min = T − WNS**. In v1 the worst path is a **half-period** path (rise → fall), so the formula changes: the *half* period must grow, and **T_min = 2 × (T/2 − WNS)**.

| Version | Measured | Formula | T_min | Fmax (estimate) |
|---|---|---|---|---|
| v1 (falling-edge BRAM) | CP1: WNS -6.162 ns on a 5 ns half period | 2 × (5 + 6.162) | 22.32 ns | **≈ 44.8 MHz** |
| v2 (LUTRAM) | CP3: WNS +4.544 ns on a 20 ns period | 20 − 4.544 | 15.46 ns | **≈ 64.7 MHz** |

Using the naive formula on v1 (10 + 6.162 = 16.2 ns → 62 MHz) would be **wrong by about 40%**. The half-cycle paths are why. Moving the data memory off the falling edge is worth about **+44% clock speed** on its own.

These are estimates: placement and routing change with every new period, so each must be confirmed by a real run.

### Runs

Generated by `python3 scripts/dashboard_data.py` from each run's `metrics.csv` (no hand-copied numbers).

<!--RUNS-->
| Run | What | Status | WNS / Fmax | Notes |
|---|---|---|---|---|
| CP1 Default | v1, board.xdc only, 100 MHz | measured | -6.162 | WHS 0.266 · 172 failing EP · crit 9.014 ns |
| CP1 Explore | same, Explore strategy | measured | -5.894 | WHS 0.278 · 170 failing EP · crit 8.776 ns |
| CP1 PostRoutePhysOpt | same, ExplorePostRoutePhysOpt | measured | -5.788 | WHS 0.278 · 169 failing EP · crit 8.670 ns |
| CP2a | v1 + I/O constraints only | measured | -6.162 | WHS 0.266 · 172 failing EP · crit 9.014 ns |
| CP2b | v1.1: clock enable instead of gated clock | measured | -4.718 | WHS 0.249 · 156 failing EP · crit 9.061 ns |
| CP3 50 MHz | v2, MMCM / 20, ILA + bitstream | measured | +4.544 | WHS 0.057 · 0 failing EP · crit 15.322 ns |
| CP4a -1 10 ns | v2 CPU + data memory alone (out of context), speed grade -1 | measured | -1.101 | WHS 0.254 · 92 failing EP · crit 10.759 ns |
| CP4a -3 10 ns | v2 CPU + data memory alone (out of context), speed grade -3 | measured | +0.128 | WHS 0.251 · 0 failing EP · crit 9.612 ns |
| CP3 62.5 MHz | v2, MMCM / 16, ILA + bitstream | measured | +1.234 | WHS 0.057 · 0 failing EP · crit 14.390 ns |
| CP4a -1 11 ns | v2 core sweep, speed grade -1 | measured | -0.245 | WHS 0.264 · 23 failing EP · crit 10.986 ns |
| CP4a -1 11.5 ns | v2 core sweep, speed grade -1 | measured | +0.020 | WHS 0.281 · 0 failing EP · crit 11.168 ns |
| CP4a -1 12 ns | v2 core sweep, speed grade -1 | measured | +0.311 | WHS 0.256 · 0 failing EP · crit 11.347 ns |
| CP4a -3 9 ns | v2 core sweep, speed grade -3 | measured | +0.241 | WHS 0.251 · 0 failing EP · crit 8.502 ns |
| CP4a v1 -1 10 ns | v1 core (falling-edge BRAM) + data memory, speed grade -1 | measured | -3.618 | WHS 0.280 · 148 failing EP · crit 7.793 ns |
| CP4a v1 -3 10 ns | v1 core (falling-edge BRAM) + data memory, speed grade -3 | measured | -1.538 | WHS 0.260 · 16 failing EP · crit 5.908 ns |
| v1 Fmax | from CP1: T ≥ 2 × (5 − WNS) because of half-cycle paths | **estimate** | 44.8 MHz | T ≥ 22.32 ns |
| v2 Fmax | from CP3 at 62.5 MHz: T ≥ 16 − WNS | **estimate** | 67.7 MHz | T ≥ 14.77 ns, includes the ILA; from 50 MHz the same formula gave 64.7 MHz |
| v2 core Fmax (-1) | from the CP4a sweep: shortest period that passed | **sweep** | 87.0 MHz | 11.0 ns fails, 11.5 ns passes; the estimate from 10 ns alone (11.10 ns) was slightly optimistic |
| CP3 / 15 | MMCM / 15 = 66.7 MHz (15 ns) | **not run** | - | estimate says +0.23 ns of margin: too close to call without a run |
| CP4b | 100 MHz clock, CPU enabled every 2nd cycle + set_multicycle_path -setup 2 -hold 1 | **not run** | - | not implemented yet: the legal 'XDC way' to give the CPU 20 ns |
<!--/RUNS-->
