function [x, originalFsHz] = prepare_reference_audio(sourceFile, startSec, cfg)
%PREPARE_REFERENCE_AUDIO Read, downmix, resample, crop and peak-scale a clip.
validateattributes(startSec, {'numeric'}, {'real', 'finite', 'scalar', 'nonnegative'});
[channels, originalFsHz] = audioread(sourceFile);
x = mean(channels, 2);

if originalFsHz ~= cfg.fsHz
    rateDivisor = gcd(cfg.fsHz, originalFsHz);
    x = resample(x, cfg.fsHz / rateDivisor, originalFsHz / rateDivisor);
end

firstSample = round(startSec * cfg.fsHz) + 1;
numSamples = round(cfg.audio.referenceDurationSec * cfg.fsHz);
lastSample = firstSample + numSamples - 1;
if lastSample > numel(x)
    error('EE301FZ:AudioTooShort', 'The source does not contain the requested clip.');
end

x = x(firstSample:lastSample);
peak = max(abs(x));
if any(~isfinite(x)) || peak == 0
    error('EE301FZ:InvalidAudio', 'The requested clip is silent or contains nonfinite samples.');
end
x = (cfg.audio.inputPeak / peak) * x;
end
