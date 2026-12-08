#!/usr/bin/env python3
"""make_figures.py - draws the figures used in STA_Project_Report.pdf.

    python3 docs/report_src/make_figures.py <sim_dir>

<sim_dir> holds v1/y_out.txt and v2/y_out.txt from sim/tb_fir.v (iverilog run).
Every number below is copied from the cp*/ metrics.csv / .rpt files.
"""
import sys
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

OUT = Path(__file__).resolve().parent / "figures"
OUT.mkdir(exist_ok=True)
plt.rcParams.update({"font.family": "Times New Roman", "font.size": 11})


def box(ax, x, y, w, h, text, fill="white", lw=1.2, fs=10.5, bold=False):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc=fill, ec="black", lw=lw))
    ax.text(x + w / 2, y + h / 2, text, ha="center", va="center", fontsize=fs,
            fontweight="bold" if bold else "normal")


def arrow(ax, x1, y1, x2, y2):
    ax.annotate("", xy=(x2, y2), xytext=(x1, y1),
                arrowprops=dict(arrowstyle="-|>", lw=1.1, color="black"))


# ---------------------------------------------------------------- 1. block diagram
def block_diagram():
    fig, ax = plt.subplots(figsize=(8.2, 3.6))
    ax.set_xlim(0, 10.4); ax.set_ylim(0, 4.1); ax.axis("off")
    box(ax, 0.1, 3.0, 1.6, 0.9, "100 MHz\ncrystal (Y9)", "#eeeeee")
    box(ax, 0.1, 1.6, 1.6, 0.9, "BTND\n(reset)", "#eeeeee")
    box(ax, 0.1, 0.2, 1.6, 0.9, "SW7..SW0", "#eeeeee")
    box(ax, 2.2, 2.3, 1.7, 1.6, "clk_rst\nMMCM x2\n100 to 200 MHz", bold=False)
    box(ax, 2.2, 0.2, 1.7, 0.9, "in_sync\n(v2 only)")
    box(ax, 4.4, 1.6, 1.5, 0.9, "sig_gen\ntriangle + noise")
    box(ax, 6.3, 1.6, 1.5, 0.9, "fir8\n8-tap FIR", bold=True)
    box(ax, 8.2, 1.6, 1.5, 0.9, "level_meter\npower / 4 cyc")
    box(ax, 8.2, 0.2, 1.5, 0.9, "led_bar\nthermometer")
    box(ax, 6.3, 0.2, 1.5, 0.9, "ILA\n(sample, y)", "#f5f5f5")
    arrow(ax, 1.7, 3.45, 2.2, 3.45); arrow(ax, 1.7, 2.05, 2.2, 2.6)
    arrow(ax, 1.7, 0.65, 2.2, 0.65)
    arrow(ax, 3.9, 0.65, 4.6, 1.6)
    arrow(ax, 5.9, 2.05, 6.3, 2.05); arrow(ax, 7.8, 2.05, 8.2, 2.05)
    arrow(ax, 8.95, 1.6, 8.95, 1.1); arrow(ax, 9.7, 0.65, 10.3, 0.65)
    ax.text(10.32, 0.95, "LD7..0", fontsize=9.5, ha="right")
    arrow(ax, 7.05, 1.6, 7.05, 1.1)
    ax.text(4.05, 3.55, "clk_200, rst  to every block", fontsize=9.5)
    for n, (x, y) in {1: (9.6, 1.05), 2: (7.7, 2.45), 3: (9.6, 2.45), 4: (3.8, 3.85), 5: (3.8, 1.05), 6: (1.62, 0.15)}.items():
        ax.add_patch(plt.Circle((x, y), 0.17, fc="white", ec="#b00000", lw=1.4))
        ax.text(x, y, str(n), ha="center", va="center", fontsize=9, color="#b00000", fontweight="bold")
    fig.tight_layout(); fig.savefig(OUT / "fig_block_diagram.png", dpi=200); plt.close(fig)


# ---------------------------------------------------------------- 2. simulated waves
def waves(sim):
    rows = []
    for line in (Path(sim) / "v2/y_out.txt").read_text().split("\n"):
        p = line.split()
        if len(p) == 3 and "x" not in p[1] + p[2]:
            rows.append(tuple(int(v) for v in p))
    pick = [r for r in rows if 1150 <= r[0] < 1550]
    n = [r[0] for r in pick]
    fig, (a1, a2) = plt.subplots(2, 1, figsize=(7.6, 3.6), sharex=True)
    a1.plot(n, [r[1] for r in pick], color="black", lw=0.8)
    a1.set_ylabel("sample"); a1.set_title("Noisy input (sig_gen, noise level 5)", fontsize=10.5, loc="left")
    a2.plot(n, [r[2] for r in pick], color="black", lw=1.0)
    a2.set_ylabel("y"); a2.set_title("Filtered output y (smooth mode, SW1:0 = 01)", fontsize=10.5, loc="left")
    a2.set_xlabel("clock cycle (5 ns each)")
    for a in (a1, a2):
        a.grid(True, color="#dddddd", lw=0.6)
    fig.tight_layout(); fig.savefig(OUT / "fig_sim_waves.png", dpi=200); plt.close(fig)


# ---------------------------------------------------------------- 3. WNS per run
def wns_chart():
    runs = [("CP1\nDefault", -4.896), ("CP1\nExplore", -4.737), ("CP1\nPostRoute\nPhysOpt", -4.568),
            ("CP2a", -4.924), ("CP2b", -5.024), ("CP3\nattempt 1", -0.147), ("CP3\nfinal", 0.281)]
    fig, ax = plt.subplots(figsize=(7.6, 3.3))
    xs = range(len(runs))
    ax.bar(xs, [v for _, v in runs], color=["#9a9a9a" if v < 0 else "#333333" for _, v in runs],
           edgecolor="black", lw=0.8, width=0.6)
    for x, (_, v) in zip(xs, runs):
        ax.text(x, v - 0.12 if v < 0 else v + 0.12, f"{v:+.3f}", ha="center", va="top" if v < 0 else "bottom", fontsize=9.5)
    ax.axhline(0, color="black", lw=1)
    ax.set_xticks(list(xs)); ax.set_xticklabels([r for r, _ in runs], fontsize=9.5)
    ax.set_ylabel("WNS (ns)"); ax.set_ylim(-5.8, 0.9)
    ax.grid(True, axis="y", color="#dddddd", lw=0.6); ax.set_axisbelow(True)
    fig.tight_layout(); fig.savefig(OUT / "fig_wns_runs.png", dpi=200); plt.close(fig)


# ---------------------------------------------------------------- 4. pipeline
def pipeline():
    fig, ax = plt.subplots(figsize=(8.0, 2.9))
    ax.set_xlim(0, 10.2); ax.set_ylim(0, 3.4); ax.axis("off")
    ax.text(0, 3.1, "v1 (one cycle):", fontsize=10.5, fontweight="bold")
    box(ax, 0.1, 2.05, 1.2, 0.7, "tap reg")
    box(ax, 1.7, 2.05, 5.2, 0.7, "8 multiplies + 3-level adder tree   (9.912 ns > 5 ns)", "#eeeeee")
    box(ax, 7.3, 2.05, 1.2, 0.7, "y_out reg")
    arrow(ax, 1.3, 2.4, 1.7, 2.4); arrow(ax, 6.9, 2.4, 7.3, 2.4)
    ax.text(0, 1.55, "v2 (pipelined):", fontsize=10.5, fontweight="bold")
    names = ["tap reg", "p_reg\n8 products", "s1_reg\n4 pair sums", "s2_reg\n2 quad sums", "y_out reg\nfinal sum"]
    for i, t in enumerate(names):
        box(ax, 0.1 + i * 2.0, 0.35, 1.5, 0.85, t, "#eeeeee" if i in (1,) else "white", fs=9.5)
        if i:
            arrow(ax, 0.1 + i * 2.0 - 0.5, 0.78, 0.1 + i * 2.0, 0.78)
    ax.text(0.1, 0.05, "each stage < 5 ns (worst FIR stage: 2.280 ns, slack +0.631 ns)   |   latency 2 -> 5 cycles, still 1 result per cycle",
            fontsize=9)
    fig.tight_layout(); fig.savefig(OUT / "fig_pipeline.png", dpi=200); plt.close(fig)


# ---------------------------------------------------------------- 5. multicycle timing
def multicycle():
    fig, ax = plt.subplots(figsize=(7.8, 3.0))
    ax.set_xlim(-0.6, 5.6); ax.set_ylim(-1.6, 3.2); ax.axis("off")
    xs, ys = [-0.5], [2.2]
    for k in range(6):
        xs += [k, k, k + 0.5, k + 0.5]; ys += [2.2, 2.8, 2.8, 2.2]
    ax.plot(xs + [5.5], ys + [2.2], color="black", lw=1)
    for k in range(6):
        ax.text(k, 2.95, f"edge {k}", ha="center", fontsize=9)
    ax.text(-0.58, 2.35, "clk", fontsize=9.5, ha="right")
    ce = [(-0.5, 1.4), (-0.02, 1.4), (-0.02, 1.9), (0.48, 1.9), (0.48, 1.4), (3.98, 1.4), (3.98, 1.9), (4.48, 1.9), (4.48, 1.4), (5.5, 1.4)]
    ax.plot([p[0] for p in ce], [p[1] for p in ce], color="black", lw=1)
    ax.text(-0.58, 1.55, "ce4", fontsize=9.5, ha="right")
    ax.plot([4, 4], [-0.2, 2.8], color="black", lw=2)
    ax.text(4.05, -0.05, "setup check with -setup 4 (20 ns)", fontsize=9)
    ax.plot([1, 1], [0.6, 2.8], color="black", lw=1, ls=":")
    ax.text(1.05, 0.75, "default setup check (5 ns)", fontsize=9)
    ax.plot([3, 3], [-0.9, 2.8], color="#b00000", lw=1.5, ls="--")
    ax.text(3.05, -0.75, "hold check with -setup 4 only (15 ns)  -> -14.803 ns", fontsize=9, color="#b00000")
    ax.plot([0, 0], [-1.45, 2.8], color="black", lw=1.5, ls="--")
    ax.text(0.05, -1.35, "hold check with -setup 4 -hold 3 (0 ns)  -> +0.263 ns", fontsize=9)
    fig.tight_layout(); fig.savefig(OUT / "fig_multicycle.png", dpi=200); plt.close(fig)


# ---------------------------------------------------------------- 6. CP4 sweep
def cp4():
    g1 = [(5.0, -4.985), (8.5, -1.449), (9.0, -1.271), (9.5, -0.524), (10.0, -0.167), (10.5, 0.019)]
    g3 = [(5.0, -2.353), (7.0, -0.256), (7.5, 0.058), (8.5, 0.679)]
    fig, ax = plt.subplots(figsize=(7.0, 3.3))
    ax.plot(*zip(*g1), marker="o", color="black", lw=1.2, label="xc7z020clg484-1 (ZedBoard)")
    ax.plot(*zip(*g3), marker="s", color="black", lw=1.2, ls="--", mfc="white", label="xc7z020clg484-3")
    ax.axhline(0, color="black", lw=0.8)
    ax.axvline(5.0, color="#999999", lw=0.8, ls=":"); ax.text(5.1, -3.6, "200 MHz", fontsize=9)
    ax.set_xlabel("clock period (ns)"); ax.set_ylabel("WNS (ns)")
    ax.grid(True, color="#dddddd", lw=0.6); ax.legend(fontsize=9.5, loc="lower right", frameon=True)
    fig.tight_layout(); fig.savefig(OUT / "fig_cp4.png", dpi=200); plt.close(fig)


if __name__ == "__main__":
    block_diagram(); waves(sys.argv[1]); wns_chart(); pipeline(); multicycle(); cp4()
    print("figures in", OUT)
