function metrics = run_fft_timing(outputDir)
%RUN_FFT_TIMING Wall-clock comparison of FFT convolution against BOTH direct baselines.
%
%   RUN_FFT_TIMING() times CONV_FFT against the two time-domain references
%   that matter to this project, then exports the table and a figure.
%   RUN_FFT_TIMING(OUTPUTDIR) writes elsewhere.
%
%   The two baselines are different questions and must not be mixed:
%
%     member 4 CONV_DIRECT   the project's own implementation, a loop over
%                            the M coefficients with one vector add each.
%                            This is the fair like-for-like comparison: two
%                            student implementations of the same operation.
%     MATLAB CONV            a compiled library kernel.  It can be faster than
%                            both of our implementations, so quoting it as
%                            "direct convolution" would understate the gain
%                            of the frequency-domain method and misrepresent
%                            what the project actually built.
%
%   Both are measured on the same inputs in the same session, so the report
%   can quote either with its label attached.
%
%   The timing matrix is the one fixed in the shared configuration:
%       N = cfg.conv.inputLengths   = 1024, 8192, 48000 samples
%       M = cfg.conv.firLengths     =  257,  513,  1025 taps
%   A final row uses the whole 10 s reference speech file (480000 samples)
%   with the 513-tap baseline, which is the workload the equaliser actually
%   sees.
%
%   Columns follow the agreed measurement practice:
%       ProjectDirectMs   member 4 CONV_DIRECT (empty when not on the path)
%       BuiltinConvMs     MATLAB CONV
%       FftMs             CONV_FFT, transforming BOTH signal and filter
%       SignalFftMs       the signal transform alone
%       FilterFftMs       the filter transform alone
%       ReuseMs           FFT convolution with the filter transform
%                         precomputed; a different measurement basis,
%                         reported separately as the plan requires
%
%   See also CONV_FFT, CHECK_FFT_CONVOLUTION, RUN_FFT_CROSSOVER.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'fft-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);
[projectHandle, builtinHandle] = direct_references();

inputLengths = cfg.conv.inputLengths(:);
firLengths = cfg.conv.firLengths(:);
numberOfInputs = numel(inputLengths);
numberOfFilters = numel(firLengths);

projectMs = nan(numberOfInputs, numberOfFilters);
builtinMs = nan(numberOfInputs, numberOfFilters);
fftMs = nan(numberOfInputs, numberOfFilters);
signalFftMs = nan(numberOfInputs, numberOfFilters);
filterFftMs = nan(numberOfInputs, numberOfFilters);
reuseMs = nan(numberOfInputs, numberOfFilters);
relativeError = nan(numberOfInputs, numberOfFilters);
fftLengths = nan(numberOfInputs, numberOfFilters);

hasProject = ~isempty(projectHandle);

fprintf('\n%s\n', repmat('=', 1, 84));
fprintf('FFT vs direct convolution timing\n');
fprintf('MATLAB %s\n', version);
if hasProject
    fprintf('direct baselines: member 4 conv_direct  /  MATLAB conv\n');
else
    fprintf('direct baseline : MATLAB conv (member 4 conv_direct not on path)\n');
end
fprintf('%s\n', repmat('=', 1, 84));
fprintf('%-7s %6s %5s %7s %11s %9s %8s %8s %6s\n', ...
    'case', 'N', 'M', 'K', 'conv_direct', 'conv', 'fft', 'reuse', 'x proj');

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
        builtinHandle(x, h);
        if hasProject
            projectHandle(x, h);
        end

        builtinMs(i, j) = 1e3 * stable_time(@() builtinHandle(x, h));
        if hasProject
            % A hand-written loop is slow, so fewer repeats keep the run short;
            % its spread is small compared with the transform timings.
            projectMs(i, j) = 1e3 * stable_time(@() projectHandle(x, h), 3);
        end
        fftMs(i, j) = 1e3 * stable_time(@() conv_fft(x, h));
        signalFftMs(i, j) = 1e3 * stable_time(@() fft(x, fftLength));
        filterFftMs(i, j) = 1e3 * stable_time(@() fft(h, fftLength));
        reuseMs(i, j) = 1e3 * stable_time(@() reuse_filtered(x, ...
            filterTransform, linearLength));

        fprintf('%-7s %6d %5d %7d %11.3f %9.3f %8.3f %8.3f %6.1f\n', ...
            'matrix', N, M, fftLength, projectMs(i, j), builtinMs(i, j), ...
            fftMs(i, j), reuseMs(i, j), projectMs(i, j) / fftMs(i, j));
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
builtinHandle(xAudio, hBaseline);
if hasProject
    projectHandle(xAudio, hBaseline);
end

audioBuiltinMs = 1e3 * stable_time(@() builtinHandle(xAudio, hBaseline));
audioProjectMs = nan;
if hasProject
    audioProjectMs = 1e3 * stable_time(@() projectHandle(xAudio, ...
        hBaseline), 3);
end
audioFftMs = 1e3 * stable_time(@() conv_fft(xAudio, hBaseline));
audioSignalFftMs = 1e3 * stable_time(@() fft(xAudio, audioFftLength));
audioFilterFftMs = 1e3 * stable_time(@() fft(hBaseline, audioFftLength));
audioReuseMs = 1e3 * stable_time(@() reuse_filtered(xAudio, ...
    audioFilterTransform, audioLinearLength));

fprintf('%-7s %6d %5d %7d %11.3f %9.3f %8.3f %8.3f %6.1f\n', ...
    'audio', numel(xAudio), baselineTaps, audioFftLength, audioProjectMs, ...
    audioBuiltinMs, audioFftMs, audioReuseMs, audioProjectMs / audioFftMs);
fprintf('%s\n', repmat('-', 1, 84));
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
allProject = [reshape(projectMs.', [], 1); audioProjectMs];
allBuiltin = [reshape(builtinMs.', [], 1); audioBuiltinMs];
allFft = [reshape(fftMs.', [], 1); audioFftMs];
allError = [reshape(relativeError.', [], 1); audioError];
allSignalFft = [reshape(signalFftMs.', [], 1); audioSignalFftMs];
allFilterFft = [reshape(filterFftMs.', [], 1); audioFilterFftMs];
allReuse = [reshape(reuseMs.', [], 1); audioReuseMs];

metrics = table(caseLabels, allN, allM, allK, allError, allProject, ...
    allBuiltin, allFft, allSignalFft, allFilterFft, allReuse, ...
    allProject ./ allFft, allBuiltin ./ allFft, ...
    'VariableNames', {'Case', 'InputSamples', 'FilterTaps', 'FftLength', ...
    'RelativeError', 'ProjectDirectMs', 'BuiltinConvMs', 'FftMs', ...
    'SignalFftMs', 'FilterFftMs', 'ReuseMs', 'SpeedupVsProject', ...
    'SpeedupVsBuiltin'});
writetable(metrics, fullfile(outputDir, 'timing.csv'));

% ------------------------------------------------------------------ figure
% The figure shows the baseline filter only, so the three baselines stay
% readable; the full matrix lives in the CSV.
baselineIndex = find(firLengths == baselineTaps, 1);
if isempty(baselineIndex)
    baselineIndex = 1;
end

fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 1040 430]);
blue = [0.08 0.31 0.59];
orange = [0.69 0.29 0.13];
green = [0.20 0.55 0.30];

ax = subplot(1, 2, 1);
hold(ax, 'on');
handleFft = plot(ax, inputLengths, fftMs(:, baselineIndex), '-o', ...
    'Color', blue, 'MarkerFaceColor', blue, 'LineWidth', 1.4);
handleOrder = handleFft;
legendText = {'FFT convolution'};
if hasProject
    handleProject = plot(ax, inputLengths, projectMs(:, baselineIndex), ...
        '--s', 'Color', orange, 'MarkerFaceColor', orange, 'LineWidth', 1.2);
    handleOrder(end + 1) = handleProject;
    legendText{end + 1} = 'member 4 conv_direct';
end
handleBuiltin = plot(ax, inputLengths, builtinMs(:, baselineIndex), ...
    ':d', 'Color', green, 'LineWidth', 1.2);
handleOrder(end + 1) = handleBuiltin;
legendText{end + 1} = 'MATLAB conv';
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Input length N (samples)');
ylabel(ax, 'Time per call (ms)');
title(ax, sprintf('A. Cost | M = %d taps', firLengths(baselineIndex)));
legend(ax, handleOrder, legendText, 'Location', 'northwest', 'FontSize', 8);

ax = subplot(1, 2, 2);
hold(ax, 'on');
if hasProject
    plot(ax, inputLengths, projectMs(:, baselineIndex) ./ ...
        fftMs(:, baselineIndex), '-s', 'Color', orange, ...
        'MarkerFaceColor', orange, 'LineWidth', 1.4);
end
plot(ax, inputLengths, builtinMs(:, baselineIndex) ./ ...
    fftMs(:, baselineIndex), ':d', 'Color', green, 'LineWidth', 1.4);
yline(ax, 1, ':', 'equal cost', 'Color', [0.4 0.4 0.4], ...
    'LabelHorizontalAlignment', 'left');
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Input length N (samples)');
ylabel(ax, 'Speed-up, direct / FFT');
title(ax, 'B. Speed-up | above 1 favours the FFT');
if hasProject
    legend(ax, {'vs member 4 conv_direct', 'vs MATLAB conv'}, ...
        'Location', 'northeast', 'FontSize', 8);
else
    legend(ax, {'vs MATLAB conv'}, 'Location', 'northeast', 'FontSize', 8);
end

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
function [projectHandle, builtinHandle] = direct_references()
%DIRECT_REFERENCES The project's own convolution and the MATLAB baseline.
builtinHandle = @conv;
if exist('conv_direct', 'file') == 2
    projectHandle = @conv_direct;
else
    projectHandle = [];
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
