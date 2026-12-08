# Team split and integration rules

The project is split into **four parts, one per checkpoint**, so each member owns one slide of the presentation and one slice of the repo.

A complete reference implementation already exists for every part (RTL, XDC, scripts, reports). **Each member chooses:**

| Choice | What it means | What you must still do |
|---|---|---|
| **A. Adopt the reference** | Use the files in the repo as they are. | Read your part until you can answer every question in your plan's "Can you explain it?" list without notes. Re-run your checkpoint once yourself and check that your numbers match `metrics.csv`. |
| **B. Rebuild your part** | Write your own RTL/XDC/scripts for your part. | Keep every rule below. Your version must pass `sim/run_sim.sh` and must reproduce (or beat) the reference numbers in your plan. Open a PR; it replaces the reference only after review. |

Mixing is fine: for example, rebuild the XDC but adopt the RTL.

## Who owns what

| Member | Part | Slide | Owns these files |
|---|---|---|---|
| Member 1 | Checkpoint 1: architecture, baseline failure, strategy sweep | 0:00–2:30 | `rtl/v1/*`, `rtl/common/*`, `xdc/board.xdc`, `xdc/cp1.xdc`, `cp1/` |
| Member 2 | Checkpoint 2: constraints (generated clock, multicycle + hold trap, I/O, clock groups) | 2:30–5:00 | `rtl/v1_1/*`, `xdc/cp2a.xdc`, `xdc/cp2b.xdc`, `scripts/hold_trap.tcl`, `cp2/` |
| Member 3 | Checkpoint 3: RTL fixes (pipeline, reset bridge, synchronisers), ILA, ZedBoard demo | 5:00–8:00 | `rtl/v2/*`, `xdc/cp3.xdc`, `scripts/ila.tcl`, `cp3/` |
| Member 4 | Checkpoint 4: speed-grade experiment; repo and integration lead | 8:00–10:00 | `cp4/`, `scripts/flow.tcl`, `scripts/reports.tcl`, `scripts/cfg.tcl`, `scripts/vm.sh`, `sim/` |

Shared and edited only through a PR that all four approve: `README.md`, `docs/REPORT.md`, `docs/STA_Dashboard.html`.

## Integration contract (do not break these)

1. **Tools and part:** Vivado **2019.1**, part **xc7z020clg484-1** (CP4 also uses `-3`). Run through `scripts/cfg.tcl` on VM 1, never the GUI project flow, so every run produces the same report set.
2. **Top-level ports are frozen:** `clk_100`, `btn_rst`, `sw[7:0]`, `led[7:0]`, with the pins in `xdc/board.xdc`.
3. **Module names, ports and instance names are frozen**, because the XDC and the reports refer to them:

   | Instance | Module | Ports |
   |---|---|---|
   | `u_clk` | `clk_rst` | `clk_100, btn_rst -> clk_200, rst` (MMCM instance `u_mmcm`, BUFG `u_bufg`) |
   | `u_sync` (v2 only) | `in_sync #(8)` | `clk, d, q` |
   | `u_gen` | `sig_gen` | `clk, rst, noise_lvl[2:0] -> sample[7:0] signed` |
   | `u_fir` | `fir8` | `clk, rst, mode[1:0], x_in[7:0] -> y_out[12:0] signed` |
   | `u_meter` | `level_meter` | `clk, rst, y_in[12:0] -> acc_reg[31:0]` |
   | `u_led` | `led_bar` | `clk, rst, acc[31:0] -> led[7:0]` |

4. **Register names used by constraints are frozen:** `u_led/div_reg` (v1 counter clock), `u_meter/x_reg`, `u_meter/acc_reg`, `u_meter/ce4`, `u_clk/rst_sync`, `u_led/led`. Renaming one means updating the XDC in the same PR.
5. **Functional behaviour is frozen:** the filter coefficients and the `/64` scaling stay as they are. `fir8` latency is 2 cycles in v1 and 5 cycles in v2 (input register to output). `sim/run_sim.sh` compares v1 and v2 cycle by cycle, so any change to the maths fails it.
6. **Reset style:** control registers use an asynchronous active-high reset `rst`. Pure datapath registers in the v2 pipeline have **no reset**, so they can map into DSP48 registers.
7. **Numbers in slides come only from files:** `cpN/*/metrics.csv` or a named `.rpt` file. No numbers from memory, and no screenshots of runs that aren't in the repo.

## Git workflow

- `main` is protected: change it only through a reviewed PR.
- One branch per member: `cp1-<name>`, `cp2-<name>`, `cp3-<name>`, `cp4-<name>`.
- Touch only the files you own. If you need a change in someone else's file, ask them or open a small PR they review.
- After an RTL change to the filter, run the simulation check before pushing:

  ```bash
  bash sim/run_sim.sh   # on the VM: Vivado xsim, pipelined v2 must equal v1 delayed 3 cycles
  ```

- After any RTL or XDC change, re-run **your** checkpoint on VM 1 and commit the new `reports/` and `metrics.csv`, never `.dcp` or `.bit` files (they are in `.gitignore`).
- Commit messages say which problem they touch, for example `cp2: add -hold 3 to meter MCP (problem 3)`.

## Integration order and checks

1. Member 1 merges first: the v1 baseline everyone builds on.
2. Member 2 merges: `cp2a.xdc` and `cp2b.xdc` must still find every cell (`report_exceptions` shows no "ignored" constraints).
3. Member 3 merges: v2 must pass `sim/run_sim.sh` (v2 = v1 delayed 3 cycles) and CP3 must close timing (WNS, WHS, WPWS ≥ 0).
4. Member 4 merges CP4 and runs the full chain once (`cp1`, `cp2a`, `cp2b`, `cp3`) from a clean clone, then freezes `main` for the presentation.

**Done for the team means:** `sim/run_sim.sh` passes, all four `metrics.csv` files are committed, the report and dashboard numbers match them, the screenshots from `docs/screenshots/README.md` are taken, and the bitstream ran on the ZedBoard once with the ILA capture saved.

## Presentation rules

- Each member presents only their own slide and answers the questions on their part.
- Every slide shows: the problem in one sentence, the Vivado evidence (a number and its report), the fix, and the number after the fix.
- Hand-over sentence between speakers, for example: "Constraints fixed everything they could. What is left needs RTL changes, which Member 3 will show."
