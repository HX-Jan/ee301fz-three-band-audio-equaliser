#!/usr/bin/env python3
"""Independent Butterworth IIR verification on the project configuration and WAVs."""

import argparse
import csv
import gzip
import hashlib
import json
import os
from pathlib import Path
import re

import numpy as np
import scipy
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, sosfreqz, zpk2sos


BANDS = ("low", "mid", "high")
FILTER_TYPES = ("lowpass", "bandpass", "highpass")
COLORS = ("#137377", "#665687", "#a65d38")
LINESTYLES = ("-", "--", ":")
PRESETS = ("P0", "P1", "P2", "P3", "P4")
DPI = 350


def read_config(source):
    code = source.read_text(encoding="utf-8")

    def numbers(name):
        match = re.search(r"^cfg\." + re.escape(name) + r"\s*=\s*(\[[^]]+\]|[^;]+);", code, re.M)
        if not match:
            raise ValueError(f"Unable to locate cfg.{name} in {source.name}")
        return np.array([float(token) for token in re.findall(r"-?\d+(?:\.\d+)?(?:e[+-]?\d+)?", match[1])])

    def scalar(name):
        value, = numbers(name)
        return value

    start, stop, length = re.search(
        r"logspace\(log10\(([\d.]+)\),\s*log10\(([\d.]+)\),\s*(\d+)\)", code
    ).groups()
    crossings = numbers("crossoverHz")
    anchors = numbers("eval.anchorHz")
    grid = np.unique(np.r_[np.geomspace(float(start), float(stop), int(length)), crossings, anchors])
    return {
        "fs": int(scalar("fsHz")),
        "baseline": int(scalar("iir.baselinePrototypeOrder")),
        "orders": numbers("iir.prototypeOrders").astype(int),
        "crossings": crossings,
        "anchors": anchors,
        "presetsDb": numbers("presetsDb").reshape(-1, 3),
        "cores": numbers("eval.coreBandsHz").reshape(3, 2),
        "grid": grid,
        "delayMaskDb": scalar("eval.delayMaskDb"),
        "flatErrorLimit": scalar("eval.flatErrorLimit"),
        "anchorErrorLimitDb": scalar("eval.anchorErrorLimitDb"),
    }


def save_csv(path, fields, rows):
    open_csv = gzip.open if path.suffix == ".gz" else open
    with open_csv(path, "wt", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, lineterminator='\n')
        writer.writerow(fields)
        writer.writerows(rows)


def design_bank(fs, crossings, order):
    cutoffs = (float(crossings[0]), crossings, float(crossings[1]))
    bank = {}
    for band, cutoff, btype in zip(BANDS, cutoffs, FILTER_TYPES):
        zeros, poles, gain = butter(order, cutoff, btype=btype, output="zpk", fs=fs)
        bank[band] = {
            "zeros": zeros,
            "poles": poles,
            "gain": gain,
            "sos": zpk2sos(zeros, poles, 1.0, pairing="nearest"),
        }
    return bank


def decibels(response):
    return 20 * np.log10(np.maximum(np.abs(response), np.finfo(float).tiny))


def frequency_responses(bank, frequencies, fs, gain_deltas):
    branches = np.array([
        stage["gain"] * sosfreqz(stage["sos"], worN=frequencies, fs=fs)[1]
        for stage in bank.values()
    ])
    combined = 1 + np.sum(gain_deltas[:, :, None] * branches[None, :, :], axis=1)
    return branches, combined


def time_responses(bank, x, gain_deltas):
    branches = np.array([
        stage["gain"] * sosfilt(stage["sos"], x) for stage in bank.values()
    ])
    combined = x + np.sum(gain_deltas[:, :, None] * branches[None, :, :], axis=1)
    return branches, combined


def characterize(response, grid, fs, threshold_db):
    gain_db = decibels(response)
    phase = np.unwrap(np.angle(response), axis=-1)
    delay = -np.gradient(phase, 2 * np.pi * grid / fs, axis=-1, edge_order=2)
    delay[gain_db < threshold_db] = np.nan
    return gain_db, phase, delay


def plot_evidence(out, cfg, banks, branch, overall, vector):
    os.environ.setdefault("MPLCONFIGDIR", str(out.parent / ".iir-mpl-cache"))
    import matplotlib as mpl

    mpl.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.lines import Line2D
    from matplotlib.ticker import FixedLocator, FuncFormatter, NullFormatter

    mpl.rcParams.update({
        "font.family": "sans-serif",
        "font.sans-serif": ["Arial", "Helvetica", "DejaVu Sans"],
        "font.size": 8,
        "axes.labelsize": 8,
        "axes.titlesize": 8,
        "axes.spines.right": False,
        "axes.spines.top": False,
        "axes.linewidth": 0.65,
        "legend.frameon": False,
        "pdf.fonttype": 42,
        "svg.fonttype": "none",
    })
    def save_figure(figure, stem):
        figure.savefig(out / f"{stem}.png", dpi=DPI)
        if vector is not None:
            figure.savefig(vector / f"{stem}.pdf")
            figure.savefig(vector / f"{stem}.svg")

    circle = np.exp(1j * np.linspace(0, 2 * np.pi, 720))
    baseline = cfg["baseline"]
    fig, axes = plt.subplots(1, 3, figsize=(7.2, 2.65))
    for i, (ax, (band, stage)) in enumerate(zip(axes, banks[baseline].items())):
        ax.axhline(0, color="#d5dbdf", lw=0.6, zorder=0)
        ax.axvline(0, color="#d5dbdf", lw=0.6, zorder=0)
        ax.plot(circle.real, circle.imag, ls="--", color="#77838c", lw=0.8)
        for key, marker, color in (("zeros", "o", "#64748b"), ("poles", "x", "#137377")):
            unique, counts = np.unique(stage[key], return_counts=True)
            ax.plot(unique.real, unique.imag, ls="none", marker=marker, ms=6,
                    markeredgewidth=1.4, markerfacecolor="none", color=color)
            for root, count in zip(unique, counts):
                if count > 1:
                    offset = -5 if root.real > 0 else 5
                    align = "right" if root.real > 0 else "left"
                    ax.annotate(f"×{count}", (root.real, root.imag), xytext=(offset, 16 if root.real > 0 else 7),
                                textcoords="offset points", color=color, ha=align, fontsize=7)
        radius = max(np.abs(stage["poles"]))
        ax.set_title(f"{chr(97+i)}   {band.capitalize()}   |p|max = {radius:.5f}", loc="left", pad=7)
        ax.set(xlim=(-1.16, 1.16), ylim=(-1.16, 1.16), aspect="equal", xlabel="Real part",
               xticks=(-1, 0, 1), yticks=(-1, 0, 1))
    axes[0].set_ylabel("Imaginary part")
    fig.legend(handles=[
        Line2D([], [], color="#77838c", ls="--", label="Unit circle"),
        Line2D([], [], color="#64748b", marker="o", ls="none", markerfacecolor="none", label="Zero"),
        Line2D([], [], color="#137377", marker="x", ls="none", label="Pole"),
    ], loc="lower center", ncol=3, bbox_to_anchor=(0.5, 0.005))
    fig.subplots_adjust(left=0.08, right=0.985, top=0.88, bottom=0.23, wspace=0.30)
    save_figure(fig, "poles_baseline")
    plt.close(fig)

    grid = cfg["grid"]
    transitions = [(f * 2**(-1/3), f * 2**(1/3)) for f in cfg["crossings"]]
    order_handles = [
        Line2D([], [], color=color, ls=style, lw=1.55, label=f"Prototype order {order}")
        for order, color, style in zip(cfg["orders"], COLORS, LINESTYLES)
    ]

    def frequency_axis(ax):
        for left, right in transitions:
            ax.axvspan(left, right, fc="#e8ebef", alpha=0.68, lw=0, zorder=0)
        for crossover in cfg["crossings"]:
            ax.axvline(crossover, color="#9ba3ad", lw=0.7, zorder=1)
        ax.set_xscale("log")
        ax.set_xlim(grid[0], grid[-1])
        ax.xaxis.set_major_locator(FixedLocator([20, 100, 250, 1000, 2500, 6000, 20000]))
        ax.xaxis.set_major_formatter(FuncFormatter(lambda f, p: f"{f/1000:g}k" if f >= 1000 else f"{f:g}"))
        ax.xaxis.set_minor_formatter(NullFormatter())
        ax.tick_params(axis="x", which="minor", length=0)
        ax.grid(axis="y", color="#e3e7eb", lw=0.6)
        ax.set_axisbelow(True)

    fig, axes = plt.subplots(3, 3, figsize=(7.2, 5.8), sharex=True, sharey="row")
    for row, ylabel in enumerate(("Magnitude (dB)", "Unwrapped phase (rad)", "Group delay (ms)")):
        for col, band in enumerate(BANDS):
            ax = axes[row, col]
            frequency_axis(ax)
            for i, (order, color, style) in enumerate(zip(cfg["orders"], COLORS, LINESTYLES)):
                values = branch[order][row][col]
                if row == 2:
                    values = values * 1000 / cfg["fs"]
                ax.plot(grid, values, color=color, ls=style, lw=1.5 if i == 0 else 1.15, zorder=2)
            if row == 0:
                ax.set_ylim(-120, 5)
                ax.set_title(f"{chr(97+col)}   {band.capitalize()}", loc="left")
            if row == 2:
                ax.set_xlabel("Frequency (Hz)")
        axes[row, 0].set_ylabel(ylabel)
    fig.legend(handles=order_handles, loc="lower center", ncol=3, bbox_to_anchor=(0.5, 0.008))
    fig.subplots_adjust(left=0.10, right=0.985, top=0.94, bottom=0.17, wspace=0.14, hspace=0.20)
    save_figure(fig, "branch_response")
    plt.close(fig)

    fig, axes = plt.subplots(2, 2, figsize=(7.2, 4.5), sharex=True, sharey=True)
    for p, ax in enumerate(axes.flat, start=1):
        frequency_axis(ax)
        nominal = np.r_[cfg["presetsDb"][p], cfg["presetsDb"][p][-1]]
        ax.step(np.r_[grid[0], cfg["crossings"], grid[-1]], nominal, where="post",
                color="#79828d", lw=0.8, alpha=0.8, zorder=1)
        for i, (order, color, style) in enumerate(zip(cfg["orders"], COLORS, LINESTYLES)):
            ax.plot(grid, overall[order][0][p], color=color, ls=style, lw=1.65 if i == 0 else 1.25,
                    zorder=2)
        gains = ", ".join(f"{g:+.0f}" if g else "0" for g in cfg["presetsDb"][p])
        ax.set_title(f"{chr(96+p)}   P{p}   [{gains}] dB", loc="left")
    for ax in axes[-1]:
        ax.set_xlabel("Frequency (Hz)")
    for ax in axes[:, 0]:
        ax.set_ylabel("Combined gain (dB)")
    fig.legend(handles=order_handles + [Line2D([], [], color="#79828d", lw=0.8, label="Nominal gain")],
               loc="lower center", ncol=4, bbox_to_anchor=(0.5, 0.005))
    fig.subplots_adjust(left=0.10, right=0.985, top=0.92, bottom=0.19, wspace=0.12, hspace=0.24)
    save_figure(fig, "combined_response")
    plt.close(fig)


def evaluate(repo, out):
    source = repo / "src" / "evaluation" / "project_config.m"
    cfg = read_config(source)
    fs, grid = cfg["fs"], cfg["grid"]
    deltas = 10**(cfg["presetsDb"] / 20) - 1
    cutoffs = (cfg["crossings"][:1], cfg["crossings"], cfg["crossings"][1:])
    signals = {"impulse": np.r_[1.0, np.zeros(fs - 1)]}
    audio_metadata = {}
    for kind in ("speech", "music"):
        path = repo / "assets" / "audio" / f"{kind}.wav"
        rate, data = wavfile.read(path)
        if rate != fs or data.ndim != 1 or data.dtype != np.int16:
            raise ValueError(f"Expected a mono {fs} Hz PCM16 file at {path.name}")
        signals[kind] = data.astype(float) / 32768
        audio_metadata[kind] = {
            "file": f"assets/audio/{path.name}",
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "samples": len(data),
            "input_peak": float(np.max(np.abs(signals[kind]))),
        }

    banks, branch, overall = {}, {}, {}
    stats, roots, coefficients, anchors, core, crossings, transitions, finite = ([] for _ in range(8))
    anchor_indices = np.searchsorted(grid, cfg["anchors"])
    cross_indices = np.searchsorted(grid, cfg["crossings"])
    for order in cfg["orders"]:
        bank = banks[order] = design_bank(fs, cfg["crossings"], order)
        branches, combined = frequency_responses(bank, grid, fs, deltas)
        branch[order] = characterize(branches, grid, fs, cfg["delayMaskDb"])
        overall[order] = characterize(combined, grid, fs, cfg["delayMaskDb"])
        for band, cutoff in zip(BANDS, cutoffs):
            stage = bank[band]
            radius = max(np.abs(stage["poles"]))
            stats.append((order, band, int(cutoff[0]), int(cutoff[-1]), len(stage["poles"]),
                          len(stage["sos"]), radius, 1 - radius, stage["gain"], radius < 1))
            for roots_name in ("zeros", "poles"):
                for k, root in enumerate(stage[roots_name], start=1):
                    roots.append((order, band, roots_name[:-1], k, root.real, root.imag, abs(root)))
            for k, section in enumerate(stage["sos"], start=1):
                coefficients.append((order, band, k, *section, stage["gain"]))

        for kind, x in signals.items():
            branch_output, combined_output = time_responses(bank, x, deltas)
            for role, response in [("branch", zip(BANDS, branch_output)),
                                   ("combined", zip(PRESETS, combined_output))]:
                for label, y in response:
                    flat_error = np.max(np.abs(y - x)) if label == "P0" else ""
                    finite.append((order, kind, role, label, len(x), len(y),
                                   np.isfinite(y).all(), np.max(np.abs(x)),
                                   np.max(np.abs(y)), flat_error))
        for k, frequency in enumerate(cfg["anchors"]):
            time = np.arange(2 * fs) / fs
            sinusoid = np.sin(2 * np.pi * frequency * time)
            quadrature = np.cos(2 * np.pi * frequency * time)
            _, output = time_responses(bank, 0.5 * sinusoid, deltas)
            basis = np.column_stack((sinusoid[fs:], quadrature[fs:]))
            fit = np.linalg.lstsq(basis, output[:, fs:].T, rcond=None)[0]
            complex_ratio = (fit[0] + 1j * fit[1]) / 0.5
            measured = decibels(complex_ratio)
            simulated_response = combined[:, anchor_indices[k]]
            theoretical = decibels(simulated_response)
            for j, name in enumerate(PRESETS):
                target = cfg["presetsDb"][j, k]
                error = abs(measured[j] - target)
                anchors.append((order, name, BANDS[k], frequency, target, theoretical[j],
                                measured[j], measured[j] - theoretical[j], error,
                                abs(complex_ratio[j] - simulated_response[j]),
                                error <= cfg["anchorErrorLimitDb"]))
        response_db, phase, delay = overall[order]
        for k, band in enumerate(BANDS):
            lower, upper = cfg["cores"][k]
            inside = (grid >= lower) & (grid <= upper)
            for j, name in enumerate(PRESETS):
                if j == 0:
                    continue
                target = cfg["presetsDb"][j, k]
                error = np.abs(response_db[j, inside] - target)
                valid_delay = delay[j, inside][np.isfinite(delay[j, inside])] * 1000 / fs
                core.append((order, name, band, lower, upper, target, np.sum(inside),
                             error.mean(), error.max(), len(valid_delay), valid_delay.min(),
                             np.median(valid_delay), valid_delay.max()))
        for j, name in enumerate(PRESETS):
            for idx in cross_indices:
                frequency = grid[idx]
                crossings.append((order, name, frequency, response_db[j, idx], phase[j, idx],
                                  delay[j, idx], delay[j, idx] * 1000 / fs))
                if j == 0:
                    continue
                lower_freq, upper_freq = frequency * 2**(-1/3), frequency * 2**(1/3)
                indices = np.flatnonzero((grid >= lower_freq) & (grid <= upper_freq))
                minimum = indices[np.argmin(response_db[j, indices])]
                maximum = indices[np.argmax(response_db[j, indices])]
                transitions.append((order, name, frequency, lower_freq, upper_freq,
                                    grid[minimum], response_db[j, minimum],
                                    grid[maximum], response_db[j, maximum]))

    save_csv(out / "stability.csv", ("prototype_order", "branch", "lower_hz", "upper_hz",
             "actual_order", "sos_count", "max_pole_radius", "stability_margin", "overall_gain",
             "stable"), stats)
    save_csv(out / "zeros_and_poles.csv", ("prototype_order", "branch", "root_type", "root_index",
             "real", "imaginary", "radius"), roots)
    save_csv(out / "sos.csv", ("prototype_order", "branch", "section", "b0", "b1", "b2",
             "a0", "a1", "a2", "branch_overall_gain"), coefficients)
    save_csv(out / "anchor_gains.csv", ("prototype_order", "preset", "band", "frequency_hz",
             "target_db", "theoretical_db", "measured_db", "measured_minus_theoretical_db",
             "absolute_target_error_db", "absolute_complex_residual", "pass_target_error"), anchors)
    save_csv(out / "core_metrics.csv", ("prototype_order", "preset", "band", "lower_hz", "upper_hz",
             "target_db", "grid_point_count", "mean_absolute_error_db", "max_absolute_error_db",
             "valid_delay_count", "min_delay_ms", "median_delay_ms", "max_delay_ms"), core)
    save_csv(out / "crossovers.csv", ("prototype_order", "preset", "frequency_hz", "gain_db",
             "unwrapped_phase_rad", "group_delay_samples", "group_delay_ms"), crossings)
    save_csv(out / "transition_extrema.csv", ("prototype_order", "preset", "crossover_hz",
             "lower_hz", "upper_hz", "minimum_frequency_hz", "minimum_gain_db",
             "maximum_frequency_hz", "maximum_gain_db"), transitions)
    save_csv(out / "finite_checks.csv", ("prototype_order", "input", "response_type", "response",
             "input_samples", "output_samples", "all_finite", "input_peak", "output_peak",
             "flat_max_absolute_error"), finite)

    def grid_rows():
        for order in cfg["orders"]:
            for source_type, labels, result in [
                ("branch", BANDS, branch[order]), ("combined", PRESETS, overall[order])
            ]:
                magnitude, phase, delay = result
                for j, label in enumerate(labels):
                    for frequency, mag, angle, samples in zip(grid, magnitude[j], phase[j], delay[j]):
                        yield (order, source_type, label, frequency, mag, angle,
                               samples if np.isfinite(samples) else "",
                               samples * 1000 / fs if np.isfinite(samples) else "")

    save_csv(out / "response_grid.csv.gz", ("prototype_order", "response_type", "response",
             "frequency_hz", "gain_db", "unwrapped_phase_rad", "group_delay_samples",
             "group_delay_ms"), grid_rows())

    metadata = {
        "runtime": {"python": os.sys.version.split()[0], "numpy": np.__version__, "scipy": scipy.__version__},
        "config_file": "src/evaluation/project_config.m",
        "config_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
        "sample_rate_hz": fs,
        "evaluation_grid_points": len(grid),
        "baseline_prototype_order": cfg["baseline"],
        "crossovers_hz": cfg["crossings"].tolist(),
        "anchor_frequencies_hz": cfg["anchors"].tolist(),
        "maximum_preset_anchor_error_db": cfg["anchorErrorLimitDb"],
        "group_delay_mask_below_db": cfg["delayMaskDb"],
        "inputs": audio_metadata,
        "sos_convention": "gain * sosfilt(zpk2sos(z, p, 1, pairing=nearest), x), gain applied once per branch. Section ordering can vary by backend.",
        "tone_measurement": "Separate 2 s sine per anchor at peak 0.5. First second discarded. Second second fit against sine and cosine at known frequency.",
        "core_mean": "Unweighted mean across points in the shared logarithmic grid that lie within each core interval.",
        "transition_extrema": "Observed grid extrema in each one-third octave interval on either side of each crossover.",
        "group_delay": "Negative derivative of unwrapped phase versus radians per sample. Grid points below configured magnitude threshold are blank.",
        "flat_error_limit": cfg["flatErrorLimit"],
    }
    with (out / "metadata.json").open("w", encoding="utf-8") as handle:
        json.dump(metadata, handle, indent=2)
        handle.write("\n")

    assert all(row[-1] for row in stats)
    assert all(row[6] and row[4] == row[5] for row in finite)
    assert all(row[-1] == 0 for row in finite if row[3] == "P0")
    assert all(row[-1] and row[-2] < 1e-9 for row in anchors)
    for order in cfg["orders"]:
        worst_anchor = max(row[8] for row in anchors if row[0] == order)
        worst_core = max(row[8] for row in core if row[0] == order)
        pole_radius = max(row[6] for row in stats if row[0] == order)
        print(f"Order {order} | max radius {pole_radius:.10f} | max anchor error {worst_anchor:.6f} dB"
              f" | max core error {worst_core:.6f} dB")
    print(f"{len(finite)} time-domain checks and {len(anchors)} steady-state tone checks passed."
          f" Worst complex residual {max(row[-2] for row in anchors):.3e}.")
    return cfg, banks, branch, overall


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True, type=Path, help="Project checkout with shared config and WAVs")
    parser.add_argument("--out", required=True, type=Path, help="Evidence output directory")
    parser.add_argument("--vector", type=Path, help="Optional directory for PDF and SVG figure exports")
    args = parser.parse_args()
    if args.vector is not None:
        args.vector.mkdir(parents=True, exist_ok=True)
    args.out.mkdir(parents=True, exist_ok=True)
    cfg, banks, branch, overall = evaluate(args.repo, args.out)
    plot_evidence(args.out, cfg, banks, branch, overall, args.vector)


if __name__ == "__main__":
    main()
