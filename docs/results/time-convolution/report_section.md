# Member 4 | Direct Time-Domain Convolution Module — Report Section

Corresponds to tasks 1–4 of the execution plan for member 4. Entries:
`src/time-convolution/conv_direct.m`, `check_time_convolution.m`,
`run_conv_timing.m`. Machine: MATLAB R2024b (Update 6, 24.2.0.2923080).
All measurements use double column vectors, warmed up, then timed with
`timeit`.

## 1. Hand-worked benchmark: `[1;2;3] * [1;-1]`

Take `x(n) = {1, 2, 3}` (n = 0, 1, 2) and `h(k) = {1, -1}` (k = 0, 1).
For each output index we list the overlapping samples and the multiply-accumulate
steps (h is flipped and slid along the time axis):

| Output n | Overlapping pairs (k, n−k) | Multiply-accumulate | Result y(n) |
| --- | --- | --- | --- |
| 0 | x(0)·h(0) | 1·1 | 1 |
| 1 | x(0)·h(1) + x(1)·h(0) | 1·(−1) + 2·1 | 1 |
| 2 | x(1)·h(1) + x(2)·h(0) | 2·(−1) + 3·1 | 1 |
| 3 | x(2)·h(1) | 3·(−1) | −3 |

Thus **y = [1; 1; 1; −3]**, matching the short case fixed by the group
acceptance table. The script asserts each sample with 0 error.

## 2. Physical meaning of flipping and sliding

- **Flipping (fold h and then slide).** The linear convolution definition is
  y(n) = Σ_k h(k)·x(n−k). Relative to x, the argument of h(k) is taken as
  (n−k), which is equivalent to folding h along the time axis into h(−k),
  shifting the whole folded sequence by n, and multiplying point by point
  with x. Physically, an FIR filter weights the *past* input (h(0) sees the
  current sample, h(1) sees the sample one step back); folding is the
  geometric form of reading the coefficients in reverse time order.
- **Sliding (the position n of h).** Output sample n is the multiply-accumulate
  of the overlapping part between x and the *folded* h that has been slid to
  position n. Each shift brings one new sample in and drops one old sample
  out — this is exactly what the code does: `y(k:k+N-1) += h(k)*x`, i.e.
  each coefficient h(k) shifts the whole x by k positions and adds it in.

## 3. Why the output length is N+M−1

- The non-zero support of x is n ∈ [0, N−1] before any shift. The original h has support
  k ∈ [0, M−1].
- For which shifts n do the two sequences overlap? There must exist k such
  that 0 ≤ k ≤ M−1 and 0 ≤ n−k ≤ N−1, i.e. n ∈ [0, (N−1)+(M−1)] =
  [0, N+M−2].
- Therefore the possible output support spans the indices
  0 … N+M−2, giving **N+M−1** samples. Shorter than this, the tail wraps onto
  the head in an FFT implementation (member 5 reproduces `[-2;1;1]` with a
  3-point FFT). Larger FFT sizes append more padding to the inputs.

## 4. Computational cost and the measured growth law

Theory: at most M multiply-adds per output sample, with N+M−1 output samples,
so the total number of multiply-adds is exactly **N·M** (the count of pairs
(n, k) that fall inside the non-zero region) — i.e. O(N·M).

Measured (warmed up, `timeit`, minimum of 5 runs; fixed rng(301) input;
Hamming 250 Hz low-pass):

| N \ M | 257 | 513 | 1025 |
| --- | --- | --- | --- |
| 1024 | 1.17 ms | 2.17 ms | 3.53 ms |
| 8192 | 4.86 ms | 10.58 ms | 18.54 ms |
| 48000 | 32.89 ms | 64.20 ms | 128.86 ms |

- Error: across the 9 grid points the normalized error vs built-in `conv` is
  ≤ 1.94e-15, well below the 1e-10 acceptance threshold.
- Growth law:
  - **Fixed M, doubling N:** time grows approximately linearly. N 1024→8192
    (×8) takes about ×4.2–5.3; 8192→48000 (×5.86) takes about ×6.1–6.9, with
    the latter already close to the linear ratio 5.86.
  - **Fixed N, doubling M:** time approximately doubles (e.g. row N=48000,
    257→513→1025 gives 32.9→64.2→128.9 ms, roughly ×2, ×2).
  - The log-log slope lies between 0.86 and 0.93, slightly below the ideal 1:
    small-N still carries JIT/allocation/warm-up residue; at large N the
    data converge to the linear O(N·M) character.
- Conclusion: the runtime of direct time-domain convolution grows
  **approximately linearly with N and with M separately**, so jointly it
  scales as **O(N·M)**. When N·M is large (e.g. 48000×1025 ≈ 4.9e7
  multiply-adds, ≈ 0.13 s) it is markedly slower than FFT convolution
  (member 5's comparison), confirming the trade-off "long sequences are
  better done in the frequency domain".

## 5. Interface agreement with member 6

- `y = conv_direct(x, h)` returns the **complete** N+M−1 point linear
  convolution, with no equal-length truncation (same signature as
  `conv_fft`).
- When member 6 calls this module inside the whole-system
  `apply_equaliser`, the agreed contract is to keep the **first N samples**
  `y(1:N)` as the causal equal-length output (aligned with the FIR baseline
  delay); no additional folding is applied by the caller.
- Cross-validation data exported to member 5:
  `docs/results/time-convolution/cross_check_data_member5.mat`
  (N=48000, M=513, rng(301) input + member 2 low-pass coefficients +
  time-domain output, error 8.88e-16).

## 6. Reproduction entry points

```matlab
cfg = setup_project();                 % Run from the repository root.
results = check_time_convolution();    % Expect 5/5 passed.
check_fft_convolution();               % Also compares with conv_direct.
outputDir = tempname;
check_time_convolution(true, outputDir);  % Writes the optional cross-check MAT.
metrics = run_conv_timing(outputDir);     % Writes all 9 timing cases.
```
