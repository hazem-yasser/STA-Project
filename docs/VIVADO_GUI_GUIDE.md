# Doing it yourself in the Vivado GUI

This guide repeats every checkpoint by hand in the Vivado 2019.1 GUI on VM 1, instead of the batch scripts. Same RTL, same constraints, same part, so you should see the same story and almost the same numbers.

> **Numbers can differ by a few tens of picoseconds.** The batch flow (`scripts/flow.tcl`) is "non-project mode"; the GUI is "project mode". The steps are the same (synthesis → opt → place → phys_opt → route), but small setting differences change placement a little. If your WNS is −4.88 instead of −4.896, that is normal. The pass/fail story never changes.

**Time needed:** about 20 minutes per checkpoint (each implementation takes 3–8 minutes), plus the board session.

---

## 0. Before you start (once)

### 0.1 Send the latest files to the VM

The VM copy still has the old six XDC files. From `Design_1/` on the Mac:

```bash
./scripts/vm.sh push
```

That copies `rtl/`, `xdc/`, `scripts/` and `sim/` to `/home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_1` on the VM. (The old XDC files stay there but you won't use them.)

### 0.2 Open Vivado on the VM desktop

Work in the VMware window, not over SSH. Open a terminal on the VM:

```bash
cd ~/Desktop/ITI_INTAKE47/STA_Project/Design_1
mkdir -p gui
vivado &
```

If `vivado` is not found, run `source /home/Xilinx/Vivado/2019.1/settings64.sh` first.

### 0.3 The rules for every project below

| Rule | Why |
|---|---|
| Create every project inside `Design_1/gui/` (e.g. `gui/cp1`) | `gui/` is in `.gitignore`, so the big project folders never get committed |
| When adding files, **untick "Copy sources into project"** | The project then points at the real repo files, so it always uses the latest RTL/XDC |
| Part: **xc7z020clg484-1** (CP4 also uses `-3`) | The ZedBoard chip |
| Top module: **`top`** (CP4: `fir8`) | |
| Include path: `rtl/common` | `led_bar.v` does `` `include "bar_func.vh" `` |
| `board.xdc` is used in synthesis **and** implementation. The stage file (`cp1/cp2a/cp2b/cp3.xdc`) is **implementation only** | This is exactly what `flow.tcl` does; the stage file names cells that only exist after synthesis |
| **Never click "Save Constraints"** after typing Tcl commands in an open design | Vivado would write those commands into the repo's XDC file. When asked on close, choose **Don't Save** |

Which files each checkpoint needs:

| Project | RTL files | Constraints |
|---|---|---|
| `cp1` | `rtl/common/sig_gen.v`, `rtl/common/level_meter.v`, `rtl/v1/top.v`, `rtl/v1/clk_rst.v`, `rtl/v1/fir8.v`, `rtl/v1/led_bar.v` | `board.xdc`, `cp1.xdc` |
| `cp2a` | same as cp1 | `board.xdc`, `cp2a.xdc` |
| `cp2b` | same, but `rtl/v1_1/led_bar.v` instead of `rtl/v1/led_bar.v` | `board.xdc`, `cp2b.xdc` |
| `cp3` | `rtl/common/*.v` + all five `rtl/v2/*.v` (`top`, `clk_rst`, `fir8`, `led_bar`, `in_sync`) | `board.xdc`, `cp3.xdc`, plus a new `debug.xdc` for the ILA |
| `cp4_*` | only `rtl/v1/fir8.v` | a project-only `ooc_clk.xdc` (one line) |

---

## 1. CP1: the baseline that fails

### 1.1 Create the project

1. **File > Project > New… > Next.**
2. Project name `cp1`, location `…/Design_1/gui`, tick **Create project subdirectory**. Next.
3. **RTL Project**, tick **Do not specify sources at this time**. Next.
4. **Parts**: search `xc7z020clg484-1` and select it. Next, Finish.

### 1.2 Add the RTL

1. In **Flow Navigator > Project Manager > Add Sources > Add or create design sources > Next**.
2. **Add Files**, pick the six CP1 RTL files from the table above.
3. **Untick "Copy sources into project"**, Finish.
4. **Settings** (Flow Navigator > Project Manager > Settings) **> General > Verilog options > Verilog Include Files Search Paths**: add `…/Design_1/rtl/common`. OK.
5. In the **Sources** window, right-click `top` > **Set as Top** (if it isn't already bold).

### 1.3 Add the constraints

1. **Add Sources > Add or create constraints > Add Files**: `xdc/board.xdc` and `xdc/cp1.xdc`. Untick copy. Finish.
2. Click `cp1.xdc` in **Sources > Constraints**. In **Source File Properties**, **untick Synthesis** (keep Implementation ticked). For CP1 the file is empty anyway, but do it every time so it becomes a habit.

### 1.4 Run

1. **Flow Navigator > Run Implementation** (it runs synthesis first). Accept the default number of jobs.
2. When it finishes, choose **Open Implemented Design**.

### 1.5 Read the results (this is the presentation material)

| What | Where in the GUI | What you should see (batch reference) |
|---|---|---|
| Timing summary | **Reports > Timing > Report Timing Summary**, OK | WNS **−4.896**, TNS **−146.524**, 45 failing endpoints, WHS +0.164, WPWS 2.000 |
| check_timing | Same window, left tree **Check Timing** (or **Reports > Timing > Check Timing**) | `no_clock`: 8 pins (`u_led/led_reg[*]/C`); 6 inputs without input delay, 8 outputs without output delay |
| The FIR critical path | Timing Summary > **Intra-Clock Paths > (the 200 MHz clock) > Setup**, double-click **Path 1** | ≈ 9.9 ns data path, logic ≈ 5.2 ns, 14 levels, from `u_fir/tap_reg…` to `u_fir/y_out_reg…` |
| Path as a schematic | Select Path 1, press **F4** | A long chain of LUTs and CARRY4s |
| Path on the chip | With Path 1 selected, **Window > Device** | Short, local route: the delay is logic, not distance |
| Clocks | **Reports > Timing > Report Clock Interaction** | Only the MMCM clocks; the LED counter clock is invisible |
| Methodology | **Reports > Report Methodology** | Warnings to read and explain, not hide |

### 1.6 Strategies (the other two CP1 runs)

1. **Flow > Create Runs… > Next**, choose **Implementation**, Next.
2. Add two runs, both using `synth_1`:
   - Strategy **Performance_Explore** (our "Explore": opt/place/phys_opt/route all with `-directive Explore`)
   - Strategy **Performance_ExplorePostRoutePhysOpt** (the same plus a post-route phys_opt)
3. Tick **Launch runs**, Finish. Both run in parallel.
4. In **Design Runs** (bottom window) compare the WNS/TNS columns.
   Reference: Explore −4.737, ExplorePostRoutePhysOpt −4.568. **The best strategy gains only ~0.33 ns of a 4.9 ns hole.**

---

## 2. CP2a: constraints only

### 2.1 Copy the project and swap the stage file

1. With `cp1` open: **File > Project > Save As…**, name `cp2a`, location `…/Design_1/gui`. Vivado opens the copy.
2. **Sources > Constraints**: right-click `cp1.xdc` > **Remove File from Project** (it only removes it from the project, not from disk).
3. **Add Sources > constraints > Add Files**: `xdc/cp2a.xdc`, untick copy. In its properties **untick Synthesis**.
4. Open `cp2a.xdc` by double-clicking. Read it section by section: each section is labelled with the problem number it answers.

### 2.2 Run and read

**Reset Runs** if Vivado asks, then **Run Implementation**, **Open Implemented Design**.

| Check | Expected (batch) | What it proves |
|---|---|---|
| Timing summary | WNS −4.924, **TNS −53.342**, **13** failing endpoints, WHS +0.093 | Only the filter still fails; the meter passes thanks to the multicycle path |
| Check Timing | `no_clock` **0**, no missing input/output delays | Nothing is unchecked any more |
| **Reports > Timing > Report Clock Interaction** | `v_clk → clk_200`: Asynchronous Groups. `clk_200 ↔ clk_led`: Timed. `v_clk → clk_led`: **Timed** | The "constraint order" finding: `clk_led` is created after `set_clock_groups`, so it isn't in the group |
| **Reports > Timing > Report CDC** | Switch/button crossings listed | The tool sees the async inputs |
| Tcl console: `report_exceptions -name exc` | The multicycle and false paths, none "ignored" | Every constraint found its cells |

### 2.3 The hold trap (what-if, report only)

In the **Tcl Console** (bottom of the window), paste one line at a time:

```tcl
set f [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}]
set t [get_pins {u_meter/acc_reg_reg[*]/D}]
report_timing -delay_type min -from $f -to $t -name hold_correct
reset_path -hold -from $f -to $t
report_timing -delay_type min -from $f -to $t -name hold_trap
```

- `hold_correct`: slack ≈ **+0.263 ns**, requirement 0 ns.
- `hold_trap`: slack ≈ **−14.803 ns**, requirement **15 ns**. That is `-setup 4` without `-hold 3`.

This only changes the constraints held in memory. **When you close the design, click Don't Save.** Otherwise Vivado deletes your `-hold 3` from `cp2a.xdc`.

---

## 3. CP2b: clock enable instead of a counter clock

1. From `cp2a`: **File > Project > Save As…** `cp2b`.
2. **Sources**: right-click `rtl/v1/led_bar.v` > **Remove File from Project**. **Add Sources > design sources**: `rtl/v1_1/led_bar.v` (untick copy).
3. Constraints: remove `cp2a.xdc`, add `cp2b.xdc`, untick Synthesis.
4. Run Implementation, open it.

| Check | Expected |
|---|---|
| Timing summary | WNS −5.024, TNS −53.615, 13 failing endpoints (all filter), WHS +0.170 |
| Report Clock Interaction | Only two rows: `clk_200 → clk_200` Timed, `v_clk → clk_200` Asynchronous Groups. **The extra clock domain is gone** |

Before you run it, compare the two files: **right-click `led_bar.v` > Open File** in both projects, or on the Mac `diff rtl/v1/led_bar.v rtl/v1_1/led_bar.v`.

---

## 4. CP3: RTL fixes, ILA and bitstream

### 4.1 Copy and swap to RTL v2

1. From `cp2b`: **Save As…** `cp3`.
2. Remove `rtl/v1/top.v`, `rtl/v1/clk_rst.v`, `rtl/v1/fir8.v`, `rtl/v1_1/led_bar.v`.
3. Add `rtl/v2/top.v`, `clk_rst.v`, `fir8.v`, `led_bar.v`, `in_sync.v` (untick copy). Check `top` is still the top.
4. Constraints: remove `cp2b.xdc`, add `cp3.xdc`, untick Synthesis.

### 4.2 Make a separate file for the ILA (protects the repo files)

The ILA wizard writes its cores into the **target** constraints file. Give it its own file:

1. **Add Sources > constraints > Create File**, name `debug`, location **`<Local to Project>`**. Finish.
2. Right-click `debug.xdc` > **Set as Target Constraint File**.

### 4.3 Synthesize and add the ILA

1. **Run Synthesis**, then **Open Synthesized Design**.
2. **Tools > Set Up Debug… > Next.** The list already shows the nets marked `(* mark_debug *)` in `rtl/v2/top.v`: `sample[7:0]` and `y[12:0]`. Clock domain: **clk_200**. Next.
3. **Sample of data depth: 4096**. Leave advanced trigger and capture control off. Next, Finish.
4. **File > Save Constraints** (this time it is right: it saves into `debug.xdc`, inside `gui/cp3`, not the repo).

> This is exactly what `scripts/ila.tcl` does in the batch flow.

### 4.4 Implement, bitstream, read

1. **Generate Bitstream** (it runs implementation first). About 8 minutes.
2. **Open Implemented Design** > **Report Timing Summary**.

| Check | Expected (CP3 final) |
|---|---|
| Timing summary | **"All user specified timing constraints are met."** WNS **+0.281**, TNS 0, WHS **+0.049**, THS 0, WPWS **+1.116** |
| Worst setup path | Inside `dbg_hub` (the ILA's debug hub), not our design |
| Our design's own worst path | Tcl console: `report_timing -to [get_cells -hier -filter {IS_SEQUENTIAL && NAME !~ dbg_hub* && NAME !~ u_ila_0*}] -name design_only` → ≈ **+0.291 ns**, meter → LED |
| FIR path | Tcl: `report_timing -to [get_cells -hier -filter {NAME =~ u_fir/* && IS_SEQUENTIAL}] -name fir` → ≈ **+0.631 ns**, into a DSP48 |
| Recovery / removal | Timing Summary > **Other Path Groups > \*\*async_default\*\*** → recovery ≈ +0.484, removal ≈ +0.325 ns (reset bridge output to every CLR pin) |
| Utilisation | **Reports > Report Utilization**: about 1229 LUTs, 2010 FFs, 12 DSPs, 2.5 BRAM |
| Methodology | `SYNTH-9` (multipliers in LUTs) is **gone** |

The bitstream and probe file are in `gui/cp3/cp3.runs/impl_1/top.bit` and `top.ltx`.

### 4.5 Optional: see attempt 1 fail

In a **copy** of `rtl/v2/fir8.v` (never the repo file), delete the `(* use_dsp = "yes" *)` line, use that copy in a `cp3_attempt1` project, and run. Expect WNS ≈ −0.147, warning SYNTH-9, and the worst path tap → `p_reg` built from LUTs and carries.

---

## 5. The ZedBoard demo (Hardware Manager)

1. **Board:** boot-mode jumpers JP7–JP11 to **GND (JTAG)**. Connect the micro-USB marked **PROG** to the Mac. Power on (SW8).
2. **Give the USB to the VM:** VMware Fusion > **Virtual Machine > USB & Bluetooth** > connect the **Digilent** device to the VM.
3. In Vivado: **Flow Navigator > Open Hardware Manager > Open Target > Auto Connect.** You should see `xc7z020_1` (and the ARM DAP).
4. Right-click `xc7z020_1` > **Program Device**. Bitstream: `gui/cp3/cp3.runs/impl_1/top.bit`. Debug probes: `top.ltx` from the same folder. **Program.** (Or use the batch outputs `cp3/final/top.bit` and `top.ltx`.)
5. The LEDs should show a moving level bar. Flip SW4:2 to change the noise and watch the bar change.
6. In the **hw_ila_1** window, press **Run Trigger Immediate** (the ▶ with the lightning bolt).
7. Waveform: right-click `sample` > **Radix > Signed Decimal**, then **Waveform Style > Analog**. Same for `y`.
8. Captures for the slides:
   - SW1:0 = **01** (smooth), SW4:2 = **101**: noisy `sample` above a smooth `y`.
   - SW1:0 = **10** (sharp): `y` keeps only the noise around 0.
   - SW1:0 = **00** (bypass): `y` looks like `sample`.
9. **File > Export > Export Waveform** if you want the data; otherwise take a screenshot.

---

## 6. CP4: speed grade, out-of-context (the filter alone)

One project, rerun with different part and period.

1. **New project** `cp4`, RTL project, part **xc7z020clg484-1**.
2. **Add Sources**: only `rtl/v1/fir8.v` (untick copy). Set `fir8` as top.
3. **Settings > Synthesis**: in **Options**, set **-mode** to **out_of_context** (or type `-mode out_of_context` in **More Options**). This means "no pins, just the module".
4. **Add Sources > constraints > Create File** `ooc_clk`, location **`<Local to Project>`**. Open it and type one line, then save:

   ```tcl
   create_clock -name clk -period 5.000 [get_ports clk]
   ```

5. **Settings > Implementation > Strategy: Performance_ExplorePostRoutePhysOpt** (same as the batch CP4).
6. **Run Implementation**, open it, Report Timing Summary. Note WNS, and in Path 1 the **logic vs net** delay and logic levels.
7. For each next point: edit the period in `ooc_clk.xdc`, and/or change the part (**Settings > General > Project device**: `xc7z020clg484-3`), then **Reset Runs** and run again.

Expected (batch reference):

| Period | `-1` WNS | `-3` WNS |
|---|---|---|
| 5.0 ns (200 MHz) | −4.985 | −2.353 |
| 7.5 ns | | +0.058 (‑3 limit) |
| 8.5 ns | **−1.449** | **+0.679** ← only `-3` passes |
| 10.0 ns | −0.167 | |
| 10.5 ns | +0.019 (‑1 limit) | |

Tip: **Flow > Create Runs** can make several implementation runs at once, each with its own part, so `-1` and `-3` run side by side. Run at most **two** at a time on VM 1.

---

## 7. Simulation in the GUI (optional)

1. In `cp1` (v1) or `cp3` (v2): **Add Sources > Add or create simulation sources**: `sim/tb_fir.v`. Right-click `tb_fir` under **Simulation Sources** > **Set as Top**.
2. **Run Simulation > Run Behavioral Simulation**, then **Run All**.
3. Add `sample` and `y` to the wave window, set both to **Signed Decimal + Analog**. Mode changes at sample 1000 (smooth) and 2000 (sharp).
4. In `cp3` you will see `y` appear **3 cycles later** than in `cp1`: the pipeline latency. The automatic proof (0 mismatches in 2941 cycles) is `./scripts/vm.sh sim`, and CI checks the same against a golden model.

---

## 8. If something goes wrong

| Symptom | Fix |
|---|---|
| `bar_func.vh` not found | Add the include path `rtl/common` (step 1.2.4) |
| Critical warnings "No cells matched `u_meter/…`" or similar in synthesis | The stage file is used in synthesis. Untick **Synthesis** in its properties |
| `div_reg_reg` not found in CP2b/CP3 | You still have `cp2a.xdc` in the project; remove it |
| Vivado asks to save constraints after you typed Tcl commands | **Don't Save**, unless you are in step 4.3 with `debug.xdc` as target |
| Numbers a little different from `metrics.csv` | Normal for project mode (see the top of this file). Big differences mean a wrong file or the stage file is in synthesis |
| Hardware Manager finds no target | USB not passed to the VM (step 5.2), or the board is not powered / jumpers not on JTAG |
| VM network drops | Don't run more than 2 implementations at once |
