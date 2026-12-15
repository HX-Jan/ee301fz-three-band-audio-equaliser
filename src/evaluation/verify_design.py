"""Independent reconstruction of the design acceptance run, including WAV export."""
import argparse
import csv
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy import io, signal

import verify_extended_scipy as ref


def rows(path):
    with path.open(encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def baseline(out):
    directory = out / "legacy"
    (directory / "matlab").mkdir(parents=True, exist_ok=True)
    shutil.copyfile(out / "baseline/evaluation/anchor-gains.csv", directory / "matlab/anchor-gains.csv")
    subprocess.run([sys.executable, str(Path(__file__).with_name("verify_evaluation_scipy.py")),
                    "--repo", str(ref.ROOT), "--out", str(directory / "scipy")], check=True)
    meta = json.loads((directory / "scipy/metadata.json").read_text(encoding="utf-8"))
    result = meta["agreement_with_matlab"]
    assert result["matched_rows"] == 105 and result["max_measured_db_diff"] <= 1e-10
    return result


def reconstruct(x, gains):
    a = 10**(np.array(gains)/20)
    h = a @ ref.fir(512, "hamming")
    yield "fir512", signal.oaconvolve(x, h)[256:256+len(x)]
    for n in (2, 4):
        y = x + sum((value-1)*signal.sosfilt(sos, x)
                    for value, sos in zip(a, ref.parallel(n)))
        yield f"parallel{n}", y
    yield "cascade", signal.sosfilt(ref.cascade(gains), x)


def verify_audio(out):
    metrics = rows(out / "audio.csv")
    clips = rows(out / "clips.csv")
    assert len(metrics) == 48 and len(clips) == 60
    by_system = {(r["Source"], r["Preset"], r["System"]): r for r in metrics}
    by_file = {r["File"]: r for r in clips}
    max_db = max_pcm = max_peak = 0.
    for source, digest in [
        ("speech", "fd63f9e646f46b731cec786fb7ab9c266da79f1734cdeca7b3d2329bdaf333eb"),
        ("music", "b86ee784e68325285da65fcd8bf29644dc74b6d90a03c61212f725240a577200")
    ]:
        data = (ref.ROOT / f"assets/audio/{source}.wav").read_bytes()
        assert hashlib.sha256(data).hexdigest() == digest
        x = ref.audio(source)
        frame = slice(2*ref.FS, 3*ref.FS)
        for name, g in ref.PRESETS.items():
            group = {"original": x[frame]}
            for system, y in reconstruct(x, g):
                row = by_system.pop((source, name, system))
                group[system] = y[frame]
                peak = np.max(np.abs(y))
                db = ref.welch(np.stack([x, y]))[2]
                expected = np.array([float(row[b+"Db"]) for b in ("Low", "Mid", "High")])
                np.testing.assert_allclose(db, expected, rtol=0, atol=1e-10)
                max_db = max(max_db, float(np.max(np.abs(db-expected))))
                assert abs(peak-float(row["Peak"])) < 1e-10
                max_peak = max(max_peak, float(abs(peak-float(row["Peak"]))))
                assert np.count_nonzero(np.abs(y) > 1) == int(row["Over"])
                assert abs(min(1, .99/max(peak, .5))-float(row["PairScale"])) < 1e-10
            scale = min(1, .99/np.max(np.abs(list(group.values()))))
            for system, part in group.items():
                filename = f"{source}-{name}-{system}.wav"
                clip = by_file.pop(filename)
                assert (int(clip["FirstSample"]), int(clip["LastSample"])) == (frame.start+1, frame.stop)
                assert abs(scale-float(clip["GroupScale"])) < 1e-10
                fs, pcm = io.wavfile.read(out / "clips" / filename)
                assert fs == ref.FS and pcm.shape == (fs,) and pcm.dtype == np.int16
                error = np.max(np.abs(pcm.astype(float)/32768-scale*part))
                assert error <= 1/32768+1e-10
                max_pcm = max(max_pcm, float(error))
    assert not by_system and not by_file
    return dict(outputs=len(metrics), clips=len(clips), max_band_db=max_db,
                max_peak=max_peak, max_pcm=max_pcm)


def verify(out):
    if not __debug__:
        raise RuntimeError("Run without -O so that acceptance assertions are enabled.")
    target = out / "verified.json"
    target.unlink(missing_ok=True)
    status = json.loads((out / "matlab.json").read_text(encoding="utf-8-sig"))
    legacy = baseline(out)
    ref.OUT = out / "extended"
    ref.main()
    extended = json.loads((ref.OUT / "agreement.json").read_text(encoding="utf-8"))
    audio = verify_audio(out)
    timings = rows(ref.OUT / "timing.csv") if status["timingIncluded"] else []
    if status["timingIncluded"]:
        paths = [(p, n) for p in ("fft", "fft-combined", "time", "ola") for n in (256, 512, 1024)]
        paths += [("iir", n) for n in (2, 3, 4)] + [("iir-cascade", 6)]
        assert len(timings) == 32
        assert {(r["Source"], r["Path"], int(r["Order"])) for r in timings} == {
            (s, p, n) for s in ("speech", "music") for p, n in paths}
        assert all(int(r["Samples"]) == 480000 and 0 < float(r["TimeMs"]) < np.inf for r in timings)
    result = dict(run=status, legacy=legacy, extended=extended, audio=audio, timing_rows=len(timings))
    target.write_text(json.dumps(result, indent=2)+"\n", encoding="utf-8")
    print("ASTRA SCIPY PASS", audio, "timeit rows", len(timings))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="fresh output of run_design_acceptance")
    verify(parser.parse_args().output.resolve())
