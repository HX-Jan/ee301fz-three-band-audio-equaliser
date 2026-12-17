# FIR path scene — narration and click script (for member 6)

For the R3 recording, scene "FIR implementation" in [equaliser-demo.md](../equaliser-demo.md): **Music → FIR → P4, then select direct time domain, three-branch FFT, combined FFT and OLA in turn; listen to the same analysis frame and watch the time.** All text below is English for the R3 English UI. Numbers come from two places and must not be mixed.

## Setup (before recording)

- Use the R3 package (`astra-eq-2026.12.16-r3`) on MATLAB R2024b; `Evidence/gui/en-*.png` are the reference screenshots.
- Start in Chinese, drag one slider (for example low to +6 dB) and then switch to **EN**: the source and gains must stay the same. Record this verification before the FIR scene (it is the task 11 precondition).
- Music, architecture FIR, FIR order 512, window Hamming, preset P4 (+6, −3, +3 dB). Keep the Windows volume fixed and note the device.

## On-screen sequence and narration

1. **Convolution = Direct** (drop-down: Direct time domain). Bottom-bar single-run time on this machine was about 1.9 s for the 10 s music clip; the report `timeit` value is 1746.83 ms (R3 retest 1741.72 ms). Narration: *"First the direct time-domain convolution from member 4: every coefficient slides over every sample. The output is exact, but this is the slowest path."* Point at the busy cursor during the calculation.
2. **Convolution = Three-branch FFT.** Bottom-bar about 59 ms; report `timeit` 35.52 ms (R3 retest 35.36 ms). Narration: *"Now each of the three band branches is convolved in the frequency domain, with a 524,288-point FFT for the 10 s file. This is the path that was originally used."*
3. **Convolution = Combined FFT.** Bottom-bar about 25 ms; report `timeit` 13.56 ms (R3 retest 13.33 ms). Narration: *"The three branches are folded algebraically into one filter at the current gains, so a single FFT convolution does the whole job — the fastest FIR path here."*
4. **Convolution = Overlap-add.** Bottom-bar about 55 ms; report `timeit` 14.54 ms (R3 retest 14.54 ms is the music value in the report column; R3 retest 15.02 ms). Narration: *"Overlap-add uses a fixed 4,096-point transform and 2,048-sample frames. It can emit output frame by frame, but collecting one frame at 48 kHz takes 42.67 ms, and the filter's own group delay is 5.33 ms."*
5. While one of the FFT paths is active, change FIR order through 256 / 512 / 1024 and window through Hamming / Hann / Rectangular / Blackman to show the controls. The path selection stays; output stays aligned. Mention that all four paths agree with the direct reference to within 1.2e−15 relative error over the 36-case table.

## Table to show in the video

Use the table from [fir-demo-table.md](fir-demo-table.md) (or the CSV). Quote the `timeit` column, not the bottom-bar number:

| Path | Transform | MACs / sample | Speech report · R3 (ms) | Music report · R3 (ms) |
| --- | --- | ---: | ---: | ---: |
| Direct | none | 1542 | 1815.95 · 1681.29 | 1746.83 · 1741.72 |
| Three-branch FFT | 3 × 524,288 | 389.66 | 36.11 · 37.31 | 35.52 · 35.36 |
| Combined FFT | 1 × 524,288 | 128.89 | 13.47 · 13.76 | 13.56 · 13.33 |
| Overlap-add | 4,096 / frame | 104.49 | 15.34 · 14.25 | 14.54 · 15.02 |

Caveat to say on camera: the bottom-bar number is a single GUI run on this machine and is for illustration only; the table values are warmed `timeit` measurements from the report session (`docs/results/design/timing.csv`) and from the independent R3 retest (`Evidence/extended/timing.csv`), quoted separately. They exclude device I/O and, for OLA, are not the 42.67 ms frame-collection latency.

## Verification already done on this machine (R2024b, English UI, Music/FIR/512/Hamming/P4)

The four paths were exercised by script in the R3 English UI: switching worked without error and the bottom bar read Time 1885.64 / 59.27 / 24.92 / 55.44 ms for direct / three-branch / combined / OLA. Use these only as the live readings; do not replace the `timeit` table with them.
