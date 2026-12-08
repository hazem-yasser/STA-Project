# flow.tcl - non-project Vivado flow shared by every checkpoint.
# The caller sets these variables, then sources this file (run from Design_2/):
#   OUT       output dir (e.g. cp1/default)
#   PART      e.g. xc7z020clg484-1
#   TOP       top module name
#   RTL       list of Verilog files
#   IMPL_XDC  the stage XDC (xdc/cp1|cp2a|cp2b|cp3.xdc), applied AFTER synthesis
#   GENERICS  optional list for synth_design -generic (e.g. DIV=20.0)
#   STRAT     Default | Explore | ExplorePostRoutePhysOpt
#   ILA       0/1   insert ILA on MARK_DEBUG nets (CP3)
#   BIT       0/1   write bitstream (CP3)
#   OOC       0/1   out-of-context (CP4: no pins, clock on a port)
#   OOC_PERIOD clock period in ns when OOC = 1
#   EXTRA_REPORTS optional Tcl file sourced after the standard reports

foreach {v d} {ILA 0 BIT 0 OOC 0 IMPL_XDC {} EXTRA_REPORTS {} STRAT Default GENERICS {}} {
    if {![info exists $v]} { set $v $d }
}
file mkdir $OUT/reports
set t0 [clock seconds]
puts "### RUN $OUT  part=$PART strat=$STRAT"

create_project -in_memory -part $PART
foreach f $RTL { read_verilog $f }

if {$OOC} {
    synth_design -top $TOP -part $PART -mode out_of_context -include_dirs rtl/common
    create_clock -name clk -period $OOC_PERIOD [get_ports clk]
} else {
    read_xdc xdc/board.xdc   ;# pins + 100 MHz board clock, every run
    set g {}
    foreach x $GENERICS { lappend g -generic $x }
    synth_design -top $TOP -part $PART -include_dirs rtl/common {*}$g
}

foreach x $IMPL_XDC { read_xdc $x }
if {$ILA} {
    # the ILA is a bonus: if inserting it fails, remove it and keep the timing run
    if {[catch {source scripts/ila.tcl} e]} {
        puts "WARN: ILA not inserted: $e"
        catch {delete_debug_core [get_debug_cores u_ila_0]}
        set ILA 0
    }
}

write_checkpoint -force $OUT/post_synth.dcp
report_timing_summary -no_detailed_paths -file $OUT/reports/synth_timing_summary.rpt
report_utilization -file $OUT/reports/synth_utilization.rpt

switch -- $STRAT {
    Default {
        opt_design
        place_design
        phys_opt_design
        route_design
    }
    Explore {
        opt_design      -directive Explore
        place_design    -directive Explore
        phys_opt_design -directive Explore
        route_design    -directive Explore
    }
    ExplorePostRoutePhysOpt {
        opt_design      -directive Explore
        place_design    -directive Explore
        phys_opt_design -directive Explore
        route_design    -directive Explore
        phys_opt_design -directive Explore
    }
}
write_checkpoint -force $OUT/post_route.dcp

source scripts/reports.tcl
do_reports $OUT $PART $STRAT
if {$EXTRA_REPORTS ne ""} { source $EXTRA_REPORTS }

if {$ILA} { write_debug_probes -force $OUT/top.ltx }
if {$BIT} { write_bitstream -force $OUT/top.bit }

puts "### DONE $OUT in [expr {[clock seconds] - $t0}] s"
