# Frequency-Domain Convolution and Overlap-Add

The frequency-domain path is a second implementation of the same linear convolution the direct path computes. All four FIR paths (direct, three-branch FFT, combined FFT and overlap-add) are evaluated against the same reference — the project’s own direct convolution — on the same inputs, coefficients and presets. Outputs are complete causal convolutions of length N+M-1; the equaliser truncates to the first N samples where an equal-length signal is required.

## Zero padding and circular aliasing

A K-point FFT realises a circular convolution of length K. With K smaller than N+M-1, the last samples of the linear result wrap around and add to the first ones. The short test pair makes this concrete: x = [1;2;3], h = [1;−1] and the exact linear result [1;1;1;−3] has four samples. A 3-point FFT folds the fourth sample onto the first and returns [−2;1;1]; a 4-point FFT returns the linear result. On a longer 12-by-9 example with N+M−1 = 20, a 16-point FFT corrupts only the first four samples while the remaining twelve are exact — which is why checking the tail alone would not reveal the error. [Zero-padding comparison](../results/fft-convolution/zero-padding.png)

`conv_fft` therefore uses K = 2^nextpow2(N+M−1), transforms both sequences to length K, multiplies pointwise, takes the real part of the inverse transform for real inputs and keeps the first N+M−1 samples. For the 10 s, 48 kHz test files with 513 taps, N+M−1 = 480,512 and K = 524,288.

## Error against the direct reference

The shared 36-case table covers two audio excerpts, three FIR orders and six gain settings (P0–P4 and All6). It reports separate entries for the built-in direct convolution, the three-branch FFT path, the combined FFT path, OLA, a streaming OLA call, and the causal N-sample outputs of each path; the tail is listed separately. The metric is the relative 2-norm error over the complete output. All 36 cases pass the 1e−12 limit: the largest full-length FFT error is 1.21e−15, OLA 1.16e−15, streaming OLA 1.16e−15, maximum tail absolute error 1.44e−15; the causal N-sample three-branch and combined outputs are at most 1.11e−15 and 1.20e−15. [36-case comparison](../results/design/convolution.csv)

The OLA-specific acceptance check uses member 4's direct convolution as its reference and the stricter R3 threshold of 1e−12. Ten boundary cases plus one irregular-frame stream all pass: a hand-worked pair, N = 1, one sample either side of a frame boundary, N shorter than the filter, M = 1 with no tail, the default 2048-sample block with a non-multiple length, a block shorter than the filter, N = 48,017, and frames of lengths 1/17/2048/127/511/43 streaming 5,000 samples. The output length equals N+M−1 in every case; the largest relative error is 8.4e−16 and the largest tail error 7.8e−14. [OLA check](../src/fft-convolution/check_conv_ola.m) · [FFT check](../src/fft-convolution/check_fft_convolution.m)

## Four FIR paths

**Direct (`time`).** Member 4’s `conv_direct` slides each coefficient over the input. It is used as the numerical reference and as a performance baseline, not as the production path.

**Three-branch FFT (`fft`).** Each of the three branch responses is convolved with `conv_fft`, and the output is assembled as y = x_ref + (g_low−1)y_low + (g_mid−1)y_mid + (g_high−1)y_high, where x_ref is the input delayed by D = 256 samples (5.33 ms for the 512th-order filter). k-point transforms use the full-length K = 2^nextpow2(N+M−1) for every branch.

**Combined FFT (`fft-combined`).** The three branches are folded algebraically into one causal FIR at the current gains, h_comb = delta + (g_low−1)h_low + (g_mid−1)h_mid + (g_high−1)h_high, and one `conv_fft` call replaces the three branch transforms. It returns the same y as the three-branch path, which the table confirms to 1e−15.

**Overlap-add (`ola`).** The combined filter is transformed once into H for a fixed block. Each block of 2,048 samples is transformed, multiplied by H, inverse-transformed, added to the 512-sample tail left by the previous block, and its new tail is retained. After the last block the final tail is appended once, so the complete result, including the last M−1 samples, is returned. `ola_init`/`ola_frame` accept frames of different lengths, and the boundary cases above include blocks both shorter and longer than that.

## Timing

The 32-case timing table was measured on one machine with MATLAB R2024b (24.2.0.2806996 Update 3), 480,000-sample speech and music inputs, double-precision column vectors, after a warm-up and with `timeit`. It covers three FIR orders (256, 512, 1024) for each of the four FIR paths, plus the IIR parallel and cascade paths, for both inputs. The report table and the R3 independent retest are separate measurement sessions and are quoted separately.

For the 512th-order Hamming FIR and P4 (+6, −3, +3 dB):

| Path | Speech report / ms | Speech R3 retest / ms | Music report / ms | Music R3 retest / ms |
| --- | ---: | ---: | ---: | ---: |
| Direct (`time`) | 1815.95 | 1681.29 | 1746.83 | 1741.72 |
| Three-branch FFT | 36.11 | 37.31 | 35.52 | 35.36 |
| Combined FFT | 13.47 | 13.76 | 13.56 | 13.33 |
| OLA | 15.34 | 14.25 | 14.54 | 15.02 |

[Report timing](../results/design/timing.csv) · [R3 retest](../results/evaluation/extended/timing.csv) · [Demonstration table](fir-demo-table.md)

Three time quantities must not be conflated. Collecting 2,048 samples at 48 kHz takes 42.67 ms; a 512th-order linear-phase FIR has a group delay of 256 samples, 5.33 ms. The `timeit` values above are measured program running times. If a complete frame must be buffered before the first OLA output, the added latency is the frame-collection time plus the filter delay; the measurements here do not include audio-device I/O or scheduler latency and do not establish real-time guarantees. The combined path is the fastest FIR path in every case and OLA is slower than the combined full-length FFT here, but OLA uses a fixed 4,096-point transform and can emit output incrementally as frames arrive.

## Literature check

Stockham [1] shows that fast Fourier transforms reduce the cost of convolution and correlation, and also that finite transforms introduce periodicity. That periodicity is the folding demonstrated above; the padding rule and the block assembly in OLA are the two ways this implementation manages it. The numbers quoted in [the five-article review](../literature-review-5-articles.md) for the three full-length FFT convolutions, OLA, the combined FFT and the IIR paths were checked against the R3 retest rows (512th order, P4) and match to the quoted precision; the check is recorded in [Stockham check](stockham-check.md).

## Reference

[1] T. G. Stockham, Jr., “High-speed convolution and correlation,” in *Proc. AFIPS Spring Joint Computer Conf.*, vol. 28, 1966, pp. 229–233, doi: [10.1145/1464182.1464209](https://doi.org/10.1145/1464182.1464209).
