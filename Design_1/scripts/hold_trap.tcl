# hold_trap.tcl - CP2a extra: what happens if we forget "-hold 3"?
# 1) report the meter hold path with the correct constraints (-setup 4 -hold 3)
# 2) remove ONLY the -hold exception (reset_path) -> "setup-only" mistake
# 3) report the same path again: the hold check moved to edge 3 (~15 ns)
# Report-only: the routed design is unchanged, so this is a fair what-if.

set f [get_cells {u_meter/x_reg_reg[*] u_meter/acc_reg_reg[*]}]
set t [get_pins  {u_meter/acc_reg_reg[*]/D}]
set r $OUT/reports

report_timing -delay_type min -from $f -to $t -max_paths 3 -input_pins -file $r/hold_mcp_correct.rpt

if {[catch {reset_path -hold -from $f -to $t} e]} {
    puts "reset_path failed ($e), falling back to -hold 0"
    set_multicycle_path -hold 0 -from $f -to $t
}
report_timing -delay_type min -from $f -to $t -max_paths 3 -input_pins -file $r/hold_trap_setup_only.rpt
report_timing_summary -no_detailed_paths -file $r/hold_trap_timing_summary.rpt

set p [get_timing_paths -delay_type min -from $f -to $t -max_paths 1]
puts "### HOLD_TRAP worst hold slack with -setup 4 only: [get_property SLACK $p]"
set fh [open $OUT/hold_trap.txt w]
puts $fh "worst_hold_slack_setup_only,[get_property SLACK $p]"
close $fh
