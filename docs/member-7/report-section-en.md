# Report section (English) — Performance Evaluation and Final Design Selection

> 成员 7 报告段落,可直接并入 IEEE 报告的 Results and Discussion / Conclusion。
> 数字取自本次运行 `docs/results/evaluation/matlab/`;组员合并模块后重跑,更新数字即可,句子结构可复用。

---

## Performance Evaluation and Final Design Selection

All candidates were scored by one automatic protocol (`run_evaluation.m`) driven
by the single shared configuration (`project_config.m`): a common logarithmic
frequency grid containing the two crossover frequencies (250 Hz and 2.5 kHz) and
three anchor tones (100 Hz, 1 kHz, 6 kHz); the complex overall response
H_EQ(f) = H_ref(f) + Σᵢ (gᵢ − 1)·Hᵢ(f), with H_ref = exp(−j2πfD/Fₛ) for the FIR
bank (D = order/2) and H_ref = 1 for the IIR bank; the acceptance thresholds of
≤ 1.5 dB anchor error for P0–P4, ≤ 1e-10 flat-setting error against each
implementation's own delayed reference, and all IIR pole radii strictly below
one; core-region errors over 60–150, 600–1600 and 5000–10000 Hz; group delay
obtained from the unwrapped phase (−dφ/dω) with responses below −60 dB masked;
and whole-equaliser timing from an in-memory input to the causal equal-length
output, measured with `timeit` after one warm-up run.

Both baseline candidates pass every acceptance check. The 512th-order Hamming
FIR bank shows a worst anchor error of 0.04 dB (0.51 dB at order 256), a worst
core-region error of 0.37 dB, and an exactly zero flat-setting error — the three
windowed branches sum to a pure delay, δ[n−D]. The second-order Butterworth SOS
bank passes at 1.29 dB worst anchor error (orders 3 and 4 at 0.84/1.34 dB),
matching the independent design study of the IIR module. Higher orders improve
magnitude monotonically but pay elsewhere: the FIR filter delay grows linearly
as (N−1)/2 (2.67/5.33/10.67 ms for orders 256/512/1024), while the IIR core-region
error and crossover interference grow with order and its pole radii approach the
unit circle (0.9782 → 0.9894). We therefore keep both baselines — FIR Hamming,
order 512, and IIR Butterworth, prototype order 2 — and let delay, timing and
listening tests decide the final mode.

Filter delay and program runtime are reported in separate columns because they
answer different questions. The FIR delay is a structural constant, visible in
the group-delay table as an identical 5.333 ms across all three core regions
(linear phase); the IIR delay varies by band (≈ 1.0, 0.2 and 0.01 ms in the
three core regions for the baseline) and cannot be compensated by a single
shift. Runtime on the reference machine (MATLAB R2024b) is 49–55 ms for the FIR bank —
branch convolution now handled by the FFT-convolution module's one-shot padded
transform (K = 2^20, filter transform recomputed per call) — and 11–12 ms for
the IIR bank on 10-second clips; both are far beyond real time. Notably, the
one-shot FFT implementation measures *slower* than the direct-convolution
fallback did earlier (25–36 ms), confirming the crossover experiment of the
FFT-convolution module: whether FFT convolution wins depends on the
implementation recipe (one-shot vs. blocked, filter-transform reuse) and on the
(N, M) pair — not on "FFT" itself.

The evaluation itself was cross-validated twice: against the IIR module's own
response function (max. deviation 9.8e-14 on the complex branch responses) and
against an independent SciPy implementation of the whole protocol (max.
difference 1.83e-13 dB over all 105 measured anchor rows), so the reported
numbers reflect the agreed definitions rather than one implementation's
behaviour.

---

## Suggested table / figure captions

- Table X. Acceptance results of all candidates (worst anchor error, worst core-region error, flat-setting error, pole radius, pass/fail) — `candidates.csv`.
- Table X+1. Whole-equaliser runtime per candidate (`timeit`, one warm-up, P4 gains, 10-s clips) and the associated constant FIR delay — `timing.csv`.
- Fig. X. Magnitude responses of the baseline FIR and IIR banks with the core evaluation regions shaded — `branch-response.png`.
- Fig. X+1. Overall equaliser response for presets P0–P4, both modes — `preset-response.png`.
- Fig. X+2. Branch group delay: constant (N−1)/2 for the FIR vs. band-dependent delay for the IIR (responses below −60 dB masked) — `group-delay.png`.
- Fig. X+3. Whole-equaliser runtime of all candidates (10-s speech) — `runtime.png`.

---

## 一句话结论(中文,报告/视频口播用)

> 两个联调基线全部通过验收:FIR 512 阶以 0.04 dB 频点误差、恒定 5.33 ms 线性相位延迟、全平精确还原取胜;IIR 2 阶以 4 个二阶节、约 25 ms 的整机耗时取胜。延迟与耗时分列报告,最终模式由试听确认。
