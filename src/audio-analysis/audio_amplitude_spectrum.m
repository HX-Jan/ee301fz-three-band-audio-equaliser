function [fHz, amplitude] = audio_amplitude_spectrum(x, fsHz, window, fftLength)
%AUDIO_AMPLITUDE_SPECTRUM Return the one-sided peak-amplitude spectrum.
validateattributes(x, {'double'}, {'real','finite','nonempty','column'});
validateattributes(fsHz, {'numeric'}, {'real','finite','positive','scalar'});
validateattributes(window, {'double'}, {'real','finite','nonnegative','column','numel',numel(x)});
validateattributes(fftLength, {'numeric'}, {'real','finite','scalar','integer','>=',numel(x)});

windowSum = sum(window);
if windowSum <= 0 || ~isfinite(windowSum)
    error('EE301FZ:InvalidAnalysisWindow', 'The analysis window must have a finite positive sum.');
end

spectrum = fft(x .* window, fftLength);
lastBin = floor(fftLength / 2) + 1;
amplitude = abs(spectrum(1:lastBin)) / windowSum;
% Only bins with a negative-frequency mirror contribute twice.
lastMirroredBin = lastBin - (mod(fftLength, 2) == 0);
amplitude(2:lastMirroredBin) = 2 * amplitude(2:lastMirroredBin);
fHz = (0:lastBin-1).' * (fsHz / fftLength);
end
