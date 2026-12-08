# Screenshot checklist

The GUI steps to reach each view (projects, reports, Hardware Manager) are in [../VIVADO_GUI_GUIDE.md](../VIVADO_GUI_GUIDE.md).

Every image referenced in [`../REPORT.md`](../REPORT.md). Save each one as a PNG in this folder under the exact file name below, and the report will show it with no edits.

**Naming:** `<checkpoint>_<what>.png`. Checkpoints are `cp1`, `cp2a`, `cp2b`, `cp3` and `cp4`; `design_` and `board_` are for images that don't belong to one run.

**GUI setup (Vivado 2019.1 on VM 1):**
1. Run `ssh -X edavm` (XQuartz must be running on the Mac).
2. `cd /home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_1`, then `vivado &`.
3. In the Tcl console, run `open_checkpoint <run>/post_route.dcp`.

The `.dcp` files exist only on the VM, because `vm.sh pull` skips them.

**Slides:**
- S1 = CP1 architecture and baseline
- S2 = CP2 constraints, CDC and multicycle path
- S3 = CP3 RTL v2 and board closure
- S4 = CP4 speed grade

| Done | File | What it shows | Exact capture steps | Slide |
|---|---|---|---|---|
| [ ] | `design_block_diagram.png` | Block diagram with the 6 yellow problem markers | Open `../../../docs/Design_Explainer.html` (or `../STA_Dashboard.html`, section "Where the six problems live") in a browser and capture the diagram | S1 |
| [ ] | `cp1_timing_summary.png` | CP1 Default Design Timing Summary: WNS -4.896, TNS -146.524, 45 failing endpoints | `open_checkpoint cp1/default/post_route.dcp`, then **Reports > Timing > Report Timing Summary**, OK. Capture the "Design Timing Summary" pane | S1 |
| [ ] | `cp1_check_timing_noclock.png` | `no_clock`: the 8 `u_led/led_reg[*]/C` pins | Same checkpoint. In the Timing Summary window, open **Check Timing > no_clock** (or **Reports > Timing > Check Timing**) and expand the list | S1 |
| [ ] | `cp1_fir_critpath_schematic.png` | The FIR critical path as a chain of LUTs and CARRY4s (14 levels) | Same checkpoint. In the Timing Summary, go to **Intra-Clock Paths > clk_200_unbuf > Setup** and select Path 1 (`tap_reg[6][1]` -> `y_out_reg[12]`), then press **F4** (Schematic) | S1 |
| [ ] | `cp1_fir_critpath_device.png` | The same path on the die: short and local, so the delay is logic, not distance | With Path 1 still selected, open **Window > Device** and zoom to the highlighted route (around SLICE_X105Y74) | S1 |
| [ ] | `cp2a_clock_interaction.png` | Clock matrix: v_clk -> clk_200 "Asynchronous Groups"; clk_200 <-> clk_led "Timed"; v_clk -> clk_led "Timed" (the constraint-order finding) | `open_checkpoint cp2/cp2a/post_route.dcp`, then **Reports > Timing > Report Clock Interaction**, OK | S2 |
| [ ] | `cp2a_hold_trap.png` | Hold trap: WHS -14.803 ns, Requirement 15.000 ns on `acc_reg_reg[3]` -> `acc_reg_reg[4]` | Same checkpoint. In the Tcl console run `reset_path -hold -from [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}] -to [get_pins {u_meter/acc_reg_reg[*]/D}]`, then **Reports > Timing > Report Timing Summary**. Capture the Hold column and Path 1 with "Requirement 15.000ns" | S2 |
| [ ] | `cp2b_clock_interaction.png` | Only 2 rows left: clk_200 -> clk_200 Timed, v_clk -> clk_200 Asynchronous Groups | `open_checkpoint cp2/cp2b/post_route.dcp`, then **Reports > Timing > Report Clock Interaction** | S2 |
| [ ] | `cp3_timing_summary.png` | CP3 final Design Timing Summary: "All user specified timing constraints are met" | `open_checkpoint cp3/final/post_route.dcp`, then **Reports > Timing > Report Timing Summary** | S3 |
| [ ] | `cp3_fir_path_pipelined.png` | Worst FIR path after pipelining (slack, levels) | Same checkpoint. Open **Tools > Timing > Report Timing**, set To = `[get_cells u_fir/y_out_reg*]` (or leave it empty for the overall worst path), OK, and capture the path header | S3 |
| [ ] | `cp3_recovery_removal.png` | Reset-bridge path `u_clk/rst_sync_reg[1]` -> CLR: recovery and removal slack | Same checkpoint. In the Timing Summary, go to **Intra-Clock Paths > clk_200 > Recovery** (then **Removal**), select Path 1 and capture the header | S3 |
| [ ] | `cp3_ila_waveform.png` | ILA: noisy `sample` above the smooth `y`, smooth mode | Connect the board by USB-JTAG. **Flow > Open Hardware Manager > Open Target > Auto Connect**, then **Program Device** with `cp3/final/top.bit` and probes file `cp3/final/top.ltx`. Set SW1:0 = 01 and SW4:2 = 101. In `hw_ila_1`, press **Run Trigger Immediate**. Right-click each probe and choose **Radix > Signed Decimal**, then **Waveform Style > Analog** | S3 |
| [ ] | `cp3_ila_sharp.png` | ILA in sharp (high-pass) mode: `y` keeps only the noise around 0 | Same as above with SW1:0 = 10 | S3 |
| [ ] | `board_leds.png` | ZedBoard running `top.bit`, with the LED bar lit | Phone photo, ideally two side by side: SW4:2 = 000 (low noise) and 111 (high noise). Save as PNG | S3 |
| [ ] | `cp4_speedgrade_sweep.png` | WNS vs clock period for -1 and -3 (unpipelined FIR) | Fill `DATA.cp4` in `../STA_Dashboard.html`, open it in a browser and capture the "CP4: would a faster FPGA help?" section | S4 |

Tip: in Vivado use a light theme (**Tools > Settings > Display**) and zoom the font to about 120 % before capturing so the slides stay readable.
