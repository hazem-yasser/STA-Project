## cp2a.xdc - Checkpoint 2a (RTL v1, constraints only). Read after synthesis.
## Note: the gated CPU clock (clk & enable in a LUT) needs NO constraint -
## Vivado propagates clk_100 through the LUT by itself. Constraints cannot
## make a gated clock safe; that is fixed in RTL (v1.1, clock enable).

## ===== Problems 5 and 6: I/O against a virtual clock =========================
create_clock -name v_clk -period 10.000
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst btn_step}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst btn_step}]
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]

## LEDs are read by human eyes: no timing requirement
set_false_path -to [get_ports {led[*]}]
