---
title: Static Timing Analysis on the ZedBoard
subtitle: ZedBoard Signal Filter at 200 MHz, from a failing design to a timing-clean one
meta: xc7z020clg484-1 (ZedBoard)  ·  Vivado 2019.1  ·  ITI Intake 47, FPGA Track  ·  December 2026
---

## 1. Introduction
<!-- toc: What static timing analysis is and what this project tries to show. -->

When we write Verilog and the simulation passes, we usually think the job is done. On a real FPGA that is only half the story. Every signal needs time to travel from one flip-flop to the next, and if it arrives too late (or too early) the design will work in simulation and fail on the board.

<span class="key">Static Timing Analysis (STA)</span> is how Vivado checks this. It does not run the design with test vectors. It looks at every path between two registers, adds up the delay of the logic and the wires, and compares it with the clock period. The result for each path is a number called <span class="key">slack</span>. Positive slack means the path is fine, negative slack means it fails.

In this project we built one small design, the **ZedBoard Signal Filter**, and on purpose we put six classic timing problems inside it. Then we removed them one by one over four checkpoints and measured every step with the same set of Vivado reports:

| Checkpoint | What we changed | Main result |
|---|---|---|
| CP1 | Nothing, only the board clock is constrained | WNS -4.896 ns, 45 failing endpoints, several things not timed at all |
| CP2 | Wrote the real constraints (CP2a), then fixed the LED clock in RTL (CP2b) | 45 to 13 failing endpoints, no untimed logic left |
| CP3 | New RTL v2: pipelined FIR, reset bridge, synchronisers, ILA | WNS +0.281 ns, WHS +0.049 ns, all constraints met |
| CP4 | Side experiment: speed grade -1 vs -3 | -3 part passes at 7.5 ns, -1 part only at 10.5 ns, neither at 5 ns |

![Worst setup slack (WNS) of every run, from the first baseline to the final design](figures/fig_wns_runs.png){width=90%}

<p class="note">All the numbers in this document are copied from the Vivado 2019.1 reports in the project folders (<code>cp1/</code> to <code>cp4/</code>). Nothing is estimated.</p>

## 2. The Design
<!-- toc: What the board does, the block diagram and the six problems we planted in it. -->

The board makes its own test signal, cleans it with a filter, measures how loud the result is and shows that level on the eight LEDs. Everything runs on one 200 MHz clock, so one clock period is only **5 ns**.

![Block diagram of the design. Red numbers mark where the six timing problems live.](figures/fig_block_diagram.png){width=96%}

#### What each block does

- **clk_rst**: takes the 100 MHz crystal on pin Y9 and uses an MMCM to make 200 MHz. It also makes the reset from the BTND button.
- **sig_gen**: a triangle wave plus random noise from an LFSR. Switches SW4..SW2 choose how much noise.
- **fir8**: an 8-tap FIR filter. SW1..SW0 choose the mode: bypass, smooth (low-pass) or sharp (high-pass).
- **level_meter**: squares the filter output and adds it up. It only works once every 4 clock cycles (a clock enable called `ce4`).
- **led_bar**: turns the level into a bar graph on LD7..LD0.
- **ILA**: only in the last version, so we can watch the real waveforms inside the chip.

This is what the filter does to the signal. The picture comes from our own simulation of the RTL (`sim/tb_fir.v`, run with iverilog), smooth mode, noise level 5:

![Simulation: noisy input from sig_gen (top) and the filter output y in smooth mode (bottom)](figures/fig_sim_waves.png){width=92%}

#### The six planted problems

| # | Problem | Where | Why it matters for timing |
|---|---|---|---|
| 1 | LED register clocked by a counter bit | `led_bar` (v1) | Vivado does not know it is a clock, so those registers are not timed at all |
| 2 | The whole FIR in one clock cycle | `fir8` (v1) | 8 multiplies and 3 levels of adders need almost 10 ns, we only have 5 |
| 3 | Level meter works every 4 cycles | `level_meter` | Vivado checks it as a 1-cycle path, so it fails for no real reason |
| 4 | Raw asynchronous reset | `clk_rst` (v1) | the release of reset is not timed (recovery and removal) |
| 5 | Switches go straight into the logic | `top` (v1) | an unsynchronised input can go metastable (CDC problem) |
| 6 | No I/O timing | XDC | inputs and outputs have pins but no delay constraints |

## 3. STA Basics We Need
<!-- toc: Clock period, setup and hold, slack and the four numbers Vivado reports. -->

#### Clock period

The period is simply one over the frequency:

<p style="text-align:center"><b>T = 1 / f &nbsp;&nbsp;→&nbsp;&nbsp; 1 / 200 MHz = 5 ns</b></p>

So between two rising edges of `clk_200` every register-to-register path has **5 ns** to finish, including the clock-to-out of the first flip-flop and the setup time of the second.

#### Setup and hold

- <span class="key">Setup check:</span> the data must arrive **before** the next clock edge (it must not be too slow).
- <span class="key">Hold check:</span> the data must not change **too soon** after the same edge (it must not be too fast).

<p style="text-align:center"><b>Setup slack = required time − arrival time</b><br><b>Hold slack = arrival time − required time</b></p>

#### The numbers in every timing summary

| Name | Meaning | Good when |
|---|---|---|
| WNS | Worst Negative Slack, the worst setup slack in the design | ≥ 0 |
| TNS | Total Negative Slack, the sum of all failing setup slacks | = 0 |
| WHS / THS | the same two numbers for hold | WHS ≥ 0, THS = 0 |
| WPWS | Worst Pulse Width Slack (clock high/low time, BRAM and DSP minimum periods) | ≥ 0 |

A path delay is split into **logic delay** (time inside LUTs, carry chains, DSPs) and **net delay** (time on the routing wires). This split tells us what to fix: if logic is most of it we need fewer logic levels (pipelining), if routing is most of it we need better placement.

<span class="red">Our goal for the final version: WNS ≥ 0, WHS ≥ 0 and WPWS ≥ 0 at 200 MHz on the real ZedBoard part (-1).</span>

## 4. Our Tool Flow
<!-- toc: How we ran Vivado with Tcl scripts and how to do the same thing in the GUI. -->

We did not click through the GUI for every run. We used the Vivado <span class="key">non-project batch flow</span>, so every checkpoint is one command and every run uses exactly the same reports. The project folder looks like this:

```text
Design_1/
  rtl/        common/  v1/  v1_1/  v2/     the four RTL versions
  xdc/        board.xdc  cp1.xdc  cp2a.xdc  cp2b.xdc  cp3.xdc
  scripts/    cfg.tcl  flow.tcl  reports.tcl  ila.tcl  hold_trap.tcl ...
  sim/        testbenches (iverilog)
  ci/         run_ci.sh  (same checks as GitHub Actions)
  cp1/ cp2/ cp3/ cp4/    one folder per run: metrics.csv + reports/
```

### Step 1: Choose the run

`scripts/cfg.tcl` is the only file that knows the checkpoints. For each run name it picks the RTL files, the stage XDC and the output folder:

```text
vivado -mode batch -source scripts/cfg.tcl -tclargs cp1 Default
vivado -mode batch -source scripts/cfg.tcl -tclargs cp3
vivado -mode batch -source scripts/cfg.tcl -tclargs cp4 3 7.5
```

### Step 2: Synthesis, implementation, reports

`scripts/flow.tcl` does the real work, in this order:

1. `read_verilog` the RTL and `read_xdc xdc/board.xdc` (pins and the 100 MHz clock).
2. `synth_design`.
3. `read_xdc` the stage file (for example `xdc/cp3.xdc`). It is read **after** synthesis because it uses cell names like `u_meter/acc_reg_reg[*]` that only exist after synthesis.
4. `opt_design`, `place_design`, `phys_opt_design`, `route_design`.
5. `source scripts/reports.tcl`, which writes the same 20+ reports for every run and one line of numbers into `metrics.csv`. For CP3, `ila.tcl` also inserts the ILA and we write `top.bit` and `top.ltx`.

### Step 3: The same thing in the GUI

The GUI gives the same results with the usual steps:

- **Create Project** → RTL Project → add the RTL of one version → part **xc7z020clg484-1**.
- **Add Sources → Add or create constraints**: add `board.xdc` and the stage file. Then right-click the stage file → **Set Used In** → untick *Synthesis*, keep *Implementation*.
- **Run Implementation**, then **Open Implemented Design → Report Timing Summary**. The full click-by-click guide is in `docs/VIVADO_GUI_GUIDE.md`.

## 5. The XDC Files Explained
<!-- toc: board.xdc line by line, then every command in the stage files and which problem it solves. -->

The constraints are split in two levels:

- **board.xdc**: the board itself (pins and the crystal). It never changes and every run reads it.
- **one stage file per checkpoint**: `cp1.xdc`, `cp2a.xdc`, `cp2b.xdc`, `cp3.xdc`. Each one is complete on its own, so to see what a checkpoint used you open one file only.

### board.xdc

```text
set_property -dict {PACKAGE_PIN Y9  IOSTANDARD LVCMOS33} [get_ports clk_100]
set_property -dict {PACKAGE_PIN R16 IOSTANDARD LVCMOS25} [get_ports btn_rst]
set_property -dict {PACKAGE_PIN F22 IOSTANDARD LVCMOS25} [get_ports {sw[0]}]
   ... sw[1..7] on G22 H22 F21 H19 H18 H17 M15 (LVCMOS25)
set_property -dict {PACKAGE_PIN T22 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
   ... led[1..7] on T21 U22 U21 V22 W22 U19 U14 (LVCMOS33)
create_clock -name clk_100 -period 10.000 [get_ports clk_100]
```

- `PACKAGE_PIN` connects a port to a real pin of the chip. We took the pins from the ZedBoard board file that comes with Vivado.
- `IOSTANDARD`: the buttons and switches are in banks powered at 2.5 V on the ZedBoard, so they are <span class="red">LVCMOS25</span>, not LVCMOS33. The clock and LEDs are LVCMOS33.
- `create_clock` tells Vivado the crystal is 100 MHz (10 ns). We do **not** write a clock for the 200 MHz. Vivado sees the MMCM and creates the 200 MHz clock by itself.

### cp1.xdc

This file is <span class="red">empty on purpose</span>. CP1 is the "we only wrote the board file" case, which is what many people do on their first project.

### cp2a.xdc, cp2b.xdc and cp3.xdc

These files use the same commands, so we explain each command once:

| Command | What it says to Vivado | Problem |
|---|---|---|
| `create_generated_clock -name clk_200 [get_pins u_clk/u_mmcm/CLKOUT0]` | Give the MMCM output a short name. Vivado already knows its period, we only rename `clk_200_unbuf` | (names only) |
| `create_clock -name v_clk -period 10.000` | A <span class="key">virtual clock</span>: a clock with no pin, used as the reference for the outside world | 6 |
| `set_input_delay -clock v_clk -max 2.000 / -min 0.500` on `sw[*]` and `btn_rst` | The inputs change between 0.5 and 2 ns after the outside clock | 6 |
| `set_clock_groups -asynchronous -group v_clk -group clk_100 (+generated)` | The outside world and our clock have no fixed relation, do not time paths between them | 5, 6 |
| `set_false_path -to [get_ports {led[*]}]` | LEDs are read by human eyes, they have no timing requirement | 6 |
| `create_generated_clock -name clk_led -divide_by 4 ...div_reg_reg[1]/Q` | (cp2a only) tell Vivado the counter bit is a clock that is 200/4 MHz | 1 |
| `set_multicycle_path -setup 4` and `-hold 3` on the meter registers | the meter has 4 cycles (20 ns), not 1 | 3 |
| `set_property IOB TRUE [get_cells {u_led/led_reg[*]}]` | (cp3 only) put the LED registers inside the I/O blocks | 6 |
| `set_false_path -from [get_ports btn_rst] -to u_clk/rst_sync_reg[*]` | (cp3 only) the button is asynchronous, only the bridge input is excluded | 4 |
| `set_false_path -from u_clk/u_mmcm/LOCKED -to u_clk/rst_sync_reg[*]` | (cp3 only) same for the MMCM locked signal | 4 |

#### Why -setup 4 needs -hold 3

This was the trickiest line for us. The meter registers only load when `ce4` is high, so data launched at edge 0 is captured at edge 4. With `-setup 4` alone Vivado moves the setup check to edge 4 (correct) but it also moves the hold check to edge 3, which is wrong. `-hold 3` moves the hold check back to edge 0.

![The multicycle path: where Vivado puts the setup and hold checks](figures/fig_multicycle.png){width=94%}

We tested this on purpose (`scripts/hold_trap.tcl`). With only `-setup 4` the real report says:

```text
Slack (VIOLATED) :        -14.803ns  (arrival time - required time)
  Source:                 u_meter/acc_reg_reg[3]/C
  Destination:            u_meter/acc_reg_reg[4]/D
  Path Type:              Hold (Min at Fast Process Corner)
  Requirement:            15.000ns  (clk_200 rise@15.000ns - clk_200 rise@0.000ns)
  Data Path Delay:        0.412ns  (logic 0.279ns (67.651%)  route 0.133ns (32.349%))
```

and with `-setup 4 -hold 3`, the same path:

```text
Slack (MET) :             0.263ns  (arrival time - required time)
  Requirement:            0.000ns  (clk_200 rise@15.000ns - clk_200 rise@15.000ns)
  Data Path Delay:        0.412ns  (logic 0.279ns (67.651%)  route 0.133ns (32.349%))
```

The data path is the same 0.412 ns in both. Only the requirement changed from 15 ns to 0 ns. <span class="red">Always write the hold line together with the setup line.</span>

#### One thing we found about the order of commands

In `cp2a.xdc` the `clk_led` clock is created **after** `set_clock_groups`. So `-include_generated_clocks clk_100` did not include `clk_led` yet, and the clock interaction report shows `v_clk → clk_led` as **Timed** instead of asynchronous. It does not fail (slack +3.576 ns) and `clk_led` is gone in CP2b anyway, but it taught us that in XDC <span class="key">the order of commands matters</span>.

## 6. Checkpoint 1: Baseline
<!-- toc: RTL v1 with only the board clock. What fails, and what Vivado does not even check. -->

**What is new:** nothing. RTL v1 and `board.xdc` only. We ran it with three implementation strategies to see if the tool alone can save us.

| Strategy | WNS (ns) | TNS (ns) | WHS (ns) |
|---|---|---|---|
| Default | -4.896 | -146.524 | +0.164 |
| Explore | -4.737 | -145.105 | |
| ExplorePostRoutePhysOpt | -4.568 | -143.109 | +0.008 |

The best strategy only gains 0.33 ns. When a path is 5 ns too long, <span class="red">no strategy can fix it, the RTL has to change.</span>

### The timing summary

```text
    WNS(ns)      TNS(ns)  TNS Failing Endpoints  TNS Total Endpoints      WHS(ns)
     -4.896     -146.524                     45                  216        0.164
```

45 of 216 endpoints fail. The worst path is inside the FIR:

```text
Slack (VIOLATED) :        -4.896ns  (required time - arrival time)
  Source:                 u_fir/tap_reg[6][1]/C
  Destination:            u_fir/y_out_reg[12]/D
  Requirement:            5.000ns  (clk_200_unbuf rise@5.000ns - clk_200_unbuf rise@0.000ns)
  Data Path Delay:        9.912ns  (logic 5.186ns (52.321%)  route 4.726ns (47.679%))
  Logic Levels:           14  (CARRY4=9 LUT2=3 LUT3=1 LUT5=1)
```

The path needs 9.912 ns and has 14 logic levels, and more than half of it is logic. This is problem 2.

### What the summary does not show

The scary part is in `check_timing.rpt`, not in the WNS:

```text
 There are 8 register/latch pins with no clock driven by root clock pin: u_led/div_reg_reg[1]/Q (HIGH)
 There are 16 pins that are not constrained for maximum delay. (HIGH)
 There are 6 input ports with no input delay specified. (HIGH)
 There are 8 ports with no output delay specified. (HIGH)
```

The 8 LED registers (problem 1) have <span class="red">no clock at all</span>, so Vivado reports their slack as infinite. A path that is not checked can never fail. That is why a green-looking number is not enough, we always read `check_timing` too.

Also, of the 45 failing endpoints, 32 are the `acc_reg` bits of the level meter. They fail only because Vivado thinks they have 5 ns when they really have 20 ns (problem 3).

## 7. Checkpoint 2: Constraints First, Then the Clock Fix
<!-- toc: CP2a fixes the constraints only, CP2b (RTL v1.1) turns the counter clock into a clock enable. -->

### CP2a: same RTL, real constraints

**What is new:** the RTL is still v1. We only replaced the empty `cp1.xdc` by `cp2a.xdc` (generated clock for the LED counter, virtual clock and input delays, async clock groups, LED false path and the multicycle path).

| | CP1 Default | CP2a |
|---|---|---|
| WNS (ns) | -4.896 | -4.924 |
| TNS (ns) | -146.524 | -53.342 |
| Failing endpoints | 45 | 13 |
| WHS (ns) | +0.164 | +0.093 |
| no_clock pins | 8 | 0 |
| unconstrained endpoints | 16 | 0 |
| inputs without delay | 6 | 0 |

The 32 meter endpoints are gone (the multicycle path), and `check_timing` is clean. The only line left is a MEDIUM one that is expected:

```text
 There are 8 ports with no output delay but user has a false path constraint (MEDIUM)
```

The WNS did not move because the FIR is still the same RTL. The 13 failing endpoints are all the FIR output bits.

The clock interaction report shows how the clocks now talk to each other:

| From | To | WNS (ns) | Classification |
|---|---|---|---|
| clk_200 | clk_200 | -4.924 | Timed |
| clk_200 | clk_led | +0.684 | Timed |
| clk_led | clk_200 | +2.666 | Timed |
| v_clk | clk_200 | | Asynchronous Groups |
| v_clk | clk_led | +3.576 | Timed |

### CP2b: RTL v1.1, the LED counter becomes a clock enable

**What is new in RTL v1.1:** only `led_bar.v` changed. In v1 the LED register was clocked by `div_reg[1]`:

```verilog
wire clk_led = div_reg[1];            // v1: logic-made clock
always @(posedge clk_led or posedge rst) ...
```

In v1.1 the counter makes a one-cycle `tick` and the register runs on the real `clk_200`:

```verilog
tick <= (div_reg == 2'd3);            // v1.1: 1 cycle in 4
always @(posedge clk or posedge rst)
    if (rst) led <= 8'd0; else if (tick) led <= bar(acc);
```

**What is new in cp2b.xdc:** the `create_generated_clock clk_led` line is removed, because that clock does not exist anymore. Everything else is the same as `cp2a.xdc`.

| | CP2a | CP2b |
|---|---|---|
| WNS (ns) | -4.924 | -5.024 |
| TNS (ns) | -53.342 | -53.615 |
| Failing endpoints | 13 | 13 |
| WHS (ns) | +0.093 | +0.170 |
| Clocks | clk_100, clk_200, clk_led, v_clk | clk_100, clk_200, v_clk |

The WNS is 0.1 ns worse. This is normal placement noise, the critical path is still the FIR (now from `coef_reg[5][1]`, 9.928 ns, 12 levels). The important thing is that the design has <span class="key">one real clock again</span>. A clock made from logic uses normal routing instead of the global clock network and adds skew. A clock enable does the same job safely.

<p class="note">After CP2 every path in the design is timed, and the only thing still failing is the FIR. Now we know exactly what to fix in the RTL.</p>

## 8. Checkpoint 3: The Timing-Clean Design
<!-- toc: RTL v2 file by file, the first attempt that failed by 0.147 ns, the DSP fix and the ILA. -->

### What is new in RTL v2

| File | Change | Problem fixed |
|---|---|---|
| `fir8.v` | pipelined into 4 register stages, datapath without reset, `(* use_dsp = "yes" *)` | 2 |
| `clk_rst.v` | reset bridge: asynchronous assert, synchronous release with 2 flip-flops | 4 |
| `in_sync.v` (new) | 2-FF synchroniser for each switch, with `ASYNC_REG` | 5 |
| `led_bar.v` | same as v1.1 (clock enable) | 1 |
| `top.v` | uses `in_sync`, and marks `sample` and `y` with `mark_debug` for the ILA | |

#### The pipelined FIR

![v1 does all the math in one cycle, v2 splits it into short stages](figures/fig_pipeline.png){width=95%}

Pipelining does not make the filter slower. It still takes one new sample and gives one result every clock cycle. The only cost is <span class="key">latency</span>: the output now comes 5 cycles after the input instead of 2. For a filter feeding LEDs, 15 ns more delay means nothing.

We also removed the reset from the datapath registers. An asynchronous reset stops Vivado from packing the registers inside the DSP48 blocks.

#### The reset bridge

```verilog
wire rst_async = btn_rst | ~locked;
(* ASYNC_REG = "TRUE" *) reg [1:0] rst_sync;
always @(posedge clk_200 or posedge rst_async)
    if (rst_async) rst_sync <= 2'b11;
    else           rst_sync <= {rst_sync[0], 1'b0};
assign rst = rst_sync[1];
```

Pressing the button resets everything at once, but the release passes through two flip-flops on `clk_200`. So every register leaves reset on the same clock edge, and Vivado can check this with recovery and removal.

#### The switch synchroniser

Each switch goes through two flip-flops before it is used. The first one may go metastable, the second one gives it a full clock cycle to settle. `ASYNC_REG` keeps both flip-flops close together.

### What is new in cp3.xdc

Compared with `cp2b.xdc`, three lines were added:

```text
set_property IOB TRUE [get_cells {u_led/led_reg[*]}]
set_false_path -from [get_ports btn_rst]       -to [get_cells {u_clk/rst_sync_reg[*]}]
set_false_path -from [get_pins u_clk/u_mmcm/LOCKED] -to [get_cells {u_clk/rst_sync_reg[*]}]
```

We only cut the path **into** the bridge. Everything after it (`rst_sync_reg[1]` to every CLR pin) keeps full recovery and removal checks.

### Attempt 1: so close

The first run of RTL v2 failed by only **0.147 ns**:

```text
Slack (VIOLATED) :        -0.147ns  (required time - arrival time)
  Source:                 u_fir/tap_reg[1][1]/C
  Destination:            u_fir/p_reg_reg[1][15]/D
  Data Path Delay:        5.124ns  (logic 2.866ns (55.938%)  route 2.257ns (44.062%))
  Logic Levels:           8  (CARRY4=5 LUT3=2 LUT4=1)
```

5 endpoints failed, all in the first FIR stage (the multiply). The path has CARRY4 and LUT cells: Vivado built the 8×8 multipliers **from LUTs**, not from the DSP48 blocks, because the multipliers are small (methodology warning SYNTH-9).

### Final: one attribute

We added `(* use_dsp = "yes" *)` on the `fir8` module and ran again:

```text
    WNS(ns)      TNS(ns)  TNS Failing Endpoints  TNS Total Endpoints      WHS(ns)
      0.281        0.000                      0                 4814        0.049

All user specified timing constraints are met.
```

<p class="shout">Timing is clean now 😊 !!</p>

| Check | Attempt 1 | Final |
|---|---|---|
| WNS (ns) | -0.147 | **+0.281** |
| TNS (ns) | -0.501 | 0 |
| WHS (ns) | +0.046 | **+0.049** |
| WPWS (ns) | +1.116 | **+1.116** |
| Recovery / removal (ns) | | +0.484 / +0.325 (183 endpoints) |

The FIR stage that failed before is now inside the DSP blocks:

```text
Slack (MET) :             0.631ns  (required time - arrival time)
  Source:                 u_fir/s1_reg_reg[3]/CLK   (DSP48E1)
  Destination:            u_fir/s2_reg_reg[1]/A[5]  (DSP48E1)
  Data Path Delay:        2.280ns  (logic 0.434ns (19.034%)  route 1.846ns (80.966%))
  Logic Levels:           0
```

#### Where the worst paths are now

- Worst setup path overall: 4.658 ns, inside the ILA debug hub (`dbg_hub`), not our logic.
- Worst setup path in **our** design: +0.291 ns, `u_meter/acc_reg_reg[31]` → `u_led/led_reg[7]/D`, 3.725 ns, mostly the route to the LED registers in the I/O blocks.
- Worst hold in our design: +0.122 ns, in the switch synchroniser.
- Utilisation: 1229 LUTs, 2010 flip-flops, 12 DSP48, 2.5 BRAM tiles (the BRAM is the ILA sample memory).

### Watching it on the board with the ILA

The ILA records `sample` (8 bits) and `y` (13 bits) at 200 MHz, 4096 samples deep. The bitstream `cp3/final/top.bit` and probes file `cp3/final/top.ltx` are in the project. To see the waves:

### Step 1: Program the board

Connect the ZedBoard by USB-JTAG, then **Open Hardware Manager → Open Target → Auto Connect**. Right-click the device → **Program Device**, choose `top.bit` and `top.ltx`.

### Step 2: Capture

Set SW1:0 = 01 (smooth) and SW4:2 = 101 (noise 5). In `hw_ila_1` press **Run Trigger Immediate**. Right-click `sample` and `y` → **Radix → Signed Decimal**, then **Waveform Style → Analog**. The two traces should look like the simulation in section 2: the noisy triangle on top and the smooth one below, and the LED bar moves with the level.

## 9. Checkpoint 4: Speed Grade Experiment
<!-- toc: The same unpipelined FIR on the -1 and -3 parts at different clock periods. -->

**The question:** if we did not pipeline, could a faster chip save us? The ZedBoard has the slowest grade (-1). We synthesised the **v1 FIR alone** (out-of-context, no board pins) on the -1 and -3 parts of the same Zynq-7020 and changed the clock period.

| Grade | Period (ns) | WNS (ns) | Logic / net (ns) | Result |
|---|---|---|---|---|
| -1 | 5.0 | -4.985 | 5.985 / 3.978 | fail |
| -1 | 8.5 | -1.449 | 5.635 / 4.292 | fail |
| -1 | 9.0 | -1.271 | 5.895 / 4.401 | fail |
| -1 | 9.5 | -0.524 | 5.683 / 4.319 | fail |
| -1 | 10.0 | -0.167 | 5.653 / 4.492 | fail |
| -1 | 10.5 | +0.019 | 5.877 / 4.582 | pass |
| -3 | 5.0 | -2.353 | 4.360 / 3.016 | fail |
| -3 | 7.0 | -0.256 | 4.076 / 3.204 | fail |
| -3 | 7.5 | +0.058 | 3.920 / 3.507 | pass |
| -3 | 8.5 | +0.679 | 4.175 / 3.669 | pass |

![WNS against clock period for the two speed grades](figures/fig_cp4.png){width=82%}

#### What we learned

- The -3 part runs the same FIR at **7.5 ns (133 MHz)**, the -1 part needs **10.5 ns (95 MHz)**.
- At 5 ns (our 200 MHz) <span class="red">both grades fail</span>. A faster chip alone was never going to fix problem 2.
- Logic delay drops from about 5.9 ns to about 4.1 ns on the -3 part. The speed grade makes the cells faster, but it cannot remove logic levels. Pipelining can.

## 10. Verification and CI
<!-- toc: How we made sure the new RTL still computes the same thing. -->

Changing RTL for timing is dangerous: it is easy to make the design faster and wrong. So every RTL version is checked against the same golden model.

- **Simulation:** `sim/tb_fir.v` runs v1 and v2 of the FIR side by side in all three modes. v2 is compared with v1 shifted by 3 cycles (latency 5 vs 2): **2941 cycles compared, 0 mismatches**.
- **CI** (`ci/run_ci.sh`, the same script runs on GitHub Actions) uses only free tools:
  1. FIR v1 vs golden model (latency 2).
  2. FIR v2 vs golden model (latency 5).
  3. Smoke test of the whole top for v1, v1.1 and v2.
  4. Yosys synthesis check of every RTL version.

```text
=== FIR v1 vs golden model
=== FIR v2 (pipelined) vs golden
=== Top v1 smoke
=== Top v1.1 smoke
=== Top v2 smoke
=== Yosys synthesis check RTL ...
ALL CI CHECKS PASSED
```

CI cannot check timing (that needs Vivado), but it makes sure the function never changed while we were fixing the timing.

## 11. Summary of Versions
<!-- toc: One table with every version, what changed and what it fixed. -->

| Run | RTL | XDC | What is new | WNS (ns) | WHS (ns) |
|---|---|---|---|---|---|
| CP1 | v1 | board + cp1 | baseline, only the board clock | -4.896 | +0.164 |
| CP2a | v1 | board + cp2a | virtual clock, I/O delays, async groups, LED false path, clk_led, multicycle path | -4.924 | +0.093 |
| CP2b | v1.1 | board + cp2b | LED counter clock → clock enable, clk_led removed | -5.024 | +0.170 |
| CP3 attempt 1 | v2 | board + cp3 | pipelined FIR, reset bridge, synchronisers, IOB, ILA | -0.147 | +0.046 |
| CP3 final | v2 | board + cp3 | `use_dsp` on the FIR | **+0.281** | **+0.049** |
| CP4 | v1 FIR | OOC clock | speed grade -1 vs -3 | -3 limit 7.5 ns, -1 limit 10.5 ns | |

#### Problems and where each one was fixed

| # | Problem | Fixed in | How |
|---|---|---|---|
| 1 | counter used as a clock | CP2a (timed), CP2b (removed) | generated clock, then clock enable |
| 2 | FIR too long for 5 ns | CP3 | pipelining + DSP48 |
| 3 | 4-cycle meter checked as 1 cycle | CP2a | `-setup 4` + `-hold 3` |
| 4 | raw async reset | CP3 | reset bridge |
| 5 | unsynchronised switches | CP3 | 2-FF synchroniser with `ASYNC_REG` |
| 6 | no I/O timing | CP2a, CP3 | virtual clock, input delays, LED false path, IOB |

#### What we will remember

1. Read `check_timing` before trusting WNS. Untimed paths look perfect.
2. Write the constraints first. They turned 45 failing endpoints into 13 without touching the RTL.
3. When a path has too many logic levels, no strategy and no faster chip will save it. Pipelining will.
4. `-setup N` always needs `-hold N-1`.
5. Small details close the last fraction of a nanosecond, like one `use_dsp` attribute.
