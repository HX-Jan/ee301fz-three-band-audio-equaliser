# FIR path demonstration table (for member 6)

For the R3 demonstration video: FIR mode, 512th-order Hamming bank, P4 gains (+6, −3, +3 dB), 10 s speech and music at 48 kHz (480,000 samples). Same machine, warmed, `timeit`; two sessions are shown separately. In the GUI the four paths are the `Convolution` drop-down options in order: Direct, Three-branch FFT, Combined FFT, Overlap-add.

| # | Convolution path | Transform | Equivalent MACs / sample | Speech / ms (report · R3) | Music / ms (report · R3) | Max error | Latency to note |
| ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| 1 | Direct time domain | none | 1542 | 1815.95 · 1681.29 | 1746.83 · 1741.72 | 1.3e−15 | 5.33 ms FIR group delay |
| 2 | Three-branch FFT | 3 × 524,288 | 389.66 | 36.11 · 37.31 | 35.52 · 35.36 | 1.2e−15 | 5.33 ms FIR group delay |
| 3 | Combined FFT | 1 × 524,288 | 128.89 | 13.47 · 13.76 | 13.56 · 13.33 | 1.2e−15 | 5.33 ms FIR group delay |
| 4 | Overlap-add | 4,096 per frame | 104.49 | 15.34 · 14.25 | 14.54 · 15.02 | 1.2e−15 | 42.67 ms frame collection + 5.33 ms if a frame is buffered |

Talking points:

- The four paths return the same signal to within 1.2e−15 relative error; they differ in cost, not in output. The two FFT paths and OLA fold the three branches into one filter, so they do one full-length convolution per audio instead of three.
- The three full-length FFT paths transform the whole 10 s file at once (K = 524,288); OLA never uses a transform longer than 4,096 points, at the price of 2,048-sample frames (42.67 ms each).
- Do not present the `timeit` durations as end-to-end latency. The 5.33 ms FIR group delay is a property of the 512th-order filter, independent of the path; the 42.67 ms is the time to collect one OLA frame. Audio-device I/O and scheduler latency are not included.
- `time` is member 4's `conv_direct` and is much slower than MATLAB's built-in `conv`; the comparison here is between the project's own implementations. The built-in `conv` is not a path in the GUI.
- Report timing and R3 retest are different sessions: use the report column when quoting `docs/results/design/timing.csv`, the R3 column when quoting `Evidence/extended/timing.csv` or `docs/results/evaluation/extended/timing.csv`.

Source: [fir-path-demo-table.csv](../results/fft-convolution/fir-path-demo-table.csv), [design timing](../results/design/timing.csv), [R3 retest timing](../results/evaluation/extended/timing.csv), [36-case error table](../results/design/convolution.csv).
