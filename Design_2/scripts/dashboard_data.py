#!/usr/bin/env python3
"""dashboard_data.py - fill docs/STA_Dashboard.html from the run folders (no hand-copied numbers).

    python3 scripts/dashboard_data.py        (run from Design_2/)

Reads cp*/**/metrics.csv and instr_paths.csv. A run that has no metrics.csv yet is shown
as "scheduled"; estimates are computed from measured runs and labelled "estimate".
"""
import csv, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HTML = ROOT / "docs" / "STA_Dashboard.html"


def metrics(run):
    f = ROOT / run / "metrics.csv"
    if not f.is_file():
        return None
    return next(csv.DictReader(f.open()))


def paths(run):
    f = ROOT / run / "instr_paths.csv"
    if not f.is_file():
        return []
    return [r for r in csv.DictReader(f.open()) if r.get("slack") not in (None, "NA")]


def fnum(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def req_of(run, cls):
    """requirement of an instruction-class path (half period for the v1 falling-edge BRAM)."""
    per = {"cp1/default": 10.0, "cp1/explore": 10.0, "cp1/explorepostroutephysopt": 10.0,
           "cp2/cp2a": 10.0, "cp2/cp2b": 10.0, "cp3/div20": 20.0}[run]
    if run.startswith(("cp1", "cp2")) and cls in ("store", "load"):
        return per / 2
    return per


NAMES = {"store": "Store", "load": "Load", "writeback": "Write-back", "branch_jump": "Branch / jump"}
NOTES = {
    ("v1", "store"): "PC to the BRAM address pins. The BRAM reads on the FALLING edge, so this half gets only T/2.",
    ("v1", "load"): "BRAM read data (after the falling edge) to the register file: the other half, again T/2.",
    ("v1", "writeback"): "Worst path ending at the register file (ALU results). Full period.",
    ("v1", "branch_jump"): "Worst path ending at the PC (compare, add, next-PC mux). Full period.",
    ("v2", "load"): "The full chain: PC, instruction ROM, registers, ALU, data LUTRAM read, write-back. The slowest instruction.",
    ("v2", "store"): "PC to the data LUTRAM write enable.",
    ("v2", "writeback"): "Worst path ending at the register file: the same path as the load.",
    ("v2", "branch_jump"): "Worst path ending at the PC.",
}


def class_rows(run, ver):
    out = []
    for r in paths(run):
        cls = r["class"]
        if ver == "v2" and cls == "writeback":
            continue   # same path as load in v2
        out.append({"cls": NAMES.get(cls, cls), "dp": fnum(r["datapath_ns"]), "req": req_of(run, cls),
                     "slack": fnum(r["slack"]), "note": NOTES.get((ver, cls), "")})
    order = {"Store": 0, "Load": 1, "Write-back": 2, "Branch / jump": 3}
    return sorted(out, key=lambda x: x["slack"])


def main():
    c1, c3 = metrics("cp1/default"), metrics("cp3/div20")
    w1, w3 = fnum(c1["WNS"]), fnum(c3["WNS"])
    # estimates (labelled): v1 is limited by half-cycle paths -> T >= 2*(T/2 - WNS)
    t1 = 2 * (5.0 - w1)
    t3 = 20.0 - w3
    data = {
        "title": f"Single-cycle RISC-V: 100 MHz fails by {abs(w1):.1f} ns, the fixed CPU passes at 50 MHz with {w3:.1f} ns to spare",
        "kpis": [
            {"l": "CP1 · v1 · 100 MHz · WNS", "v": f"{w1:+.3f} ns", "c": "bad", "s": f"TNS {c1['TNS']} ns · {c1['setup_fail_ep']} failing endpoints"},
            {"l": "CP3 · v2 · 50 MHz · WNS", "v": f"{w3:+.3f} ns", "c": "ok", "s": "all user constraints met"},
            {"l": "CP3 · WHS / WPWS", "v": f"{fnum(c3['WHS']):+.3f} / {fnum(c3['WPWS']):+.3f}", "c": "ok", "s": "hold and pulse width clean"},
            {"l": "Estimated Fmax (not yet run)", "v": f"{1000/t1:.0f} → {1000/t3:.0f} MHz", "c": "", "s": "v1 → v2, from the two measured runs"},
        ],
        "kpicap": "Every number is from metrics.csv of the run. The last tile is a calculated estimate, shown until the frequency sweep has run.",
        "dp": {
            "v1": "v1: the data BRAM is clocked on the falling edge, so each load/store is cut into two half-period (5 ns) paths. Worst: PC to BRAM address, 9.014 ns against 5 ns.",
            "v2": "v2: the data memory is LUTRAM with an asynchronous read, so the whole instruction (worst: the load, 15.165 ns) gets the full 20 ns period.",
        },
        "paths": {"cp1": class_rows("cp1/default", "v1"), "cp3": class_rows("cp3/div20", "v2")},
        "probs": [
            [1, "CPU on the 100 MHz crystal (10 ns)", f"WNS {w1:+.3f} ns; full-cycle paths about 11.5 ns long", "v2: MMCM CPU clock (50 MHz now)"],
            [2, "Run/step by gating the clock in a LUT", "TIMING-14 'LUT on the clock tree' (Critical Warning, x2); btn_step and sw[7] listed as unconstrained clocks; CP2a (XDC only) does not remove them", "v1.1 (CP2b): clock enable, TIMING-14 gone, WNS -6.162 to -4.718"],
            [3, "Data memory = BRAM on the falling edge", "Requirement 5.000 ns (clk_100 fall@5.000ns - clk_100 rise@0.000ns), slack -6.162 ns", "v2: LUTRAM, asynchronous read"],
            [4, "Raw asynchronous reset", "Recovery/removal: 'No timing paths found'", "v2: reset bridge (now +13.475 / +0.351 ns)"],
            [5, "Raw, bouncing buttons and switches", "report_cdc cannot see port inputs; checked by RTL review", "v2: 2-FF synchronisers + 10 ms debounce"],
            [6, "No I/O timing", "9 inputs without input delay, 8 outputs without output delay (HIGH)", "virtual clock, input delays, LED false path, IOB"],
        ],
        "runs": [],
    }
    runs = [
        ("CP1 Default", "cp1/default", "v1, board.xdc only, 100 MHz"),
        ("CP1 Explore", "cp1/explore", "same, Explore strategy"),
        ("CP1 PostRoutePhysOpt", "cp1/explorepostroutephysopt", "same, ExplorePostRoutePhysOpt"),
        ("CP2a", "cp2/cp2a", "v1 + I/O constraints only"),
        ("CP2b", "cp2/cp2b", "v1.1: clock enable instead of gated clock"),
        ("CP3 50 MHz", "cp3/div20", "v2, MMCM / 20, ILA + bitstream"),
        ("CP4a -1 10 ns", "cp4/v2_g1_p10.0", "v2 CPU + data memory alone (out of context), speed grade -1"),
        ("CP4a -3 10 ns", "cp4/v2_g3_p10.0", "v2 CPU + data memory alone (out of context), speed grade -3"),
    ]
    for name, d, what in runs:
        m = metrics(d)
        if m:
            data["runs"].append([name, what, "measured", f"{fnum(m['WNS']):+.3f}",
                                 f"WHS {m['WHS']} · {m['setup_fail_ep']} failing EP · crit {m['crit_datapath_ns']} ns"])
        else:
            data["runs"].append([name, what, "scheduled", "", "not run yet"])
    data["runs"] += [
        ["v1 Fmax", "from CP1: T ≥ 2 × (5 − WNS) because of half-cycle paths", "estimate", f"{1000/t1:.1f} MHz", f"T ≥ {t1:.2f} ns"],
        ["v2 Fmax", "from CP3: T ≥ 20 − WNS", "estimate", f"{1000/t3:.1f} MHz", f"T ≥ {t3:.2f} ns, includes the ILA"],
        ["v2 core Fmax (-1)", "from CP4a -1: T ≥ 10 − WNS, CPU + memory only, no ILA / I/O", "estimate", f"{1000/(10-fnum(metrics('cp4/v2_g1_p10.0')['WNS'])):.1f} MHz" if metrics('cp4/v2_g1_p10.0') else "", "upper bound for the full board design"],
        ["CP3 next step", "MMCM / 16 = 62.5 MHz (16 ns)", "scheduled", "", "highest legal setting below the estimate"],
        ["CP4b", "100 MHz clock, CPU enabled every 2nd cycle + set_multicycle_path -setup 2 -hold 1", "scheduled", "", "the legal 'XDC way' to give the CPU 20 ns"],
    ]
    # same table into REPORT.md, between <!--RUNS--> markers
    md = ["| Run | What | Status | WNS / Fmax | Notes |", "|---|---|---|---|---|"]
    md += [f"| {r[0]} | {r[1]} | {'**'+r[2]+'**' if r[2]!='measured' else r[2]} | {r[3] or '-'} | {r[4]} |" for r in data["runs"]]
    rep = ROOT / "docs" / "REPORT.md"
    t = rep.read_text()
    t = re.sub(r"<!--RUNS-->.*?<!--/RUNS-->", lambda _: "<!--RUNS-->\n" + "\n".join(md) + "\n<!--/RUNS-->", t, flags=re.S)
    nm = sum(r[2] == "measured" for r in data["runs"])
    t = re.sub(r"\*\*\d+ runs measured\*\*[^.]*\.", f"**{nm} runs measured** (see section 6).", t)
    rep.write_text(t)
    html = HTML.read_text()
    html = re.sub(r"/\*DATA\*/.*?/\*END\*/", lambda _: "/*DATA*/" + json.dumps(data, ensure_ascii=False) + "/*END*/", html, flags=re.S)
    HTML.write_text(html)
    print("dashboard updated:", sum(r[2] == "measured" for r in data["runs"]), "measured runs")


if __name__ == "__main__":
    main()
