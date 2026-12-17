"""Check committed Git objects only. No MATLAB or PR code is executed."""
import argparse
from pathlib import PurePosixPath
import subprocess
import sys


def git(*args):
    return subprocess.check_output(["git", *args])


def tree(commit):
    entries = {}
    for item in git("ls-tree", "-rz", commit).split(b"\0"):
        if item:
            meta, name = item.split(b"\t", 1)
            mode, _, blob = meta.decode().split()
            entries[name.decode()] = (mode, blob)
    return entries


def check(base, head):
    base, head = (git("rev-parse", "--verify", "--end-of-options", ref+"^{commit}").decode().strip()
                  for ref in (base, head))
    print(f"Base {base}  Head {head}")
    if git("rev-parse", "--is-shallow-repository").strip() == b"true":
        return ["Full history required. Run git fetch --unshallow origin."]
    if subprocess.run(["git", "merge-base", "--is-ancestor", base, head]).returncode:
        return ["Branch is behind main. Fetch origin, integrate origin/main, resolve conflicts and retest."]
    old, new = tree(base), tree(head)
    failures = []
    modules = {}
    for path in sorted(new):
        file = PurePosixPath(path)
        if file.suffix.lower() == ".m" and (len(file.parts) == 1 or file.parts[0].lower() == "src"):
            key = file.name.casefold()
            if key in modules:
                failures.append(f"Duplicate MATLAB entry: {modules[key]} and {path}")
            modules[key] = path

    for path, entry in old.items():
        if new.get(path) == entry:
            continue
        if (path.startswith("assets/audio/") and path.endswith(".wav")) or (
                path.startswith("docs/results/") and not path.endswith(".md")):
            failures.append(f"Preserve measured evidence and inputs: {path}. Save new runs separately.")
            continue
        core = (path.startswith(("src/", "assets/audio/", "scripts/", ".github/"))
                or path.endswith((".m", ".ps1")) or path in {
                    "README.md", "CONTRIBUTING.md", "docs/astra-design.md",
                    "docs/astra-tasks.csv", "docs/astra-team-handoff.md",
                    "docs/member-1/listening-player.html", "docs/member-1/listening-record.csv"})
        if not core:
            continue
        if path not in new or new[path][0] != entry[0]:
            failures.append(f"Missing file or changed file mode: {path}")
            continue
        # Detect copies from earlier main commits even after a stale PR is rebased.
        blob = new[path][1]
        history = git("log", "--first-parent", "--format=", "--raw", "--no-abbrev",
                      "--no-renames", base, "--", path)
        if any(line.startswith(b":") and blob.encode() in line.split(b"\t", 1)[0].split()[2:4]
               for line in history.splitlines()):
            failures.append(f"Restored a superseded main version: {path}")

    # A partial copy of old code may not have a historic blob ID.
    required = {
        "run_equaliser_demo.m": ["eq_aligned(", "eq_protect(", "iir-cascade", "fft-combined",
                                 "'language'", "loadAudio", "eq_ui_text("],
        "check_release.m": ["check_conv_ola(", "check_equaliser_demo(", "SHA256SUMS.txt"],
        "src/fft-convolution/check_conv_ola.m": ["streamTail", "state.tail", "ola_frame("],
        "src/equaliser/apply_equaliser.m": ["iir-cascade", "conv_ola", "conv_direct", "conv_fft"],
        "run_design_acceptance.m": ["check_design_choices(", "check_convolution_paths(",
                                    "check_design_audio(", "check_equaliser_demo(", "benchmark_extended("],
        "verify_astra.ps1": ["run_design_acceptance(", "verify_design.py"],
        "src/time-convolution/conv_direct.m": ["'column'"],
    }
    for path, tokens in required.items():
        if path not in new:
            failures.append(f"Missing required entry: {path}")
            continue
        source = git("show", f"{head}:{path}").decode("utf-8-sig")
        missing = [token for token in tokens if token not in source]
        if missing:
            failures.append(f"Missing integration in {path}: {missing}")
    return failures


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", nargs="?", default="origin/main")
    parser.add_argument("head", nargs="?", default="HEAD")
    args = parser.parse_args()
    problems = check(args.base, args.head)
    for problem in problems:
        print("FAIL:", problem, file=sys.stderr)
    if problems:
        sys.exit(1)
    print("Astra version check passed. DSP tests are separate.")
