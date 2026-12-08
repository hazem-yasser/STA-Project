# Member 3: Checkpoint 3, RTL fixes, full timing closure and the ZedBoard demo

**Slide:** 5:00–8:00. Show the fixes only RTL can make, the green timing summary, and the design running on the board.
**Your files:** `rtl/v2/*`, `xdc/cp3.xdc`, `scripts/ila.tcl`, `cp3/`.
**Rules:** [00_TEAM_RULES.md](00_TEAM_RULES.md).

## Goal
RTL v2 + `cp3.xdc` must close **100%** on xc7z020clg484-1 (WNS, WHS, WPWS ≥ 0, TNS = THS = 0), with:
- **Problem 2:** filter pipelined into multiply, pair-add, quad-add and final-add stages.
- **Problem 4:** reset bridge, i.e. asynchronous assert and synchronous release through 2 flip-flops.
- **Problem 5:** a 2-flip-flop `ASYNC_REG` synchroniser on every switch.
- **Problem 6:** LED registers placed in the I/O blocks (`IOB TRUE`).
- **ILA:** an ILA on `sample` and `y`, plus a bitstream that runs on the ZedBoard.

## Steps
1. Diff v1 against v2 and be able to explain every changed line:

   ```bash
   diff rtl/v1/fir8.v rtl/v2/fir8.v
   ```

   ```bash
   diff rtl/v1/clk_rst.v rtl/v2/clk_rst.v
   ```

   ```bash
   diff rtl/v1/top.v rtl/v2/top.v
   ```

2. Run the simulation check on the VM. It proves the pipelined filter computes the same values, 3 cycles later:

   ```bash
   bash sim/run_sim.sh   # on the VM: Vivado xsim, pipelined v2 must equal v1 delayed 3 cycles
   ```

3. Run CP3 on VM 1. It takes about 8 minutes because it also inserts the ILA and writes the bitstream:

   ```bash
   ./scripts/vm.sh run cp3
   ```

   ```bash
   ./scripts/vm.sh pull
   ```

   ```bash
   ./scripts/vm.sh pullbit
   ```

4. **Board demo:**
   1. Set the ZedBoard boot jumpers to JTAG and connect the PROG micro-USB.
   2. Pass the Digilent USB device through to VM 1 (VMware Fusion: Virtual Machine → USB & Bluetooth).
   3. In the Vivado Hardware Manager, program `cp3/final/top.bit` with `top.ltx`.
   4. Capture `sample` and `y` in bypass (SW1:0 = 00) and smooth (SW1:0 = 01) with noise on (SW4:2 = 101).
   5. Set the waveform style to analog and save both captures.
5. Fill your section of `docs/REPORT.md` and take the CP3 screenshots (green timing summary, ILA waveforms, board photo).

## Numbers you must reproduce (reference)

| Run | WNS (ns) | TNS (ns) | WHS (ns) | WPWS (ns) | Note |
|---|---|---|---|---|---|
| CP2b (before) | −5.024 | −53.615 | +0.170 | 2.000 | filter only |
| CP3 attempt 1 (`cp3/attempt1_lut_mult`) | −0.147 | −0.501 | +0.046 | 1.116 | 8×8 multiplies built from LUTs; path tap → p_reg 5.124 ns, 8 levels |
| **CP3 final** (`cp3/final`) | **+0.281** | **0** | **+0.049** | **+1.116** | `(* use_dsp = "yes" *)` puts the multipliers in DSP48 blocks |

- **Recovery/removal:** after the bridge, recovery and removal are timed, e.g. `u_gen/lfsr_reg/CLR` recovery +0.484 ns. They were not timed at all in CP1, because the raw button was unconstrained.
- **Worst setup path:** now inside the ILA's debug hub, not our design. The design's own tightest paths are the LED bar (+0.29 ns).
- **Methodology warnings still present (explain, don't hide):**
  - `PDRC-190` ×10: placement hint on the synchroniser chains.
  - `SYNTH-12` ×3: DSP input not registered.
  - `LUTAR-1` / `DPIR-1`: reset-tree style warnings.

## If you choose to rebuild (choice B)
- The filter must keep the interface and the maths. `sim/run_sim.sh` expects v2 to equal v1 delayed by **3 cycles** (latency 5 vs 2). A different pipeline depth means changing that delay in `sim/run_sim.sh` in the same PR, and telling everyone the latency changed.
- Datapath pipeline registers have no reset (so they can live in DSP48 registers). Control registers keep the async reset from the bridge.
- Keep `(* mark_debug = "true" *)` on `sample` and `y` in `top.v`, or `scripts/ila.tcl` finds no probes.

## Can you explain it? (answer without notes)
1. What does pipelining cost (latency) and what does it keep (throughput)? How many cycles, and how does `sim/run_sim.sh` prove the values are unchanged?
2. Why did attempt 1 still fail, and why did the DSP attribute fix it? What is Logic Levels telling you?
3. Reset bridge: why is assertion allowed to be asynchronous but release must be synchronous? Which paths does the `set_false_path` lines in `cp3.xdc` remove, and which stay timed?
4. Why is a 2-flip-flop synchroniser enough for the switches, and why would it be wrong for a multi-bit counter?
5. Why does the ILA appear in `report_cdc` and as the worst setup path? Does it change the design's own timing?

## Done when
`cp3/final/metrics.csv` shows all slacks ≥ 0, `sim/run_sim.sh` passes, the bitstream ran on the board, the ILA captures and board photo are in `docs/screenshots/`, and your report section is filled.
