function metrics = run_fft_timing(outputDir)
%RUN_FFT_TIMING Wall-clock comparison of FFT and direct convolution.
%
%   RUN_FFT_TIMING() times CONV_FFT against the direct time-domain reference
%   on the agreed input and coefficient lengths, then exports a table and a
%   figure for the report body.  RUN_FFT_TIMING(OUTPUTDIR) writes elsewhere.
%
%   The timing matrix is the one fixed in the shared configuration:
%       N = cfg.conv.inputLengths   = 1024, 8192, 48000 samples
%       M = cfg.conv.firLengths     =  257,  513,  1025 taps
%   A final row uses the whole 10 s reference speech file (480000 samples)
%   with the 513-tap baseline, which is the workload the equaliser actually
%   sees, so the report can quote a realistic per-file time.
%
%   Columns follow the agreed measurement practice:
%       DirectMs      direct time-domain convolution, one call
%       FftMs         CONV_FFT, which transforms BOTH the signal and the
%                     filter on every call
%       SignalFftMs   the signal transform alone
%       FilterFftMs   the filter transform alone
%       ReuseMs       FFT convolution with the filter transform precomputed
%                     and reused; a different measurement basis and reported
%                     separately, exactly as the plan requires
%       Speedup       DirectMs / FftMs
%
%   The direct reference is MEMBER 4's CONV_DIRECT when it is on the path;
%   otherwise MATLAB's built-in CONV is used and the substitution is recorded
%   in the output, so the table is never silently mislabelled.
%
%   Everything is warmed up before TIMEIT takes the measurement, on the same
%   machine, in the same session, with double column vectors throughout.
%
%   See also CONV_FFT, CHECK_FFT_CONVOLUTION.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'fft-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);
[directLabel, directHandle] = direct_reference();

inputLengths = cfg.conv.inputLengths(:);
firLengths = cfg.conv.firLengths(:);
numberOfInputs = numel(inputLengths);
numberOfFilters = numel(firLengths);

directMs = zeros(numberOfInputs, numberOfFilters);
fftMs = zeros(numberOfInputs, numberOfFilters);
signalFftMs = zeros(numberOfInputs, numberOfFilters);
filterFftMs = zeros(numberOfInputs, numberOfFilters);
reuseMs = zeros(numberOfInputs, numberOfFilters);
relativeError = zeros(numberOfInputs, numberOfFilters);
fftLengths = zeros(numberOfInputs, numberOfFilters);

fprintf('\n%s\n', repmat('=', 1, 78));
fprintf('FFT vs direct convolution timing\n');
fprintf('MATLAB %s | direct reference: %s\n', version, directLabel);
fprintf('%s\n', repmat('=', 1, 78));
fprintf('%-8s %6s %6s %8s %10s %10s %10s %6s\n', ...
    'case', 'N', 'M', 'K', 'direct/ms', 'fft/ms', 'reuse/ms', 'x');

for i = 1:numberOfInputs
    N = inputLengths(i);
    x = signals.benchmarkInput(1:N);

    for j = 1:numberOfFilters
        M = firLengths(j);
        h = local_fir(cfg, M);
        fftLength = 2^nextpow2(N + M - 1);
        linearLength = N + M - 1;
        filterTransform = fft(h, fftLength);

        yFft = conv_fft(x, h);
        yRef = reference_convolution(x, h);
        relativeError(i, j) = max(abs(yFft - yRef)) / max(1, max(abs(yRef)));
        fftLengths(i, j) = fftLength;

        % Warm up every path before measuring it.
        fft(x, fftLength); fft(h, fftLength);
        reuse_filtered(x, filterTransform, linearLength);
        directHandle(x, h);

        directMs(i, j) = 1e3 * stable_time(@() directHandle(x, h));
        fftMs(i, j) = 1e3 * stable_time(@() conv_fft(x, h));
        signalFftMs(i, j) = 1e3 * stable_time(@() fft(x, fftLength));
        filterFftMs(i, j) = 1e3 * stable_time(@() fft(h, fftLength));
        reuseMs(i, j) = 1e3 * stable_time(@() reuse_filtered(x, ...
            filterTransform, linearLength));

        fprintf('%-8s %6d %6d %8d %10.3f %10.3f %10.3f %6.2f\n', ...
            'matrix', N, M, fftLength, directMs(i, j), fftMs(i, j), ...
            reuseMs(i, j), directMs(i, j) / fftMs(i, j));
    end
end

% ------------------------------------------- the real workload: a 10 s file
xAudio = load_reference_audio(cfg, 'speech');
baselineTaps = cfg.fir.baselineOrder + 1;
hBaseline = local_fir(cfg, baselineTaps);
audioFftLength = 2^nextpow2(numel(xAudio) + baselineTaps - 1);
audioLinearLength = numel(xAudio) + baselineTaps - 1;
audioFilterTransform = fft(hBaseline, audioFftLength);

yAudioFft = conv_fft(xAudio, hBaseline);
yAudioRef = reference_convolution(xAudio, hBaseline);
audioError = max(abs(yAudioFft - yAudioRef)) / max(1, max(abs(yAudioRef)));

% Warm up every path on the real workload too.
fft(xAudio, audioFftLength);
reuse_filtered(xAudio, audioFilterTransform, audioLinearLength);
directHandle(xAudio, hBaseline);

audioDirectMs = 1e3 * stable_time(@() directHandle(xAudio, hBaseline));
audioFftMs = 1e3 * stable_time(@() conv_fft(xAudio, hBaseline));
audioSignalFftMs = 1e3 * stable_time(@() fft(xAudio, audioFftLength));
audioFilterFftMs = 1e3 * stable_time(@() fft(hBaseline, audioFftLength));
audioReuseMs = 1e3 * stable_time(@() reuse_filtered(xAudio, ...
    audioFilterTransform, audioLinearLength));

fprintf('%-8s %6d %6d %8d %10.3f %10.3f %10.3f %6.2f\n', ...
    'audio', numel(xAudio), baselineTaps, audioFftLength, ...
    audioDirectMs, audioFftMs, audioReuseMs, audioDirectMs / audioFftMs);
fprintf('%s\n', repmat('-', 1, 78));
fprintf('largest relative error %.3e (limit %.0e)\n', ...
    max(relativeError(:)), cfg.conv.normalizedErrorLimit);
fprintf(['note: direct cost grows like N*M, FFT cost grows like K*log2(K); ' ...
    'reuse excludes the filter transform.\n\n']);

% ------------------------------------------------------------------- table
caseLabels = [repmat({'matrix'}, numberOfInputs * numberOfFilters, 1); ...
    {'audio'}];
% Rows are filled input-major: all filters for N(1), then all filters for
% N(2), and so on.  KEEP THIS ORDER IN STEP with the reshape calls below.
allN = [kron(inputLengths, ones(numberOfFilters, 1)); numel(xAudio)];
allM = [repmat(firLengths(:), numberOfInputs, 1); baselineTaps];
allK = [reshape(fftLengths.', [], 1); audioFftLength];
allDirect = [reshape(directMs.', [], 1); audioDirectMs];
allFft = [reshape(fftMs.', [], 1); audioFftMs];
allError = [reshape(relativeError.', [], 1); audioError];
allSignalFft = [reshape(signalFftMs.', [], 1); audioSignalFftMs];
allFilterFft = [reshape(filterFftMs.', [], 1); audioFilterFftMs];
allReuse = [reshape(reuseMs.', [], 1); audioReuseMs];

metrics = table(caseLabels, allN, allM, allK, allError, allDirect, allFft, ...
    allSignalFft, allFilterFft, allReuse, allDirect ./ allFft, ...
    'VariableNames', {'Case', 'InputSamples', 'FilterTaps', 'FftLength', ...
    'RelativeError', 'DirectMs', 'FftMs', 'SignalFftMs', 'FilterFftMs', ...
    'ReuseMs', 'Speedup'});
writetable(metrics, fullfile(outputDir, 'timing.csv'));

% ------------------------------------------------------------------ figure
fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 1040 430]);
blue = [0.08 0.31 0.59];
orange = [0.69 0.29 0.13];
firColors = [0.08 0.31 0.59; 0.20 0.55 0.30; 0.69 0.29 0.13];
legendText = cell(1, 2 * numberOfFilters);
handleOrder = zeros(1, 2 * numberOfFilters);

ax = subplot(1, 2, 1);
hold(ax, 'on');
for j = 1:numberOfFilters
    handleOrder(j) = plot(ax, inputLengths, fftMs(:, j), '-o', ...
        'Color', firColors(j, :), 'MarkerFaceColor', firColors(j, :), ...
        'LineWidth', 1.3);
    legendText{j} = sprintf('FFT, M = %d', firLengths(j));
    handleOrder(numberOfFilters + j) = plot(ax, inputLengths, ...
        directMs(:, j), '--s', 'Color', firColors(j, :), ...
        'LineWidth', 1.1);
    legendText{numberOfFilters + j} = sprintf('direct, M = %d', firLengths(j));
end
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Input length N (samples)');
ylabel(ax, 'Time per call (ms)');
title(ax, 'A. Cost versus input length | solid FFT, dashed direct');
legend(ax, handleOrder, legendText, 'Location', 'northwest', 'FontSize', 8);

ax = subplot(1, 2, 2);
hold(ax, 'on');
for j = 1:numberOfFilters
    plot(ax, inputLengths, directMs(:, j) ./ fftMs(:, j), '-o', ...
        'Color', firColors(j, :), 'MarkerFaceColor', firColors(j, :), ...
        'LineWidth', 1.3);
end
set(ax, 'XScale', 'log');
yline(ax, 1, ':', 'equal cost', 'Color', orange, ...
    'LabelHorizontalAlignment', 'left');
grid(ax, 'on');
xlabel(ax, 'Input length N (samples)');
ylabel(ax, 'Speed-up, direct / FFT');
title(ax, 'B. Speed-up | below 1 favours direct convolution');
legend(ax, arrayfun(@(M) sprintf('M = %d', M), firLengths, ...
    'UniformOutput', false), 'Location', 'northwest', 'FontSize', 8);

save_plot_png(fig, fullfile(outputDir, 'timing.png'));
close(fig);

fprintf('table and figure written to %s\n\n', outputDir);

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
%LOCAL_FIR Hamming low-pass with the requested number of taps, always a column.
h = fir1(numberOfTaps - 1, cfg.crossoverHz(1) / (cfg.fsHz / 2), ...
    'low', hamming(numberOfTaps));
h = h(:);
end
% -------------------------------------------------------------------------
function y = reference_convolution(x, h)
%REFERENCE_CONVOLUTION Ground truth, always a column.
%
%   CONV is not orientation-safe: for some input sizes MATLAB's internal
%   branch returns a row even when both inputs are columns, so comparing it
%   with CONV_FFT directly can produce an N-by-N broadcast instead of an
%   element-wise difference.  Forcing both operands to columns, and the
%   result too, removes that trap.
y = conv(x(:), h(:));
y = y(:);
end
% -------------------------------------------------------------------------
function [label, handle] = direct_reference()
%DIRECT_REFERENCE Member 4's conv_direct when available, else built-in conv.
if exist('conv_direct', 'file') == 2
    label = 'member 4 conv_direct';
    handle = @conv_direct;
else
    label = 'built-in conv (member 4 conv_direct not on path)';
    handle = @conv;
end
end
% -------------------------------------------------------------------------
function y = reuse_filtered(x, filterTransform, linearLength)
%REUSE_FILTERED FFT convolution with an already computed filter transform.
%
%   Both operands are forced to columns.  Without that, a row filter
%   transform times a column signal broadcasts into an N-by-N matrix, and the
%   measured time silently becomes the cost of a huge two-dimensional IFFT
%   instead of the cost of the convolution.
y = real(ifft(fft(x(:), numel(filterTransform)) .* filterTransform(:)));
y = y(1:linearLength);
end
% -------------------------------------------------------------------------
function seconds = stable_time(f, repeats)
%STABLE_TIME Shortest of several TIMEIT measurements of the same call.
%
%   A single TIMEIT result moves by tens of percent here, because the long
%   transforms are dominated by cache and allocation behaviour rather than by
%   arithmetic.  The minimum is the standard estimator for this situation: an
%   interfering task can only ever make a measurement longer, never shorter,
%   so the smallest of several runs is the closest estimate of the true cost.
%   Repeats are 5 by default.  Residual session-to-session drift remains, and
%   is stated next to the tables rather than hidden.
if nargin < 2
    repeats = 5;
end
samples = zeros(1, repeats);
for k = 1:repeats
    samples(k) = timeit(f);
end
seconds = min(samples);
end
