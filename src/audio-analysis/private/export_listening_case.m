function [peak, scale] = export_listening_case(cfg, outputDir, stem, frames)
%EXPORT_LISTENING_CASE Write aligned original, FIR and IIR clips at shared gain.
peak = max(abs(frames), [], 'all');
scale = 1;
if peak > cfg.audio.playbackPeakLimit
    scale = cfg.audio.playbackPeakLimit / peak;
end
modes = ["original", "fir", "iir"];
for k = 1:numel(modes)
    file = fullfile(outputDir, stem + "-" + modes(k) + ".wav");
    audiowrite(file, frames(:,k) * scale, cfg.fsHz, ...
        'BitsPerSample', cfg.audio.bitsPerSample);
end
end
