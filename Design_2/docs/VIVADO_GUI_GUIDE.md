# Doing it yourself in the Vivado GUI (Design_2: single-cycle RISC-V)

This guide repeats the Design_2 checkpoints by hand in the Vivado 2019.1 GUI on VM 1, instead of the batch scripts. Same RTL, same constraints, same part (`xc7z020clg484-1`), so you should see the same story and almost the same numbers.

> **Numbers can differ a little.** The batch flow (`scripts/flow.tcl`) is "non-project mode"; the GUI is "project mode". The steps are the same (synthesis → opt → place → phys_opt → route), but small setting differences change placement a little. A few tens of picoseconds of difference is normal. The pass/fail story never changes.

> **Where the official numbers are.** Every measured number is in [`REPORT.md`](REPORT.md) and in [`STA_Dashboard.html`](STA_Dashboard.html). This guide only repeats numbers that are already written in `REPORT.md`. Today that means **CP1 Default** and **CP3 at 50 MHz**. The other runs (CP1 Explore / ExplorePostRoutePhysOpt, CP2a, CP2b, CP4) are listed there as scheduled; when you do them in the GUI, write down your own numbers and compare them with `REPORT.md` once the batch results are added.

**Time needed:** about 15 minutes per checkpoint (the CPU is small; each implementation takes a few minutes), plus the board session.

**There is no CI in Design_2, on purpose.** The proof that the CPU works is the local simulation `sim/run_sim.sh` on the Mac (section 7). Run it and see **"ALL PASS: 0 mismatches"** before you spend time in Vivado.

---

## 0. Before you start (once)

### 0.1 Send the latest files to the VM

From `Design_2/` on the Mac:

```bash
./scripts/vm.sh push
```

That copies `rtl/`, `xdc/`, `scripts/`, `sim/` and **`sw/`** to `/home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_2` on the VM. The `sw/` folder matters: it contains `sw/demo.hex`, the program that is loaded into the instruction ROM (see section 1).

### 0.2 Open Vivado on the VM desktop

Work in the VMware window, not over SSH. Open a terminal on the VM:

```bash
cd ~/Desktop/ITI_INTAKE47/STA_Project/Design_2
mkdir -p gui
vivado &
```

If `vivado` is not found, run `source /home/Xilinx/Vivado/2019.1/settings64.sh` first.

### 0.3 The rules for every project below

| Rule | Why |
|---|---|
| Create every project inside `Design_2/gui/` on the VM (e.g. `gui/cp1`) | `vm.sh pull` only copies `cp1 cp2 cp3 cp4 logs` back to the Mac, so the big GUI folders stay on the VM and never mix with the batch results |
| When adding files, **untick "Copy sources into project"** | The project then points at the real files, so it always uses the latest RTL/XDC after a new `vm.sh push` |
| Part: **xc7z020clg484-1** | The ZedBoard chip |
| Top module: **`top`** | Same top name in v1, v1.1 and v2 |
| No include path is needed | Design_2 has no `` `include `` lines (unlike Design_1) |
| The ROM program `sw/demo.hex` must be found by synthesis | See section 1. If it is not found, the CPU has an empty ROM and every result is wrong |
| `board.xdc` is used in synthesis **and** implementation. The stage file (`cp1/cp2a/cp2b/cp3.xdc`) is **implementation only** | This is exactly what `flow.tcl` does: it reads `board.xdc` before `synth_design` and the stage file after it, because the stage file names cells (`led_reg[*]`, `u_clk/rst_sync_reg[*]`, `u_clk/u_mmcm/CLKOUT0`) that only exist after synthesis |
| **Never click "Save Constraints"** after typing Tcl commands in an open design | Vivado would write those commands into the repo's XDC file. When asked on close, choose **Don't Save** (the only exception is the ILA step 5.3, with `debug.xdc` as target) |

Which files each checkpoint needs (this is `scripts/cfg.tcl`):

| Project | RTL files | Constraints |
|---|---|---|
| `cp1` | all six `rtl/common/*.v` (`alu`, `regfile`, `imm_gen`, `control`, `imem`, `cpu_core`) + `rtl/v1/top.v`, `rtl/v1/clk_rst.v`, `rtl/v1/dmem.v` | `board.xdc`, `cp1.xdc` |
| `cp2a` | same as cp1 | `board.xdc`, `cp2a.xdc` |
| `cp2b` | `rtl/common/*.v` + **`rtl/v1_1/top.v`** + `rtl/v1/clk_rst.v` + `rtl/v1/dmem.v` | `board.xdc`, `cp2b.xdc` |
| `cp3` | `rtl/common/*.v` + all five `rtl/v2/*.v` (`top`, `clk_rst`, `dmem`, `in_sync`, `debounce`), generic **DIV=20.0** | `board.xdc`, `cp3.xdc`, plus a new `debug.xdc` for the ILA |

---

## 1. The instruction ROM file (`sw/demo.hex`): read this first

`rtl/common/imem.v` fills the 256-word ROM like this:

```verilog
module imem #(parameter HEX = "sw/demo.hex") ( ... );
    initial $readmemh(HEX, mem);
```

The path `sw/demo.hex` is **relative**. It is relative to the folder in which synthesis runs:

- **Batch flow:** Vivado runs in `Design_2/`, so `sw/demo.hex` is found.
- **GUI project:** synthesis runs inside `gui/cpN/cpN.runs/synth_1/`. There is no `sw/` folder there, so the file is **not** found.

If the file is not found, synthesis does not stop. It prints a warning and continues with an empty ROM. The CPU then has no program, most of its logic is removed as "unused", and the timing results mean nothing. So you must fix the path, and then check it.

### 1.1 Method A (recommended, always works): copy the file into the run folder before synthesis

1. In a VM terminal, make a small Tcl file in `gui/` (it is not part of the repo):

   ```bash
   cd ~/Desktop/ITI_INTAKE47/STA_Project/Design_2
   cat > gui/copy_hex.tcl <<'EOF'
   # runs inside <project>.runs/synth_1, just before synth_design
   file mkdir sw
   file copy -force /home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_2/sw/demo.hex sw/demo.hex
   EOF
   ```

2. In each project: **Settings > Synthesis**, find the line **tcl.pre** (under the synth_design options), click **…** and pick `gui/copy_hex.tcl`. OK.

Now every synthesis run first creates `synth_1/sw/demo.hex`, so the relative path works. It also works after **Reset Runs**, because the copy is done again each time. When you use **File > Project > Save As…** the setting is copied with the project; check it once in the new project.

Only synthesis needs the file: the ROM contents are written into the LUTs during synthesis, so implementation does not read `demo.hex` again.

### 1.2 Method B (simpler, but check it): add the file to the project

1. **Add Sources > Add or create design sources > Add Files**. In the file dialog set **Files of type: All Files**, pick `sw/demo.hex`. Untick copy. Finish.
2. Vivado lists it in **Sources** under a non-HDL group (for example Memory/Data files).

Vivado can find `$readmemh` files that are part of the project, but our RTL asks for `sw/demo.hex` **with a folder name**, so this may or may not work in your setup. **Always do the check below.** If the check fails, use Method A.

### 1.3 How to check that the ROM was filled

After **Run Synthesis**:

1. Open the **synthesis log**: the **Log** tab at the bottom, or **Reports** tab > **Synthesis** > `Vivado Synthesis Report`. Use the search box (or the **Messages** tab with the filter) and look for `readmem`.
   - **Good:** the same line the batch run printed:

     ```text
     INFO: [Synth 8-3876] $readmem data file 'sw/demo.hex' is read successfully
     ```

   - **Bad:** a **warning** that Vivado **could not open** the `$readmem` data file `sw/demo.hex`. Fix the path (Method A) and run synthesis again.
2. From a VM terminal you can also search the log file directly:

   ```bash
   grep -i readmem gui/cp1/cp1.runs/synth_1/runme.log
   ```

3. **Sanity check on size:** after implementation, **Reports > Report Utilization**. The batch CP1 design uses **729 LUTs, 57 FFs, 48 LUTRAM, 1 RAMB18** (from `REPORT.md`). If your LUT count is very much smaller, the ROM is empty and the CPU was optimised away.

---

## 2. CP1: the baseline that fails (RTL v1, 100 MHz)

### 2.1 Create the project

1. **File > Project > New… > Next.**
2. Project name `cp1`, location `…/Design_2/gui`, tick **Create project subdirectory**. Next.
3. **RTL Project**, tick **Do not specify sources at this time**. Next.
4. **Parts**: search `xc7z020clg484-1` and select it. Next, Finish.

### 2.2 Add the RTL

1. **Flow Navigator > Project Manager > Add Sources > Add or create design sources > Next**.
2. **Add Files**, pick the nine CP1 RTL files from the table in 0.3 (`rtl/common/*.v` and the three `rtl/v1/*.v`).
3. **Untick "Copy sources into project"**, Finish.
4. In the **Sources** window, right-click `top` > **Set as Top** (if it isn't already bold). Check the tree: `top` > `u_clk` (clk_rst), `u_cpu` (cpu_core, with `u_imem`, `u_ctrl`, `u_imm`, `u_rf`, `u_alu`), `u_dmem` (dmem).
5. Set up the ROM file (section 1, Method A: **Settings > Synthesis > tcl.pre** = `gui/copy_hex.tcl`).

### 2.3 Add the constraints

1. **Add Sources > Add or create constraints > Add Files**: `xdc/board.xdc` and `xdc/cp1.xdc`. Untick copy. Finish.
2. Click `cp1.xdc` in **Sources > Constraints**. In **Source File Properties**, **untick Synthesis** (keep Implementation ticked). In CP1 the file is empty on purpose, but do it every time so it becomes a habit.

### 2.4 Run

1. **Flow Navigator > Run Synthesis**. When it finishes, **check the ROM message** (section 1.3).
2. **Run Implementation**. When it finishes, choose **Open Implemented Design**.

### 2.5 Read the results (this is the presentation material)

| What | Where in the GUI | What you should see (batch reference, `REPORT.md` section 4) |
|---|---|---|
| Timing summary | **Reports > Timing > Report Timing Summary**, OK | WNS **−6.162**, TNS **−275.900**, **172 of 757** failing endpoints, WHS **+0.266**, WPWS **+3.750** |
| The worst path | Timing Summary > **Intra-Clock Paths > clk_100 > Setup**, double-click **Path 1** | `u_cpu/pc_reg…` → `u_dmem/mem_reg/ADDRBWRADDR…`, requirement **5.000 ns**, data path 9.014 ns (logic 1.572 / route 7.442), 9 levels |
| Path as a schematic | Select Path 1, press **F4** | PC → instruction ROM LUTs → register file → ALU → BRAM address |
| Path on the chip | With Path 1 selected, **Window > Device** | Long routes across the chip: about 80% of the delay is routing, not logic |
| Utilisation | **Reports > Report Utilization** | 729 LUTs / 57 FFs / 48 LUTRAM / 1 RAMB18 |

### 2.6 Which instruction sets the clock (the CPU-specific report)

`scripts/reports.tcl` (proc `instr_paths`) finds the worst path for each instruction class. You can do exactly the same in the GUI. Paste these lines, one at a time, into the **Tcl Console** (bottom of the window). They only read the design; they change nothing.

```tcl
set pc  [get_cells -hier -filter {NAME =~ u_cpu/pc_reg* && IS_SEQUENTIAL}]
set rf  [get_cells -hier -filter {NAME =~ u_cpu/u_rf/* && IS_PRIMITIVE && PRIMITIVE_GROUP != LUT}]
set dm  [get_cells -hier -filter {NAME =~ u_dmem/* && IS_PRIMITIVE && PRIMITIVE_GROUP != LUT}]
set dmo [get_pins -of $dm -filter {DIRECTION == OUT}]
```

What they are:
- `$pc`: the 32 PC flip-flops.
- `$rf`: the register file memory cells (LUTRAM, `RAM32M`), not the LUTs around them.
- `$dm`: the data memory cells (CP1: the block RAM `u_dmem/mem_reg`; CP3: the LUTRAM cells).
- `$dmo`: the **output pins** of the data memory, i.e. the load data.

Now one report per class. Each `-name` opens a new result tab in the GUI:

```tcl
report_timing -delay_type max -to $pc -input_pins -name branch_jump
report_timing -delay_type max -to $dm -input_pins -name store
report_timing -delay_type max -through $dmo -to $rf -input_pins -name load
report_timing -delay_type max -to $rf -input_pins -name writeback
```

| Class | Meaning | Batch CP1 result (`REPORT.md`) |
|---|---|---|
| `branch_jump` | paths ending at the PC register (next PC) | slack −1.673, requirement 10.000 ns |
| `store` | paths ending at the data memory (address / data / write enable) | slack **−6.162**, requirement **5.000 ns** (rise → fall) |
| `load` | paths that go **through** the data memory read data into the register file | slack −0.803, requirement **5.000 ns** (fall → rise) |
| `writeback` | every path ending at the register file | slack −1.777, requirement 10.000 ns |

**If you prefer the dialog:** **Reports > Timing > Report Timing…**, tab **Targets**. The fields **Start points (From)**, **Through points** and **End points (To)** each have a **…** button that opens a Find dialog. For example, for the load class: **Through** = Find **Pins** of `u_dmem/mem_reg` with direction out; **To** = Find **Cells** with name `u_cpu/u_rf/*` that are not LUTs. Give the result a name in **Results name**. The Tcl lines above do the same thing faster, and the dialog shows the equivalent command at the bottom, so you can compare.

### 2.7 The half-cycle paths (problem 3: BRAM on the falling edge)

Open the `store` result (or Path 1 of the timing summary) and look at the top of the path report:

```text
Requirement:            5.000ns  (clk_100 fall@5.000ns - clk_100 rise@0.000ns)
```

- The address leaves the PC register on the **rising** edge (0 ns) and must reach the BRAM before its **falling** edge (5 ns). That is half of the 10 ns period.
- Now open the `load` result: it starts at `u_dmem/mem_reg/CLKARDCLK` and its requirement is again 5 ns, but **fall@5 → rise@10**.
- So one load is split into two half-period paths. This is why the store/address path is the worst path in CP1.
- In the path's **Destination Clock Path** section you can see the capture edge is the **falling** edge of `clk_100`.
- **Reports > Timing > Report Clock Interaction**: the `clk_100 → clk_100` row shows **rise - fall** in the WNS path clock edges column. Another quick way to see that the worst path is a half-cycle path.

### 2.8 The gated clock (problem 2): methodology and clock networks

| Check | Where in the GUI | Batch CP1 result (`REPORT.md`) |
|---|---|---|
| Methodology | **Reports > Report Methodology**, OK | **TIMING-14 "LUT on the clock tree" ×2** (Critical Warning). Click each one: the LUTs are `cpu_clk_BUFG_inst_i_1` and `u_dmem/mem_reg_i_1`. Also TIMING-16 ×86, TIMING-18 ×17, SYNTH-6 ×1 |
| Clock networks | **Reports > Timing > Report Clock Networks** | Under **Unconstrained Clocks**: **`btn_step`** and **`sw[7]`**, each driving 147 clock pins. Gating the clock with `sw[7] \| btn_step` turned a switch and a button into clock sources |
| Clock path in a timing path | Open any path that ends in the CPU (for example `branch_jump`) and read **Source/Destination Clock Path** | The clock goes through a LUT before the BUFG: extra insertion delay on the CPU clock |

### 2.9 check_timing, reset and I/O (problems 4 and 6)

| Check | Where in the GUI | Batch CP1 result (`REPORT.md`) |
|---|---|---|
| check_timing | Timing Summary window, left tree **Check Timing** (or **Reports > Timing > Check Timing**) | *"9 input ports with no input delay"*, *"8 ports with no output delay"* (HIGH) |
| Recovery / removal | Timing Summary > **Other Path Groups > \*\*async_default\*\*** | Nothing there: *"No timing paths found"*. The raw reset release is not checked at all |

### 2.10 Strategies (the other two CP1 runs)

These match `vm.sh run cp1 Explore` and `vm.sh run cp1 ExplorePostRoutePhysOpt`.

1. **Flow > Create Runs… > Next**, choose **Implementation**, Next.
2. Add two runs, both using `synth_1`:
   - Strategy **Performance_Explore** (our "Explore": opt/place/phys_opt/route all with `-directive Explore`).
   - Strategy **Performance_ExplorePostRoutePhysOpt** (the same plus a post-route phys_opt).
3. Tick **Launch runs**, Finish. Both run in parallel (two jobs is the VM limit).
4. In **Design Runs** (bottom window) compare the WNS/TNS columns with `impl_1` (Default).

These two runs are **scheduled** in `REPORT.md`, so there is no batch number to compare yet. The question to answer: can a strategy fix a −6 ns half-cycle problem? Write down how much each strategy gains, and compare it with the size of the hole.

---

## 3. CP2a: constraints only (still RTL v1)

### 3.1 Copy the project and swap the stage file

1. With `cp1` open: **File > Project > Save As…**, name `cp2a`, location `…/Design_2/gui`. Vivado opens the copy. Check **Settings > Synthesis > tcl.pre** still points at `gui/copy_hex.tcl`.
2. **Sources > Constraints**: right-click `cp1.xdc` > **Remove File from Project** (it only removes it from the project, not from disk).
3. **Add Sources > constraints > Add Files**: `xdc/cp2a.xdc`, untick copy. In its properties **untick Synthesis**.
4. Open `cp2a.xdc` by double-clicking. It has: a virtual clock `v_clk` with input delays on `sw[*]`, `btn_rst`, `btn_step`; async clock groups between `v_clk` and `clk_100`; a false path to `led[*]`. Note the comment at the top: **there is no constraint for the gated clock**. A constraint cannot make a gated clock safe; that is fixed in RTL (CP2b).

### 3.2 Run and read

**Reset Runs** if Vivado asks, then **Run Implementation**, **Open Implemented Design**.

| Check | Where | What to look for |
|---|---|---|
| Timing summary | Report Timing Summary | Compare WNS/TNS with CP1. The CPU datapath is unchanged, so constraints alone should not fix the half-cycle path |
| check_timing | Check Timing | The *"no input delay"* lines should be gone; the outputs now have a false path |
| Clock interaction | **Reports > Timing > Report Clock Interaction** | `v_clk → clk_100` should be **Asynchronous Groups** |
| Exceptions | Tcl console: `report_exceptions -name exc` | The LED false path and the clock groups, none "ignored" |
| Clock networks | Report Clock Networks | Are `btn_step` and `sw[7]` still listed as unconstrained clocks? (The gated clock is still in the RTL) |

The batch CP2a result is not yet in `REPORT.md`; write down what you see.

---

## 4. CP2b: clock enable instead of a gated clock (RTL v1.1)

1. From `cp2a`: **File > Project > Save As…** `cp2b`.
2. **Sources**: right-click `rtl/v1/top.v` > **Remove File from Project**. **Add Sources > design sources**: `rtl/v1_1/top.v` (untick copy). Keep `rtl/v1/clk_rst.v` and `rtl/v1/dmem.v` and all `rtl/common` files. Check `top` is still the top.
3. Constraints: remove `cp2a.xdc`, add `cp2b.xdc`, untick Synthesis.
4. Run Implementation, open it.

Before you run it, compare the two `top.v` files: **right-click `top.v` > Open File** in both projects, or on the Mac `diff rtl/v1/top.v rtl/v1_1/top.v`. The CPU now runs on the free clock and only moves when `ce = sw[7] | (btn_step & ~btn_d)` is 1.

| Check | What to look for |
|---|---|
| Report Methodology | TIMING-14 "LUT on the clock tree" should be **gone**: no LUT in the clock path any more |
| Report Clock Networks | Only `clk_100`; `btn_step` and `sw[7]` should no longer be clocks |
| Timing summary | The half-cycle store path is still there: v1.1 still uses the falling-edge BRAM (`rtl/v1/dmem.v`) and 100 MHz |

The batch CP2b result is not yet in `REPORT.md`; write down what you see.

---

## 5. CP3: RTL v2, 50 MHz, ILA and bitstream

### 5.1 Copy and swap to RTL v2

1. From `cp2b`: **Save As…** `cp3`.
2. Remove `rtl/v1_1/top.v`, `rtl/v1/clk_rst.v`, `rtl/v1/dmem.v`.
3. Add `rtl/v2/top.v`, `clk_rst.v`, `dmem.v`, `in_sync.v`, `debounce.v` (untick copy). Check `top` is still the top and the ROM setting (section 1) is still there.
4. Constraints: remove `cp2b.xdc`, add `cp3.xdc`, untick Synthesis.

### 5.2 Set the clock divider (the DIV generic)

The CPU clock is `100 MHz × 10 / DIV` (MMCM VCO 1000 MHz). The batch run `vm.sh run cp3 20` passes `-generic DIV=20.0`, which gives **50 MHz (20 ns)**.

1. **Settings > General > Generics/Parameters**, click **…** (or **+**).
2. Name **`DIV`**, value **`20.0`**. OK.

`top.v` already has `DIV = 20.0` as default, so the result is the same without this step. But do it: this is where you change the frequency later (18 = 55.56 MHz, 16 = 62.5 MHz, …). Note: the 10 ms debounce (`DB_N = 19`) was sized for 50 MHz.

### 5.3 Make a separate file for the ILA (protects the repo files)

The ILA wizard writes its cores into the **target** constraints file. Give it its own file:

1. **Add Sources > constraints > Create File**, name `debug`, location **`<Local to Project>`**. Finish.
2. Right-click `debug.xdc` > **Set as Target Constraint File**.

### 5.4 Synthesize and add the ILA

1. **Run Synthesis**, check the ROM message (section 1.3), then **Open Synthesized Design**.
2. **Tools > Set Up Debug… > Next.** The list already shows the nets marked `(* mark_debug *)` in `rtl/v2/top.v`: **`pc`, `instr`, `alu_y`, `wb_data`** (32 bits each), **`rf_we`** and **`ce`** (1 bit each).
3. **Clock domain:** all of them must use the CPU clock, the net **`clk`** (the BUFG output after the MMCM). In the synthesized design this clock does not yet have the name `clk_cpu`, because `cp3.xdc` (which names it) is implementation only; Vivado shows the name it derived from the MMCM output. If a row says "undefined", right-click it > **Select Clock Domain** and pick the net `clk`. Next.
4. **Sample of data depth: 1024** (the same as `scripts/ila.tcl`). Leave advanced trigger and capture control off. Next, Finish.
5. **File > Save Constraints** (this time it is right: it saves into `debug.xdc`, inside `gui/cp3`, not the repo).

> This is exactly what `scripts/ila.tcl` does in the batch flow.

### 5.5 Implement, bitstream, read

1. **Generate Bitstream** (it runs implementation first).
2. **Open Implemented Design** > **Report Timing Summary**.

| Check | Expected (batch CP3, `REPORT.md` section 5) |
|---|---|
| Timing summary | **"All user specified timing constraints are met."** WNS **+4.544**, TNS 0, WHS **+0.057**, THS 0, WPWS **+3.000**, 7133 setup endpoints |
| Worst setup path | The **load** path (15.322 ns), ending in the ILA capture register, because `wb_data` is probed |
| Which instruction sets the clock | Paste the same Tcl lines as in 2.6. Batch result: **load** +4.548 (data path 15.165 ns, 14 levels), store +6.164, branch/jump +8.487. All requirements are now **20.000 ns**: no more `rise - fall` |
| Half-cycle paths | Report Clock Interaction: the `clk_cpu → clk_cpu` row shows **rise - rise** (CP1 showed rise - fall) |
| Methodology | **Reports > Report Methodology**: **TIMING-14 is gone**. Remaining: PDRC-190 ×10 (all in `dbg_hub`) and LUTAR-1 ×6 (5 in `dbg_hub`, 1 is our `btn_rst \| ~locked` driving the reset bridge's asynchronous set: the intended async assert) |
| Clock networks | Report Clock Networks: the **Unconstrained Clocks** section is empty. Only constrained clocks are listed: `clk_100` (the CPU clock `clk_cpu` comes from it through the MMCM), `v_clk`, and the JTAG clock of the ILA debug hub |
| check_timing | 0 inputs without input delay, 0 outputs without output delay. Only the expected MEDIUM line: *"8 ports with no output delay but user has a false path constraint"* |
| Recovery / removal | Timing Summary > **Other Path Groups > \*\*async_default\*\*** → **+13.475 / +0.351 ns** over 160 endpoints (reset bridge output to every CLR pin) |
| Utilisation | **Reports > Report Utilization** (and **Hierarchical**): 2321 LUTs (399 as memory), 2583 FFs, 4 RAMB36, 1 MMCM, 0 DSP. The CPU core alone is only 711 LUTs and 32 FFs (the PC) |

**Our design's worst path without the ILA:** the `load` result from 2.6 already ends at the register file, not in the ILA. You can also run:

```tcl
report_timing -to [get_cells -hier -filter {IS_SEQUENTIAL && NAME !~ dbg_hub* && NAME !~ u_ila_0*}] -name design_only
```

The bitstream and probe file are in `gui/cp3/cp3.runs/impl_1/top.bit` and `top.ltx`. The batch versions are in `cp3/div20/top.bit` and `top.ltx` (on the VM, and on the Mac after `./scripts/vm.sh pullbit`).

---

## 6. The ZedBoard demo (Hardware Manager)

### 6.1 Program the board

1. **Board:** boot-mode jumpers JP7–JP11 to **GND (JTAG)**. Connect the micro-USB marked **PROG** to the Mac. Power on (SW8).
2. **Give the USB to the VM:** VMware Fusion > **Virtual Machine > USB & Bluetooth** > connect the **Digilent** device to the VM.
3. In Vivado: **Flow Navigator > Open Hardware Manager > Open Target > Auto Connect.** You should see `xc7z020_1` (and the ARM DAP).
4. Right-click `xc7z020_1` > **Program Device**. Bitstream: `top.bit`. Debug probes file: **`top.ltx` from the same folder** (both must come from the same run). **Program.**

### 6.2 Board controls (from `README.md`)

| Control | Function |
|---|---|
| SW7 | run (1) / step (0) |
| BTNC | one instruction per press, in step mode |
| SW6:SW5 | LED view: 00 program output, 01 PC[9:2], 10 ALU result, 11 instruction[31:24] |
| SW4:SW0 | `n` for the Fibonacci program |
| BTND | reset |

### 6.3 Run mode: the program output

1. SW7 = **1** (run), SW6:SW5 = **00**.
2. Set `n` on SW4:SW0. The LEDs show the low 8 bits of fib(n). Example: SW4:0 = `01010` (n = 10) → fib(10) = 55 = `0011_0111` on LD7..LD0.
3. Change `n`: the program starts again about every 0.25 s, so the LEDs follow.

### 6.4 Step mode: watch the PC on the LEDs

1. SW7 = **0** (step), SW6:SW5 = **01** (SW6 down, SW5 up): the LEDs show **PC[9:2]**, i.e. the instruction number (PC / 4).
2. Press **BTND** (reset): PC = 0, all LEDs off.
3. Press **BTNC** once per instruction. The LEDs count 1, 2, 3, … Thanks to the debounce, one press = exactly one step.
4. Follow `sw/demo.s`: instruction 0 is `lui`, 1 is `lw` (read the switches), 2–6 set up the loop, 7 is the loop test `bge`, 8–14 the loop body, and 14 (`j loop`) jumps back to 7. With a small `n` (e.g. SW4:0 = `00010`) you soon see it leave the loop to instruction 15 (`done`).
5. SW6:SW5 = **10** shows the ALU result, **11** the top 8 bits of the instruction (the opcode area), at the same step.

### 6.5 ILA: capture the CPU at a chosen PC

1. In the **hw_ila_1** window, **Trigger Setup** > **+** > add the probe **`pc`**.
2. Operator **`==`**, radix **[H] Hex**, value **`0000003C`**. Address `0x3C` is the label `done` in `demo.s` (instruction 15): right after the loop, before the load.
3. In **Settings** (ILA window), set **Trigger position in window** to about **100**, so you also see some cycles before the trigger.
4. SW7 = 1 (run). Press **Run Trigger** (▶). It fires once per program loop.
5. In the waveform, right-click `pc`, `instr`, `alu_y`, `wb_data` > **Radix > Hexadecimal**. Read the instructions after the trigger:
   - `pc = 0x3C`: `sw t1, 0(t4)`, stores fib(n) into data memory.
   - `pc = 0x40`: `lw a0, 0(t4)`, **the load** (the slowest instruction in STA). `rf_we = 1` and `wb_data` = fib(n), e.g. `0x37` for n = 10.
   - `pc = 0x44`: `sw a0, 0(s0)`, `alu_y = 0x80000000` (the LED register address).
   - Then the delay loop (`pc = 0x50`, `0x54` repeating).
6. **`ce`** is 1 every cycle in run mode.

**Step mode with the ILA:** SW7 = 0, trigger on **`ce == 1`** instead of the PC, press **Run Trigger**, then press BTNC once. The capture shows exactly one cycle with `ce = 1`, and `pc` changes by one instruction right after it.

**Export:** **File > Export > Export Waveform** if you want the data; otherwise take a screenshot.

---

## 7. Simulation (on the Mac, not in Vivado)

The real verification is `sim/run_sim.sh`. It uses **iverilog** and runs on the **Mac**, not on the VM:

```bash
bash sim/run_sim.sh
```

It assembles `sw/demo.s` and `sw/test_all.s` with `sw/rvasm.py`, runs the CPU with the v1 dmem and the v2 dmem in iverilog (`sim/tb_cpu.v`), and compares every register write and every store with the Python reference model `sw/iss.py`. The result goes to `sim/sim_result.txt`; it must end with **"ALL PASS: 0 mismatches"**. (`./scripts/vm.sh sim` is not used for Design_2.)

### 7.1 Optional: the same testbench in Vivado xsim

1. In `cp1` (v1 dmem) or `cp3` (v2 dmem): **Add Sources > Add or create simulation sources**: `sim/tb_cpu.v` (untick copy). Right-click `tb_cpu` under **Simulation Sources** > **Set as Top**.
2. `tb_cpu` has the same relative-path problem as section 1 (`HEX = "sw/test_all.hex"`), because xsim runs in `cpN.sim/sim_1/behav/xsim/`. Here `HEX` is a parameter of the **top** of the simulation, so you can override it: **Settings > Simulation > Generics/Parameters**: `HEX` = `"/home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_2/sw/test_all.hex"` and `CYCLES` = `120`.
3. **Run Simulation > Run Behavioral Simulation**, then **Run All**. The testbench stops by itself after `CYCLES` clocks.
4. The **Tcl Console** prints the trace: `R pc instr rd value` for each register write and `S addr value` for each store. Add `u_cpu/pc`, `instr`, `alu_y`, `wb_data` to the wave window if you want to see it.
5. To compare by hand, run on the Mac `python3 sw/iss.py sw/test_all.hex 120 0x9a`: the lines must be the same.

The ROM inside `cpu_core` is also loaded by `$readmemh(HEX)`, but in `tb_cpu` the `HEX` value is passed down from the testbench, so this one setting is enough.

---

## 8. Where the results are

| What | Where |
|---|---|
| All measured numbers, problems and fixes | [`docs/REPORT.md`](REPORT.md) |
| The same as a page with charts | [`docs/STA_Dashboard.html`](STA_Dashboard.html) |
| Batch reports per run | `cp1/default/reports/`, `cp3/div20/reports/` (full `.rpt` files) |
| One line of key numbers per run | `cp1/default/metrics.csv`, `cp3/div20/metrics.csv` |
| Worst path per instruction class | `cp1/default/instr_paths.csv`, `cp3/div20/instr_paths.csv` (and `reports/instr_paths.rpt`) |
| Simulation result | `sim/sim_result.txt` |

Fmax values in `REPORT.md` section 6 are **estimates** and are labelled so. Do not present your GUI numbers as the official ones; the official ones come from the batch runs.

---

## 9. If something goes wrong

| Symptom | Fix |
|---|---|
| Synthesis warns it could not open the `$readmem` data file `sw/demo.hex` | Section 1, Method A (`tcl.pre` hook). Then **Reset Runs** and synthesise again |
| Very few LUTs, timing "passes" easily, board does nothing | The ROM is empty. Check the `readmem` line in the synthesis log (section 1.3) |
| Critical warnings "No cells matched `led_reg[*]`" / `u_clk/rst_sync_reg[*]` / `u_clk/u_mmcm/CLKOUT0` in synthesis | The stage file is used in synthesis. Untick **Synthesis** in its properties |
| `u_clk/u_mmcm` or `rst_sync_reg` not found in CP2a/CP2b | You have `cp3.xdc` in a v1/v1.1 project; use the matching stage file |
| Both `rtl/v1/top.v` and `rtl/v1_1/top.v` (or a v1 and a v2 file) in one project | Two modules with the same name. Keep exactly the files from the table in 0.3 |
| Vivado asks to save constraints after you typed Tcl commands | **Don't Save**, unless you are in step 5.4 with `debug.xdc` as target |
| Numbers a little different from `metrics.csv` / `REPORT.md` | Normal for project mode (see the top of this file). Big differences mean a wrong file, an empty ROM, or the stage file in synthesis |
| Set Up Debug shows fewer than six probe groups | You opened the v1/v1.1 design: only `rtl/v2/top.v` has `mark_debug` |
| Hardware Manager finds no target | USB not passed to the VM (step 6.1.2), or the board is not powered / jumpers not on JTAG |
| ILA "debug hub core was not detected" | `top.ltx` and `top.bit` from different runs, or the board was reset while programming. Program both again from the same folder |
| BTNC does nothing | SW7 must be 0 (step mode). In run mode the CPU already moves every cycle |
| VM network drops | Don't run more than 2 implementations at once |
