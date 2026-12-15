# Member 4 | Direct Time-Domain Convolution Module — Report Section

Corresponds to member 4, tasks 1–4 of the execution plan. Entry points:
`src/time-convolution/conv_direct.m`, `check_time_convolution.m`, and
`run_conv_timing.m`. The final verification on 2026-12-15 used MATLAB R2024b
(Update 6, 24.2.0.2923080). All inputs and coefficients were double column
vectors. Every timing case was warmed up and then measured with `timeit`.
The three module files produced zero MATLAB Code Analyzer messages.

## 1. Hand-worked benchmark: `[1;2;3] * [1;-1]`

Take `x(n) = {1, 2, 3}` for `n = 0,1,2` and `h(k) = {1,-1}` for `k = 0,1`.
For each output index, fold and slide `h`, retain only the overlapping samples,
and multiply-accumulate them:

| Output n | Overlapping products after folding and sliding | Multiply-accumulate | y(n) |
| --- | --- | --- | --- |
| 0 | `x(0)h(0)` | `1×1` | 1 |
| 1 | `x(0)h(1) + x(1)h(0)` | `1×(−1) + 2×1 = −1 + 2` | 1 |
| 2 | `x(1)h(1) + x(2)h(0)` | `2×(−1) + 3×1 = −2 + 3` | 1 |
| 3 | `x(2)h(1)` | `3×(−1)` | −3 |

The implementation uses the equivalent shifted-copy form. It preallocates a
four-sample zero buffer and accumulates one shifted copy per filter coefficient:

| Filter index k | Scaled sequence | Shift | Contribution to output positions 0…3 |
| --- | --- | --- | --- |
| 0 | `h(0)x = [1;2;3]` | 0 samples | `[1;2;3;0]` |
| 1 | `h(1)x = [-1;-2;-3]` | 1 sample | `[0;-1;-2;-3]` |
| **Sum** |  |  | **`[1;1;1;-3]`** |

Thus **y = [1;1;1;−3]**. The test script checks every sample against this
hand-derived vector and against built-in `conv`; both comparisons have zero
error for this fixture.

## 2. Physical meaning of flipping and sliding

Linear convolution is

`y(n) = Σ_k h(k)x(n−k)`.

For a fixed output index `n`, replacing the filter argument by `n−k` is
equivalent to folding `h(k)` into `h(−k)`, shifting the folded sequence to
position `n`, and summing the products over the overlap with `x`. The fold
expresses causal FIR memory in geometric form: `h(0)` weights the current input,
`h(1)` weights the input one sample earlier, and so on. Increasing `n` slides
the overlap one sample at a time, producing successive output samples.

The shifted-copy loop in `conv_direct` is algebraically identical but avoids
explicitly reversing an array:

```matlab
y = zeros(N + M - 1, 1);
for k = 1:M
    y(k:k + N - 1) = y(k:k + N - 1) + h(k) * x;
end
```

Each iteration scales `x` by one coefficient, shifts it by `k−1` samples, and
accumulates it. Built-in `conv` is not called by this function.

## 3. Why the output length is N+M−1

The nonzero support of `x` is `0…N−1`, and that of `h` is `0…M−1`. An output
index `n` has a potentially nonzero contribution only when some `k` satisfies
both `0 ≤ k ≤ M−1` and `0 ≤ n−k ≤ N−1`. Combining these inequalities gives

`0 ≤ n ≤ (N−1) + (M−1) = N+M−2`.

The complete output support therefore contains **N+M−1** samples. Equivalently,
the shifted copies occupy positions `1…N`, `2…N+1`, …, `M…N+M−1` in MATLAB
indices; the union of these intervals has `N+M−1` positions.

## 4. Correctness and cross-module verification

The error metric is the group-standard normalized pointwise error:

`max(abs(y−yRef)) / max(1,max(abs(yRef)))`, with `yRef = conv(x(:),h(:))` and
acceptance threshold `1e-10`.

| Case | N | M | Output length | Relative error | Result |
| --- | ---: | ---: | ---: | ---: | --- |
| Hand-worked short pair | 3 | 2 | 4 | 0 | Pass |
| Unit impulse × member 2 low-pass FIR | 1024 | 513 | 1536 | 0 | Pass |
| Fixed random, `rng(301)` | 1024 | 257 | 1280 | 2.776e-16 | Pass |
| Fixed random, `rng(301)` | 8192 | 513 | 8704 | 6.106e-16 | Pass |
| Fixed random, `rng(301)` | 48000 | 1025 | 49024 | 1.943e-15 | Pass |

Empty inputs and row vectors in either argument are also tested and rejected;
`conv_direct` enforces the agreed non-empty column-vector interface.

The member 2 baseline low-pass FIR was tested with the full `N=48000`,
`M=513` handoff fixture: relative error against built-in `conv` was
**8.882e-16**. The same input, coefficients, and direct-convolution output are
stored in `cross_check_data_member5.mat`. Member 5's FFT check compared the two
implementations on the same input and coefficients and obtained **3.886e-16**.
A separate member 6 integration call using `apply_equaliser(...,'fir',bank,'time')`
returned exactly N samples with **zero** error against the explicit three-branch
formula and first-N truncation.

## 5. Timing experiment and growth law

The theoretical work is exactly **N·M coefficient-input products** and N·M
accumulations into the zero-initialized output buffer, so the asymptotic cost is
**O(N·M)**. The output buffer contains N+M−1 double samples.

The final measurements used the fixed `rng(301)` input, Hamming 250 Hz low-pass
filters, one warm-up call per parameter pair, and the minimum of five `timeit`
measurements. The complete machine-readable data are in `timing.csv`; the plot
is `timing.png`.

| N | M | N·M | Relative error | Time (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1024 | 257 | 263168 | 2.776e-16 | 0.207792 |
| 1024 | 513 | 525312 | 6.106e-16 | 0.420322 |
| 1024 | 1025 | 1049600 | 1.527e-16 | 0.856092 |
| 8192 | 257 | 2105344 | 3.608e-16 | 1.280304 |
| 8192 | 513 | 4202496 | 6.106e-16 | 2.384804 |
| 8192 | 1025 | 8396800 | 8.327e-16 | 4.853804 |
| 48000 | 257 | 12336000 | 7.216e-16 | 10.814804 |
| 48000 | 513 | 24624000 | 8.882e-16 | 21.310904 |
| 48000 | 1025 | 49200000 | 1.943e-15 | 42.751004 |

The largest normalized error over all nine points is **1.943e-15**. With M
fixed, the fitted `log(time)` versus `log(N)` slopes are **1.02, 1.01, and
1.01** for M = 257, 513, and 1025 respectively, close to the theoretical slope
1. With N = 48000 fixed, increasing M from 257 to 513 to 1025 changes the time
from 10.815 to 21.311 to 42.751 ms, approximately doubling at each step. Small
parameter cases retain proportionally more call/allocation overhead and cache
effects, so individual ratios need not equal the ideal ratios exactly. Overall,
the data support approximately linear growth in N at fixed M, approximately
linear growth in M at fixed N, and joint **O(N·M)** scaling.

## 6. Interface agreement with member 6

- `yFull = conv_direct(x,h)` returns the **complete** N+M−1 point linear
  convolution as a double column vector; it performs no equal-length truncation.
- When member 6 needs a causal equal-length result, the agreed operation is
  `y = yFull(1:N)`. This is implemented by `fir_branch` in `apply_equaliser`.
- The direct implementation can be selected with
  `apply_equaliser(x,gainDb,'fir',bank,'time')`.

## 7. Reproduction

Run from the repository root with Signal Processing Toolbox available:

```matlab
cfg = setup_project();
check_project_setup();
results = check_time_convolution();  % 5/5 numerical cases plus input contract
metrics = run_conv_timing();         % 3×3 grid, CSV and PNG output
check_fft_convolution();             % member 5 cross-check

% Explicitly regenerate the member 5 MAT handoff in a chosen directory:
outputDir = fullfile(cfg.root,'docs','results','time-convolution');
check_time_convolution(true,outputDir);

% Member 6 direct-convolution interface:
bank = design_fir_bank(cfg,512,'hamming');
signals = reference_signals(cfg);
x = signals.benchmarkInput(1:1024);
[y,info] = apply_equaliser(x,[6 -3 2],'fir',bank,'time');
assert(numel(y) == numel(x));
```
