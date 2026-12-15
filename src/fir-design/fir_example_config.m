function cfg = fir_example_config()
%FIR_EXAMPLE_CONFIG Standalone example, not a replacement for member 7's config.
% Copy/merge these explicit fields into project_config when it is available.
    cfg.Fs = 48000;
    cfg.allowedWindows = {'hann','hamming'}; % Original standalone experiment
    cfg.crossoverHz = [250 2500];
    cfg.orders = [256 512 1024];
    cfg.baselineOrder = 512;
    cfg.baselineWindow = 'hamming';
    cfg.markerHz = [100 1000 6000];
    cfg.coreBandsHz = [60 150; 600 1600; 5000 10000];
    cfg.presetNames = {'P0','P1','P2','P3','P4'};
    cfg.presetsDb = [0 0 0;6 0 0;0 -6 0;0 0 6;6 -3 3];
    cfg.pointToleranceDb = 1.5;
    cfg.numericTolerance = 1e-10;
    cfg.phaseMaskDb = -60;
    % Same logarithmic grid as the committed public project_config.
    cfg.frequencyHz = unique([logspace(log10(20),log10(20000),4096).'; ...
        cfg.markerHz(:);cfg.crossoverHz(:)]);
end
