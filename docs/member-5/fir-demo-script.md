# FIR path scene — narration and click script (R5, for member 6)

For the R5 recording, scene "FIR implementation" in [equaliser-demo.md](../equaliser-demo.md): **Music → FIR → P4, then select Combined FFT, Overlap-Add, Three-Branch FFT and Direct Convolution in turn; listen to the same analysis frame and watch the time.** Use the R5 English UI; the menu order below is the actual order in R5 and the earlier R3-era order is superseded.

## Setup (before recording)

- Use the R5 package (`astra-eq-2026.12.17-r5`) on MATLAB R2024b. `Evidence/gui/en-*.png` are the R5 reference screenshots.
- Start in Chinese, drag one slider (for example low to +6 dB), then switch to **EN**: source and gains must stay the same. Record this verification before the FIR scene (task 11 precondition).
- Music, architecture FIR, FIR order 512, window Hamming, preset P4 (+6, −3, +3 dB). Keep the Windows volume fixed and note the device.
- Before the scene, confirm the four paths under the English menu read: Combined FFT, Overlap-Add, Three-Branch FFT, Direct Convolution.

## On-screen sequence and narration

1. **Convolution = Combined FFT.** Bottom-bar single-run time on this machine was about 25 ms for the 10 s music clip; `timeit` values: report 13.56 ms, extended experiment 13.33 ms, R3 package 15.43 ms. Narration: *"First the combined FFT: the three branches are folded algebraically into one filter at the current gains, so a single 524,288-point FFT convolution does the whole job. It is the fastest FIR path in every batch."*
2. **Convolution = Overlap-Add.** Bottom-bar about 55 ms; `timeit`: report 14.54 ms, extended 15.02 ms, R3 package 17.50 ms (music). Narration: *"Overlap-add uses a fixed 4,096-point transform and 2,048-sample frames. It can emit output frame by frame, but collecting one frame at 48 kHz takes 42.67 ms, and the filter's own group delay is 5.33 ms."*
3. **Convolution = Three-Branch FFT.** Bottom-bar about 59 ms; `timeit`: report 35.52 ms, extended 35.36 ms, R3 package 38.92 ms (music). Narration: *"Here each of the three band branches is convolved in the frequency domain, with a full-length FFT for every branch. This is the original three-branch path."*
4. **Convolution = Direct Convolution.** Bottom-bar about 1.9 s (busy cursor while calculating); `timeit`: report 1746.83 ms, extended 1741.72 ms, R3 package 1662.53 ms (music). Narration: *"Finally the direct time-domain convolution from member 4: every coefficient slides over every sample. The output is exact, but this is the slowest path."*
5. While an FFT path is active, change FIR order through 256 / 512 / 1024 and window through Hamming / Hann / Rectangular / Blackman to show the controls. The path selection stays; the output stays aligned. Mention that all four paths agree with the direct reference to about 1e−15; the 36-case maximum causal N-sample relative errors are 1.203e−15 (Combined FFT), 1.162e−15 (Overlap-Add), 1.109e−15 (Three-Branch FFT) and 1.257e−15 (Direct), so do not claim a single 1.2e−15 bound.

## Table to show in the video

Use [fir-demo-table.md](fir-demo-table.md) or the CSV. For each path quote the three batches separately, never as one measurement:

| Menu | Path | Speech report · extended · R3 pkg (ms) | Music report · extended · R3 pkg (ms) |
| ---: | --- | ---: | ---: |
| 1 | Combined FFT | 13.47 · 13.76 · 15.63 | 13.56 · 13.33 · 15.43 |
| 2 | Overlap-Add | 15.34 · 14.25 · 16.59 | 14.54 · 15.02 · 17.50 |
| 3 | Three-Branch FFT | 36.11 · 37.31 · 40.09 | 35.52 · 35.36 · 38.92 |
| 4 | Direct Convolution | 1815.95 · 1681.29 · 1850.96 | 1746.83 · 1741.72 · 1662.53 |

Caveat to say on camera: the bottom-bar number is a single GUI run on this machine and is for illustration only. The table values are warmed `timeit` measurements from the report session, the extended experiment and the R3 package retest, quoted separately. They exclude device I/O and, for OLA, are not the 42.67 ms frame-collection latency.

## Verification already done on this machine (R2024b, English UI, Music/FIR/512/Hamming/P4)

The four paths were exercised by script in the R3 English UI: switching worked without error and the bottom bar read Time 24.92 / 55.44 / 59.27 / 1885.64 ms for Combined FFT / Overlap-Add / Three-Branch FFT / Direct. Use these only as the live readings; do not replace the `timeit` table with them. (R5 keeps the same DSP and menu order.)
