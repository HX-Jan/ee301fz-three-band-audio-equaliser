function [x, fsHz] = load_reference_audio(cfg, kind)
%LOAD_REFERENCE_AUDIO Load the checked-in speech or music reference clip.
kind = validatestring(kind, {'speech', 'music'});
[x, fsHz] = audioread(cfg.audio.files.(kind));
expectedSamples = round(cfg.audio.referenceDurationSec * cfg.fsHz);
if fsHz ~= cfg.fsHz || ~isequal(size(x), [expectedSamples, 1])
    error('EE301FZ:AudioFormat', ...
        'Expected %s.wav to contain %d mono samples at %d Hz.', ...
        kind, expectedSamples, cfg.fsHz);
end
end
