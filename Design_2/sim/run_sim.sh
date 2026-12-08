#!/bin/bash
# run_sim.sh - check every RTL version of the CPU against the Python reference (sw/iss.py).
# Run from Design_2/:  bash sim/run_sim.sh
# For each version (v1 falling-edge BRAM dmem, v2 LUTRAM dmem) and each program,
# the iverilog trace must match the ISS trace exactly. Result -> sim/sim_result.txt
set -e
cd "$(dirname "$0")/.."
B=$(mktemp -d -t d2sim)
python3 sw/rvasm.py sw/demo.s sw/demo.hex
python3 sw/rvasm.py sw/test_all.s sw/test_all.hex
C="rtl/common/alu.v rtl/common/regfile.v rtl/common/imm_gen.v rtl/common/control.v rtl/common/imem.v rtl/common/cpu_core.v"
fail=0
{
echo "Design_2 simulation: RTL trace vs sw/iss.py   ($(date '+%Y-%m-%d %H:%M'))"
for v in v1 v2; do
  for p in "test_all 120" "demo 3000"; do
    set -- $p
    iverilog -g2012 -Wall -o $B/${v}_$1.vvp -P tb_cpu.HEX="\"sw/$1.hex\"" -P tb_cpu.CYCLES=$2 \
        $C rtl/$v/dmem.v sim/tb_cpu.v 2> $B/iv.log || { cat $B/iv.log; exit 1; }
    vvp -n $B/${v}_$1.vvp | grep -E '^(R|S) ' > $B/hw.txt
    python3 sw/iss.py sw/$1.hex $2 0x9a > $B/iss.txt
    n=$(wc -l < $B/iss.txt | tr -d ' ')
    if diff -q $B/hw.txt $B/iss.txt > /dev/null; then r="PASS"; else r="FAIL"; fail=1; fi
    printf "%-4s dmem  %-9s %5s cycles  %5s trace lines  %s\n" $v $1 $2 $n $r
    [ $r = FAIL ] && diff $B/hw.txt $B/iss.txt | head -5
  done
done
echo "(v1.1 uses the same core and v1 dmem as v1; only top.v differs)"
[ $fail = 0 ] && echo "ALL PASS: 0 mismatches" || echo "MISMATCHES FOUND"
} | tee sim/sim_result.txt
exit $fail
