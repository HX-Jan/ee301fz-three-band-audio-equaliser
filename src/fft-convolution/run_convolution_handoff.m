function metrics = run_convolution_handoff(outputDir)
%RUN_CONVOLUTION_HANDOFF Handoff package for member 7 (15 December node).
%
%   RUN_CONVOLUTION_HANDOFF() produces the three items the plan asks members
%   4 and 5 to hand over on 15 December:
%
%     1. an error table  conv-error-table.csv
%        FFT convolution vs member 4's conv_direct, and vs MATLAB conv, over
%        the matrix, the short fixture, and the two full-length audio files;
%     2. speech and music before/after figures
%        speech-convolution-before-after.png
%        music-convolution-before-after.png
%        the original audio and the FIR low-pass branch convolved with
%        conv_fft, delay compensated, plus the residual difference between the
%        FFT and the direct implementation on the real file;
%     3. timing curves already live in timing.png and crossover.png from
%        run_fft_timing and run_fft_crossover -- this script only restates
%        where they are.
%
%   The timing curves are NOT regenerated here on purpose: they are separate
%   runs so the table and the plots stay tied to their own measurement session.
%
%   See also RUN_FFT_TIMING, RUN_FFT_CROSSOVER.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'fft-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);
tolerance = cfg.conv.normalizedErrorLimit;
[hBaseline, firSource] = baseline_fir(cfg);
[projectHandle, builtinHandle, directLabel] = direct_references();
hasDirect = ~isempty(projectHandle);

fprintf('\n%s\n', repmat('=', 1, 80));
fprintf('Convolution handoff package\n');
fprintf('MATLAB %s | h source: %s | direct: %s\n', version, firSource, directLabel);
fprintf('%s\n', repmat('=', 1, 80));

% ------------------------------------------------------------- error table
audioNames = {'speech', 'music'};
signalsList = struct('name', {}, 'x', {}, 'h', {}, 'source', {});

signalsList(1).name = 'fixture [1;2;3]*[1;-1]';
signalsList(1).x = signals.conv.x;
signalsList(1).h = signals.conv.h;
signalsList(1).source = 'fixture';

for a = 1:numel(audioNames)
    x = load_reference_audio(cfg, audioNames{a});
    idx = numel(signalsList) + 1;
    signalsList(idx).name = sprintf('%s (10 s)', audioNames{a});
    signalsList(idx).x = x;
    signalsList(idx).h = hBaseline;
    signalsList(idx).source = audioNames{a};
end

% Matrix rows mirror the agreed timing matrix so the two deliverables line up.
inputLengths = cfg.conv.inputLengths(:);
firLengths = cfg.conv.firLengths(:);
for i = 1:numel(inputLengths)
    for j = 1:numel(firLengths)
        idx = numel(signalsList) + 1;
        signalsList(idx).name = sprintf('random N=%d M=%d', inputLengths(i), ...
            firLengths(j));
        signalsList(idx).x = signals.benchmarkInput(1:inputLengths(i));
        signalsList(idx).h = local_fir(cfg, firLengths(j));
        signalsList(idx).source = 'benchmark';
    end
end

numberOfRows = numel(signalsList);
relativeError = nan(numberOfRows, 1);
maxAbsError = nan(numberOfRows, 1);
relativeErrorBuiltin = nan(numberOfRows, 1);
maxAbsErrorBuiltin = nan(numberOfRows, 1);
fftLengths = nan(numberOfRows, 1);
Nall = nan(numberOfRows, 1);
Mall = nan(numberOfRows, 1);

fprintf('%-26s %7s %5s %8s %13s %13s\n', 'signal', 'N', 'M', 'K', ...
    'rel vs direct', 'rel vs conv');
for k = 1:numberOfRows
    x = signalsList(k).x;
    h = signalsList(k).h;

    yFft = conv_fft(x, h);
    yBuiltin = builtinHandle(x(:), h(:));
    yBuiltin = yBuiltin(:);

    N = numel(x);
    M = numel(h);
    fftLengths(k) = 2^nextpow2(N + M - 1);
    Nall(k) = N;
    Mall(k) = M;

    maxAbsErrorBuiltin(k) = max(abs(yFft - yBuiltin));
    relativeErrorBuiltin(k) = maxAbsErrorBuiltin(k) / max(1, max(abs(yBuiltin)));

    if hasDirect
        yDirect = projectHandle(x, h);
        yDirect = yDirect(:);
        maxAbsError(k) = max(abs(yFft - yDirect));
        relativeError(k) = maxAbsError(k) / max(1, max(abs(yDirect)));
    end

    fprintf('%-26s %7d %5d %8d %13.3e %13.3e\n', signalsList(k).name, ...
        N, M, fftLengths(k), relativeError(k), relativeErrorBuiltin(k));
end

names = {signalsList.name}.';
metrics = table(names, Nall, Mall, fftLengths, maxAbsError, ...
    relativeError, maxAbsErrorBuiltin, relativeErrorBuiltin, ...
    'VariableNames', {'Signal', 'N', 'M', 'FftLength', ...
    'MaxAbsVsDirect', 'RelVsDirect', 'MaxAbsVsConv', 'RelVsConv'});
writetable(metrics, fullfile(outputDir, 'conv-error-table.csv'));

allErrors = [relativeError; relativeErrorBuiltin];
allErrors = allErrors(isfinite(allErrors));
assert(all(allErrors <= tolerance), ...
    'A convolution error exceeded the %.0e tolerance.', tolerance);
fprintf('%s\n', repmat('-', 1, 80));
fprintf('largest relative error %.3e (limit %.0e)\n', ...
    max(allErrors), tolerance);

% --------------------------------- speech and music before/after figures
delaySamples = cfg.fir.baselineOrder / 2;
for a = 1:numel(audioNames)
    name = audioNames{a};
    x = load_reference_audio(cfg, name);
    h = hBaseline;
    yFft = conv_fft(x, h);
    yAligned = yFft(delaySamples + 1 : delaySamples + numel(x));

    % One second in the middle of the file, and a 60 ms zoom inside it.
    Fs = cfg.fsHz;
    segmentStart = round(2 * Fs) + 1;
    segmentEnd = round(3 * Fs);
    idxSegment = segmentStart:segmentEnd;
    idxZoom = (segmentStart + round(0.02 * Fs)): ...
        (segmentStart + round(0.08 * Fs));

    fig = figure('Visible', 'off', 'Color', 'white', ...
        'Position', [100 100 1020 760]);
    blue = [0.08 0.31 0.59];
    orange = [0.69 0.29 0.13];
    green = [0.20 0.55 0.30];

    ax = subplot(3, 1, 1);
    t = (idxSegment) / Fs;
    plot(ax, t, x(idxSegment), 'Color', blue, 'LineWidth', 1.0);
    hold(ax, 'on');
    plot(ax, t, yAligned(idxSegment), 'Color', orange, 'LineWidth', 1.0);
    grid(ax, 'on');
    xlim(ax, [t(1) t(end)]);
    xlabel(ax, 'Time (s)');
    ylabel(ax, 'Amplitude');
    title(ax, sprintf('%s | before vs after FIR low-pass (513 taps, FFT convolution) | 2.0-3.0 s', ...
        capitalize(name)));
    legend(ax, {'original', 'after FIR low-pass'}, 'Location', 'northeast');

    ax = subplot(3, 1, 2);
    tz = idxZoom / Fs;
    plot(ax, tz, x(idxZoom), 'Color', blue, 'LineWidth', 1.2);
    hold(ax, 'on');
    plot(ax, tz, yAligned(idxZoom), 'Color', orange, 'LineWidth', 1.2);
    grid(ax, 'on');
    xlim(ax, [tz(1) tz(end)]);
    xlabel(ax, 'Time (s)');
    ylabel(ax, 'Amplitude');
    title(ax, 'Zoom: 60 ms window');
    legend(ax, {'original', 'after FIR low-pass'}, 'Location', 'northeast');

    ax = subplot(3, 1, 3);
    if hasDirect
        yDirect = projectHandle(x, h);
        yDirect = yDirect(:);
        residual = abs(yFft - yDirect);
        plot(ax, (1:numel(residual)) / Fs, residual, 'Color', green, ...
            'LineWidth', 1.0);
        grid(ax, 'on');
        xlim(ax, [0 numel(x) / Fs]);
        xlabel(ax, 'Time (s)');
        ylabel(ax, '|difference|');
        title(ax, sprintf('Residual |conv\\_fft - conv\\_direct| over the whole file | max %.2e', ...
            max(residual)));
        ylim(ax, [0 max(1e-15, 1.5 * max(residual))]);
        ytickformat(ax, '%.0e');
    else
        text(ax, 0.5, 0.5, 'conv_direct not on the path', ...
            'HorizontalAlignment', 'center');
        axis(ax, 'off');
    end

    save_plot_png(fig, fullfile(outputDir, ...
        sprintf('%s-convolution-before-after.png', name)));
    close(fig);
    fprintf('  wrote %s-convolution-before-after.png\n', name);
end

fprintf('%s\n', repmat('=', 1, 80));
fprintf('handoff package written to %s\n', outputDir);
fprintf('timing curves: timing.png, crossover.png (from run_fft_timing, run_fft_crossover)\n\n');

end

% -------------------------------------------------------------------------
function cfg = local_config()
if exist('project_config', 'file') ~= 2
    moduleDir = fileparts(mfilename('fullpath'));
    addpath(genpath(fullfile(moduleDir, '..', '..', 'src')));
end
cfg = project_config();
end
% -------------------------------------------------------------------------
function [h, source] = baseline_fir(cfg)
if exist('design_fir_bank', 'file') == 2
    bank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
    h = bank.low(:);
    source = 'design_fir_bank (member 2), low branch';
else
    h = fir1(cfg.fir.baselineOrder, cfg.crossoverHz(1) / (cfg.fsHz / 2), ...
        'low', hamming(cfg.fir.baselineOrder + 1));
    h = h(:);
    source = 'local fir1 fallback';
end
end
% -------------------------------------------------------------------------
function h = local_fir(cfg, numberOfTaps)
h = fir1(numberOfTaps - 1, cfg.crossoverHz(1) / (cfg.fsHz / 2), ...
    'low', hamming(numberOfTaps));
h = h(:);
end
% -------------------------------------------------------------------------
function [projectHandle, builtinHandle, label] = direct_references()
builtinHandle = @conv;
if exist('conv_direct', 'file') == 2
    projectHandle = @conv_direct;
    label = 'member 4 conv_direct';
else
    projectHandle = [];
    label = 'MATLAB conv (conv_direct not on path)';
end
end
% -------------------------------------------------------------------------
function s = capitalize(s)
s(1) = upper(s(1));
end
