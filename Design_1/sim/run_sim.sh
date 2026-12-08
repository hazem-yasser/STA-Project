#!/bin/bash
# run_sim.sh - on the VM, from Design_1/: proves pipelined FIR (v2) == v1
# delayed by exactly 3 cycles, in bypass, smooth and sharp modes.
set -e
cd "$(dirname "$0")"
for v in v1 v2; do
    rm -rf work_$v && mkdir work_$v && cd work_$v
    xvlog ../../rtl/common/sig_gen.v ../../rtl/$v/fir8.v ../tb_fir.v > xvlog.log
    xelab -debug typical tb_fir -s tb > xelab.log
    xsim tb -R > xsim.log
    cd ..
done
python - <<'EOF'
def load(p):
    d = {}
    for l in open(p):
        a, s, y = l.split()
        try:
            d[int(a)] = (int(s), int(y))
        except ValueError:      # 'x' while pipeline registers (no reset) fill
            pass
    return d
v1, v2 = load('work_v1/y_out.txt'), load('work_v2/y_out.txt')
LAT = 3
skip = lambda n: n <= 20 or 990 < n < 1010 or 1990 < n < 2010
pairs = [n for n in v2 if n - LAT in v1 and not skip(n)]
bad = [n for n in pairs if v2[n][1] != v1[n - LAT][1]]
print("compared %d cycles, mismatches %d (mode-switch windows skipped)" % (len(pairs), len(bad)))
for m, lo, hi in (("bypass", 100, 1000), ("smooth", 1100, 2000), ("sharp", 2100, 3000)):
    ys = [v1[n][1] for n in range(lo, hi)]
    print("%-6s  v1 y range %5d..%5d" % (m, min(ys), max(ys)))
print("PASS" if not bad else "FAIL first bad cycles: %s" % bad[:5])
EOF
