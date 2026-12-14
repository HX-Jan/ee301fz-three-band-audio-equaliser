function metrics = run_fft_crossover(outputDir)
%RUN_FFT_CROSSOVER Filter-length sweep against BOTH direct baselines.
%
%   RUN_FFT_CROSSOVER() sweeps the filter length at a fixed input length and
%   records where the frequency-domain method overtakes each time-domain
%   reference.  This is the evidence behind the interview question "when
%   might the FFT be faster?".
%
%   Two references are swept, because they answer different questions:
%
%     member 4 CONV_DIRECT   the project's own implementation.  This is the
%                            like-for-like comparison and the one the report
%                            should quote as "direct convolution".
%     MATLAB CONV            a compiled library kernel, kept as an
%                            engineering upper bound.  Beating it is not a
%                            goal of the project, but reporting how far we
%                            are from it is honest.
%
%   The input length is fixed at cfg.conv.inputLengths(end), one second of
%   audio, so the sweep isolates the filter length.
%
%   Outputs (default docs/results/fft-convolution/)
%       crossover.png   cost and speed-up versus filter length
%       crossover.csv   the numbers behind the figure
%
%   See also CONV_FFT, RUN_FFT_TIMING.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'fft-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

[projectHandle, builtinHandle] = direct_references();
hasProject = ~isempty(projectHandle);

N = cfg.conv.inputLengths(end);
x = randn(N, 1);

% 257 taps is the shortest agreed candidate; 8193 is long enough that the
% O(N*M) term must lose against the project's own implementation too.
tapList = [257; 513; 1025; 2049; 4097; 8193];
numberOfPoints = numel(tapList);

projectMs = nan(numberOfPoints, 1);
builtinMs = nan(numberOfPoints, 1);
fftMs = nan(numberOfPoints, 1);
relativeError = nan(numberOfPoints, 1);

fprintf('\n%s\n', repmat('=', 1, 76));
fprintf('FFT versus direct: filter-length sweep at N = %d\n', N);
if hasProject
    fprintf('direct baselines: member 4 conv_direct  /  MATLAB conv\n');
else
    fprintf('direct baseline : MATLAB conv\n');
end
fprintf('%s\n', repmat('=', 1, 76));
fprintf('%7s %8s %12s %9s %7s %6s\n', ...
    'M', 'K', 'conv_direct', 'conv', 'fft', 'x proj');

for k = 1:numberOfPoints
    M = tapList(k);
    h = local_fir(cfg, M);
    fftLength = 2^nextpow2(N + M - 1);

    yFft = conv_fft(x, h);
    yRef = reference_convolution(x, h);
    relativeError(k) = max(abs(yFft - yRef)) / max(1, max(abs(yRef)));

    % Warm up before measuring.
    fft(x, fftLength); fft(h, fftLength);
    builtinHandle(x, h); conv_fft(x, h);
    if hasProject
        projectHandle(x, h);
    end

    builtinMs(k) = 1e3 * stable_time(@() builtinHandle(x, h));
    if hasProject
        projectMs(k) = 1e3 * stable_time(@() projectHandle(x, h), 3);
    end
    fftMs(k) = 1e3 * stable_time(@() conv_fft(x, h));

    fprintf('%7d %8d %12.3f %9.3f %7.3f %6.1f\n', M, fftLength, ...
        projectMs(k), builtinMs(k), fftMs(k), projectMs(k) / fftMs(k));
end

speedupProject = projectMs ./ fftMs;
speedupBuiltin = builtinMs ./ fftMs;

fprintf('%s\n', repmat('-', 1, 76));
fprintf('%s\n', crossover_sentence(speedupProject, tapList, ...
    'member 4 conv_direct'));
fprintf('%s\n', crossover_sentence(speedupBuiltin, tapList, 'MATLAB conv'));
fprintf('largest relative error %.3e\n\n', max(relativeError));

metrics = table(tapList, arrayfun(@(M) 2^nextpow2(N + M - 1), tapList), ...
    projectMs, builtinMs, fftMs, speedupProject, speedupBuiltin, ...
    relativeError, 'VariableNames', {'FilterTaps', 'FftLength', ...
    'ProjectDirectMs', 'BuiltinConvMs', 'FftMs', 'SpeedupVsProject', ...
    'SpeedupVsBuiltin', 'RelativeError'});
writetable(metrics, fullfile(outputDir, 'crossover.csv'));

% ------------------------------------------------------------------ figure
fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 1000 420]);
blue = [0.08 0.31 0.59];
orange = [0.69 0.29 0.13];
green = [0.20 0.55 0.30];

ax = subplot(1, 2, 1);
hold(ax, 'on');
handleOrder = gobjects(0,1);
legendText = {};
if hasProject
    handleOrder(end + 1) = plot(ax, tapList, projectMs, '--s', ...
        'Color', orange, 'MarkerFaceColor', orange, 'LineWidth', 1.3);
    legendText{end + 1} = 'member 4 conv_direct';
end
handleOrder(end + 1) = plot(ax, tapList, builtinMs, ':d', ...
    'Color', green, 'LineWidth', 1.3);
legendText{end + 1} = 'MATLAB conv';
handleOrder(end + 1) = plot(ax, tapList, fftMs, '-o', ...
    'Color', blue, 'MarkerFaceColor', blue, 'LineWidth', 1.3);
legendText{end + 1} = 'FFT convolution';
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Filter length M (taps)');
ylabel(ax, 'Time per call (ms)');
title(ax, sprintf('A. Cost versus filter length | N = %d', N));
legend(ax, handleOrder, legendText, 'Location', 'northwest', 'FontSize', 8);

ax = subplot(1, 2, 2);
hold(ax, 'on');
if hasProject
    plot(ax, tapList, speedupProject, '-s', 'Color', orange, ...
        'MarkerFaceColor', orange, 'LineWidth', 1.4);
end
plot(ax, tapList, speedupBuiltin, ':d', 'Color', green, 'LineWidth', 1.4);
yline(ax, 1, ':', 'equal cost', 'Color', [0.4 0.4 0.4], ...
    'LabelHorizontalAlignment', 'left');
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Filter length M (taps)');
ylabel(ax, 'Speed-up, direct / FFT');
title(ax, 'B. Speed-up | above 1 favours the FFT');
if hasProject
    legend(ax, {'vs member 4 conv_direct', 'vs MATLAB conv'}, ...
        'Location', 'northeast', 'FontSize', 8);
else
    legend(ax, {'vs MATLAB conv'}, 'Location', 'northeast', 'FontSize', 8);
end

save_plot_png(fig, fullfile(outputDir, 'crossover.png'));
close(fig);
fprintf('figure and table written to %s\n\n', outputDir);

end

% -------------------------------------------------------------------------
function text = crossover_sentence(speedup, tapList, label)
%CROSSOVER_SENTENCE Describe where a baseline crosses equal cost.
%
%   A single crossing number would overstate the precision: run-to-run spread
%   moves the equality point by one sample in the sweep, so the interval that
%   brackets equal cost is quoted instead.
firstWinning = find(speedup >= 1, 1, 'first');
if isempty(firstWinning)
    text = sprintf('vs %-20s FFT never wins in this sweep.', label);
elseif firstWinning == 1
    text = sprintf('vs %-20s FFT wins at every length tested (>= %.2fx).', ...
        label, min(speedup));
else
    text = sprintf(['vs %-20s crossover between M = %d (%.2fx) and ' ...
        'M = %d (%.2fx).'], label, tapList(firstWinning - 1), ...
        speedup(firstWinning - 1), tapList(firstWinning), ...
        speedup(firstWinning));
end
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
function h = local_fir(cfg, numberOfTaps)
h = fir1(numberOfTaps - 1, cfg.crossoverHz(1) / (cfg.fsHz / 2), ...
    'low', hamming(numberOfTaps));
h = h(:);
end
% -------------------------------------------------------------------------
function y = reference_convolution(x, h)
y = conv(x(:), h(:));
y = y(:);
end
% -------------------------------------------------------------------------
function [projectHandle, builtinHandle] = direct_references()
builtinHandle = @conv;
if exist('conv_direct', 'file') == 2
    projectHandle = @conv_direct;
else
    projectHandle = [];
end
end
% -------------------------------------------------------------------------
function seconds = stable_time(f, repeats)
%STABLE_TIME Shortest of several TIMEIT measurements of the same call; see
%RUN_FFT_TIMING for why the minimum is used instead of the mean.
if nargin < 2
    repeats = 5;
end
samples = zeros(1, repeats);
for k = 1:repeats
    samples(k) = timeit(f);
end
seconds = min(samples);
end
