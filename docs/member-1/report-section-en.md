# Reference Audio and Spectral Analysis

The test set consists of a LibriVox reading of the *Gettysburg Address* by Michael Scherer and Kevin MacLeod’s *Funk Game Loop*. The repository contains excerpts from 14–24 s and 40–50 s of their respective sources. Each excerpt contains 480,000 mono samples at 48 kHz and has a peak magnitude of 0.5. The original source and licence information is recorded with the input files. [Audio sources and attribution](../../assets/audio/README.md)

The 2.0–3.0 s interval of each test clip was analysed using a 48,000-point periodic Hann window and a 65,536-point FFT. Bin k maps to k Fs/K Hz, where Fs is the sampling rate and K is the FFT length. The one-sided amplitude spectrum was divided by the sum of the window coefficients and doubled at bins with a negative-frequency counterpart. The spectrum is expressed in dBFS. The periodogram was integrated over the low (<250 Hz), mid (250 to <2500 Hz) and high (≥2500 Hz) bands. In the selected interval, the speech had 69.64% of its power in the mid band, and the music had 73.44% of its power in the low band. These observations informed the use of speech for the mid-band cut and music for the low-band boost. [Input spectra and measurements](../results/audio-analysis/)

## Spectral leakage

With a 0.1 s rectangular window and a 4,800-point FFT, the bin spacing was 10 Hz. A bin-centred 1,000 Hz sinusoid returned a peak amplitude of 1. A 997 Hz sinusoid returned a peak of 0.858 at the 1,000 Hz bin and about 26.36% of its power fell outside the peak bin. At the same observation length, switching to a Hann window reduced the maximum relative level measured 50–120 Hz from 997 Hz by 29.28 dB, and widened the −3 dB peak from 8.83 to 14.41 Hz. With the Hann window and a fixed 16,384-point FFT, doubling the observation time to 0.2 s narrowed the peak to 7.21 Hz. The common FFT length holds the plotting grid constant while the observation time changes. [Leakage figure](../results/audio-analysis/spectral-leakage.png) · [Window measurements](../results/audio-analysis/window-comparison.csv)

Harris [1] compares windows for detecting sinusoids in noise and near stronger tones. Lower sidelobes help a weak component stand out, while a wider main lobe makes close components harder to resolve. The local two-window experiment quantifies this trade-off for the chosen samples and motivates using a Hann window for the audio plots. Because the experiment uses one isolated tone, it measures peak width and leakage without establishing a two-tone resolution threshold.

## Real-audio equaliser comparison

The comparison used the recommended 512th-order Hamming-window FIR bank with FFT convolution and the second-order Butterworth prototype IIR bank implemented as second-order sections. Each plot overlays the original and the two outputs for the same 2.0–3.0 s interval with common axes. The FIR waveform was shifted by its fixed 256-sample delay (5.33 ms) for visual and spectral alignment. The IIR waveform kept its original sample indices. Target-band change was computed as 10 log10(Pout/Pin) using the same Hann-window periodogram for all signals.

| Input and preset | Measured band | FIR change (dB) | IIR change (dB) |
| --- | --- | ---: | ---: |
| Speech, P2 (mid −6 dB) | Mid | −5.64 | −3.27 |
| Music, P1 (low +6 dB) | Low | +5.91 | +5.64 |

Each output changed in the intended direction. The measured changes combine the clip’s spectral distribution with the response across the entire band, including the crossover region. Therefore the values describe these excerpts, while the representative-tone tests evaluate the preset against its specified gains. Across the four complete processed clips, the largest absolute sample value was 0.81144 and every output had zero samples exceeding full scale. [Speech comparison](../results/audio-analysis/equaliser-comparison/speech-p2-equaliser-comparison.png) · [Music comparison](../results/audio-analysis/equaliser-comparison/music-p1-equaliser-comparison.png) · [Results CSV](../results/audio-analysis/equaliser-comparison/comparison-metrics.csv)

## Reference

[1] F. J. Harris, “On the use of windows for harmonic analysis with the discrete Fourier transform,” *Proc. IEEE*, vol. 66, no. 1, pp. 51–83, Jan. 1978, doi: [10.1109/PROC.1978.10837](https://doi.org/10.1109/PROC.1978.10837).
