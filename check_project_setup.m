function check_project_setup()
%CHECK_PROJECT_SETUP Check the shared MATLAB setup, assets, and reference vectors.
cfg = setup_project();
signals = reference_signals(cfg);

for kind = {'speech', 'music'}
    name = kind{1};
    [x, fsHz] = load_reference_audio(cfg, name);
    info = audioinfo(cfg.audio.files.(name));
    assert(info.BitsPerSample == cfg.audio.bitsPerSample, ...
        'The reference WAV must use the configured PCM bit depth.');
    assert(all(isfinite(x)), 'The reference WAV contains nonfinite samples.');
    peak = max(abs(x));
    oneLsb = 2^(1 - cfg.audio.bitsPerSample);
    assert(abs(peak - cfg.audio.inputPeak) <= oneLsb, ...
        'The reference audio peak does not match the agreed level.');
    fprintf('%s: %d samples, %d Hz, mono, peak %.5f\n', name, numel(x), fsHz, peak);
end

fixture = signals.conv;
assert(isequal(conv(fixture.x, fixture.h), fixture.expectedLinear), ...
    'The short linear convolution example is inconsistent.');
shortResult = ifft(fft(fixture.x, 3) .* fft(fixture.h, 3));
assert(max(abs(shortResult - fixture.expectedCircular3)) <= cfg.conv.normalizedErrorLimit, ...
    'The circular convolution example is inconsistent.');
fftLength = numel(fixture.expectedLinear);
paddedResult = ifft(fft(fixture.x, fftLength) .* fft(fixture.h, fftLength));
assert(max(abs(paddedResult - fixture.expectedLinear)) <= cfg.conv.normalizedErrorLimit, ...
    'The padded FFT convolution example is inconsistent.');

assert(isequal(size(signals.leakageTones), ...
    [max(cfg.spectrum.frameSamples), numel(cfg.spectrum.leakageToneHz)]), ...
    'Unexpected leakage-tone dimensions.');
assert(isequal(size(signals.anchorTones), [cfg.fsHz, numel(cfg.eval.anchorHz)]), ...
    'Unexpected anchor-tone dimensions.');
assert(numel(signals.benchmarkInput) == max(cfg.conv.inputLengths), ...
    'The reference benchmark input is shorter than the largest case.');
fprintf('Foundation checks passed.\n');
end
