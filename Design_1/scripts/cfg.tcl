# cfg.tcl - one place that defines every checkpoint run.
# Usage (from Design_1/):  vivado -mode batch -source scripts/cfg.tcl -tclargs <run> [args]
#   cp1 <Default|Explore|ExplorePostRoutePhysOpt>
#   cp2a | cp2b | cp3
#   cp4 <speed grade 1|3> <period ns>

set COMMON {rtl/common/sig_gen.v rtl/common/level_meter.v}
set RTL_V1   [concat $COMMON rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1/led_bar.v]
set RTL_V1_1 [concat $COMMON rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1_1/led_bar.v]
set RTL_V2   [concat $COMMON rtl/v2/top.v rtl/v2/clk_rst.v rtl/v2/fir8.v rtl/v2/led_bar.v rtl/v2/in_sync.v]

set run  [lindex $argv 0]
set PART xc7z020clg484-1
set TOP  top

switch -- $run {
    cp1 {
        # RTL v1 + board.xdc only (board clock + pins), 3 strategies
        set STRAT [lindex $argv 1]
        set OUT   cp1/[string tolower $STRAT]
        set RTL   $RTL_V1
        set IMPL_XDC {xdc/cp1.xdc}
    }
    cp2a {
        # RTL v1 + cp2a.xdc: constraints only (generated clock, I/O, MCP)
        set OUT cp2/cp2a
        set RTL $RTL_V1
        set IMPL_XDC {xdc/cp2a.xdc}
        set EXTRA_REPORTS scripts/hold_trap.tcl
    }
    cp2b {
        # RTL v1.1 (counter clock -> clock enable) + cp2b.xdc
        set OUT cp2/cp2b
        set RTL $RTL_V1_1
        set IMPL_XDC {xdc/cp2b.xdc}
    }
    cp3 {
        # RTL v2 (pipeline, reset bridge, synchronisers) + cp3.xdc + ILA + bitstream
        set OUT cp3/final
        set RTL $RTL_V2
        set IMPL_XDC {xdc/cp3.xdc}
        set ILA 1
        set BIT 1
    }
    cp4 {
        # Unpipelined FIR alone, out-of-context, speed grade vs clock period
        set g [lindex $argv 1]
        set OOC_PERIOD [lindex $argv 2]
        set PART xc7z020clg484-$g
        set TOP  fir8
        set OUT  cp4/g${g}_p${OOC_PERIOD}
        set RTL  {rtl/v1/fir8.v}
        set OOC  1
        set STRAT ExplorePostRoutePhysOpt
    }
    default { error "unknown run $run" }
}
source scripts/flow.tcl
