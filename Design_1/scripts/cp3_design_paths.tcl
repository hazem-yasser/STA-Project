# cp3_design_paths.tcl - extra CP3 reports that leave out the ILA debug logic
# (in CP3 the worst path overall is inside dbg_hub, not in our design).
# Usage (Design_1/): vivado -mode batch -source scripts/cp3_design_paths.tcl
open_checkpoint cp3/final/post_route.dcp
set r cp3/final/reports

set fir    [get_cells -hier -filter {NAME =~ u_fir/* && IS_SEQUENTIAL}]
set design [get_cells -hier -filter {IS_SEQUENTIAL && NAME !~ dbg_hub* && NAME !~ u_ila_0*}]

report_timing -to $fir    -delay_type max -max_paths 5 -nworst 1 -input_pins -file $r/path_fir_setup.rpt
report_timing -to $fir    -delay_type min -max_paths 5 -nworst 1 -input_pins -file $r/path_fir_hold.rpt
report_timing -to $design -delay_type max -max_paths 10 -nworst 1 -input_pins -file $r/design_only_setup_top10.rpt
report_timing -to $design -delay_type min -max_paths 10 -nworst 1 -input_pins -file $r/design_only_hold_top10.rpt
report_utilization -hierarchical -file $r/utilization_hier.rpt

set fh [open cp3/final/design_paths.csv w]
puts $fh "scope,type,slack,datapath_ns,logic_ns,net_ns,levels,start,end"
foreach {scope cells} [list fir $fir design $design] {
    foreach t {max min} {
        set p [get_timing_paths -to $cells -delay_type $t -max_paths 1]
        set v {}
        foreach prop {SLACK DATAPATH_DELAY DATAPATH_LOGIC_DELAY DATAPATH_NET_DELAY LOGIC_LEVELS STARTPOINT_PIN ENDPOINT_PIN} {
            lappend v [get_property $prop $p]
        }
        puts $fh [join [concat $scope [expr {$t eq "max" ? "setup" : "hold"}] $v] ,]
    }
}
close $fh
puts "### DESIGN_PATHS done"
