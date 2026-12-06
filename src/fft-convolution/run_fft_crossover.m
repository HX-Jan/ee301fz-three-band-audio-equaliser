function metrics = run_fft_crossover(outputDir)
%RUN_FFT_CROSSOVER Find the filter length at which FFT convolution wins.
%
%   RUN_FFT_CROSSOVER() sweeps the filter length at a fixed input length and
%   records where the frequency-domain method overtakes direct convolution.
%   This is the evidence behind the interview question "when might the FFT
%   be faster?", and it separates the two effects that the agreed 3x3 timing
%   matrix cannot show on its own:
%
%     * the coefficient length M, because direct cost grows like N*M while
%       the FFT cost grows like K*log2(K) and K depends on N+M;
%     * the power-of-two padding step, because rounding N+M-1 up to the next
%       power of two can nearly double the transform cost.
%
%   The input length is fixed at cfg.conv.inputLengths(end), one second of
%   audio, so the sweep isolates the filter length.
%
%   Outputs (default docs/results/fft-convolution/)
%       crossover.png   time and speed-up versus filter length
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

[directLabel, directHandle] = direct_reference();

N = cfg.conv.inputLengths(end);
x = randn(N, 1);

% 257 taps is the shortest agreed candidate, 4097 is long enough that the
% O(N*M) term must lose.  Intermediate points keep the sweep readable.
tapList = [257; 513; 1025; 2049; 4097; 8193];
numberOfPoints = numel(tapList);

directMs = zeros(numberOfPoints, 1);
fftMs = zeros(numberOfPoints, 1);
relativeError = zeros(numberOfPoints, 1);

fprintf('\n%s\n', repmat('=', 1, 70));
fprintf('FFT versus direct: filter-length sweep at N = %d\n', N);
fprintf('direct reference: %s\n', directLabel);
fprintf('%s\n', repmat('=', 1, 70));
fprintf('%8s %9s %10s %10s %8s\n', 'M', 'K', 'direct/ms', 'fft/ms', 'x');

for k = 1:numberOfPoints
    M = tapList(k);
    h = local_fir(cfg, M);
    fftLength = 2^nextpow2(N + M - 1);

    yFft = conv_fft(x, h);
    yRef = reference_convolution(x, h);
    relativeError(k) = max(abs(yFft - yRef)) / max(1, max(abs(yRef)));

    % Warm up before measuring.
    fft(x, fftLength); fft(h, fftLength);
    directHandle(x, h); conv_fft(x, h);

    directMs(k) = 1e3 * stable_time(@() directHandle(x, h));
    fftMs(k) = 1e3 * stable_time(@() conv_fft(x, h));

    fprintf('%8d %9d %10.3f %10.3f %8.2f\n', M, fftLength, ...
        directMs(k), fftMs(k), directMs(k) / fftMs(k));
end

speedup = directMs ./ fftMs;
firstWinning = find(speedup >= 1, 1, 'first');

fprintf('%s\n', repmat('-', 1, 70));
if isempty(firstWinning)
    fprintf('FFT does not win anywhere in this sweep.\n');
elseif firstWinning == 1
    fprintf('FFT already wins at the shortest filter tested (M = %d).\n', ...
        tapList(1));
else
    % A single crossing point would overstate the precision: run-to-run
    % spread moves the equality point by one sample in the sweep.  Quote the
    % interval that brackets equal cost instead.
    fprintf(['Crossover lies between M = %d taps (%.2fx) and M = %d taps ' ...
        '(%.2fx).\n'], tapList(firstWinning - 1), ...
        speedup(firstWinning - 1), tapList(firstWinning), ...
        speedup(firstWinning));
end
fprintf('largest relative error %.3e\n\n', max(relativeError));

metrics = table(tapList, zeros(numberOfPoints, 1), directMs, fftMs, speedup, ...
    relativeError, 'VariableNames', {'FilterTaps', 'FftLength', ...
    'DirectMs', 'FftMs', 'Speedup', 'RelativeError'});
for k = 1:numberOfPoints
    metrics.FftLength(k) = 2^nextpow2(N + tapList(k) - 1);
end
writetable(metrics, fullfile(outputDir, 'crossover.csv'));

% ------------------------------------------------------------------ figure
fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 1000 420]);
blue = [0.08 0.31 0.59];
orange = [0.69 0.29 0.13];
green = [0.20 0.55 0.30];

ax = subplot(1, 2, 1);
hold(ax, 'on');
hDirect = plot(ax, tapList, directMs, '--s', 'Color', orange, ...
    'MarkerFaceColor', orange, 'LineWidth', 1.3);
hFft = plot(ax, tapList, fftMs, '-o', 'Color', blue, ...
    'MarkerFaceColor', blue, 'LineWidth', 1.3);
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Filter length M (taps)');
ylabel(ax, 'Time per call (ms)');
title(ax, sprintf('A. Cost versus filter length | N = %d', N));
legend(ax, [hDirect hFft], {directLabel, 'FFT convolution'}, ...
    'Location', 'northwest', 'FontSize', 8);

ax = subplot(1, 2, 2);
hold(ax, 'on');
plot(ax, tapList, speedup, '-o', 'Color', green, ...
    'MarkerFaceColor', green, 'LineWidth', 1.4);
yline(ax, 1, ':', 'equal cost', 'Color', orange, ...
    'LabelHorizontalAlignment', 'left');
set(ax, 'XScale', 'log');
xlim(ax, [200, 12000]);
ylim(ax, [0.1, 2.2]);
grid(ax, 'on');
xlabel(ax, 'Filter length M (taps)');
ylabel(ax, 'Speed-up, direct / FFT');
title(ax, 'B. Where the FFT overtakes direct');
if ~isempty(firstWinning)
    xline(ax, tapList(firstWinning), ':', 'Color', blue, 'LineWidth', 1.2);
    text(ax, tapList(firstWinning) * 0.93, 0.15, ...
        sprintf('M = %d', tapList(firstWinning)), ...
        'HorizontalAlignment', 'right', 'Color', blue, 'FontSize', 9);
end

save_plot_png(fig, fullfile(outputDir, 'crossover.png'));
close(fig);
fprintf('figure and table written to %s\n\n', outputDir);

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
function [label, handle] = direct_reference()
if exist('conv_direct', 'file') == 2
    label = 'conv_direct';
    handle = @conv_direct;
else
    label = 'built-in conv';
    handle = @conv;
end
end
% -------------------------------------------------------------------------
function y = reference_convolution(x, h)
y = conv(x(:), h(:));
y = y(:);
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
