#!/bin/bash
# cp4_sweep.sh - run the CP4 speed-grade sweep, two Vivado jobs at a time
# (VM 1 lost its network once with three parallel jobs). Run from Design_1/.
cd "$(dirname "$0")/.."
SSH="ssh -o BatchMode=yes -o ConnectTimeout=4 edavm"
L=/home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_1/logs
# do not start while another run is still going
until [ "$($SSH "pgrep -fc 'unwrapped.*cfg.tcl'" 2>/dev/null | tail -1)" = "0" ]; do sleep 20; done
PAIRS=("1 5.0|3 7.5" "1 8.5|3 8.5" "1 9.5|3 7.0" "1 10.0|1 9.0")
for p in "${PAIRS[@]}"; do
    IFS='|' read -r a b <<< "$p"
    ta=cp4_$(echo $a | tr ' ' _); tb=cp4_$(echo $b | tr ' ' _)
    ( ./scripts/vm.sh run cp4 $a > /dev/null 2>&1 & )
    ( ./scripts/vm.sh run cp4 $b > /dev/null 2>&1 & )
    sleep 30
    until $SSH "test -f $L/run_$ta.done && test -f $L/run_$tb.done" 2>/dev/null; do sleep 20; done
    echo "done: $a / $b"
done
$SSH "grep -h '### METRICS cp4' $L/run_cp4_*.log" 2>/dev/null
