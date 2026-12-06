function signals = reference_signals(cfg)
%REFERENCE_SIGNALS Reproducible inputs shared by all seven project modules.
signals.conv.x = [1; 2; 3];
signals.conv.h = [1; -1];
signals.conv.expectedLinear = [1; 1; 1; -3];
signals.conv.expectedCircular3 = [-2; 1; 1];

% One column per frequency. Use the first frameSamples(k) rows for frame k.
leakageTimeSec = (0:max(cfg.spectrum.frameSamples) - 1).' / cfg.fsHz;
signals.leakageTones = sin(2 * pi * leakageTimeSec * cfg.spectrum.leakageToneHz);

oneSecondTimeSec = (0:cfg.fsHz - 1).' / cfg.fsHz;
signals.anchorTones = 0.2 * sin(2 * pi * oneSecondTimeSec * cfg.eval.anchorHz);
signals.stressTone = cfg.stress.inputPeak * sin(2 * pi * oneSecondTimeSec * cfg.stress.toneHz);

signals.impulse = zeros(max(cfg.conv.inputLengths), 1);
signals.impulse(1) = 1;

% Use a private stream so a check does not disturb MATLAB's global RNG state.
stream = RandStream('mt19937ar', 'Seed', cfg.conv.randomSeed);
signals.benchmarkInput = randn(stream, max(cfg.conv.inputLengths), 1);
end
