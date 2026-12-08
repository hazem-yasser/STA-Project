#!/bin/bash
# run_ci.sh - the same checks GitHub Actions runs (iverilog + vvp + yosys).
# Run from anywhere:  bash ci/run_ci.sh
# Catches: syntax errors, broken FIR maths (v1 and pipelined v2 both checked
# against a golden model), a dead top level, and unsynthesisable RTL.
set -euo pipefail
cd "$(dirname "$0")/.."
B=build/ci
rm -rf "$B" && mkdir -p "$B"
COMMON="rtl/common/sig_gen.v rtl/common/level_meter.v"
PRIMS=sim/models/xilinx_prims_sim.v

step() { echo; echo "=== $*"; }

# vvp exits 0 on $fatal in some versions, so we also require "PASS" in the log
sim() {   # name, iverilog args...
    local name=$1; shift
    iverilog -g2012 -Wall -I rtl/common -o "$B/$name.vvp" "$@" 2> "$B/$name.iverilog.log" || { cat "$B/$name.iverilog.log"; exit 1; }
    vvp -n "$B/$name.vvp" | tee "$B/$name.log"
    grep -q '^PASS' "$B/$name.log" || { echo "FAILED: $name"; exit 1; }
}

step "FIR v1 vs golden model";         sim fir_v1 -P tb_fir_golden.LAT=2 rtl/common/sig_gen.v rtl/v1/fir8.v sim/ci/tb_fir_golden.v
step "FIR v2 (pipelined) vs golden";   sim fir_v2 -P tb_fir_golden.LAT=5 rtl/common/sig_gen.v rtl/v2/fir8.v sim/ci/tb_fir_golden.v
step "Top v1 smoke";   sim top_v1  $COMMON rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1/led_bar.v $PRIMS sim/ci/tb_top_smoke.v
step "Top v1.1 smoke"; sim top_v11 $COMMON rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1_1/led_bar.v $PRIMS sim/ci/tb_top_smoke.v
step "Top v2 smoke";   sim top_v2  $COMMON rtl/v2/top.v rtl/v2/clk_rst.v rtl/v2/fir8.v rtl/v2/led_bar.v rtl/v2/in_sync.v $PRIMS sim/ci/tb_top_smoke.v

for v in v1 v1_1 v2; do
    case $v in
        v1)   F="rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1/led_bar.v" ;;
        v1_1) F="rtl/v1/top.v rtl/v1/clk_rst.v rtl/v1/fir8.v rtl/v1_1/led_bar.v" ;;
        v2)   F="rtl/v2/top.v rtl/v2/clk_rst.v rtl/v2/fir8.v rtl/v2/led_bar.v rtl/v2/in_sync.v" ;;
    esac
    step "Yosys synthesis check RTL $v"
    yosys -q -l "$B/yosys_$v.log" -p "
        read_verilog -lib $PRIMS;
        read_verilog -I rtl/common $COMMON $F;
        hierarchy -check -top top;
        synth -top top;
        check -assert;
        stat" > /dev/null
    grep -A30 'Printing statistics' "$B/yosys_$v.log" | grep -E 'Number of cells|cells$' | head -2
done

echo; echo "ALL CI CHECKS PASSED"
