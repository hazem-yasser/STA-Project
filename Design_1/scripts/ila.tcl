# ila.tcl - insert an ILA on the nets marked (* mark_debug *) in rtl/v2/top.v
#   probe0 = sample[7:0]  (noisy input of the filter)
#   probe1 = y[12:0]      (filtered output)
# Sampled on clk_200, 4096 samples deep. Run right after synth_design.

proc bus_nets {name} { return [lsort -dictionary [get_nets -hier -filter "NAME =~ ${name}\[*\] && MARK_DEBUG == 1"]] }

create_debug_core u_ila_0 ila
set_property C_DATA_DEPTH          4096  [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES   0     [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN           false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN          false [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER         false [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU     true  [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 1     [get_debug_cores u_ila_0]

set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets clk_200]

set s [bus_nets sample]
set_property port_width [llength $s] [get_debug_ports u_ila_0/probe0]
connect_debug_port u_ila_0/probe0 $s

create_debug_port u_ila_0 probe
set y [bus_nets y]
set_property port_width [llength $y] [get_debug_ports u_ila_0/probe1]
connect_debug_port u_ila_0/probe1 $y

set_property C_CLK_INPUT_FREQ_HZ  200000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false     [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN    1         [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets clk_200]

puts "### ILA: probe0 [llength $s] bits, probe1 [llength $y] bits"
