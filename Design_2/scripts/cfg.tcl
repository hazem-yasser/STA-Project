# cfg.tcl - one place that defines every Design_2 checkpoint run.
# Usage (from Design_2/):  vivado -mode batch -source scripts/cfg.tcl -tclargs <run> [args]
#   cp1 <Default|Explore|ExplorePostRoutePhysOpt>   RTL v1,   100 MHz
#   cp2a | cp2b                                      constraints only / clock enable
#   cp3 [DIV]                                        RTL v2, MMCM 1000 MHz / DIV (default 20 = 50 MHz)
#   cp4a <grade 1|3> <period ns> <v1|v2>             CPU core + dmem out-of-context
set COMMON {rtl/common/alu.v rtl/common/regfile.v rtl/common/imm_gen.v rtl/common/control.v rtl/common/imem.v rtl/common/cpu_core.v}
set RTL_V1   [concat $COMMON rtl/v1/top.v   rtl/v1/clk_rst.v rtl/v1/dmem.v]
set RTL_V1_1 [concat $COMMON rtl/v1_1/top.v rtl/v1/clk_rst.v rtl/v1/dmem.v]
set RTL_V2   [concat $COMMON rtl/v2/top.v   rtl/v2/clk_rst.v rtl/v2/dmem.v rtl/v2/in_sync.v rtl/v2/debounce.v]

set run  [lindex $argv 0]
set PART xc7z020clg484-1
set TOP  top

switch -- $run {
    cp1 {
        set STRAT [lindex $argv 1]
        set OUT   cp1/[string tolower $STRAT]
        set RTL   $RTL_V1
        set IMPL_XDC {xdc/cp1.xdc}
    }
    cp2a { set OUT cp2/cp2a; set RTL $RTL_V1;   set IMPL_XDC {xdc/cp2a.xdc} }
    cp2b { set OUT cp2/cp2b; set RTL $RTL_V1_1; set IMPL_XDC {xdc/cp2b.xdc} }
    cp3 {
        set div [expr {[llength $argv] > 1 ? [lindex $argv 1] : 20}]
        set OUT cp3/div$div
        set RTL $RTL_V2
        set IMPL_XDC {xdc/cp3.xdc}
        set GENERICS [list DIV=$div.0]
        set ILA 1
        set BIT 1
    }
    cp4a {
        set g [lindex $argv 1]; set OOC_PERIOD [lindex $argv 2]; set v [lindex $argv 3]
        set PART xc7z020clg484-$g
        set TOP  cpu_mem
        set OUT  cp4/${v}_g${g}_p${OOC_PERIOD}
        set RTL  [concat $COMMON rtl/$v/dmem.v rtl/v2/cpu_mem.v]
        set OOC  1
        set STRAT ExplorePostRoutePhysOpt
    }
    default { error "unknown run $run" }
}
source scripts/flow.tcl
