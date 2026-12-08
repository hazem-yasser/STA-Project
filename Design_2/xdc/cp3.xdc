## cp3.xdc - Checkpoint 3 (RTL v2: MMCM CPU clock, reset bridge, synchronisers,
## LUTRAM data memory). Read after synthesis, on top of board.xdc.
## Same as cp2b.xdc plus: clock name, IOB on the LEDs, reset-bridge false paths.
## There is NO multicycle path: every CPU path really is a one-cycle path.

## ===== Clock name ===========================================================
## Vivado already knows the MMCM output (1000 MHz / DIV); we only give it a name.
create_generated_clock -name clk_cpu [get_pins u_clk/u_mmcm/CLKOUT0]

## ===== Problems 5 and 6: I/O against the virtual clock =======================
create_clock -name v_clk -period 10.000
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst btn_step}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst btn_step}]
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]

## LEDs: human-read outputs, no timing requirement
set_false_path -to [get_ports {led[*]}]
## LED register inside the I/O block: short, repeatable pin timing
set_property IOB TRUE [get_cells {led_reg[*]}]

## ===== Problem 4: reset bridge ===============================================
## Only the paths INTO the bridge are cut. rst_sync_reg[1] -> every CLR pin
## keeps full recovery/removal checks.
set_false_path -from [get_ports btn_rst]             -to [get_cells {u_clk/rst_sync_reg[*]}]
## (MMCM LOCKED needs no line: it is not a timing startpoint, so it is never timed.
##  An earlier "set_false_path -from u_mmcm/LOCKED" here was rejected by Vivado with
##  CRITICAL WARNING 18-513 "no valid startpoints" and had no effect on CP3 div20.)
