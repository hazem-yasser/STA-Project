# ila.tcl - ILA on the nets marked (* mark_debug *) in rtl/v2/top.v, on the CPU clock.
#   probe0 = pc[31:0]   probe1 = instr[31:0]   probe2 = alu_y[31:0]
#   probe3 = wb_data[31:0]   probe4 = rf_we   probe5 = ce
# 1024 samples deep. Run right after synth_design (flow.tcl).

proc dbg_nets {name} {
    set n [lsort -dictionary [get_nets -quiet -filter "NAME =~ ${name}\[*\] && MARK_DEBUG == 1"]]
    if {[llength $n] == 0} { set n [get_nets -filter "NAME == $name && MARK_DEBUG == 1"] }
    return $n
}

create_debug_core u_ila_0 ila
set_property C_DATA_DEPTH          1024  [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES   0     [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN           false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN          false [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER         false [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU     true  [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 1     [get_debug_cores u_ila_0]

set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets clk]

set i 0
foreach sig {pc instr alu_y wb_data rf_we ce} {
    if {$i > 0} { create_debug_port u_ila_0 probe }
    set n [dbg_nets $sig]
    set_property port_width [llength $n] [get_debug_ports u_ila_0/probe$i]
    connect_debug_port u_ila_0/probe$i $n
    puts "### ILA probe$i = $sig ([llength $n] bits)"
    incr i
}

set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN    1     [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets clk]
