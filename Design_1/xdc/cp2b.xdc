## cp2b.xdc - Checkpoint 2b (RTL v1.1: LED bar uses a clock enable).
## Read after synthesis, on top of board.xdc. Same as cp2a.xdc WITHOUT the
## counter-made LED clock (that clock no longer exists in the RTL).

## ===== Clock name ===========================================================
## Readable name for the MMCM output (Vivado auto-derives it; this renames it)
create_generated_clock -name clk_200 [get_pins u_clk/u_mmcm/CLKOUT0]

## ===== Problem 6: I/O described against a VIRTUAL clock ======================
## v_clk = the clock of the "outside world" (here: a human / board buttons).
create_clock -name v_clk -period 10.000

## Switches and reset button: assumed 0.5..2.0 ns external delay (teaching values)
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst}]

## ===== Problem 5: the outside world is asynchronous ==========================
## No phase relation with our MMCM clocks: declare them asynchronous.
## Timing is cut, report_cdc still analyses the crossing.
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]

## ===== Problem 6: LED outputs ================================================
## LEDs are read by a human eye, not sampled by another chip -> no timing needed.
set_false_path -to [get_ports {led[*]}]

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
