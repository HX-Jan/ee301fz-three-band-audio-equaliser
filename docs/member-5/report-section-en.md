# Frequency-Domain Convolution and Overlap-Add

*Revised for R5. The menu order and the timing batches follow `docs/results/technical-acceptance-20261217/FIR路径与计时.csv`; the earlier PR #30 comparison table is superseded.*

The frequency-domain path is a second implementation of the same linear convolution the direct path computes. All four FIR paths (combined FFT, overlap-add, three-branch FFT and direct convolution) are evaluated against the same reference — the project's own direct convolution — on the same inputs, coefficients and presets. Outputs are complete causal convolutions of length N+M-1; the equaliser truncates to the first N samples where an equal-length signal is required.

## Zero padding and circular aliasing

A K-point FFT realises a circular convolution of length K. With K smaller than N+M-1, the last samples of the linear result wrap around and add to the first ones. The short test pair makes this concrete: x = [1;2;3], h = [1;−1] and the exact linear result [1;1;1;−3] has four samples. A 3-point FFT folds the fourth sample onto the first and returns [−2;1;1]; a 4-point FFT returns the linear result. On a longer 12-by-9 example with N+M−1 = 20, a 16-point FFT corrupts only the first four samples while the remaining twelve are exact — which is why checking the tail alone would not reveal the error. [Zero-padding comparison](../results/fft-convolution/zero-padding.png)

`conv_fft` therefore uses K = 2^nextpow2(N+M−1), transforms both sequences to length K, multiplies pointwise, takes the real part of the inverse transform for real inputs and keeps the first N+M−1 samples. For the 10 s, 48 kHz test files with 513 taps, N+M−1 = 480,512 and K = 524,288.

## Error against the direct reference

The shared 36-case table covers two audio excerpts, three FIR orders and six gain settings (P0–P4 and All6). It reports separate entries for the built-in direct convolution, the three-branch FFT path, the combined FFT path, OLA, a streaming OLA call, and the causal N-sample outputs of each path; the tail is listed separately. The metric is the relative 2-norm error over the complete output. All 36 cases pass the 1e−12 limit. Over the 36 cases the maximum causal N-sample relative error is 1.203e−15 for combined FFT, 1.162e−15 for OLA, 1.109e−15 for three-branch FFT and 1.257e−15 for direct convolution; the largest full-length FFT error is 1.206e−15, OLA 1.162e−15, streaming OLA 1.156e−15, and the maximum tail absolute error is 1.443e−15. The four paths therefore do not share one common upper bound; the worst N-sample value belongs to the direct path. [36-case comparison](../results/design/convolution.csv) · [corrected path/timing table](../results/technical-acceptance-20261217/FIR路径与计时.csv)

The OLA-specific acceptance check uses member 4's direct convolution as its reference and the stricter threshold of 1e−12. Ten boundary cases plus an irregular-frame stream all pass: a hand-worked pair, N = 1, one sample either side of a frame boundary, N shorter than the filter, M = 1 with no tail, the default 2048-sample block with a non-multiple length, a block shorter than the filter, N = 48,017, and frames of lengths 1/17/2048/127/511/43 streaming 5,000 samples. The largest fixed-length relative error is 8.375e−16; the irregular stream has relative error 6.128e−16, produces 5,256 output samples, and its tail maximum absolute difference is 2.132e−14. The R4 check additionally asserts the per-frame lengths and the tail. [OLA check](../src/fft-convolution/check_conv_ola.m) · [FFT check](../src/fft-convolution/check_fft_convolution.m)

## Four FIR paths

The English menu lists the four paths in this order, and the figures and video follow it.

**Combined FFT (`fft-combined`, menu 1).** The three branches are folded algebraically into one causal FIR at the current gains, h_comb = delta + (g_low−1)h_low + (g_mid−1)h_mid + (g_high−1)h_high, and one `conv_fft` call replaces the three branch transforms. It returns the same y as the three-branch path, confirmed to about 1e−15.

**Overlap-add (`ola`, menu 2).** The combined filter is transformed once into H for a fixed block. Each block of 2,048 samples is transformed, multiplied by H, inverse-transformed, added to the 512-sample tail left by the previous block, and its new tail is retained. After the last block the final tail is appended once, so the complete result, including the last M−1 samples, is returned. `ola_init`/`ola_frame` accept frames of different lengths, and the boundary cases above include blocks both shorter and longer than that.

**Three-branch FFT (`fft`, menu 3).** Each of the three branch responses is convolved with `conv_fft`, and the output is assembled as y = x_ref + (g_low−1)y_low + (g_mid−1)y_mid + (g_high−1)y_high, where x_ref is the input delayed by D = 256 samples (5.33 ms for the 512th-order filter). K-point transforms use the full-length K = 2^nextpow2(N+M−1) for every branch.

**Direct Convolution (`time`, menu 4).** Member 4’s `conv_direct` slides each coefficient over the input. It is used as the numerical reference and as a performance baseline, not as the production path.

## Timing

The 32-case timing table was measured on one machine with MATLAB R2024b, 480,000-sample speech and music inputs, double-precision column vectors, after a warm-up and with `timeit`. It covers three FIR orders (256, 512, 1024) for each of the four FIR paths, plus the IIR paths, for both inputs. Three batches exist and are quoted separately: the report original (`docs/results/design/timing.csv`), the extended experiment (`docs/results/evaluation/extended/timing.csv`) and the R3 package retest (`Evidence/extended/timing.csv` in the R3 release, preserved unchanged in R5). They are not merged into one session.

For the 512th-order Hamming FIR and P4 (+6, −3, +3 dB), in the English menu order:

| Menu | Path | Speech original / extended / R3 package (ms) | Music original / extended / R3 package (ms) |
| ---: | --- | ---: | ---: |
| 1 | Combined FFT | 13.47 / 13.76 / 15.63 | 13.56 / 13.33 / 15.43 |
| 2 | Overlap-Add | 15.34 / 14.25 / 16.59 | 14.54 / 15.02 / 17.50 |
| 3 | Three-Branch FFT | 36.11 / 37.31 / 40.09 | 35.52 / 35.36 / 38.92 |
| 4 | Direct Convolution | 1815.95 / 1681.29 / 1850.96 | 1746.83 / 1741.72 / 1662.53 |

[Report timing](../results/design/timing.csv) · [Extended experiment](../results/evaluation/extended/timing.csv) · [Corrected table](../results/technical-acceptance-20261217/FIR路径与计时.csv) · [Demonstration table](fir-demo-table.md)

Three time quantities must not be conflated. Collecting 2,048 samples at 48 kHz takes 42.67 ms; a 512th-order linear-phase FIR has a group delay of 256 samples, 5.33 ms. The `timeit` values above are measured program running times. If a complete frame must be buffered before the first OLA output, the added latency is the frame-collection time plus the filter delay; the measurements here do not include audio-device I/O or scheduler latency and do not establish real-time guarantees. Combined FFT is the fastest FIR path in every batch; OLA is slower than combined full-length FFT here, but uses a fixed 4,096-point transform and can emit output incrementally as frames arrive.

## Literature check

Stockham [1] shows that fast Fourier transforms reduce the cost of convolution and correlation, and also that finite transforms introduce periodicity. That periodicity is the folding demonstrated above; the padding rule and the block assembly in OLA are the two ways this implementation manages it. The numbers quoted in [the five-article review](../literature-review-5-articles.md) for the three full-length FFT convolutions, OLA, combined FFT and the IIR paths match the extended-experiment rows (512th order, P4), not the report-original or the R3-package retest rows. The check is recorded in [Stockham check](stockham-check.md).

## Reference

[1] T. G. Stockham, Jr., “High-speed convolution and correlation,” in *Proc. AFIPS Spring Joint Computer Conf.*, vol. 28, 1966, pp. 229–233, doi: [10.1145/1464182.1464209](https://doi.org/10.1145/1464182.1464209).
