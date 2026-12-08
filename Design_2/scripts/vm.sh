#!/bin/bash
# vm.sh - run from the Mac. Direct SSH to VM 1 (edavm), no SSHFS.
#   ./scripts/vm.sh push                 copy Design_2 sources to the VM
#   ./scripts/vm.sh run <cfg args...>    start detached, e.g. run cp1 Default | run cp4 1 5.0
#   ./scripts/vm.sh status               finished runs (*.done) and metric lines
#   ./scripts/vm.sh sim                  (not used: simulation runs on the Mac, sim/run_sim.sh)
#   ./scripts/vm.sh pull                 copy reports/metrics back (no .dcp/.bit)
#   ./scripts/vm.sh pullbit              also copy cp3 bitstream + .ltx
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SSH="ssh -o BatchMode=yes -o ConnectTimeout=4 edavm"
RDIR=/home/ICer/Desktop/ITI_INTAKE47/STA_Project/Design_2

case "$1" in
  push)
    COPYFILE_DISABLE=1 tar --no-mac-metadata --no-xattrs -C "$HERE" -cf - rtl xdc scripts sim sw | $SSH "mkdir -p $RDIR && tar -C $RDIR -xf -" ;;
  run)
    # detached on the VM (nohup): survives a dropped SSH link
    shift
    TAG=$(echo "$*" | tr ' ' _)
    $SSH "bash -l -c 'cd $RDIR && mkdir -p logs && rm -f logs/run_$TAG.done && nohup bash -c \"vivado -mode batch -nojournal -log logs/run_$TAG.log -source scripts/cfg.tcl -tclargs $* > /dev/null 2>&1; touch logs/run_$TAG.done\" < /dev/null > /dev/null 2>&1 &'" < /dev/null ;;
  status)
    $SSH "cd $RDIR && ls logs/*.done 2>/dev/null; grep -h '### METRICS' logs/run_*.log 2>/dev/null; grep -l '^ERROR' logs/run_*.log 2>/dev/null; pgrep -f 'vivado.*cfg.tcl' | wc -l" ;;
  sim)
    $SSH "bash -l -c 'cd $RDIR && bash sim/run_sim.sh'" ;;
  pull)
    $SSH "tar -C $RDIR -cf - --exclude='*.dcp' --exclude='*.bit' --exclude='*.ltx' cp1 cp2 cp3 cp4 logs 2>/dev/null" | tar -C "$HERE" -xf - ;;
  pullbit)
    $SSH "tar -C $RDIR -cf - cp3/*/top.bit cp3/*/top.ltx" | tar -C "$HERE" -xf - ;;
  *) echo "usage: $0 push|run|status|sim|pull|pullbit"; exit 1 ;;
esac
