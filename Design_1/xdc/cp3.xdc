## cp3.xdc - Checkpoint 3 (RTL v2: pipeline, reset bridge, synchronisers).
## Read after synthesis, on top of board.xdc. Same as cp2b.xdc plus the reset
## bridge false paths and IOB TRUE on the LED registers.

## ===== Clock name ===========================================================
create_generated_clock -name clk_200 [get_pins u_clk/u_mmcm/CLKOUT0]

## ===== Problems 5 and 6: I/O against the virtual clock =======================
create_clock -name v_clk -period 10.000
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst}]
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]

## LEDs: human-read outputs, no timing requirement
set_false_path -to [get_ports {led[*]}]
## LED register placed inside the I/O block: short, repeatable pin timing
set_property IOB TRUE [get_cells {u_led/led_reg[*]}]

## ===== Problem 4: reset bridge ===============================================
## Only the button -> bridge path is excluded. Everything AFTER the bridge
## (rst_sync_reg[1] -> every CLR pin) keeps full recovery/removal checks.
set_false_path -from [get_ports btn_rst] -to [get_cells {u_clk/rst_sync_reg[*]}]
## MMCM LOCKED is also asynchronous to clk_200 and only feeds the same bridge
set_false_path -from [get_pins u_clk/u_mmcm/LOCKED] -to [get_cells {u_clk/rst_sync_reg[*]}]

## ===== Problem 3: level meter multicycle path ==============================
## x_reg and acc_reg load ONLY when ce4 = 1 (every 4th clk_200 cycle), so data
## launched at ce4 edge k is captured at ce4 edge k+4: a true 20 ns budget.
## -to the D pins only: the ce4 -> CE path stays a normal 1-cycle path.

set mcp_from [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}]
set mcp_to   [get_pins  {u_meter/acc_reg_reg[*]/D}]

set_multicycle_path -setup 4 -from $mcp_from -to $mcp_to
## Without the next line the hold check moves to edge 3 -> large hold violation
## ("hold trap": -14.803 ns, see cp2/cp2a/hold_trap.txt)
set_multicycle_path -hold  3 -from $mcp_from -to $mcp_to
