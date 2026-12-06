function results = run_iir_sweep(cfg, outputDir)
%RUN_IIR_SWEEP Reproduce member 3's design, stability and preset tests.
%   From the repository root: cfg = setup_project(); run_iir_sweep(cfg).
%   Pass a separate outputDir to preserve the checked-in reference results.

if nargin < 1 || isempty(cfg)
    cfg = project_config();
end
if nargin < 2 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'iir-design', 'matlab');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);
inputNames = {'impulse', 'speech', 'music'};
inputs = {signals.impulse, load_reference_audio(cfg, 'speech'), ...
    load_reference_audio(cfg, 'music')};
fs = cfg.fsHz;
orders = cfg.iir.prototypeOrders;
fHz = cfg.eval.gridHz(:);
toneHz = cfg.eval.anchorHz(:);
toneTime = (0:size(signals.anchorTones, 1)-1).' / fs;
toneBasis = exp(-1i*2*pi*toneTime*toneHz.');
steady = floor(numel(toneTime)/2)+1:numel(toneTime);
transitionRatio = 2^(1/3);
baselineIndex = find(orders == cfg.iir.baselinePrototypeOrder, 1);
[isFlat, flatIndex] = ismember([0 0 0], cfg.presetsDb, 'rows');
assert(isFlat && ~isempty(baselineIndex), 'The sweep requires a flat preset and the baseline order.');

% The exported tables are small and some row counts depend on SOS pairing.
%#ok<*AGROW>
branchRows = {};
sosRows = {};
rootRows = {};
signalRows = {};
anchorRows = {};
coreRows = {};
crossoverRows = {};
timingRows = {};
for k = 1:numel(orders)
    n = orders(k);
    bank = design_iir_bank(cfg, n);
    [HBand, HTotal] = iir_bank_response(bank, fHz, cfg.presetsDb);
    [~, HAnchor] = iir_bank_response(bank, toneHz, cfg.presetsDb);
    [~, HCross] = iir_bank_response(bank, cfg.crossoverHz, cfg.presetsDb);
    results.banks(k) = bank;
    results.curves(k).HBand = HBand;
    results.curves(k).HTotal = HTotal;
    [bandDb, results.curves(k).branchPhaseRad, results.curves(k).branchDelaySamples] = ...
        responseMetrics(HBand, fHz, fs, cfg.eval.delayMaskDb);
    [totalDb, results.curves(k).totalPhaseRad, results.curves(k).totalDelaySamples] = ...
        responseMetrics(HTotal, fHz, fs, cfg.eval.delayMaskDb);
    results.curves(k).branchMagnitudeDb = bandDb;
    results.curves(k).totalMagnitudeDb = totalDb;
    for b = 1:numel(cfg.bandNames)
        name = cfg.bandNames{b};
        branch = bank.(name);
        branchRows(end+1, :) = {n, name, branch.order, size(branch.sos, 1), ...
            branch.maxPoleRadius, branch.gain, branch.k};
        for section = 1:size(branch.sos, 1)
            sosRows(end+1, :) = [{n, name, section, branch.gain}, ...
                num2cell(branch.sos(section, :))];
        end
        rootTypes = {'zero', 'pole'};
        rootValues = {branch.z, branch.p};
        for typeIndex = 1:numel(rootTypes)
            for root = rootValues{typeIndex}.'
                rootRows(end+1, :) = {n, name, rootTypes{typeIndex}, ...
                    real(root), imag(root), abs(root)};
            end
        end
    end
    branchOutput = cellfun(@(x) filterBranches(x, bank, cfg.bandNames), inputs, ...
        'UniformOutput', false);
    toneOutput = cell(numel(toneHz), 1);
    for b = 1:numel(toneHz)
        toneOutput{b} = filterBranches(signals.anchorTones(:, b), bank, cfg.bandNames);
    end
    for preset = 1:numel(cfg.presetNames)
        presetName = cfg.presetNames{preset};
        target = cfg.presetsDb(preset, :);
        weights = (10.^(target / 20) - 1).';
        for s = 1:numel(inputs)
            x = inputs{s};
            branches = branchOutput{s};
            y = x + branches * weights;
            isFinite = all(isfinite(branches), 'all') && all(isfinite(y));
            assert(isequal(size(y), size(x)) && isFinite, ...
                'Nonfinite or wrong-length output for order %d, %s, %s.', n, presetName, inputNames{s});
            flatError = NaN;
            if preset == flatIndex
                flatError = max(abs(y - x));
                assert(flatError <= cfg.eval.flatErrorLimit, 'P0 did not reproduce its input.');
            end
            signalRows(end+1, :) = {n, presetName, inputNames{s}, numel(x), isFinite, ...
                max(abs(branches(:, 1))), max(abs(branches(:, 2))), max(abs(branches(:, 3))), ...
                max(abs(y)), flatError};
        end
        for b = 1:numel(toneHz)
            x = signals.anchorTones(:, b);
            y = x + toneOutput{b} * weights;
            basis = toneBasis(steady, b);
            measuredDb = magnitudeDb(sum(y(steady).*basis) / sum(x(steady).*basis));
            expectedDb = magnitudeDb(HAnchor(b, preset));
            assert(abs(measuredDb - expectedDb) <= 1e-8, ...
                'Steady-tone and SOS frequency responses disagree for order %d, %s.', n, presetName);
            errDb = abs(measuredDb - target(b));
            correctDirection = target(b) == 0 || sign(measuredDb) == sign(target(b));
            anchorRows(end+1, :) = {n, presetName, cfg.bandNames{b}, toneHz(b), ...
                target(b), measuredDb, expectedDb, abs(measuredDb - expectedDb), ...
                errDb, errDb <= cfg.eval.anchorErrorLimitDb, correctDirection};

            limits = cfg.eval.coreBandsHz(b, :);
            inside = fHz >= limits(1) & fHz <= limits(2);
            absError = abs(totalDb(inside, preset) - target(b));
            delay = results.curves(k).totalDelaySamples(inside, preset) * 1000 / fs;
            coreRows(end+1, :) = {n, presetName, cfg.bandNames{b}, limits(1), limits(2), ...
                nnz(inside), target(b), mean(absError), max(absError), ...
                min(delay, [], 'omitnan'), max(delay, [], 'omitnan')};
        end
        for c = 1:numel(cfg.crossoverHz)
            edge = cfg.crossoverHz(c);
            inside = fHz >= edge/transitionRatio & fHz <= edge*transitionRatio;
            transitionHz = fHz(inside);
            [minDb, minIndex] = min(totalDb(inside, preset));
            [maxDb, maxIndex] = max(totalDb(inside, preset));
            crossoverRows(end+1, :) = {n, presetName, edge, ...
                magnitudeDb(HCross(c, preset)), minDb, transitionHz(minIndex), ...
                maxDb, transitionHz(maxIndex)};
        end
    end
    % Measure only the causal, in-memory IIR preset application. The P4 run
    % uses all three branches and excludes design, I/O and playback.
    mixIndex = size(cfg.presetsDb, 1);
    weights = (10.^(cfg.presetsDb(mixIndex, :) / 20) - 1).';
    for s = 2:numel(inputs)
        x = inputs{s};
        process = @() x + filterBranches(x, bank, cfg.bandNames) * weights;
        process();
        timingRows(end+1, :) = {n, cfg.presetNames{mixIndex}, inputNames{s}, ...
            numel(x), timeit(process)};
    end
end

results.fHz = fHz;
results.config = rmfield(cfg, 'root');
results.config.audio = rmfield(cfg.audio, 'files');
results.release = version;
results.platform = computer;
results.branches = writeRows(branchRows, {'PrototypeOrder', 'Band', 'ActualOrder', ...
    'SOSCount', 'MaxPoleRadius', 'SOSGain', 'ZPKGain'}, outputDir, 'branches');
results.sections = writeRows(sosRows, {'PrototypeOrder', 'Band', 'Section', 'SOSGain', ...
    'B0', 'B1', 'B2', 'A0', 'A1', 'A2'}, outputDir, 'sos');
results.zerosPoles = writeRows(rootRows, {'PrototypeOrder', 'Band', 'Root', ...
    'Real', 'Imag', 'Radius'}, outputDir, 'zeros-poles');
results.signalChecks = writeRows(signalRows, {'PrototypeOrder', 'Preset', 'Input', ...
    'Samples', 'AllFinite', 'LowPeak', 'MidPeak', 'HighPeak', 'OutputPeak', 'FlatError'}, ...
    outputDir, 'signal-checks');
results.anchorGains = writeRows(anchorRows, {'PrototypeOrder', 'Preset', 'Band', 'FrequencyHz', ...
    'TargetDb', 'MeasuredDb', 'ResponseDb', 'ToneResponseErrorDb', 'AbsoluteErrorDb', ...
    'Passed', 'DirectionCorrect'}, outputDir, 'anchor-gains');
results.coreErrors = writeRows(coreRows, {'PrototypeOrder', 'Preset', 'Band', 'StartHz', ...
    'EndHz', 'GridPoints', 'TargetDb', 'MeanAbsoluteErrorDb', 'MaxAbsoluteErrorDb', ...
    'MinDelayMs', 'MaxDelayMs'}, outputDir, 'core-errors');
results.crossovers = writeRows(crossoverRows, {'PrototypeOrder', 'Preset', 'CrossoverHz', ...
    'GainAtCrossoverDb', 'MinGainDb', 'MinGainFrequencyHz', ...
    'MaxGainDb', 'MaxGainFrequencyHz'}, outputDir, 'crossovers');
results.timing = writeRows(timingRows, {'PrototypeOrder', 'Preset', 'Input', 'Samples', ...
    'Seconds'}, outputDir, 'local-timing');
save(fullfile(outputDir, 'iir-sweep.mat'), 'results');
plot_iir_sweep(results, baselineIndex, outputDir);

passMask = results.anchorGains.Passed & results.anchorGains.DirectionCorrect;
fprintf('IIR sweep on MATLAB %s: %d/%d anchor checks passed. Results: %s\n', ...
    version, nnz(passMask), numel(passMask), outputDir);
if ~all(passMask)
    warning('EE301FZ:IirAnchorCheck', 'See failed rows in anchor-gains.csv.');
end
end

function y = filterBranches(x, bank, bandNames)
y = zeros(numel(x), numel(bandNames));
for b = 1:numel(bandNames)
    branch = bank.(bandNames{b});
    y(:, b) = branch.gain * sosfilt(branch.sos, x);
end
end

function [db, phaseRad, delay] = responseMetrics(H, fHz, fs, delayMaskDb)
db = magnitudeDb(H);
phaseRad = unwrap(angle(H), [], 1);
delay = zeros(size(H));
omega = 2*pi*fHz/fs;
for k = 1:size(H, 2)
    delay(:, k) = -gradient(phaseRad(:, k), omega);
end
delay(db < delayMaskDb) = NaN;
end

function db = magnitudeDb(x)
db = 20 * log10(max(abs(x), realmin));
end

function values = writeRows(rows, names, outputDir, fileStem)
values = cell2table(rows, 'VariableNames', names);
writetable(values, fullfile(outputDir, [fileStem, '.csv']));
end
