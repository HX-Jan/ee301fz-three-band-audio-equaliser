"""Render design decisions from fresh acceptance data. No original CSV is modified."""
import argparse
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy import signal

from verify_extended_scipy import FS, audio, filtered


def read(file):
    with file.open(encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def middle(out):
    rows = []
    for source in ("speech", "music"):
        pair = filtered(audio(source), "iir-cascade")
        f, p = signal.welch(pair, FS, window="hann", nperseg=4096, detrend=False)
        edges = [250, 400, 600, 1000, 1600, 2500]
        mid = p[:, (f >= edges[0]) & (f < edges[-1])].sum(axis=1)
        ref, = [float(r["MidDb"]) for r in read(out / "audio.csv") if
                (r["Source"], r["Preset"], r["System"]) == (source, "P4", "cascade")]
        assert abs(10*np.log10(mid[1]/mid[0])-ref) < 1e-10
        ratios = []
        for lo, hi in zip(edges, edges[1:]):
            a, b = p[:, (f >= lo) & (f < hi)].sum(axis=1)
            ratios.append(b/mid[0])
            rows.append([source, lo, hi, 100*a/mid[0], 10*np.log10(b/a), b/mid[0]])
        assert abs(10*np.log10(sum(ratios))-ref) < 1e-10
    with (out / "middle.csv").open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(["Source", "FromHz", "ToHzExclusive", "InputSharePct", "GainDb", "OutputOverInputMid"])
        writer.writerows(rows)
    return rows


def plot(out):
    rows = read(out / "candidates.csv")
    mid = middle(out)
    navy, teal, orange = "#162f47", "#00796c", "#b8481c"
    plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                         "axes.edgecolor": "#aebdc5", "text.color": navy, "axes.labelcolor": navy,
                         "xtick.color": navy, "ytick.color": navy, "axes.axisbelow": True,
                         "axes.titleweight": "bold", "axes.titlepad": 12})
    fig, axs = plt.subplots(2, 2, figsize=(13, 8.3))
    fig.subplots_adjust(top=.85, left=.08, bottom=.10, right=.97, wspace=.26, hspace=.53)
    fig.text(.08, .942, "Astra EQ  /  Design choices", size=20, weight="bold")
    fig.text(.08, .903, "48 kHz mono     •     250 Hz and 2.5 kHz crossovers     •     P0–P4 and All6     •     5 Hz response grid", size=11)
    a, b, c, d = axs.ravel()
    for ax in (a, b, c, d):
        ax.grid(axis="y", color="#dce4e8", lw=.8)
    for window, color, mark in zip(("rectangular", "hann", "hamming", "blackman"),
                                   (orange, "#627585", teal, "#83579c"), ("s", "^", "o", "D")):
        data = [r for r in rows if r["Design"] == window]
        a.plot([int(r["Order"])*500/FS for r in data], [float(r["WorstCoreDb"]) for r in data],
               label=window.title(), color=color, marker=mark, lw=2 if window == "hamming" else 1.3)
    a.set_title("A    FIR order and window", loc="left")
    a.set(xticks=np.array([256, 512, 1024])*500/FS, xticklabels=["256  /  2.67", "512  /  5.33", "1024  /  10.67"],
          xlabel="Order  /  group delay (ms)", ylabel="Worst core error (dB)", ylim=(-.06,1.3))
    a.legend(framealpha=1, edgecolor="none", ncol=2, fontsize=9)
    cascade = [r for r in rows if r["Mode"] == "iir-cascade"]
    q = [float(r["Q"]) for r in cascade]
    for col, title, color in [("WorstCoreDb", "Core error", teal), ("WorstAnchorDb", "Anchor error", navy),
                              ("All6RippleDb", "All6 ripple", orange)]:
        b.semilogx(q, [float(r[col]) for r in cascade], "o-", color=color, label=title, ms=4)
    b.set_title("B    Cascade peak bandwidth", loc="left")
    b.set(xlabel="Peak Q  (log scale)", ylabel="Magnitude (dB)", xticks=q, xticklabels=[str(i) for i in q], ylim=(0,6))
    b.minorticks_off()
    b.tick_params(axis="x", labelsize=8.5)
    b.axvline(.35, ls=":", color=navy)
    b.legend(framealpha=1, edgecolor="none", fontsize=9, loc="upper left")
    chosen = [r for r in rows if (r["Design"] == "hamming" and r["Order"] == "512")
              or r["Mode"] == "iir" or r["Q"] == "0.35"]
    values = [float(r["P1At250Db"]) for r in chosen]
    bars = c.bar(["FIR 512", "Parallel 2", "Parallel 3", "Parallel 4", "Cascade"], values,
                 color=[navy, "#7790a0", "#7790a0", orange, teal], width=.65)
    c.axhline(0, color=navy, lw=.8)
    c.bar_label(bars, fmt="%+.2f", padding=3)
    c.set_title("C    P1 at the low crossover", loc="left")
    c.set(ylabel="Gain at 250 Hz (dB)", ylim=(-13.3,6.0), xlabel="Low control +6 dB, mid and high at 0 dB")
    for i, (src, color) in enumerate([("speech", navy), ("music", teal)]):
        data = [r for r in mid if r[0] == src]
        v = 10*np.log10(sum(r[5] for r in data))
        d.bar(np.arange(5)+.18*(2*i-1), [r[3] for r in data], width=.36, color=color,
              label=f"{src.title()}  ({v:+.2f} dB)")
    d.set(xticks=np.arange(5), xticklabels=[f"{r[1]}–{r[2]}" for r in data],
          xlabel="Frequency (Hz)  /  legend shows total mid-band change", ylabel="Share of input mid power (%)")
    d.set_title("D    P4 cascade and source spectrum", loc="left")
    d.legend(framealpha=1, edgecolor="none", fontsize=9)
    fig.savefig(out / "choices.png", dpi=160)
    plt.close(fig)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    plot(parser.parse_args().output)
