# reports.tcl - the SAME report set for every Design_2 run (copied from Design_1,
# block names changed to the CPU) + the CPU-specific "which instruction sets the
# clock" table:  reports/instr_paths.rpt and instr_paths.csv
#   reports/*.rpt  full Vivado reports
#   metrics.csv    one line of key numbers for the slides

proc safe {cmd} { if {[catch {uplevel 1 $cmd} e]} { puts "WARN: $cmd -> $e" } }

proc path_props {p} {
    set r {}
    foreach prop {SLACK DATAPATH_DELAY DATAPATH_LOGIC_DELAY DATAPATH_NET_DELAY LOGIC_LEVELS STARTPOINT_PIN ENDPOINT_PIN STARTPOINT_CLOCK ENDPOINT_CLOCK} {
        if {[catch {set v [get_property $prop $p]}]} { set v NA }
        lappend r $v
    }
    return $r
}

# worst path per instruction class (single-cycle CPU: the slowest class sets the clock)
#   branch_jump : paths ending at the PC register
#   store       : paths ending at the data memory (address / data / write enable)
#   load        : paths that go THROUGH the data memory read data into the register file
#   writeback   : all paths ending at the register file (ALU results and loads)
proc instr_paths {out} {
    set r $out/reports
    set pc   [get_cells -quiet -hier -filter {NAME =~ u_cpu/pc_reg* && IS_SEQUENTIAL}]
    set rf   [get_cells -quiet -hier -filter {NAME =~ u_cpu/u_rf/* && IS_PRIMITIVE && PRIMITIVE_GROUP != LUT}]
    set dm   [get_cells -quiet -hier -filter {NAME =~ u_dmem/* && IS_PRIMITIVE && PRIMITIVE_GROUP != LUT}]
    set dmo  [get_pins  -quiet -of $dm -filter {DIRECTION == OUT}]
    set fh [open $out/instr_paths.csv w]
    puts $fh "class,slack,datapath_ns,logic_ns,net_ns,levels,start,end,launch_clk,capture_clk"
    set fr [open $r/instr_paths.rpt w]; close $fr
    foreach {cls args} [list branch_jump [list -to $pc] store [list -to $dm] \
                             load [list -through $dmo -to $rf] writeback [list -to $rf]] {
        if {[catch {set p [get_timing_paths -delay_type max -max_paths 1 -nworst 1 {*}$args]} e] || [llength $p] == 0} {
            puts $fh "$cls,NA"; continue
        }
        puts $fh [join [concat $cls [path_props $p]] ,]
        safe {report_timing -of_objects $p -input_pins -append -file $r/instr_paths.rpt}
    }
    close $fh
}

proc do_reports {out part strat} {
    set r $out/reports
    safe {report_timing_summary -max_paths 10 -report_unconstrained -warn_on_violation -file $r/timing_summary.rpt}
    safe {check_timing -verbose -file $r/check_timing.rpt}
    safe {report_clocks -file $r/clocks.rpt}
    safe {report_clock_networks -file $r/clock_networks.rpt}
    safe {report_clock_interaction -delay_type min_max -significant_digits 3 -file $r/clock_interaction.rpt}
    safe {report_cdc -details -file $r/cdc.rpt}
    safe {report_exceptions -file $r/exceptions.rpt}
    safe {report_methodology -file $r/methodology.rpt}
    safe {report_pulse_width -file $r/pulse_width.rpt}
    safe {report_timing -delay_type max -max_paths 10 -nworst 1 -input_pins -file $r/timing_setup_top10.rpt}
    safe {report_timing -delay_type min -max_paths 10 -nworst 1 -input_pins -file $r/timing_hold_top10.rpt}
    safe {report_timing -group {**async_default**} -delay_type min_max -max_paths 5 -input_pins -file $r/timing_recovery_removal.rpt}
    safe {report_utilization -file $r/utilization.rpt}
    safe {report_utilization -hierarchical -file $r/utilization_hier.rpt}
    safe {report_drc -file $r/drc.rpt}
    safe {report_high_fanout_nets -max_nets 10 -file $r/high_fanout.rpt}

    # one named path per block (skipped if the cells don't exist)
    foreach {tag pat} {pc u_cpu/pc_reg* led led_reg* rstsync u_clk/rst_sync_reg*} {
        set c [get_cells -quiet $pat]
        if {[llength $c]} {
            safe {report_timing -to $c -delay_type max -max_paths 3 -nworst 1 -input_pins -file $r/path_${tag}_setup.rpt}
            safe {report_timing -to $c -delay_type min -max_paths 3 -nworst 1 -input_pins -file $r/path_${tag}_hold.rpt}
        }
    }
    safe {instr_paths $out}

    # ---- metrics line --------------------------------------------------------
    set s [report_timing_summary -no_detailed_paths -no_check_timing -return_string]
    regexp {WNS\(ns\)[^\n]*\n[ \t-]*\n\s*(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)} $s -> \
        wns tns tnsf tnst whs ths thsf thst wpws tpws tpwsf tpwst
    foreach v {wns tns tnsf tnst whs ths thsf thst wpws tpws tpwsf tpwst} { if {![info exists $v]} { set $v NA } }

    set ct [check_timing -return_string]
    set nclk 0; set unc 0
    regexp {There (?:is|are) (\d+) register/latch pins? with no clock} $ct -> nclk
    regexp {There (?:is|are) (\d+) pins? that (?:is|are) not constrained for maximum delay} $ct -> unc

    set sp [get_timing_paths -delay_type max -max_paths 1 -nworst 1]
    set hp [get_timing_paths -delay_type min -max_paths 1 -nworst 1]
    set spp [path_props $sp]
    set hslack NA; catch {set hslack [get_property SLACK $hp]}

    set fh [open $out/metrics.csv w]
    puts $fh "run,part,strategy,WNS,TNS,setup_fail_ep,WHS,THS,hold_fail_ep,WPWS,TPWS,no_clock_pins,unconstrained_max_pins,crit_slack,crit_datapath_ns,crit_logic_ns,crit_net_ns,crit_levels,crit_start,crit_end,crit_launch_clk,crit_capture_clk,worst_hold_slack"
    puts $fh [join [list $out $part $strat $wns $tns $tnsf $whs $ths $thsf $wpws $tpws $nclk $unc {*}$spp $hslack] ,]
    close $fh
    puts "### METRICS [join [list $out WNS=$wns TNS=$tns WHS=$whs THS=$ths WPWS=$wpws noclk=$nclk crit=[lrange $spp 0 4]] { }]"
}
