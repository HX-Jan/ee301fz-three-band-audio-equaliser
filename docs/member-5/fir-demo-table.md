# FIR path demonstration table (for member 6) — R5 revision

For the R5 demonstration video: FIR mode, 512th-order Hamming bank, P4 gains (+6, −3, +3 dB), 10 s speech and music at 48 kHz (480,000 samples). Same machine, warmed, `timeit`. The four paths follow the **actual English menu order** of R5: **Combined FFT → Overlap-Add → Three-Branch FFT → Direct Convolution**. The earlier R3-era order (direct first) is superseded.

Three timing batches exist and must be quoted separately: **Report** = `Project/docs/results/design/timing.csv`; **Extended** = `Project/docs/results/evaluation/extended/timing.csv`; **R3 package** = `Evidence/extended/timing.csv` in the R3 release, preserved unchanged in R5. Do not mix them into one column or one measurement session.

| Menu | Convolution path | Transform | MACs / sample | Speech (report · extended · R3 pkg) / ms | Music (report · extended · R3 pkg) / ms | N-sample max error |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 1 | Combined FFT | 1 × 524,288 | 128.89 | 13.47 · 13.76 · 15.63 | 13.56 · 13.33 · 15.43 | 1.203e−15 |
| 2 | Overlap-Add | 4,096 per frame | 104.49 | 15.34 · 14.25 · 16.59 | 14.54 · 15.02 · 17.50 | 1.162e−15 |
| 3 | Three-Branch FFT | 3 × 524,288 | 389.66 | 36.11 · 37.31 · 40.09 | 35.52 · 35.36 · 38.92 | 1.109e−15 |
| 4 | Direct Convolution | none | 1542 | 1815.95 · 1681.29 · 1850.96 | 1746.83 · 1741.72 · 1662.53 | 1.257e−15 |

Talking points:

- The four paths return the same signal; their 36-case maximum causal N-sample relative errors are all below 1.3e−15 and are listed per path — do not state a single common upper bound of 1.2e−15, because direct convolution is about 1.257e−15.
- Combined FFT and Overlap-Add fold the three branches into one filter, so they do one full-length convolution per audio instead of three. Three-Branch FFT transforms each branch separately. Direct convolution does no FFT.
- The full-length FFT paths transform the whole 10 s file at once (K = 524,288); OLA never uses a transform longer than 4,096 points, at the price of 2,048-sample frames (42.67 ms each).
- Do not present the `timeit` durations as end-to-end latency. The 5.33 ms FIR group delay is a property of the 512th-order filter, independent of the path; 42.67 ms is the time to collect one OLA frame. Audio-device I/O and scheduler latency are not included.
- `Direct Convolution` is member 4's `conv_direct` and is much slower than MATLAB's built-in `conv`; the comparison is between the project's own implementations. Built-in `conv` is not a path in the GUI.
- GUI bottom-bar single-run readings are for illustration only; the table above uses `timeit` values. GUI single-run readings from this machine (Music / FIR / 512 / Hamming / P4, English UI): Combined FFT 24.92 ms, Overlap-Add 55.44 ms, Three-Branch FFT 59.27 ms, Direct 1885.64 ms.

Source: [fir-path-demo-table.csv](../results/fft-convolution/fir-path-demo-table.csv) · [Corrected FIR path/timing table](../results/technical-acceptance-20261217/FIR路径与计时.csv) · [36-case error table](../results/design/convolution.csv)
