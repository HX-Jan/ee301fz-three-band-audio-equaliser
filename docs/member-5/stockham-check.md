# Stockham literature check (for member 7)

The review sentence in [literature-review-5-articles.md](../literature-review-5-articles.md) quotes measured numbers for the Stockham discussion. Every quote was checked against the R3 retest rows in [docs/results/evaluation/extended/timing.csv](../results/evaluation/extended/timing.csv) (MATLAB R2024b 24.2.0.2806996 Update 3, 480,000 samples, 512th-order FIR, P4 = +6/−3/+3 dB). The R3 retest — not the older report table — is the source of these numbers, so the two sessions are not mixed.

| Claim in the review | Value in R3 retest | Match |
| --- | --- | --- |
| Speech, three full-length FFT convolutions | `speech,fft,512` = 37.3094445 ms → 37.31 ms | yes |
| Speech, OLA | `speech,ola,512` = 14.2516445 ms → 14.25 ms | yes |
| OLA speed-up over three full-length FFTs | 37.3094445 / 14.2516445 = 2.618 → 2.62-fold | yes |
| Music, three full-length FFT convolutions | `music,fft,512` = 35.3586445 ms → 35.36 ms | yes |
| Music, OLA | `music,ola,512` = 15.0184445 ms → 15.02 ms | yes |
| Speech, combined FFT (fastest full-length path) | `speech,fft-combined,512` = 13.7599445 ms → 13.76 ms | yes |
| Music, combined FFT | `music,fft-combined,512` = 13.3269445 ms → 13.33 ms | yes |
| Cascade: 15 real multiplications per sample, speech | `speech,iir-cascade,6` = 3.2061445 ms → 3.21 ms; MACeq = 15 | yes |
| Fourth-order parallel prototype, speech | `speech,iir,4` = 8.7833445 ms → 8.78 ms | yes |
| 2048-sample frame collection at 48 kHz | 2048 / 48000 = 0.0426667 s = 42.67 ms | yes |
| 512th-order FIR group delay | 256 / 48000 = 0.0053333 s = 5.33 ms | yes |

Two limits of the check, stated so the report does not overclaim:

- The review says the measurements "exclude device I/O and filter design" and establish neither real-time scheduling nor listener preference. Both the CSV and `src/evaluation/run_extended_evaluation.m` agree: the timing covers the in-memory processing path only.
- The review's "three full-length FFT convolutions" corresponds to the three-branch `fft` path (three separate branch transforms), not the combined single-filter path. The 37.31 ms row is `fft`; the combined path is the 13.76 ms row, which the review quotes separately. This distinction is the same one used in [report-section-en.md](report-section-en.md).

Stockham's reference itself (T. G. Stockham, Jr., “High-speed convolution and correlation,” AFIPS 1966) is entry [5] in the five-article review, with DOI 10.1145/1464182.1464209. The review's use of it — finite transforms introduce periodicity, so convolution by pointwise multiplication needs padding or block assembly — is consistent with the project's own zero-padding experiment ([report-section-en.md](report-section-en.md), `docs/results/fft-convolution/zero-padding.png`).
