#!/usr/bin/env python3
"""Independent SciPy re-computation of the member-7 evaluation metrics.

Re-computes, without MATLAB, the same quantities that
src/evaluation/run_evaluation.m produces:

  * FIR bank (window method, two low-pass difference construction, same as
    the project conventions) and IIR bank (Butterworth ZPK -> SOS);
  * overall complex response H_EQ = H_ref + sum_i (g_i - 1) * H_i
    (H_ref = exp(-j*2*pi*f*D/fs) for FIR, 1 for IIR);
  * anchor gains at 100/1000/6000 Hz for P0-P4 with the 1.5 dB threshold;
  * core-region mean/max absolute errors (60-150 / 600-1600 / 5000-10000 Hz);
  * group delay from the unwrapped phase with the -60 dB mask;
  * stability (max pole radius) and P0 flat-error / finite-impulse checks
    on the repository WAVs.

Timing is intentionally NOT re-computed here: it is machine-specific and is
owned by run_evaluation.m on the shared evaluation computer.

Outputs (default docs/results/evaluation/scipy/):
  anchor-gains.csv, core-errors.csv, group-delay.csv, branches.csv,
  finite-checks.csv, branch_response.png, combined_response.png,
  metadata.json (includes an automatic agreement check against the MATLAB
  tables when docs/results/evaluation/matlab/ is present).

Usage (from the repository root):
  python src/evaluation/verify_evaluation_scipy.py --repo . --out docs/results/evaluation/scipy
"""

import argparse
import csv
import hashlib
import json
import math
import re
from pathlib import Path

import numpy as np
import scipy
from scipy.io import wavfile
from scipy.signal import butter, firwin, windows, zpk2sos

BANDS = ("low", "mid", "high")
FILTER_TYPES = ("lowpass", "bandpass", "highpass")
PRESETS = ("P0", "P1", "P2", "P3", "P4")
DPI = 200


# ---------------------------------------------------------------- config

def read_config(config_path: Path) -> dict:
    code = config_path.read_text(encoding="utf-8")

    def numbers(name):
        match = re.search(r"^cfg\." + re.escape(name) + r"\s*=\s*(\[[^]]+\]|[^;\n]+);",
                          code, re.M)
        if not match:
            raise ValueError(f"Unable to locate cfg.{name} in {config_path.name}")
        return np.array([float(token) for token in
                         re.findall(r"-?\d+(?:\.\d+)?(?:e[+-]?\d+)?", match[1])])

    def scalar(name):
        value, = numbers(name)
        return float(value)

    def quoted(name):
        match = re.search(r"^cfg\." + re.escape(name) + r"\s*=\s*'([^']+)'", code, re.M)
        if not match:
            raise ValueError(f"Unable to locate cfg.{name} in {config_path.name}")
        return match.group(1)

    start, stop, length = re.search(
        r"logspace\(log10\(([\d.]+)\),\s*log10\(([\d.]+)\),\s*(\d+)\)", code).groups()
    crossings = numbers("crossoverHz")
    anchors = numbers("eval.anchorHz")
    grid = np.unique(np.r_[np.geomspace(float(start), float(stop), int(length)),
                           crossings, anchors])
    return {
        "fs": int(scalar("fsHz")),
        "firOrders": numbers("fir.orders").astype(int),
        "firBaselineOrder": int(scalar("fir.baselineOrder")),
        "firBaselineWindow": quoted("fir.baselineWindow"),
        "iirOrders": numbers("iir.prototypeOrders").astype(int),
        "iirBaseline": int(scalar("iir.baselinePrototypeOrder")),
        "crossovers": crossings,
        "anchors": anchors,
        "presetsDb": numbers("presetsDb").reshape(-1, 3),
        "presetNames": PRESETS,
        "cores": numbers("eval.coreBandsHz").reshape(3, 2),
        "grid": grid,
        "delayMaskDb": scalar("eval.delayMaskDb"),
        "flatErrorLimit": scalar("eval.flatErrorLimit"),
        "anchorErrorLimitDb": scalar("eval.anchorErrorLimitDb"),
    }


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def save_csv(path: Path, fields, rows):
    with open(path, "wt", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(fields)
        writer.writerows(rows)


# ---------------------------------------------------------------- designs

def design_fir_bank(cfg, order, window_name):
    """Same recipe as design_fir_bank.m / the conventions document."""
    fs = cfg["fs"]
    edge = np.asarray(cfg["crossovers"], dtype=float) / (fs / 2.0)
    n = order + 1
    win = window_name.lower()
    if win not in ("hamming", "hann"):
        raise ValueError(f"unsupported window {window_name}")
    # get_window(..., fftbins=False) == MATLAB 的 'symmetric' 窗
    h1 = firwin(n, edge[0], window=win, pass_zero=True, scale=True)
    h2 = firwin(n, edge[1], window=win, pass_zero=True, scale=True)
    delta = np.zeros(n)
    delta[order // 2] = 1.0
    return {
        "low": h1.astype(np.float64),
        "mid": (h2 - h1).astype(np.float64),
        "high": (delta - h2).astype(np.float64),
        "delay": order // 2,
    }


def design_iir_bank(cfg, proto_order):
    fs = cfg["fs"]
    crossings = cfg["crossovers"]
    cutoffs = (float(crossings[0]), crossings, float(crossings[1]))
    bank = {}
    for band, cutoff, btype in zip(BANDS, cutoffs, FILTER_TYPES):
        zeros, poles, gain = butter(proto_order, cutoff, btype=btype,
                                    output="zpk", fs=fs)
        # scipy zpk2sos folds the ZPK gain into the SOS numerators, so the
        # separate "gain" factor stays 1.0 (MATLAB zp2sos keeps it separate;
        # both conventions give the same overall transfer function).
        sos = zpk2sos(zeros, poles, gain)
        bank[band] = {
            "sos": sos,
            "gain": 1.0,
            "zpkGain": gain,
            "poles": poles,
            "maxPoleRadius": float(np.max(np.abs(poles))),
        }
    return bank


def safe_stats(values):
    valid = values[~np.isnan(values)]
    if valid.size == 0:
        return (float("nan"),) * 4
    return (float(np.mean(valid)), float(np.std(valid)),
            float(np.min(valid)), float(np.max(valid)))


# ---------------------------------------------------------------- response

def branch_response(branch, f_hz, fs):
    """Complex response of one branch (FIR vector or IIR dict) at f_hz."""
    z = np.exp(-1j * 2 * math.pi * np.asarray(f_hz, dtype=float) / fs)
    if isinstance(branch, np.ndarray):          # FIR taps
        return np.polyval(branch[::-1].astype(np.complex128), z)
    q_powers = np.stack([np.ones_like(z), z, z ** 2], axis=1)   # F x 3
    h = None
    for row in branch["sos"]:
        b = row[:3]
        a = row[3:]
        section = (q_powers @ b) / (q_powers @ a)
        h = section if h is None else h * section
    return branch["gain"] * h


def bank_responses(bank, mode, delay, f_hz, fs, presets_db):
    h_band = np.stack([branch_response(bank[b], f_hz, fs)
                       for b in BANDS], axis=1)                     # F x 3
    if mode == "fir":
        h_ref = np.exp(-1j * 2 * math.pi * np.asarray(f_hz) * delay / fs)
    else:
        h_ref = np.ones_like(np.asarray(f_hz, dtype=complex))
    gain = 10.0 ** (np.asarray(presets_db, dtype=float) / 20.0) - 1.0
    h_total = h_ref[:, None] + h_band @ gain.T                      # F x P
    return h_band, h_total


def group_delay_samples(h, f_hz, fs, mask_db):
    phase = np.unwrap(np.angle(h))
    omega = 2 * math.pi * np.asarray(f_hz, dtype=float) / fs
    gd = -np.gradient(phase, omega)
    mask = 20 * np.log10(np.abs(h) + np.finfo(float).tiny) >= mask_db
    gd = np.where(mask, gd, np.nan)
    return gd, mask


# ---------------------------------------------------------------- checks

def apply_equaliser_numpy(bank, mode, delay, x, gains_db):
    """Reference combination formula, mirroring apply_equaliser.m."""
    x = np.asarray(x, dtype=float).reshape(-1, 1)
    n = x.size
    if mode == "fir":
        d = min(delay, n)
        x_ref = np.vstack([np.zeros((d, 1)), x[:n - d]])
        y_bands = [np.convolve(x.ravel(), bank[b])[:n] for b in BANDS]
    else:
        from scipy.signal import sosfilt
        x_ref = x
        y_bands = [bank[b]["gain"] * sosfilt(bank[b]["sos"], x.ravel()) for b in BANDS]
    g = 10.0 ** (np.asarray(gains_db, dtype=float) / 20.0)
    y = x_ref + sum((g[i] - 1.0) * y_bands[i].reshape(-1, 1) for i in range(3))
    return y.ravel()


def flat_error(bank, mode, delay, x):
    y0 = apply_equaliser_numpy(bank, mode, delay, x, [0.0, 0.0, 0.0])
    n = x.size
    if mode == "fir":
        d = min(delay, n)
        x_ref = np.concatenate([np.zeros(d), x[:n - d]])
    else:
        x_ref = x
    return float(np.max(np.abs(y0 - x_ref)))


# ---------------------------------------------------------------- main

def main():
    repo = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=str(repo))
    parser.add_argument("--out", default="docs/results/evaluation/scipy")
    args = parser.parse_args()

    repo = Path(args.repo).resolve()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    cfg = read_config(repo / "src/evaluation/project_config.m")
    fs = cfg["fs"]
    grid = cfg["grid"]
    presets_db = cfg["presetsDb"]

    candidates = []
    for order in cfg["firOrders"]:
        candidates.append(("fir", order, "hamming"))
    candidates.append(("fir", cfg["firBaselineOrder"], "hann"))
    for order in cfg["iirOrders"]:
        candidates.append(("iir", order, ""))

    rows_anchor, rows_region, rows_delay, rows_branch, rows_finite = [], [], [], [], []
    figures_banks = {}

    # repository audio
    audio = {}
    for kind in ("speech", "music"):
        fs_a, data = wavfile.read(repo / f"assets/audio/{kind}.wav")
        assert fs_a == fs, f"{kind}.wav sample rate {fs_a} != {fs}"
        if data.ndim > 1:
            data = data.mean(axis=1)
        x = data.astype(np.float64)
        if np.max(np.abs(x)) > 1.0:
            x = x / 32768.0
        audio[kind] = x

    impulse = np.zeros(max(48000, 1))
    impulse[0] = 1.0

    for mode, order, window in candidates:
        label = f"{mode}/{window}/{order}" if mode == "fir" else f"iir/{order}"
        print(f"--- verify {label} ---")
        if mode == "fir":
            bank = design_fir_bank(cfg, order, window)
            delay = bank["delay"]
            max_pole = float("nan")
            taps = f"3 x {order + 1} taps"
        else:
            bank = design_iir_bank(cfg, order)
            delay = 0
            max_pole = max(bank[b]["maxPoleRadius"] for b in BANDS)
            taps = f"{sum(bank[b]['sos'].shape[0] for b in BANDS)} SOS"

        h_band, h_total = bank_responses(bank, mode, delay, grid, fs, presets_db)
        mag_db = 20 * np.log10(np.abs(h_total) + np.finfo(float).tiny)
        anchor_idx = [int(np.where(grid == a)[0][0]) for a in cfg["anchors"]]

        cand_max_anchor = 0.0
        for p, preset in enumerate(cfg["presetNames"]):
            for k, anchor in enumerate(cfg["anchors"]):
                measured = float(mag_db[anchor_idx[k], p])
                target = float(presets_db[p, k])
                err = abs(measured - target)
                cand_max_anchor = max(cand_max_anchor, err)
                direction = 1
                if p in (1, 2, 3):
                    adj = int(np.argmax(np.abs(presets_db[p])))
                    if adj == k:
                        direction = int(np.sign(measured) == np.sign(target)
                                        and measured != 0)
                rows_anchor.append([mode, window, order, preset, BANDS[k],
                                    anchor, target, measured, err,
                                    int(err <= cfg["anchorErrorLimitDb"]), direction])

        worst_region = 0.0
        for p, preset in enumerate(cfg["presetNames"]):
            for k in range(3):
                idx = (grid >= cfg["cores"][k, 0]) & (grid <= cfg["cores"][k, 1])
                target = float(presets_db[p, k])
                err_vec = np.abs(mag_db[idx, p] - target)
                gd_ms, _ = group_delay_samples(h_band[:, k], grid, fs,
                                               cfg["delayMaskDb"])
                gd_ms = gd_ms[idx] * 1000.0 / fs
                valid = gd_ms[~np.isnan(gd_ms)]
                rows_region.append([mode, window, order, preset, BANDS[k],
                                    cfg["cores"][k, 0], cfg["cores"][k, 1],
                                    int(np.count_nonzero(idx)), target,
                                    float(np.mean(err_vec)),
                                    float(np.max(err_vec)),
                                    float(np.mean(valid)) if valid.size else float("nan"),
                                    float(np.min(valid)) if valid.size else float("nan"),
                                    float(np.max(valid)) if valid.size else float("nan")])
                worst_region = max(worst_region, float(np.max(err_vec)))

        for k in range(3):
            gd_s, mask = group_delay_samples(h_band[:, k], grid, fs,
                                             cfg["delayMaskDb"])
            mean_s, std_s, min_s, max_s = safe_stats(gd_s)
            rows_delay.append([mode, window, order, BANDS[k],
                               mean_s, std_s, min_s, max_s,
                               mean_s * 1000.0 / fs,
                               100.0 * np.count_nonzero(~mask) / mask.size])

        for b in BANDS:
            if mode == "fir":
                rows_branch.append([mode, window, order, b, order + 1, 0,
                                    max_pole, "fir (all-zero)"])
            else:
                rows_branch.append([mode, window, order, b,
                                    order if b != "mid" else 2 * order,
                                    int(bank[b]["sos"].shape[0]),
                                    bank[b]["maxPoleRadius"], "iir (butterworth)"])

        flat_speech = flat_error(bank, mode, delay, audio["speech"])
        flat_music = flat_error(bank, mode, delay, audio["music"])
        y_imp = apply_equaliser_numpy(bank, mode, delay, impulse,
                                      presets_db[4])
        finite = bool(np.all(np.isfinite(y_imp)))
        rows_finite.append([mode, window, order, flat_speech, flat_music,
                            finite,
                            int(flat_speech <= cfg["flatErrorLimit"]
                                and flat_music <= cfg["flatErrorLimit"] and finite)])

        if (mode, order, window) == ("fir", cfg["firBaselineOrder"],
                                     cfg["firBaselineWindow"]) or \
                (mode == "iir" and order == cfg["iirBaseline"]):
            figures_banks[label] = (bank, mode, delay)

    # ---------------- CSV output ----------------
    save_csv(out / "anchor-gains.csv",
             ["Mode", "WindowName", "Order", "Preset", "Band", "FrequencyHz",
              "TargetDb", "MeasuredDb", "AbsoluteErrorDb", "Passed",
              "DirectionCorrect"], rows_anchor)
    save_csv(out / "core-errors.csv",
             ["Mode", "WindowName", "Order", "Preset", "Band", "StartHz",
              "EndHz", "GridPoints", "TargetDb", "MeanAbsoluteErrorDb",
              "MaxAbsoluteErrorDb", "MeanDelayMs", "MinDelayMs",
              "MaxDelayMs"], rows_region)
    save_csv(out / "group-delay.csv",
             ["Mode", "WindowName", "Order", "Band", "MeanSamples",
              "StdSamples", "MinSamples", "MaxSamples", "MeanMs",
              "MaskedPercent"], rows_delay)
    save_csv(out / "branches.csv",
             ["Mode", "WindowName", "Order", "Band", "ActualOrder",
              "SOSCount", "MaxPoleRadius", "Family"], rows_branch)
    save_csv(out / "finite-checks.csv",
             ["Mode", "WindowName", "Order", "FlatMaxErrorSpeech",
              "FlatMaxErrorMusic", "FiniteImpulse",
              "AcceptancePassed"], rows_finite)

    # ---------------- figures ----------------
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        fig, axes = plt.subplots(2, 1, figsize=(9, 7), sharex=True)
        for ax, (label, (bank, mode, delay)) in zip(axes, figures_banks.items()):
            h_band, _ = bank_responses(bank, mode, delay, grid, fs, presets_db)
            for k, band_name in enumerate(BANDS):
                ax.semilogx(grid, 20 * np.log10(np.abs(h_band[:, k]) + 1e-12),
                            label=band_name, lw=1.2)
            ax.set_ylim(-100, 8)
            ax.grid(True, which="both", alpha=0.3)
            ax.set_ylabel("magnitude (dB)")
            ax.set_title(label)
            ax.legend(loc="lower left", fontsize=8)
        axes[-1].set_xlabel("frequency (Hz)")
        fig.tight_layout()
        fig.savefig(out / "branch_response.png", dpi=DPI)
        plt.close(fig)

        fig, axes = plt.subplots(2, 1, figsize=(9, 7), sharex=True)
        for ax, (label, (bank, mode, delay)) in zip(axes, figures_banks.items()):
            _, h_total = bank_responses(bank, mode, delay, grid, fs, presets_db)
            for p, preset in enumerate(cfg["presetNames"]):
                ax.semilogx(grid,
                            20 * np.log10(np.abs(h_total[:, p]) + 1e-12),
                            label=f"{preset} {presets_db[p].tolist()} dB", lw=1.1)
            ax.set_ylim(-35, 20)
            ax.grid(True, which="both", alpha=0.3)
            ax.set_ylabel("EQ gain (dB)")
            ax.set_title(label)
            ax.legend(loc="upper left", fontsize=7)
        axes[-1].set_xlabel("frequency (Hz)")
        fig.tight_layout()
        fig.savefig(out / "combined_response.png", dpi=DPI)
        plt.close(fig)
    except Exception as exc:                                  # matplotlib optional
        print(f"figures skipped: {exc}")

    # ---------------- agreement with MATLAB ----------------
    agreement = {}
    matlab_dir = out.parent / "matlab"
    if (matlab_dir / "anchor-gains.csv").exists():
        with open(matlab_dir / "anchor-gains.csv", encoding="utf-8-sig") as fh:
            matlab_rows = list(csv.DictReader(fh))
        key = lambda r: (r["Mode"], r["WindowName"], r["Order"],
                         r["Preset"], r["Band"])
        mine = {key({"Mode": r[0], "WindowName": r[1] or "", "Order": str(r[2]),
                     "Preset": r[3], "Band": r[4]}): r[7] for r in rows_anchor}
        diffs = []
        for row in matlab_rows:
            k = key(row)
            if k in mine:
                diffs.append(abs(float(row["MeasuredDb"]) - float(mine[k])))
        if diffs:
            agreement = {"matched_rows": len(diffs),
                         "max_measured_db_diff": max(diffs)}
            print(f"agreement with MATLAB: {len(diffs)} rows, "
                  f"max |Δ measured dB| = {max(diffs):.3e}")

    metadata = {
        "runtime": {"python": ".".join(map(str, __import__('sys').version_info[:3])),
                    "numpy": np.__version__,
                    "scipy": scipy.__version__},
        "config_file": "src/evaluation/project_config.m",
        "config_sha256": sha256(repo / "src/evaluation/project_config.m"),
        "inputs": {kind: {"file": f"assets/audio/{kind}.wav",
                          "sha256": sha256(repo / f"assets/audio/{kind}.wav"),
                          "samples": int(audio[kind].size)} for kind in audio},
        "sample_rate_hz": fs,
        "evaluation_grid_points": int(grid.size),
        "crossovers_hz": cfg["crossovers"].tolist(),
        "anchor_frequencies_hz": cfg["anchors"].tolist(),
        "maximum_preset_anchor_error_db": cfg["anchorErrorLimitDb"],
        "flat_error_limit": cfg["flatErrorLimit"],
        "group_delay_mask_below_db": cfg["delayMaskDb"],
        "fir_orders": cfg["firOrders"].tolist(),
        "fir_baseline_window": cfg["firBaselineWindow"],
        "iir_prototype_orders": cfg["iirOrders"].tolist(),
        "note": ("SOS section pairing/ordering may differ from MATLAB zp2sos; "
                 "compare complex responses, poles and outputs, not SOS rows. "
                 "Timing is intentionally not recomputed here (machine-specific, "
                 "owned by run_evaluation.m)."),
        "agreement_with_matlab": agreement,
    }
    with open(out / "metadata.json", "wt", encoding="utf-8") as handle:
        json.dump(metadata, handle, indent=2)
    print(f"done -> {out}")


if __name__ == "__main__":
    main()
