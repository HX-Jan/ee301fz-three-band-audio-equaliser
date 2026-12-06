function [toneChecks, inputChecks, timing] = check_iir_integration(cfg, outputDir)
%CHECK_IIR_INTEGRATION Exercise the team apply_equaliser IIR entry point.
%   Run from a checkout that has both member 3 and member 6 on the path.
%   Use setup_project() and supply an output directory for the three CSVs.

if nargin < 1 || isempty(cfg)
    cfg = project_config();
end
if nargin < 2 || isempty(outputDir)
    outputDir = fullfile(tempdir, 'ee301fz-iir-integration');
end
if isempty(which('apply_equaliser'))
    error('EE301FZ:MissingEqualiser', ...
        'Add the team apply_equaliser.m implementation to the MATLAB path.');
end

signals = reference_signals(cfg);
inputs = {signals.impulse, load_reference_audio(cfg, 'speech'), ...
    load_reference_audio(cfg, 'music')};
inputNames = {'impulse', 'speech', 'music'};
fHz = unique([cfg.eval.anchorHz(:); cfg.crossoverHz(:)]);
[isAnchor, band] = ismember(fHz, cfg.eval.anchorHz);
nPresets = numel(cfg.presetNames);
nOrders = numel(cfg.iir.prototypeOrders);
t = (0:cfg.fsHz-1).' / cfg.fsHz;
omegaT = 2*pi*t*fHz.';
sinusoids = sin(omegaT);
cosinusoids = cos(omegaT);
amplitude = 0.2;
steady = floor(numel(t)/2)+1:numel(t);
complexTolerance = 1e-8;
p4 = find(strcmp(cfg.presetNames, 'P4'), 1);
assert(~isempty(p4), 'The integration benchmark requires P4.');

toneRows = cell(nOrders*nPresets*numel(fHz), 12);
inputRows = cell(nOrders*nPresets*numel(inputs), 9);
timingRows = cell(nOrders*2, 5);
toneRow = 0;
inputRow = 0;
timingRow = 0;
for order = cfg.iir.prototypeOrders(:).'
    bank = design_iir_bank(cfg, order);
    [~, expectedH] = iir_bank_response(bank, fHz, cfg.presetsDb);
    for p = 1:nPresets
        gains = cfg.presetsDb(p, :);
        label = cfg.presetNames{p};
        flat = all(gains == 0);
        for k = 1:numel(inputs)
            x = inputs{k};
            y = apply_equaliser(x, gains, 'iir', bank);
            [sameShape, finite] = checkOutput(x, y);
            flatError = NaN;
            if flat
                flatError = max(abs(y - x));
                assert(flatError <= cfg.eval.flatErrorLimit, 'P0 failed for %s.', inputNames{k});
            end
            inputRow = inputRow+1;
            inputRows(inputRow, :) = {order, label, inputNames{k}, numel(x), ...
                numel(y), sameShape, finite, max(abs(y)), flatError};
        end
        for k = 1:numel(fHz)
            x = amplitude*sinusoids(:, k);
            y = apply_equaliser(x, gains, 'iir', bank);
            checkOutput(x, y);
            basis = [sinusoids(steady, k), cosinusoids(steady, k)];
            fit = basis \ y(steady);
            observed = complex(fit(1), fit(2)) / amplitude;
            expected = expectedH(k, p);
            residual = abs(observed - expected);
            phaseErrorDeg = rad2deg(angle(observed * conj(expected)));
            measuredDb = 20*log10(abs(observed));
            targetDb = NaN;
            targetErrorDb = NaN;
            if isAnchor(k)
                targetDb = gains(band(k));
                targetErrorDb = abs(measuredDb - targetDb);
            end
            toneRow = toneRow+1;
            toneRows(toneRow, :) = {order, label, fHz(k), isAnchor(k), targetDb, ...
                measuredDb, 20*log10(abs(expected)), rad2deg(angle(observed)), ...
                rad2deg(angle(expected)), phaseErrorDeg, residual, targetErrorDb};
        end
    end
    for k = 2:numel(inputs)
        x = inputs{k};
        process = @() apply_equaliser(x, cfg.presetsDb(p4, :), 'iir', bank);
        process();
        timingRow = timingRow+1;
        timingRows(timingRow, :) = {order, 'P4', inputNames{k}, numel(x), timeit(process)};
    end
end

toneChecks = cell2table(toneRows, 'VariableNames', {'PrototypeOrder', 'Preset', ...
    'FrequencyHz', 'IsAnchor', 'TargetDb', 'MeasuredDb', 'ExpectedDb', 'MeasuredPhaseDeg', ...
    'ExpectedPhaseDeg', 'PhaseErrorDeg', 'ComplexResidual', 'TargetErrorDb'});
inputChecks = cell2table(inputRows, 'VariableNames', {'PrototypeOrder', 'Preset', ...
    'Input', 'InputSamples', 'OutputSamples', 'SameShape', 'AllFinite', 'OutputPeak', 'FlatError'});
timing = cell2table(timingRows, 'VariableNames', {'PrototypeOrder', 'Preset', ...
    'Input', 'Samples', 'Seconds'});

if ~isfolder(outputDir)
    mkdir(outputDir);
end
writetable(toneChecks, fullfile(outputDir, 'interface-tones.csv'));
writetable(inputChecks, fullfile(outputDir, 'interface-inputs.csv'));
writetable(timing, fullfile(outputDir, 'interface-timing.csv'));
assert(all(toneChecks.ComplexResidual <= complexTolerance), ...
    'Member 6 output differs from the complex SOS response. See interface-tones.csv.');
anchors = toneChecks(toneChecks.IsAnchor, :);
assert(all(anchors.TargetErrorDb <= cfg.eval.anchorErrorLimitDb), ...
    'A representative tone missed the target. See interface-tones.csv.');
assert(all(anchors.TargetDb == 0 | sign(anchors.MeasuredDb) == sign(anchors.TargetDb)), ...
    'A representative tone moved in the wrong direction. See interface-tones.csv.');
fprintf('Passed %d waveform cases and %d complex tone cases. Max complex error %.3g.\n', ...
    height(inputChecks), height(toneChecks), max(toneChecks.ComplexResidual));
end

function [sameShape, finite] = checkOutput(x, y)
sameShape = isequal(size(y), size(x));
finite = all(isfinite(y), 'all');
assert(sameShape && finite, 'The IIR interface must return finite, equal-length column output.');
end
