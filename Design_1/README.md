# ZedBoard Signal Filter: an STA closure project

<!-- After pushing to GitHub, add the CI badge: ![rtl-ci](https://github.com/<owner>/<repo>/actions/workflows/ci.yml/badge.svg) -->

A small FPGA design for the ZedBoard (Zynq-7020, **xc7z020clg484-1**, Vivado **2019.1**), built to show six classic static timing analysis problems and how each one is found and fixed, across four checkpoints.

The board makes a noisy test signal (a triangle wave plus LFSR noise), smooths it with an 8-tap FIR filter, measures its power every 4th cycle, and shows the level on the 8 LEDs. The switches choose the filter type and the noise amount, BTND is reset, and an ILA shows the noisy and filtered waves live.

## Results

| Checkpoint | RTL + XDC | WNS (ns) | TNS (ns) | WHS (ns) | WPWS (ns) | Unconstrained endpoints | What it shows |
|---|---|---|---|---|---|---|---|
| CP1 Default | v1 + `board.xdc` only (`cp1.xdc` is empty) | −4.896 | −146.524 | +0.164 | 2.000 | 16 (+8 no-clock pins) | Baseline: filter and meter fail, the counter clock is untimed |
| CP1 Explore | same | −4.737 | −145.105 | +0.164 | 2.000 | 16 | A stronger strategy gains 0.16 ns |
| CP1 ExplorePostRoutePhysOpt | same | −4.568 | −143.109 | +0.008 | 2.000 | 16 | The best strategy still fails by 4.6 ns |
| CP2a | v1 + `cp2a.xdc` | −4.924 | −53.342 | +0.093 | 2.000 | 0 | Constraints fix the meter (multicycle), the I/O and the untimed counter clock |
| CP2b | v1.1 + `cp2b.xdc` | −5.024 | −53.615 | +0.170 | 2.000 | 0 | Counter clock → clock enable. Only the filter is left. |
| CP3 attempt 1 | v2 + `cp3.xdc` | −0.147 | −0.501 | +0.046 | 1.116 | 0 | Pipelined, but the multipliers landed in LUTs |
| **CP3 final** | v2 (DSP multipliers) + `cp3.xdc` | **+0.281** | **0** | **+0.049** | **+1.116** | 0 | **Timing closed on the ZedBoard, with ILA and bitstream** |
| CP4 at 5 ns, `-1` | unpipelined filter alone (OOC) | −4.985 | −54.996 | +0.184 | 2.000 | 0 | Logic alone 5.985 ns > 5 ns period |
| CP4 at 5 ns, `-3` | same, fastest speed grade | −2.353 | −23.553 | +0.194 | 2.000 | 0 | A faster chip still fails at 200 MHz |

CP4 sweep: `-3` closes the unpipelined filter at 7.5 ns (133 MHz), `-1` only at 10.5 ns (95 MHz). At P\* = 8.5 ns, `-3` passes (+0.679) and `-1` fails (−1.449). A faster part helps between 7.5 and 10 ns, but at 5 ns only pipelining works. Table: [docs/REPORT.md](docs/REPORT.md#cp4-speed-grade-side-experiment).

Hold trap (CP2a): `set_multicycle_path -setup 4` without `-hold 3` gives worst hold slack **−14.803 ns**.

Every number comes from `cp*/*/metrics.csv` or the `.rpt` files beside it.

## Where to start

| You want to… | Open |
|---|---|
| Understand the design in 5 minutes | [docs/STA_Dashboard.html](docs/STA_Dashboard.html) (interactive) or the [design explainer](../docs/Design_Explainer.html) |
| Read the full technical report | [docs/REPORT.md](docs/REPORT.md) |
| Redo every checkpoint yourself in the Vivado GUI | [docs/VIVADO_GUI_GUIDE.md](docs/VIVADO_GUI_GUIDE.md) |
| See who presents and builds what | [docs/team/00_TEAM_RULES.md](docs/team/00_TEAM_RULES.md) and the four member plans next to it |
| Take the presentation screenshots | [docs/screenshots/README.md](docs/screenshots/README.md) |

## Folder structure

```
Design_1/
├── rtl/
│   ├── common/     sig_gen.v, level_meter.v, bar_func.vh   (used by every version)
│   ├── v1/         top, clk_rst (raw reset), fir8 (one-cycle), led_bar (counter clock)
│   ├── v1_1/       led_bar with clock enable (CP2b)
│   └── v2/         top, clk_rst (reset bridge), fir8 (pipelined, DSP), led_bar, in_sync
├── xdc/            board.xdc (pins + board clock, every run) and ONE file per checkpoint: cp1.xdc, cp2a.xdc, cp2b.xdc, cp3.xdc
├── scripts/        cfg.tcl (every run), flow.tcl, reports.tcl, ila.tcl, hold_trap.tcl, cp3_design_paths.tcl, cp4_sweep.sh, vm.sh (Mac → VM)
├── sim/            Vivado xsim check (run_sim.sh), CI testbenches (ci/), Xilinx primitive stand-ins (models/)
├── ci/run_ci.sh    iverilog + vvp + yosys checks (also run by GitHub Actions)
├── cp1/ cp2/ cp3/ cp4/   one folder per run: metrics.csv + reports/*.rpt
├── logs/           Vivado batch logs of every run
├── gui/            (not in git) your own Vivado GUI projects, see docs/VIVADO_GUI_GUIDE.md
└── docs/           REPORT.md, VIVADO_GUI_GUIDE.md, STA_Dashboard.html, team/, screenshots/
```

Each run folder holds `metrics.csv` (one line: WNS, TNS, WHS, THS, WPWS, unconstrained, critical path logic/net split) and `reports/`, which contains: timing summary, `check_timing`, clock interaction, CDC, exceptions, methodology, pulse width, top-10 setup and hold paths, recovery/removal, utilisation, and one path report per block. Vivado checkpoints (`.dcp`) and the bitstream are not in git; regenerate them, or download `top.bit` and `top.ltx` from the release.

## How to reproduce

Vivado runs on the lab VM (`edavm`, CentOS 7, Vivado 2019.1) over plain SSH. Run these from `Design_1/` on the Mac.

1. Copy the sources to the VM:

   ```bash
   ./scripts/vm.sh push
   ```

2. Run one checkpoint (it starts detached on the VM):

   ```bash
   ./scripts/vm.sh run cp1 Default
   ```

   The other runs are `cp1 Explore`, `cp1 ExplorePostRoutePhysOpt`, `cp2a`, `cp2b`, `cp3`, and `cp4 <grade> <period>` (for example `cp4 3 6.5`). Run at most two at once.

3. See which runs have finished:

   ```bash
   ./scripts/vm.sh status
   ```

4. Copy the reports back:

   ```bash
   ./scripts/vm.sh pull
   ```

5. For CP3, also copy the bitstream and ILA probes:

   ```bash
   ./scripts/vm.sh pullbit
   ```

To do the same by hand in the Vivado GUI, follow [docs/VIVADO_GUI_GUIDE.md](docs/VIVADO_GUI_GUIDE.md).

On any machine with Vivado 2019.1, a run is:

```bash
vivado -mode batch -source scripts/cfg.tcl -tclargs cp3
```

## Continuous integration

GitHub Actions (`.github/workflows/ci.yml`) runs only **iverilog + vvp + yosys** on every push and pull request:

- **Filter checks:** v1 and pipelined v2 `fir8` are each compared against a golden model, in all three filter modes (latency 2 and 5).
- **Top-level smoke tests:** v1, v1.1 and v2 each go through reset and must show a running, valid LED bar.
- **Synthesis check:** Yosys synthesises all three RTL versions (`hierarchy -check`, `check -assert`).

CI catches broken RTL and broken maths, not timing. Timing needs Vivado and the real part. Run the same checks locally:

```bash
bash ci/run_ci.sh
```

## Board demo

1. Set the boot jumpers to JTAG, connect the PROG micro-USB, and open the Vivado Hardware Manager.
2. Program `cp3/final/top.bit` with `top.ltx`.
3. Use the controls:

| Control | Effect |
|---|---|
| SW1:0 | 00 bypass, 01 smooth, 10 sharp |
| SW4:2 | Noise level |
| BTND | Reset |
| LD7:0 | Level bar |
| ILA | `sample` (noisy input) and `y` (filtered output); set them to analog view |
