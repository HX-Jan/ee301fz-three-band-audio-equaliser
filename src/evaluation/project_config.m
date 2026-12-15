function cfg = project_config()
%PROJECT_CONFIG Shared defaults, test inputs, and acceptance thresholds.
cfg.root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cfg.fsHz = 48000;
cfg.bandNames = {'low', 'mid', 'high'};
cfg.crossoverHz = [250, 2500];

cfg.gainLimitsDb = [-12, 12];
cfg.gainStepDb = 1;
cfg.presetNames = {'P0', 'P1', 'P2', 'P3', 'P4'};
cfg.presetsDb = [
    0,  0, 0
    6,  0, 0
    0, -6, 0
    0,  0, 6
    6, -3, 3
];

cfg.audio.files.speech = fullfile(cfg.root, 'assets', 'audio', 'speech.wav');
cfg.audio.files.music = fullfile(cfg.root, 'assets', 'audio', 'music.wav');
cfg.audio.referenceDurationSec = 10;
cfg.audio.inputPeak = 0.5;
cfg.audio.bitsPerSample = 16;
cfg.audio.playbackPeakLimit = 0.99;

cfg.fir.baselineOrder = 512;
cfg.fir.baselineWindow = 'hamming';
cfg.fir.orders = [256, 512, 1024];
cfg.fir.windows = {'hann', 'hamming'};
cfg.iir.baselinePrototypeOrder = 2;
cfg.iir.prototypeOrders = [2, 3, 4];

% Offline demo profile. Keep historical seven-candidate defaults intact.
cfg.demo.firMethod = 'fft-combined';
cfg.demo.parallelOrder = 4;
cfg.demo.peakQ = 0.35;
cfg.demo.preset = 'P4';

cfg.spectrum.leakageToneHz = [1000, 997];
cfg.spectrum.frameSamples = [4800, 9600];
cfg.spectrum.plotFftLength = 16384;

cfg.conv.inputLengths = [1024, 8192, 48000];
cfg.conv.firLengths = cfg.fir.orders + 1;
cfg.conv.randomSeed = 301;
cfg.conv.normalizedErrorLimit = 1e-10;

cfg.eval.anchorHz = [100, 1000, 6000];
cfg.eval.coreBandsHz = [60, 150; 600, 1600; 5000, 10000];
cfg.eval.gridHz = unique([logspace(log10(20), log10(20000), 4096), ...
    cfg.crossoverHz, cfg.eval.anchorHz]).';
cfg.eval.flatErrorLimit = 1e-10;
cfg.eval.anchorErrorLimitDb = 1.5;
cfg.eval.delayMaskDb = -60;

cfg.stress.toneHz = cfg.eval.anchorHz(1);
cfg.stress.inputPeak = 0.95;
cfg.stress.gainDb = [12, 0, 0];
end
