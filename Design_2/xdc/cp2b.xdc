## cp2b.xdc - Checkpoint 2b (RTL v1.1, clock enable instead of gated clock). Read after synthesis.

## ===== Problems 5 and 6: I/O against a virtual clock =========================
create_clock -name v_clk -period 10.000
set_input_delay -clock v_clk -max 2.000 [get_ports {sw[*] btn_rst btn_step}]
set_input_delay -clock v_clk -min 0.500 [get_ports {sw[*] btn_rst btn_step}]
set_clock_groups -name async_ext -asynchronous \
    -group [get_clocks v_clk] \
    -group [get_clocks -include_generated_clocks clk_100]

## LEDs are read by human eyes: no timing requirement
set_false_path -to [get_ports {led[*]}]
