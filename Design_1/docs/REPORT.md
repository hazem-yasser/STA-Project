# ZedBoard Signal Filter: Static Timing Analysis Report

**Device** `xc7z020clg484-1` (ZedBoard, Zynq-7020, speed grade -1) · **Tool** Vivado 2019.1 (lin64), non-project batch flow on VM 1 (`edavm`) · **Main clock** 200 MHz (5.000 ns) from an MMCM

Interactive version: [`STA_Dashboard.html`](STA_Dashboard.html) (open from disk). Design walk-through: [`../../docs/Design_Explainer.html`](../../docs/Design_Explainer.html).

> Every number here is copied from a Vivado report under `Design_1/cp*/`, and each section links the report it came from. All CP1 to CP4 values are now filled from finished runs. Only the screenshots (marked `TODO screenshot`) remain to be taken; see [`screenshots/README.md`](screenshots/README.md). The [source list](#fill-in-list-for-cp3-and-cp4) at the end says which file each late number comes from.

---

## Contents

1. [Summary](#1-summary)
2. [Results table, all runs](#2-results-table-all-runs)
3. [Design overview](#3-design-overview)
4. [The six STA problems](#4-the-six-sta-problems)
   - [P1 Counter-made LED clock](#p1-counter-made-led-clock-no_clock)
   - [P2 FIR too long for 5 ns](#p2-fir-too-long-for-5-ns-setup)
   - [P3 Level-meter multicycle path](#p3-level-meter-multicycle-path-and-the-hold-trap)
   - [P4 Raw asynchronous reset](#p4-raw-asynchronous-reset-recoveryremoval)
   - [P5 Unsynchronised switches](#p5-unsynchronised-switches-cdc--metastability)
   - [P6 Unconstrained I/O](#p6-unconstrained-io)
5. [Checkpoints](#5-checkpoints)
6. [Implementation strategy sweep (CP1)](#6-implementation-strategy-sweep-cp1)
7. [Hold-trap demonstration](#7-hold-trap-demonstration)
8. [Honest findings and limitations](#8-honest-findings-and-limitations)
9. [How to reproduce](#9-how-to-reproduce)
10. [Q&A for the instructor](#10-qa-for-the-instructor)
11. [Fill-in list for CP3 and CP4](#fill-in-list-for-cp3-and-cp4)

---

## 1. Summary

We built a small 200 MHz signal-processing design for the ZedBoard with six classic timing problems in it on purpose. We then removed them one checkpoint at a time and measured every step with the same Vivado report set.

| Step | What we changed | Result (measured) |
|---|---|---|
| **CP1** baseline | RTL v1, only the 100 MHz board clock constrained | WNS **-4.896 ns**, TNS **-146.524 ns**, 45 failing endpoints, 8 `no_clock` pins, 16 unconstrained endpoints, 6 inputs and 8 outputs with no I/O delay |
| CP1 strategies | Default vs Explore vs ExplorePostRoutePhysOpt | Best WNS -4.568 ns: the strategies win back only **0.328 ns** of a ~4.9 ns deficit |
| **CP2a** constraints only | generated clock, virtual I/O clock, LED false path, multicycle path | TNS **-53.342 ns**, 13 failing endpoints (FIR only), `no_clock` 0, unconstrained 0 |
| **CP2b** RTL v1.1 | counter clock replaced by a clock enable | WNS -5.024 ns, TNS -53.615 ns, 13 endpoints (FIR only); the extra clock domain is gone |
| **CP3 attempt 1** RTL v2 + `cp3.xdc` | pipelined FIR (multipliers left in LUTs), reset bridge, 2-FF switch synchronisers, ILA | WNS **-0.147 ns**, TNS -0.501 ns, 5 failing endpoints (all in the first FIR stage), WHS +0.046 ns, WPWS +1.116 ns, recovery +0.271 ns |
| **CP3 final** | as attempt 1 plus `(* use_dsp = "yes" *)` on the FIR: multiplies in DSP48 blocks | WNS **+0.281 ns**, TNS 0, WHS **+0.049 ns**, WPWS **+1.116 ns**: **timing closed on the ZedBoard**, bitstream and ILA probes written |
| **CP4** side experiment | unpipelined FIR alone, -1 vs -3 speed grade, clock sweep | At 5 ns **both fail** (-1: -4.985 ns, -3: -2.353 ns). `-3` closes at 7.5 ns, `-1` only at 10.5 ns. At P\* = 8.5 ns, -3 passes and -1 fails |

**Three take-aways**

1. **Constraints come first.** With only the board clock, Vivado reported a big failure but also *hid* problems. The LED registers were not timed at all (slack `inf`), and the reset and switch inputs had no timing. Writing the right constraints (CP2a) removed 32 of the 45 failing endpoints without touching the RTL. Those 32 endpoints were a real 4-cycle path that Vivado had been checking as a 1-cycle path.
2. **Some failures come from the architecture, not the tools.** The FIR critical path has **5.186 ns of pure cell (logic) delay** in a **5.000 ns** clock period (CP1 Default). No placement or routing can fix that, and the three implementation strategies only moved WNS by 0.328 ns. Pipelining (RTL v2) is the fix. Simulation shows the pipelined FIR gives exactly the same output 3 cycles later (2941 cycles compared, 0 mismatches).
3. **STA has blind spots.** `report_cdc` said "All paths are Safely Timed" in every run, yet in RTL v1 the switch inputs go straight into the logic. STA cannot prove that a crossing from the outside world is metastability-safe; only the synchroniser in the RTL makes it safe. We also found that the order in which XDC files are read changed what `set_clock_groups` covered.

---

## 2. Results table, all runs

Source: each run's `metrics.csv` (written by [`scripts/reports.tcl`](../scripts/reports.tcl)), cross-checked against `reports/timing_summary.rpt` and `reports/check_timing.rpt`.

| Run | RTL | XDC | Strategy | WNS (ns) | TNS (ns) | Setup fail EP | WHS (ns) | THS (ns) | WPWS (ns) | no_clock | unconstr. | Crit. path (ns) | logic / net (ns) | Levels |
|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|
| [cp1/default](../cp1/default/reports/timing_summary.rpt) | v1 | v1 | Default | **-4.896** | -146.524 | 45 | 0.164 | 0.000 | 2.000 | 8 | 16 | 9.912 | 5.186 / 4.726 | 14 |
| [cp1/explore](../cp1/explore/reports/timing_summary.rpt) | v1 | v1 | Explore | -4.737 | -145.105 | 45 | 0.164 | 0.000 | 2.000 | 8 | 16 | 9.673 | 5.762 / 3.911 | 15 |
| [cp1/explorepostroutephysopt](../cp1/explorepostroutephysopt/reports/timing_summary.rpt) | v1 | v1 | ExplorePostRoutePhysOpt | -4.568 | -143.109 | 45 | 0.008 | 0.000 | 2.000 | 8 | 16 | 9.546 | 5.274 / 4.272 | 13 |
| [cp2/cp2a](../cp2/cp2a/reports/timing_summary.rpt) | v1 | v2 + gen_clk_led + mcp | Default | -4.924 | -53.342 | 13 | 0.093 | 0.000 | 2.000 | 0 | 0 | 9.699 | 4.736 / 4.963 | 12 |
| [cp2/cp2b](../cp2/cp2b/reports/timing_summary.rpt) | v1.1 | v2 + mcp | Default | -5.024 | -53.615 | 13 | 0.170 | 0.000 | 2.000 | 0 | 0 | 9.928 | 5.508 / 4.420 | 12 |
| [cp3/attempt1_lut_mult](../cp3/attempt1_lut_mult/reports/timing_summary.rpt) | v2 (LUT multipliers) | v3 + mcp | Default | -0.147 | -0.501 | 5 | 0.046 | 0.000 | 1.116 | 0 | 0 | 5.124 | 2.866 / 2.257 | 8 |
| [cp3/final](../cp3/final/reports/timing_summary.rpt) | v2 (DSP multipliers) | v3 + mcp | Default | **+0.281** | 0.000 | 0 | 0.049 | 0.000 | 1.116 | 0 | 0 | 4.658 (ILA debug hub) | 1.076 / 3.582 | 5 |

CP3 attempt 1 is a near miss. Pipelining shrank the worst FIR path from 9.9 ns to 5.124 ns, but the 8x8 multiplies were still built from LUTs, so `tap -> p_reg` (one multiply) is 0.147 ns too long. The `cp3/final` row is the re-run after that was fixed.

In CP1, CP2a and CP2b every critical path ends at `u_fir/y_out_reg[11]/D` or `[12]/D` and starts at a FIR tap or coefficient register on the same 200 MHz clock. Hold is met in every run (THS 0.000, 0 hold-failing endpoints), and so is pulse width (WPWS 2.000 ns).

CP4 times the out-of-context `fir8` only, so it can't be compared with the rows above. It has its own table in [CP4](#cp4-speed-grade-side-experiment).

![TODO: CP1 Default timing summary window](screenshots/cp1_timing_summary.png)

> TODO screenshot: on the VM run `vivado &`, then in the Tcl console `open_checkpoint cp1/default/post_route.dcp`, then **Reports > Timing > Report Timing Summary** (defaults, OK). Capture the "Design Timing Summary" tab with WNS -4.896 / TNS -146.524 / 45 failing endpoints in red.

---

## 3. Design overview

"ZedBoard Signal Filter": the board generates a noisy test wave, filters it, measures how loud it is and shows the level on the eight LEDs.

```
 Y9 100 MHz --> MMCM --> clk_200 (5 ns) ---------------- to every block
 BTND --------> reset ---------------------------------- to every block
 SW4:2 noise -> sig_gen -> fir8 -> level_meter -> led_bar -> LD7..LD0
 SW1:0 mode  -------------^  (8 taps)  (x^2 average,  (8-LED bar)
                                        every 4th cycle)
```

| Block | File(s) | Function | Problem it carries |
|---|---|---|---|
| `clk_rst` | [`rtl/v1/clk_rst.v`](../rtl/v1/clk_rst.v), [`rtl/v2/clk_rst.v`](../rtl/v2/clk_rst.v) | MMCME2_BASE: 100 MHz x 10 = 1000 MHz VCO, / 5 = 200 MHz, BUFG; reset | **P4** raw reset (v1) / reset bridge (v2) |
| `sig_gen` | [`rtl/common/sig_gen.v`](../rtl/common/sig_gen.v) | triangle wave + LFSR noise, a new 8-bit sample every cycle, noise level from SW4:2 | **P5** (switch input) |
| `fir8` | [`rtl/v1/fir8.v`](../rtl/v1/fir8.v), [`rtl/v2/fir8.v`](../rtl/v2/fir8.v) | 8-tap FIR, modes bypass / smooth (low-pass) / sharp (high-pass) from SW1:0 | **P2** setup (v1), **P5** (switch input) |
| `level_meter` | [`rtl/common/level_meter.v`](../rtl/common/level_meter.v) | `acc <= acc - acc/16 + x^2`, updates only when `ce4` = 1 (every 4th cycle) | **P3** multicycle path |
| `led_bar` | [`rtl/v1/led_bar.v`](../rtl/v1/led_bar.v), [`rtl/v1_1/led_bar.v`](../rtl/v1_1/led_bar.v) | bar display of the level on LD7..LD0 | **P1** counter clock (v1), **P6** outputs |
| `in_sync` (v2 only) | [`rtl/v2/in_sync.v`](../rtl/v2/in_sync.v) | 2-flip-flop synchroniser per switch, `ASYNC_REG` | fix for **P5** |
| ILA (v2 only) | [`scripts/ila.tcl`](../scripts/ila.tcl) | 4096-sample ILA on `sample[7:0]` and `y[12:0]` at 200 MHz | debugging on the board |

RTL versions:
- **v1** contains all six problems.
- **v1.1** is v1 with only the clock-enable `led_bar` changed.
- **v2** has every RTL fix.

XDC versions:
Every run reads [`board.xdc`](../xdc/board.xdc) (pins + 100 MHz board clock) **before** synthesis, then **one stage file** after synthesis:

- **CP1:** [`cp1.xdc`](../xdc/cp1.xdc), intentionally empty (board clock only). This is "XDC v1".
- **CP2a:** [`cp2a.xdc`](../xdc/cp2a.xdc): clock name, virtual clock + input delays, async clock groups, LED false path, the counter-made LED clock, the multicycle path. "XDC v2".
- **CP2b:** [`cp2b.xdc`](../xdc/cp2b.xdc): the same without the LED clock.
- **CP3:** [`cp3.xdc`](../xdc/cp3.xdc): CP2b's contents plus the reset-bridge false paths and IOB TRUE on the LEDs. "XDC v3".

> The constraints were first written as six small files (`pins`, `clk_base`, `timing_v2`, `gen_clk_led`, `mcp`, `timing_v3`) and merged into one file per stage afterwards. The merged files hold the same commands in the same order (checked line by line), so the committed results stay valid without a re-run. Older report files may still name the old files.

The design is tiny (from [`cp1/default/reports/utilization.rpt`](../cp1/default/reports/utilization.rpt)): 531 LUTs (1.00 %), 200 registers (0.19 %) and 1 DSP48E1, used for the meter's `x^2`. Vivado built the FIR multipliers from LUTs and CARRY4 chains, which is why the FIR path has 12 to 15 logic levels.

![TODO: block diagram of the design](screenshots/design_block_diagram.png)

> TODO screenshot: open [`../../docs/Design_Explainer.html`](../../docs/Design_Explainer.html) in a browser, scroll to "The whole design fits on one drawing" and capture the block diagram with the yellow markers 1-6. The clickable diagram in `STA_Dashboard.html` works too.

---

## 4. The six STA problems

### P1 Counter-made LED clock (`no_clock`)

**Where.** In [`rtl/v1/led_bar.v`](../rtl/v1/led_bar.v), bit 1 of a 2-bit counter is used as the clock of the LED register:

```verilog
wire clk_led = div_reg[1];   // BAD: logic-generated clock
always @(posedge clk_led or posedge rst) ...
```

**Why it is a problem.** Vivado only knows about clocks that are declared or that come out of clock primitives. A clock made by a flip-flop is neither, so the 8 LED registers are not timed at all. Even once it is declared, this clock runs on fabric routing, not on a global clock buffer, so it arrives late and with skew compared with `clk_200`.

**Evidence, CP1** ([`cp1/default/reports/check_timing.rpt`](../cp1/default/reports/check_timing.rpt)):

```
1. checking no_clock
 There are 8 register/latch pins with no clock driven by root clock pin: u_led/div_reg_reg[1]/Q (HIGH)
u_led/led_reg[0]/C
...
4. checking unconstrained_internal_endpoints
 There are 16 pins that are not constrained for maximum delay. (HIGH)
```

The 16 unconstrained pins are the D and CLR pins of the same 8 LED registers. The path into them is reported with infinite slack and no path group ([`cp1/default/reports/path_led_setup.rpt`](../cp1/default/reports/path_led_setup.rpt)):

```
Slack:                    inf
  Source:                 u_meter/acc_reg_reg[23]/C
  Destination:            u_led/led_reg[3]/D
  Path Group:             (none)
```

`report_methodology` flags it as a Critical Warning ([`cp1/default/reports/methodology.rpt`](../cp1/default/reports/methodology.rpt)): `TIMING-17 | Critical Warning | Non-clocked sequential cell | 8`.

**Step 1, a constraint (CP2a)**, at the end of [`xdc/cp2a.xdc`](../xdc/cp2a.xdc):

```tcl
create_generated_clock -name clk_led -divide_by 4 \
    -source [get_pins u_led/div_reg_reg[1]/C] \
    [get_pins u_led/div_reg_reg[1]/Q]
```

Now the path is timed, and the cost of a fabric clock becomes visible ([`cp2/cp2a/reports/path_led_setup.rpt`](../cp2/cp2a/reports/path_led_setup.rpt), [`path_led_hold.rpt`](../cp2/cp2a/reports/path_led_hold.rpt)):

```
Slack (MET) :             0.684ns  (required time - arrival time)
  Destination:            u_led/led_reg[0]/D  (... clocked by clk_led {rise@0.000ns fall@10.000ns period=20.000ns})
  Requirement:            5.000ns  (clk_led rise@20.000ns - clk_200 rise@15.000ns)
  Clock Path Skew:        0.982ns (DCD - SCD + CPR)
--- hold ---
Slack (MET) :             0.157ns  (arrival time - required time)
  Clock Path Skew:        0.907ns (DCD - SCD - CPR)
```

That is almost 1 ns of clock skew between two clocks that come from the same MMCM output. Hold passes by only 0.157 ns, so a different placement could break it.

**Step 2, the RTL fix (CP2b, RTL v1.1)** in [`rtl/v1_1/led_bar.v`](../rtl/v1_1/led_bar.v). The counter now makes a one-cycle `tick` that is used as a clock enable, and every register stays on `clk_200`:

```verilog
tick <= (div_reg == 2'd3);           // 1 cycle in 4
...
always @(posedge clk or posedge rst)
    if (rst) led <= 8'd0; else if (tick) led <= bar(acc);
```

| | CP1 | CP2a (constraint) | CP2b (RTL fix) |
|---|---|---|---|
| no_clock pins | 8 | 0 | 0 |
| clocks in the design | clk_100, clk_200_unbuf, clkfb | + clk_led (20 ns), v_clk | clk_100, clk_200, clkfb, v_clk |
| LED path setup / hold slack | untimed (`inf`) | +0.684 / +0.157 ns, skew 0.982 / 0.907 ns | +0.844 / +0.202 ns, skew -0.058 / 0.017 ns |

The CP2b numbers come from [`cp2/cp2b/reports/path_led_setup.rpt`](../cp2/cp2b/reports/path_led_setup.rpt) and [`path_led_hold.rpt`](../cp2/cp2b/reports/path_led_hold.rpt). The setup skew drops from 0.982 ns to -0.058 ns because the register is back on the global clock tree.

![TODO: CP1 check_timing no_clock](screenshots/cp1_check_timing_noclock.png)

> TODO screenshot: with `cp1/default/post_route.dcp` open, go to **Reports > Timing > Check Timing** (or the "Check Timing" section of Report Timing Summary), expand `no_clock` and capture the 8 `u_led/led_reg[*]/C` pins.

---

### P2 FIR too long for 5 ns (setup)

**Where.** In [`rtl/v1/fir8.v`](../rtl/v1/fir8.v), the tap registers, 8 multiplies and a 3-level adder tree all sit between two registers:

```verilog
wire signed [15:0] p0 = tap[0]*coef[0], ... p7 = tap[7]*coef[7];
wire signed [16:0] s01 = p0 + p1, ...;   wire signed [17:0] s03 = s01 + s23, ...;
wire signed [18:0] sum = s03 + s47;      // y_out <= sum[18:6] next clock
```

**Evidence, CP1 Default** ([`cp1/default/reports/path_fir_setup.rpt`](../cp1/default/reports/path_fir_setup.rpt)):

```
Slack (VIOLATED) :        -4.896ns  (required time - arrival time)
  Source:                 u_fir/tap_reg[6][1]/C
  Destination:            u_fir/y_out_reg[12]/D
  Requirement:            5.000ns  (clk_200_unbuf rise@5.000ns - clk_200_unbuf rise@0.000ns)
  Data Path Delay:        9.912ns  (logic 5.186ns (52.321%)  route 4.726ns (47.679%))
  Logic Levels:           14  (CARRY4=9 LUT2=3 LUT3=1 LUT5=1)
```

The path needs 9.912 ns in a 5 ns period. **The logic delay alone (5.186 ns) is longer than the clock period**, so the path would fail even with zero-length wires.

All 13 bits of `y_out` fail. They are 13 of the 45 failing endpoints in CP1; the other 32 belong to P3. After CP2a the FIR is the *only* failing block: 13 endpoints, TNS -53.342 ns ([`cp2/cp2a/reports/timing_summary.rpt`](../cp2/cp2a/reports/timing_summary.rpt)).

**What did not fix it:**

| Attempt | WNS (ns) | Logic (ns) | Net (ns) |
|---|---:|---:|---:|
| CP1 Default | -4.896 | 5.186 | 4.726 |
| CP1 Explore | -4.737 | 5.762 | 3.911 |
| CP1 ExplorePostRoutePhysOpt | -4.568 | 5.274 | 4.272 |
| CP2a (constraints) | -4.924 | 4.736 | 4.963 |
| CP2b (RTL v1.1) | -5.024 | 5.508 | 4.420 |

Whatever we change outside the FIR, WNS stays between -4.568 and -5.024 ns. The spread between runs is placement noise.

**Fix, RTL v2** in [`rtl/v2/fir8.v`](../rtl/v2/fir8.v): three pipeline stages (products, pairs, pairs of pairs), then the final add. The datapath registers have no reset, so Vivado can pack them into the DSP48 internal registers. In CP1, methodology check `DPIR-1` warned 48 times that registers with an asynchronous reset prevent this packing.

```verilog
for (k = 0; k < 8; k = k + 1) p_reg[k]  <= tap[k] * coef[k];
for (k = 0; k < 4; k = k + 1) s1_reg[k] <= p_reg[2*k] + p_reg[2*k+1];
for (k = 0; k < 2; k = k + 1) s2_reg[k] <= s1_reg[2*k] + s1_reg[2*k+1];
```

**Proof that it still computes the same thing** ([`sim/sim_result.txt`](../sim/sim_result.txt), from [`sim/run_sim.sh`](../sim/run_sim.sh) and [`sim/tb_fir.v`](../sim/tb_fir.v)): the v2 output equals the v1 output delayed by exactly 3 cycles in bypass, smooth and sharp modes.

```
compared 2941 cycles, mismatches 0 (mode-switch windows skipped)
PASS
```

**After, CP3 attempt 1** ([`cp3/attempt1_lut_mult/reports/timing_setup_top10.rpt`](../cp3/attempt1_lut_mult/reports/timing_setup_top10.rpt)). Pipelining did what it should: the longest FIR path dropped from 9.912 ns to 5.124 ns, and the deficit from -4.896 to -0.147 ns. The output stage `y_out` no longer fails. What is left is one stage, a single 8x8 multiply:

```
Slack (VIOLATED) :        -0.147ns  (required time - arrival time)
  Destination:            u_fir/p_reg_reg[1][15]/D
  Data Path Delay:        5.124ns  (logic 2.866ns (55.938%)  route 2.257ns (44.062%))
  Logic Levels:           8  (CARRY4=5 LUT3=2 LUT4=1)
```

The 5 failing endpoints are `p_reg_reg[1][11..15]`. [`methodology.rpt`](../cp3/attempt1_lut_mult/reports/methodology.rpt) explains why: `SYNTH-9` x13, *"Detected multiplier ... of size 8x8, it is implemented as LUTs due to its small size. To force the multiplier onto a DSP block, use the USE_DSP48 attribute."* The 9 DSPs used ([`utilization.rpt`](../cp3/attempt1_lut_mult/reports/utilization.rpt)) hold the adders and the meter, not the 8 multiplies. WPWS dropped to +1.116 ns because a DSP48E1 has a 3.884 ns minimum clock period ([`pulse_width.rpt`](../cp3/attempt1_lut_mult/reports/pulse_width.rpt)).

**After, CP3 final.** FIR worst setup slack **+0.631 ns**, on `u_fir/s1_reg_reg[3]` → `u_fir/s2_reg_reg[1]` (a DSP48 input). Its data path is 2.280 ns: logic 0.434 / net 1.846 ns, 0 LUT levels (from [`path_fir_setup.rpt`](../cp3/final/reports/path_fir_setup.rpt) and [`design_paths.csv`](../cp3/final/design_paths.csv)). 12 DSPs ([`utilization.rpt`](../cp3/final/reports/utilization.rpt); CP1 used 1, CP3 attempt 1 used 9). The 5.1 ns, 8-level LUT multiply from attempt 1 is gone.

![TODO: CP1 FIR critical path schematic](screenshots/cp1_fir_critpath_schematic.png)

> TODO screenshot: in `cp1/default/post_route.dcp`, open Report Timing Summary > **Intra-Clock Paths > clk_200_unbuf > Setup**, select Path 1 (`tap_reg[6][1]` -> `y_out_reg[12]`) and press **F4** (Schematic). Capture the chain of LUTs and CARRY4s.

![TODO: CP1 FIR critical path in the device view](screenshots/cp1_fir_critpath_device.png)

> TODO screenshot: with the same path selected, open **Window > Device** and zoom to the highlighted route (around SLICE_X105Y74). It shows that the path is local, so the delay comes from logic, not distance.

![TODO: CP3 FIR path after pipelining](screenshots/cp3_fir_path_pipelined.png)

> TODO screenshot: `open_checkpoint cp3/final/post_route.dcp`, then **Tools > Timing > Report Timing** with "To" = `[get_cells u_fir/y_out_reg*]`. Capture the header of the worst path (slack, logic levels).

---

### P3 Level-meter multicycle path (and the hold trap)

**Where.** In [`rtl/common/level_meter.v`](../rtl/common/level_meter.v), `x_reg` and `acc_reg` load only when `ce4` = 1, once every 4 clock cycles. So the squaring and accumulation really have 4 x 5 = 20 ns. Without an exception, Vivado checks them against 5 ns.

**Evidence, CP1** ([`cp1/default/reports/path_meter_setup.rpt`](../cp1/default/reports/path_meter_setup.rpt)):

```
Slack (VIOLATED) :        -3.521ns  (required time - arrival time)
  Source:                 u_meter/x_reg_reg[12]/C
  Destination:            u_meter/acc_reg_reg[29]/D
  Requirement:            5.000ns  (clk_200_unbuf rise@5.000ns - clk_200_unbuf rise@0.000ns)
  Data Path Delay:        8.507ns  (logic 5.795ns (68.124%)  route 2.712ns (31.876%))
  Logic Levels:           9  (CARRY4=7 DSP48E1=1 LUT3=1)
```

This is a **false failure**. All 32 bits of `acc_reg` fail (32 of the 45 failing endpoints), but in hardware the result is only sampled 4 cycles later.

**Fix, a constraint**, the multicycle section of [`cp2a.xdc`](../xdc/cp2a.xdc), [`cp2b.xdc`](../xdc/cp2b.xdc) and [`cp3.xdc`](../xdc/cp3.xdc):

```tcl
set mcp_from [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}]
set mcp_to   [get_pins  {u_meter/acc_reg_reg[*]/D}]
set_multicycle_path -setup 4 -from $mcp_from -to $mcp_to
set_multicycle_path -hold  3 -from $mcp_from -to $mcp_to
```

The exception targets the D pins only (`-to`), so the `ce4 -> CE` enable path stays a normal 1-cycle path. [`cp2/cp2a/reports/exceptions.rpt`](../cp2/cp2a/reports/exceptions.rpt) lists both exceptions as applied (`cycles=4` for setup, `cycles=3` for hold).

**After (CP2a)** ([`cp2/cp2a/reports/path_meter_setup.rpt`](../cp2/cp2a/reports/path_meter_setup.rpt)): the worst path into `acc_reg` is now the 1-cycle enable path, and it passes. The `x_reg -> acc_reg/D` paths no longer appear among the worst paths.

```
Slack (MET) :             2.826ns  (required time - arrival time)
  Source:                 u_meter/ce4_reg/C
  Destination:            u_meter/acc_reg_reg[0]/CE
```

| | CP1 | CP2a |
|---|---|---|
| Worst slack into `acc_reg` | -3.521 ns (D pin, 1-cycle check) | +2.826 ns (CE pin, 1-cycle check); the D paths get 20 ns |
| Failing endpoints, whole design | 45 | 13 |
| TNS, whole design | -146.524 ns | -53.342 ns |

The hold side of this exception is shown in [Section 7](#7-hold-trap-demonstration): forgetting `-hold 3` gives a **-14.803 ns** hold violation.

---

### P4 Raw asynchronous reset (recovery/removal)

**Where.** In [`rtl/v1/clk_rst.v`](../rtl/v1/clk_rst.v), `assign rst = btn_rst;` means the BTND pin drives the asynchronous clear of every flip-flop directly.

**Why it is a problem.** *Asserting* an asynchronous reset at any time is fine. *Releasing* it is not. If the release lands too close to a clock edge (inside the recovery/removal window), some flip-flops leave reset one cycle later than others, or go metastable. A push button is never aligned to `clk_200`.

**Evidence, CP1** ([`cp1/default/reports/timing_recovery_removal.rpt`](../cp1/default/reports/timing_recovery_removal.rpt), command `report_timing -group **async_default** -delay_type min_max`):

```
No timing paths found.
```

STA is silent here, not happy. `btn_rst` has no input delay ([`check_timing.rpt`](../cp1/default/reports/check_timing.rpt) lists it under `no_input_delay`), so its paths to the CLR pins are not timed. This is the dangerous case: the problem exists, but no report shows a negative number.

**CP2a** shows one recovery/removal check ([`cp2/cp2a/reports/timing_recovery_removal.rpt`](../cp2/cp2a/reports/timing_recovery_removal.rpt)). It exists only by accident, because `clk_led` was left out of the asynchronous clock group (see [finding 2](#8-honest-findings-and-limitations)):

```
Slack (MET) :             1.661ns  (arrival time - required time)
  Source:                 btn_rst  (input port clocked by v_clk ...)
  Destination:            u_led/led_reg[4]/CLR  (removal check against rising-edge clock clk_led ...)
  Path Type:              Removal (Min at Slow Process Corner)
```

In **CP2b** the reset input belongs to `v_clk`, which is declared asynchronous to `clk_200`, so the report again says `No timing paths found` ([`cp2/cp2b/reports/timing_recovery_removal.rpt`](../cp2/cp2b/reports/timing_recovery_removal.rpt)). Constraints alone cannot make a raw button reset safe.

**Fix, RTL v2** in [`rtl/v2/clk_rst.v`](../rtl/v2/clk_rst.v): a reset bridge with asynchronous assert and synchronous release. It also holds reset while the MMCM is not locked.

```verilog
wire rst_async = btn_rst | ~locked;
(* ASYNC_REG = "TRUE" *) reg [1:0] rst_sync;
always @(posedge clk_200 or posedge rst_async)
    if (rst_async) rst_sync <= 2'b11;
    else           rst_sync <= {rst_sync[0], 1'b0};
assign rst = rst_sync[1];
```

**Constraint**, the reset-bridge section of [`xdc/cp3.xdc`](../xdc/cp3.xdc): only the asynchronous input of the bridge is cut. The path from `rst_sync_reg[1]` to every CLR pin keeps full recovery/removal checks on `clk_200`.

```tcl
set_false_path -from [get_ports btn_rst] -to [get_cells {u_clk/rst_sync_reg[*]}]
set_false_path -from [get_pins u_clk/u_mmcm/LOCKED] -to [get_cells {u_clk/rst_sync_reg[*]}]
```

**After, CP3 attempt 1.** The reset is now timed on `clk_200` and passes. [`cp3/attempt1_lut_mult/reports/timing_summary.rpt`](../cp3/attempt1_lut_mult/reports/timing_summary.rpt) (`**async_default**`, clk_200 -> clk_200) gives recovery +0.271 ns and removal +0.367 ns over 195 endpoints. The worst path ([`timing_recovery_removal.rpt`](../cp3/attempt1_lut_mult/reports/timing_recovery_removal.rpt)):

```
Slack (MET) :             0.271ns  (required time - arrival time)
  Source:                 u_clk/rst_sync_reg[1]/C
  Destination:            u_gen/sample_reg[4]/CLR
  Path Type:              Recovery (Max at Slow Process Corner)
  Requirement:            5.000ns  (clk_200 rise@5.000ns - clk_200 rise@0.000ns)
  Data Path Delay:        3.922ns  (logic 0.419ns (10.682%)  route 3.503ns (89.318%))
```

The route makes up 89 % of that path: one reset net fans out to 195 clear pins. If the margin ever gets too small, replicate `rst_sync_reg[1]` or move the datapath to a synchronous reset.

**After, CP3 final.** Recovery **+0.484 ns**, removal **+0.325 ns** over 183 endpoints in clk_200 (from [`cp3/final/reports/timing_summary.rpt`](../cp3/final/reports/timing_summary.rpt), "Other Path Groups Table", `**async_default**`). The bridge's own internal path `rst_sync_reg[0] -> rst_sync_reg[1]` has +4.231 ns ([`path_rstsync_setup.rpt`](../cp3/final/reports/path_rstsync_setup.rpt)).

![TODO: CP3 recovery/removal report](screenshots/cp3_recovery_removal.png)

> TODO screenshot: in `cp3/final/post_route.dcp`, open Report Timing Summary > **Intra-Clock Paths > clk_200 > Recovery** (and **Removal**), select Path 1 and capture the header with source `u_clk/rst_sync_reg[1]` and the slack.

---

### P5 Unsynchronised switches (CDC / metastability)

**Where.** In [`rtl/v1/top.v`](../rtl/v1/top.v), `sw[1:0]` goes straight into `fir8` (mode) and `sw[4:2]` into `sig_gen` (noise level), both clocked at 200 MHz. A person flips a switch at any moment, so the first flip-flop that samples it can go metastable.

**Evidence.**

- CP1 [`check_timing.rpt`](../cp1/default/reports/check_timing.rpt): `There are 6 input ports with no input delay specified. (HIGH)`, listing `btn_rst sw[0] sw[1] sw[2] sw[3] sw[4]`. `sw[7:5]` are unused and removed by synthesis.
- CP2a/CP2b [`clock_interaction.rpt`](../cp2/cp2b/reports/clock_interaction.rpt): `v_clk -> clk_200 ... Ignored  Asynchronous Groups` (216 endpoints in CP2b).
- Every run's `cdc.rpt` ([CP1](../cp1/default/reports/cdc.rpt), [CP2a](../cp2/cp2a/reports/cdc.rpt), [CP2b](../cp2/cp2b/reports/cdc.rpt)): `All paths are Safely Timed.`

That last line does **not** prove the design is safe. `report_cdc` analyses crossings between clocked registers. An input port timed against a virtual clock (`v_clk`) has no launching register, so the switch-to-flip-flop crossing is never analysed. STA can describe the switches as asynchronous, but it cannot tell us whether the design survives metastability. See [limitation 1](#8-honest-findings-and-limitations).

**Constraint (CP2a onward)**, the clock-groups section of [`cp2a.xdc`](../xdc/cp2a.xdc) (same in `cp2b.xdc` and `cp3.xdc`): the switches belong to an outside clock with no phase relation to the MMCM.

```tcl
create_clock -name v_clk -period 10.000
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst}]
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]
```

**Fix, RTL v2**: [`rtl/v2/in_sync.v`](../rtl/v2/in_sync.v), instantiated in [`rtl/v2/top.v`](../rtl/v2/top.v) for all 8 switches. Each switch is an independent, slow, single bit, so a 2-FF synchroniser per bit is enough. `ASYNC_REG` keeps both flip-flops in one slice and tells Vivado they form a synchroniser.

```verilog
(* ASYNC_REG = "TRUE" *) reg [W-1:0] s1;
(* ASYNC_REG = "TRUE" *) reg [W-1:0] s2;
always @(posedge clk) begin s1 <= d; s2 <= s1; end
```

**After, CP3 attempt 1** ([`cp3/attempt1_lut_mult/reports/cdc.rpt`](../cp3/attempt1_lut_mult/reports/cdc.rpt)). The report now lists `CDC-3` x9 (1-bit synchronised with ASYNC_REG), `CDC-6` x7, `CDC-9` x2 and `CDC-15` x149. **All of them belong to the ILA debug hub** (`dbg_hub`, JTAG TCK <-> clk_200); the report contains no line for `u_sync` or `u_clk/rst_sync`. This confirms the limitation: even with correct synchronisers in place, `report_cdc` does not see the switch and button inputs. The synchronisers are checked by RTL review and the `ASYNC_REG` attribute, not by this report.

**After, CP3 final.** Same as attempt 1: [`cdc.rpt`](../cp3/final/reports/cdc.rpt) lists `CDC-3` x9, `CDC-6` x7, `CDC-9` x2, `CDC-15` x149, all inside the ILA debug hub, and 0 lines for `u_sync` or `rst_sync`.

![TODO: CP2a clock interaction matrix](screenshots/cp2a_clock_interaction.png)

> TODO screenshot: `open_checkpoint cp2/cp2a/post_route.dcp`, then **Reports > Timing > Report Clock Interaction**. Capture the matrix: v_clk -> clk_200 "Asynchronous Groups", clk_200 <-> clk_led "Timed", and v_clk -> clk_led "Timed" (the constraint-order finding).

---

### P6 Unconstrained I/O

**Where.** In XDC v1, all 6 used inputs and the 8 LED outputs have pin locations ([`xdc/board.xdc`](../xdc/board.xdc)) but no timing.

**Evidence, CP1** ([`cp1/default/reports/check_timing.rpt`](../cp1/default/reports/check_timing.rpt)):

```
5. checking no_input_delay
 There are 6 input ports with no input delay specified. (HIGH)
6. checking no_output_delay
 There are 8 ports with no output delay specified. (HIGH)
```

**Fix, constraints (CP2a onward).** The inputs get an input delay against `v_clk` (snippet under P5). The LEDs are read by a human eye, not by another chip, so they have no real timing requirement:

```tcl
set_false_path -to [get_ports {led[*]}]
```

`cp3.xdc` also places the LED register inside the I/O block, so the pin path is short and the same on every build: `set_property IOB TRUE [get_cells {u_led/led_reg[*]}]`.

**After (CP2a)** ([`cp2/cp2a/reports/check_timing.rpt`](../cp2/cp2a/reports/check_timing.rpt)):

```
 There are 0 input ports with no input delay specified.
 There are 0 ports with no output delay specified.
 There are 8 ports with no output delay but user has a false path constraint (MEDIUM)
```

The remaining MEDIUM line is intended: it confirms that the LED false path is the reason those ports have no output delay. The input delay values (0.5 / 2.0 ns) are teaching values, not board measurements. Because of `set_clock_groups -asynchronous`, they create no timed path to `clk_200` anyway.

---

## 5. Checkpoints

Every run uses the same flow ([`scripts/flow.tcl`](../scripts/flow.tcl)) and the same report set ([`scripts/reports.tcl`](../scripts/reports.tcl)). [`scripts/cfg.tcl`](../scripts/cfg.tcl) selects the run. From the Mac: `./scripts/vm.sh push`, then `./scripts/vm.sh run <args>`, then `./scripts/vm.sh pull`.

### CP1 Baseline (RTL v1, board.xdc only, three strategies)

- **Changed:** nothing is fixed. The only timing constraint is `create_clock -name clk_100 -period 10.000 [get_ports clk_100]`; Vivado derives `clk_200_unbuf` through the MMCM.
- **Commands:** `./scripts/vm.sh run cp1 Default`, `./scripts/vm.sh run cp1 Explore`, `./scripts/vm.sh run cp1 ExplorePostRoutePhysOpt`
- **Results (Default):** WNS -4.896 ns, TNS -146.524 ns, 45 of 216 endpoints failing, WHS +0.164 ns, WPWS 2.000 ns. 8 `no_clock` pins, 16 unconstrained endpoints, 6 inputs and 8 outputs without an I/O delay.
- **Methodology** ([`methodology.rpt`](../cp1/default/reports/methodology.rpt)):
  - `TIMING-17` x8, Critical Warning: non-clocked LED registers
  - `DPIR-1` x48: registers with an async reset on DSP inputs
  - `SYNTH-13` x1: combinational multiplier `u_meter/pwr`
  - `TIMING-16` x45: large setup violation
- **Takeaway:** the summary looks like "one big setup problem", but `check_timing` shows that part of the design is not being checked at all. Fix the constraints before trusting WNS.

### CP2a Constraints only (RTL v1, cp2a.xdc)

- **Changed:**
  - `clk_200` is now a named generated clock
  - `clk_led` is a generated clock on the counter output
  - `v_clk` with input delays, and asynchronous clock groups
  - false path on the LEDs
  - multicycle `-setup 4 -hold 3` on the meter
  - extra report script: [`scripts/hold_trap.tcl`](../scripts/hold_trap.tcl)
- **Command:** `./scripts/vm.sh run cp2a`
- **Results:**
  - WNS -4.924 ns, TNS -53.342 ns, **13** failing endpoints (all `u_fir/y_out_reg`), WHS +0.093 ns
  - `no_clock` 0, unconstrained 0
  - `clk_200 -> clk_led`: setup +0.684 ns, hold +0.157 ns, with 0.982 / 0.907 ns clock skew
  - Methodology is down to `DPIR-1` x48 and `TIMING-16` x13 ([`methodology.rpt`](../cp2/cp2a/reports/methodology.rpt))
- **Takeaway:** correct constraints removed 32 false failures and exposed the real cost of the counter clock. What remains (the FIR) is a real problem that constraints cannot solve.

### CP2b Clock enable instead of counter clock (RTL v1.1, cp2b.xdc)

- **Changed:** [`rtl/v1_1/led_bar.v`](../rtl/v1_1/led_bar.v) uses a clock enable; the LED-clock section is not in `cp2b.xdc`.
- **Command:** `./scripts/vm.sh run cp2b`
- **Results:** WNS -5.024 ns, TNS -53.615 ns, 13 failing endpoints (FIR only), WHS +0.170 ns. All logic now runs on one clock domain (`clk_200`), with `v_clk` only for the I/O ([`clock_interaction.rpt`](../cp2/cp2b/reports/clock_interaction.rpt)). The LED path passes setup by +0.844 ns with clock skew -0.058 ns.
- **Takeaway:** one clock is simpler to time and has no fabric skew. The 0.1 ns WNS difference from CP2a is placement noise on the unchanged FIR.

![TODO: CP2b clock interaction, one domain](screenshots/cp2b_clock_interaction.png)

> TODO screenshot: `open_checkpoint cp2/cp2b/post_route.dcp`, then **Reports > Timing > Report Clock Interaction**. Capture the 2-row matrix (clk_200 -> clk_200 Timed, v_clk -> clk_200 Asynchronous Groups).

### CP3 Timing-clean design on the board (RTL v2, cp3.xdc, ILA, bitstream)

- **Changed:**
  - pipelined FIR (P2)
  - reset bridge, with recovery/removal still timed (P4)
  - `in_sync` on all switches (P5)
  - clock-enable LED bar (P1)
  - LED registers in the IOB (P6)
  - ILA on `sample` and `y` ([`scripts/ila.tcl`](../scripts/ila.tcl)), and a bitstream
- **Command:** `./scripts/vm.sh run cp3`, then `./scripts/vm.sh pull` and `./scripts/vm.sh pullbit`
- **Goal:** WNS >= 0, WHS >= 0, WPWS >= 0, `no_clock` 0, unconstrained 0.
- **Attempt 1 results** ([`cp3/attempt1_lut_mult`](../cp3/attempt1_lut_mult/metrics.csv)):
  - WNS **-0.147 ns**, TNS -0.501 ns, 5 failing endpoints (`u_fir/p_reg_reg[1][11..15]`)
  - WHS +0.046 ns, THS 0.000 ns, WPWS +1.116 ns
  - `no_clock` 0, unconstrained 0
  - critical path 5.124 ns (logic 2.866 / net 2.257, 8 levels), `u_fir/tap_reg[1][1]` -> `u_fir/p_reg_reg[1][15]`
  - recovery +0.271 ns, removal +0.367 ns (195 endpoints)
  - 1314 LUTs, 2077 FFs, 9 DSPs, 2.5 BRAM tiles. The ILA explains most of the growth from 529 LUTs / 190 FFs in CP2b.
  - Diagnosis: Vivado kept the 8x8 multiplies in LUTs (`SYNTH-9` x13), so one multiply alone is just over 5 ns.
- **Final results:**
  - WNS **+0.281 ns**, TNS 0.000 ns, failing endpoints 0
  - WHS **+0.049 ns**, THS 0.000 ns, WPWS **+1.116 ns**
  - `no_clock` 0, unconstrained 0
  - critical path 4.658 ns overall (logic 1.076 / net 3.582, 5 levels), inside the ILA debug hub (`dbg_hub`). The design's own worst setup path: **+0.291 ns**, `u_meter/acc_reg_reg[31]` → `u_led/led_reg[7]/D`, 3.725 ns (logic 0.704 / net 3.021, 2 levels), mostly the route to the LED registers in the I/O blocks ([`design_only_setup_top10.rpt`](../cp3/final/reports/design_only_setup_top10.rpt)). The design's worst hold: +0.122 ns, `u_sync` stage 1 → stage 2.
  - utilisation: 1229 LUTs, 2010 FFs, 12 DSPs, 2.5 BRAM tiles (ILA) ([`utilization.rpt`](../cp3/final/reports/utilization.rpt))
  - recovery +0.484 ns, removal +0.325 ns (183 endpoints)
  - methodology: `SYNTH-9` is gone; remaining `DPIR-1` x48, `LUTAR-1` x6, `PDRC-190` x10, `SYNTH-12` x3 (warnings, explained in [Member 3's plan](team/03_member3_cp3_rtl_closure.md))
- **Takeaway:** one attribute closed the last 0.147 ns. Every check is positive, and the worst path left is inside the ILA debug hub, not our design. The design is timing-clean at 200 MHz on the ZedBoard's `-1` part, with a bitstream ready for the board.

![TODO: CP3 timing summary, all green](screenshots/cp3_timing_summary.png)

> TODO screenshot: `open_checkpoint cp3/final/post_route.dcp`, then **Reports > Timing > Report Timing Summary**. Capture the Design Timing Summary with "All user specified timing constraints are met."

![TODO: ILA waveform on the ZedBoard](screenshots/cp3_ila_waveform.png)

> TODO screenshot: connect the board by USB-JTAG, then **Flow > Open Hardware Manager > Open Target > Auto Connect** and **Program Device** with `cp3/final/top.bit` and the probes file `cp3/final/top.ltx`. In `hw_ila_1`, press **Run Trigger Immediate**. Right-click `sample` and `y`, choose **Radix > Signed Decimal**, then **Waveform Style > Analog**. Set SW1:0 = 01 (smooth) and SW4:2 = 101. Capture the noisy `sample` above the smooth `y`.

![TODO: ILA waveform, sharp mode](screenshots/cp3_ila_sharp.png)

> TODO screenshot: same as above with SW1:0 = 10 (sharp, high-pass). `y` should keep only the noise around 0.

![TODO: ZedBoard photo with the LED bar lit](screenshots/board_leds.png)

> TODO screenshot: phone photo of the ZedBoard running `top.bit`, with LD7..LD0 showing a bar. Ideally two photos side by side (SW4:2 = 000 low noise vs 111 high noise) to show the bar length change. Save as PNG.

### CP4 Speed-grade side experiment

- **What:** `fir8` v1 (unpipelined) on its own, out-of-context (`synth_design -mode out_of_context`, `create_clock -name clk -period <P> [get_ports clk]`), strategy ExplorePostRoutePhysOpt. It runs on `xc7z020clg484-1` and on `xc7z020clg484-3`, over a sweep of clock periods.
- **Commands:** `./scripts/vm.sh run cp4 1 5.0` and `./scripts/vm.sh run cp4 3 5.0`, then the same for each period in the sweep. Output goes to `cp4/g<grade>_p<period>/`.
- **Question:** at which period does the faster -3 part pass where the -1 part fails, and does either pass at 5.0 ns (200 MHz)?

| Period (ns) | f (MHz) | -1 WNS (ns) | -3 WNS (ns) | -1 logic / net (ns) | -3 logic / net (ns) | Verdict |
|---:|---:|---:|---:|---|---|---|
| 5.0 | 200 | **-4.985** (TNS -54.996, 13 EP) | **-2.353** (TNS -23.553, 13 EP) | 5.985 / 3.978, 16 levels | 4.360 / 3.016, 15 levels | **both fail**: our target; only pipelining works |
| 7.0 | 143 | not run | -0.256 | | 4.076 / 3.204 | -3 fails |
| 7.5 | 133 | not run | **+0.058** | | 3.920 / 3.507 | **-3 limit** (passes) |
| 8.5 | 118 | **-1.449** | **+0.679** | 5.635 / 4.292 | 4.175 / 3.669 | **P\***: -3 passes, -1 fails |
| 9.0 | 111 | -1.271 | not run | 5.895 / 4.401 | | -1 fails |
| 9.5 | 105 | -0.524 | not run | 5.683 / 4.319 | | -1 fails |
| 10.0 | 100 | -0.167 (2 EP) | not run | 5.653 / 4.492 | | -1 still fails at 100 MHz |
| 10.5 | 95 | **+0.019** | not run | 5.877 / 4.582 | | **-1 limit** (passes) |

Sources: [`cp4/g<grade>_p<period>/metrics.csv`](../cp4/) and the `reports/` folder beside each. Every run also passes hold (WHS +0.184 to +0.305 ns) and pulse width.

- **Takeaway:** the `-3` part closes the unpipelined filter at **7.5 ns (133 MHz)**; the ZedBoard's `-1` part needs **10.5 ns (95 MHz)**, so `-3` gives about 40 % more Fmax. At **P\* = 8.5 ns**, `-3` passes (+0.679) while `-1` fails (-1.449): for any target between 7.5 and 10.0 ns, buying the faster part would have been enough. At **5.0 ns (200 MHz) both fail**, by 4.985 and 2.353 ns. Even the `-3` part's logic delay alone (4.360 ns) nearly fills the period, so pipelining was mandatory. Note how the `-1` 5 ns result (-4.985 ns, logic 5.985 ns) matches the in-system CP1 result (-4.896 ns, logic 5.186 ns): the filter, not the rest of the design, sets the limit.

![TODO: CP4 speed-grade sweep plot](screenshots/cp4_speedgrade_sweep.png)

> TODO screenshot: open `docs/STA_Dashboard.html` after filling `DATA.cp4`, scroll to "CP4 speed-grade sweep" and capture the plot.

---

## 6. Implementation strategy sweep (CP1)

The RTL and constraints are the same in all three runs; only the implementation directives change ([`scripts/flow.tcl`](../scripts/flow.tcl)):
- `Default`
- `Explore` on opt, place, phys_opt and route
- `ExplorePostRoutePhysOpt`: Explore plus a second `phys_opt_design -directive Explore` after routing

| Strategy | WNS (ns) | Gain vs Default (ns) | TNS (ns) | Fail EP | WHS (ns) | Crit. path (ns) | Logic / net (ns) | Levels | Start point | LUT / FF |
|---|---:|---:|---:|---:|---:|---:|---|---:|---|---|
| [Default](../cp1/default/reports/timing_summary.rpt) | -4.896 | 0.000 | -146.524 | 45 | 0.164 | 9.912 | 5.186 / 4.726 | 14 | `u_fir/tap_reg[6][1]` | 531 / 200 |
| [Explore](../cp1/explore/reports/timing_summary.rpt) | -4.737 | +0.159 | -145.105 | 45 | 0.164 | 9.673 | 5.762 / 3.911 | 15 | `u_fir/tap_reg[2][0]_replica_2` | 551 / 219 |
| [ExplorePostRoutePhysOpt](../cp1/explorepostroutephysopt/reports/timing_summary.rpt) | -4.568 | +0.328 | -143.109 | 45 | 0.008 | 9.546 | 5.274 / 4.272 | 13 | `u_fir/coef_reg[5][7]_rep__0_replica` | 551 / 219 |

Observations:

- The best strategy wins back **0.328 ns** of a **4.896 ns** deficit (6.7 %). The number of failing endpoints stays at 45 in all three runs.
- The tools did their job. Explore *replicated* registers (`_replica`, +19 FFs) and cut routing delay from 4.726 to 3.911 ns. But logic delay stays above 5 ns in all three runs (5.186 / 5.762 / 5.274 ns), so placement and routing have nothing left to win.
- The extra post-route `phys_opt` bought setup slack by spending hold margin: WHS fell from 0.164 to 0.008 ns.
- Conclusion: tool strategies are for closing the last few hundred picoseconds, not for a path that is twice the clock period.

---

## 7. Hold-trap demonstration

The script [`scripts/hold_trap.tcl`](../scripts/hold_trap.tcl) runs after CP2a routing:
1. It reports the meter hold path with the correct constraints.
2. It removes **only** the `-hold` exception with `reset_path -hold`.
3. It reports the same path again.

The placed and routed design is identical in both reports, so the comparison is fair.

**With `-setup 4 -hold 3`** ([`cp2/cp2a/reports/hold_mcp_correct.rpt`](../cp2/cp2a/reports/hold_mcp_correct.rpt)):

```
Slack (MET) :             0.263ns  (arrival time - required time)
  Source:                 u_meter/acc_reg_reg[3]/C
  Destination:            u_meter/acc_reg_reg[4]/D
  Path Type:              Hold (Min at Fast Process Corner)
  Requirement:            0.000ns  (clk_200 rise@15.000ns - clk_200 rise@15.000ns)
```

**With `-setup 4` only** ([`cp2/cp2a/reports/hold_trap_setup_only.rpt`](../cp2/cp2a/reports/hold_trap_setup_only.rpt), [`cp2/cp2a/hold_trap.txt`](../cp2/cp2a/hold_trap.txt)):

```
Slack (VIOLATED) :        -14.803ns  (arrival time - required time)
  Source:                 u_meter/acc_reg_reg[3]/C
  Destination:            u_meter/acc_reg_reg[4]/D
  Requirement:            15.000ns  (clk_200 rise@15.000ns - clk_200 rise@0.000ns)
  Data Path Delay:        0.412ns  (logic 0.279ns (67.651%)  route 0.133ns (32.349%))
```

For the whole design, the trap case gives WHS **-14.803 ns**, THS **-471.968 ns** and **32** hold-failing endpoints, one for every bit of `acc_reg` ([`cp2/cp2a/reports/hold_trap_timing_summary.rpt`](../cp2/cp2a/reports/hold_trap_timing_summary.rpt)). The correct run has WHS +0.093 ns and THS 0.000 ns.

Why this happens:
- `-setup 4` moves the setup capture edge from 5 ns to 20 ns.
- Vivado's default hold check sits one clock *before* the setup capture edge, so it moves too, to 15 ns.
- A 0.412 ns path would have to be at least 15 ns long to pass that check.
- `-hold 3` moves the hold check back 3 cycles to the launch edge (requirement 0 ns), which is what the hardware really needs.

```
 clk_200   |  0 ns   |  5 ns   | 10 ns   | 15 ns   | 20 ns
 ce4       ^ launch                                  ^ capture (setup 4)
 -setup 4 -hold 3 : hold check at  0 ns  -> slack +0.263 ns
 -setup 4 only    : hold check at 15 ns  -> slack -14.803 ns
```

![TODO: hold trap report in the GUI](screenshots/cp2a_hold_trap.png)

> TODO screenshot: `open_checkpoint cp2/cp2a/post_route.dcp`. In the Tcl console run `reset_path -hold -from [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}] -to [get_pins {u_meter/acc_reg_reg[*]/D}]`, then **Reports > Timing > Report Timing Summary**. Capture the Hold column with WHS -14.803 ns, then the path view with "Requirement 15.000ns".

---

## 8. Honest findings and limitations

1. **`report_cdc` cannot prove the switches are safe.** It printed `All paths are Safely Timed.` in CP1, CP2a and CP2b, although RTL v1 has no synchroniser. In CP3 attempt 1, with the synchronisers in place, it lists 167 CDC items, but all of them are inside the ILA debug hub and none is `u_sync` or `rst_sync`.
   - In CP1 the inputs have no clock, so there is no crossing to analyse.
   - In CP2a/b the source is a port on the virtual clock `v_clk`, not a register, so no CDC path is built, and the clock group marks those paths "Ignored" ([`cp2/cp2b/reports/clock_interaction.rpt`](../cp2/cp2b/reports/clock_interaction.rpt)).

   Here, metastability safety comes from the RTL (`in_sync`, `ASYNC_REG`) and from design review, not from a report. The CP3 attempt 1 `cdc.rpt` confirms that the `ASYNC_REG` pairs on the inputs are not listed.

2. **XDC read order changed what `set_clock_groups` covered.** In CP2a, the `set_clock_groups` line (with `-include_generated_clocks clk_100`) comes *before* the `create_generated_clock clk_led` line at the end of [`cp2a.xdc`](../xdc/cp2a.xdc) (originally two separate files read in that order). XDC is applied as a sequence of Tcl commands, so `clk_led` did not exist yet when the group was built, and it was left out. Evidence from [`cp2/cp2a/reports/clock_interaction.rpt`](../cp2/cp2a/reports/clock_interaction.rpt):

   ```
   v_clk         clk_200    ...   Ignored              Asynchronous Groups
   v_clk         clk_led    rise - rise    3.576 ...   Virtual Clock        Timed
   ```

   The clock-group line in [`exceptions.rpt`](../cp2/cp2a/reports/exceptions.rpt) also lists `[get_clocks { clk_100 clk_200 clkfb }]`, without `clk_led`.
   - **Effect:** `btn_rst -> u_led/led_reg[*]/CLR` was timed against `v_clk` (removal +1.661 ns) while every other reset path was cut.
   - **Fix:** move the LED-clock section above `set_clock_groups`, or name `clk_led` explicitly in the group. The order is kept in `cp2a.xdc` so it reproduces the CP2a reports. No longer needed after CP2b, because `clk_led` is gone.
   - **Lesson:** check `report_clock_interaction` after every XDC change.

3. **"No timing paths found" for recovery/removal is not a pass.** In CP1 and CP2b the raw reset was simply not timed. A missing path is something to explain, not to celebrate.

4. **Estimates vs measured values.**
   - All slack numbers in this report are post-route Vivado STA at the slow (setup) and fast (hold) process corners.
   - The I/O delays (0.5 / 2.0 ns) are teaching values, not board measurements.
   - The [Design Explainer](../../docs/Design_Explainer.html) was written before CP1, so its numbers are expectations. Where they differ, this report wins.
   - Run-to-run differences of about 0.1 to 0.3 ns (CP2a -4.924 vs CP2b -5.024 ns on an unchanged FIR) are placement noise, not the effect of the change.

5. **CP4 is not the ZedBoard design.** It times `fir8` alone, out-of-context, with the clock on a port, so the rest of the chip adds no I/O or clock-tree effects. It answers "how fast is this logic on each speed grade", not "does the full design close".

6. **Hold slack after phys_opt.** ExplorePostRoutePhysOpt left WHS at only +0.008 ns. It is met, but with a margin that small we would re-check hold after any change.

---

## 9. How to reproduce

Prerequisites: VM 1 (`edavm`) reachable by SSH key, Vivado 2019.1 on the VM's `PATH` (login shell), and the ZedBoard parts installed (`xc7z020clg484-1` and `-3`).

```bash
cd Design_1
./scripts/vm.sh push                       # copy rtl/ xdc/ scripts/ sim/ to the VM
./scripts/vm.sh run cp1 Default            # each run is detached (nohup) on the VM
./scripts/vm.sh run cp1 Explore
./scripts/vm.sh run cp1 ExplorePostRoutePhysOpt
./scripts/vm.sh run cp2a                   # also writes the hold-trap reports
./scripts/vm.sh run cp2b
./scripts/vm.sh run cp3                    # ILA + bitstream
./scripts/vm.sh run cp4 1 5.0              # grade, period in ns; repeat for the sweep
./scripts/vm.sh run cp4 3 5.0
./scripts/vm.sh status                     # finished runs and ### METRICS lines
./scripts/vm.sh sim                        # FIR v1 vs v2 equivalence (xsim)
./scripts/vm.sh pull                       # reports + metrics.csv back (no .dcp/.bit)
./scripts/vm.sh pullbit                    # cp3/final/top.bit + top.ltx
```

To run directly on the VM: `vivado -mode batch -source scripts/cfg.tcl -tclargs cp2a` from `Design_1/`. Each run writes:
- `<out>/post_synth.dcp` and `<out>/post_route.dcp` (these stay on the VM)
- `<out>/reports/*.rpt`
- `<out>/metrics.csv`

For GUI screenshots: `ssh -X edavm`, `cd` to `Design_1/`, `vivado &`, then `open_checkpoint <run>/post_route.dcp`.

---

## 10. Q&A for the instructor

**Q: Why not just use a faster strategy or a faster chip for the FIR?**
The FIR path has 5.186 ns of cell delay in a 5.000 ns period (CP1 Default). Strategies change placement and routing, not cell delay, and the best one gained 0.328 ns. A faster speed grade lowers cell delay by some fraction, which is what CP4 measures: the `-3` part cuts the filter's logic delay from 5.985 to 4.360 ns and closes at 7.5 ns instead of 10.5 ns. But a path that needs about 9.9 ns will not fit in 5 ns on either grade. Pipelining splits the path itself.

**Q: Pipelining adds latency. Does that break the design?**
No. It adds 3 cycles (15 ns) of latency and still produces one result per cycle. Simulation compares v2 with v1 delayed by 3 cycles: 2941 cycles, 0 mismatches. 15 ns is invisible on the LEDs and in the ILA.

**Q: How do you know the multicycle path is really 4 cycles?**
The launch registers (`x_reg`, `acc_reg`) and the capture register (`acc_reg`) all load only on `ce4`, which is high 1 cycle in 4. Data launched at one `ce4` edge is not captured until the next `ce4` edge, 4 cycles later. The exception applies only to the D pins (`-to`), so the `ce4 -> CE` path is still checked as a 1-cycle path (+2.826 ns in CP2a).

**Q: Why do you need `-hold 3` at all?**
Because `-setup 4` also moves the default hold check to 15 ns. Measured: forgetting it gives WHS -14.803 ns on 32 endpoints. `-hold 3` brings the hold check back to the launch edge.

**Q: CP2a timed the counter clock and it passed. Why was it still bad?**
It passed hold by only +0.157 ns because of 0.907 ns of clock skew on a fabric clock, and that margin depends on placement. With a clock enable (CP2b) the skew is 0.017 ns and the design has one clock domain.

**Q: You false-pathed the reset button. Isn't that hiding the problem?**
Only the path *into* the reset bridge is a false path (button and MMCM LOCKED to `rst_sync_reg`). The bridge output that clears every register is synchronous to `clk_200` and keeps full recovery/removal checks (recovery +0.484 ns, removal +0.325 ns in CP3 final). In RTL v1 there was no bridge, and the reset was simply untimed ("No timing paths found").

**Q: report_cdc says it's safe. Why add synchronisers?**
Because the report never analysed the switches (see finding 1). A switch flip can land inside the setup/hold window of the first flip-flop. The 2-FF synchroniser gives that flip-flop a full 5 ns cycle to settle before the logic uses its output.

**Q: Why a false path on the LEDs instead of an output delay?**
Nothing samples the LEDs with a clock; a human eye reads them. An output delay would invent a requirement that does not exist. In CP3 the LED register is placed in the IOB anyway, so the pin path is short and fixed.

**Q: Why is WNS in CP2b slightly worse than in CP2a?**
The FIR is identical in both runs, and so is the logic depth (12 levels). -4.924 vs -5.024 ns is placement variation, with a different start point. Between those two runs, only the change in failing endpoints and clock structure is meaningful.

**Q: CP3 attempt 1 still failed by 0.147 ns. What did you do?**
We looked at the worst path. It is one 8x8 multiply (5.124 ns, 8 levels) that Vivado built from LUTs; `SYNTH-9` says so and suggests `USE_DSP48`. A DSP48 multiplier with its internal register closes this easily. Other options: Explore / post-route phys_opt (about 0.3 ns in CP1, enough for a 0.147 ns gap), or one more pipeline stage inside the multiply. Final result: we added `(* use_dsp = "yes" *)` to `rtl/v2/fir8.v`. The multiplies moved into DSP48 blocks (9 → 12 DSPs, `SYNTH-9` gone) and the design closed with WNS +0.281 ns.

---

## Fill-in list for CP3 and CP4

| Placeholder | Take it from |
|---|---|
| CP3 row in [Section 2](#2-results-table-all-runs), CP3 results in [Section 5](#cp3-timing-clean-design-on-the-board-rtl-v2-xdc-v3--mcp-ila-bitstream) | `cp3/final/metrics.csv` (same columns as the CP1/CP2 files) |
| P2 "After (CP3)" | `cp3/final/reports/path_fir_setup.rpt`, `cp3/final/reports/utilization.rpt` (DSPs) |
| P4 "After (CP3)" | `cp3/final/reports/timing_recovery_removal.rpt`, `cp3/final/reports/path_rstsync_setup.rpt` |
| P5 "After (CP3)", finding 1 | `cp3/final/reports/cdc.rpt`, `cp3/final/reports/methodology.rpt` |
| CP4 table and takeaway | `cp4/g1_p<period>/metrics.csv`, `cp4/g3_p<period>/metrics.csv` (WNS, crit_logic_ns, crit_net_ns) |
| Q&A "faster chip" | CP4 5.0 ns row |

All of these are filled. If you re-run CP3 or CP4, update the numbers here and in the dashboard keys `DATA.runs.cp3_final` and `DATA.cp4`, between the `DATA START` / `DATA END` comments at the top of the `<script>` in [`STA_Dashboard.html`](STA_Dashboard.html). Screenshot checklist: [`screenshots/README.md`](screenshots/README.md).
