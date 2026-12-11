function metrics = run_conv_timing(outputDir)
%RUN_CONV_TIMING Time CONV_DIRECT over the agreed 3x3 parameter grid.
%
%   RUN_CONV_TIMING() measures the cost of the hand-written direct
%   convolution on the parameter grid fixed in the shared configuration:
%       N = cfg.conv.inputLengths = 1024, 8192, 48000 samples
%       M = cfg.conv.firLengths   =   257,   513,   1025 taps
%   (orders 256, 512, 1024 -> 257/513/1025 taps).  All 9 combinations are
%   covered, each with double column vectors.
%
%   Measurement practice (member 4, task 3):
%       * the input is the fixed rng(301) benchmark stream, the filter the
%         same Hamming 250 Hz low-pass member 2 uses at each tap count;
%       * before every timed call a warm-up call is issued so that MATLAB's
%         JIT has compiled the loop and the buffers are faulted in;
%       * the cost itself is measured with TIMEIT (itself the recommended
%         estimator), and repeated 5 times, taking the minimum -- one
%         TIMEIT run can vary with machine load. The minimum describes the
%         fastest of those five measurements on this machine.
%
%   For every grid point the script also records
%       relativeError   max(abs(y-yRef))/max(1,max(abs(yRef))) vs built-in conv
%       ops             N*M multiplications, the theoretical operation count
%       ns/op          elapsed nanoseconds divided by N*M.
%
%   Outputs: timing.csv, timing.png and a plain-text summary are written to
%   OUTPUTDIR (default docs/results/time-convolution).  RUN_CONV_TIMING()
%   also returns the table.
%
%   See also CONV_DIRECT, CHECK_TIME_CONVOLUTION, PROJECT_CONFIG.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'time-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);

inputLengths = cfg.conv.inputLengths(:);
firLengths = cfg.conv.firLengths(:);
numberOfInputs = numel(inputLengths);
numberOfFilters = numel(firLengths);

directMs = zeros(numberOfInputs, numberOfFilters);
relativeError = zeros(numberOfInputs, numberOfFilters);

fprintf('\n%s\n', repmat('=', 1, 80));
fprintf('Direct time-domain convolution timing\n');
fprintf('MATLAB %s | rng(%d) benchmark input | timeit, warmed up\n', ...
    version, cfg.conv.randomSeed);
fprintf('%s\n', repmat('=', 1, 80));
fprintf('%-8s %6s %6s %9s %12s %12s %10s\n', ...
    'case', 'N', 'M', 'ops=N*M', 'rel. error', 'time/ms', 'ns/op');

for i = 1:numberOfInputs
    N = inputLengths(i);
    x = signals.benchmarkInput(1:N);

    for j = 1:numberOfFilters
        M = firLengths(j);
        h = local_fir(cfg, M);

        y = conv_direct(x, h);
        yRef = reference_convolution(x, h);
        relativeError(i, j) = max(abs(y - yRef)) / max(1, max(abs(yRef)));

        ops = N * M;

        % Warm-up call: compile the loop with the actual data sizes.
        conv_direct(x, h);

        directMs(i, j) = 1e3 * stable_time(@() conv_direct(x, h));

        fprintf('%-8s %6d %6d %9d %12.3e %12.3f %10.2f\n', ...
            'matrix', N, M, ops, relativeError(i, j), directMs(i, j), ...
            1e6 * directMs(i, j) / ops);
    end
end

% ------------------------------------------------------------- regression
fprintf('%s\n', repmat('-', 1, 80));
worstError = max(relativeError(:));
fprintf('largest relative error %.3e (limit %.0e)\n', ...
    worstError, cfg.conv.normalizedErrorLimit);
assert(worstError <= cfg.conv.normalizedErrorLimit, ...
    'The direct convolution timing grid exceeded the shared error tolerance.');

% ---------------------------------------------- scaling-law check (task 3)
% On log-log axes a true O(N*M) cost should lie on straight lines of slope 1
% in N.  Fit each filter row in N, print the slope, and compare with the
% theoretical factor when N quadruples from one row to the next.
fprintf('\nScaling in N (same M, log-log slope):\n');
for j = 1:numberOfFilters
    p = polyfit(log10(inputLengths), log10(directMs(:, j)), 1);
    fprintf('  M = %5d: slope d(log t)/d(log N) = %.2f  (theory 1.00 for O(N*M))\n', ...
        firLengths(j), p(1));
end
fprintf('  N: %d -> %d (x8) -> %d (x5.86)\n', inputLengths(1), ...
    inputLengths(2), inputLengths(3));
fprintf('  measured time ratios row 1->2: ');
fprintf('%.1f / ', directMs(2, :) ./ directMs(1, :));
fprintf('(theory 8.0)\n');
fprintf('  measured time ratios row 2->3: ');
fprintf('%.1f / ', directMs(3, :) ./ directMs(2, :));
fprintf('(theory %.1f)\n', inputLengths(3) / inputLengths(2));

% ------------------------------------------------------------------- table
caseLabels = repmat({'matrix'}, numberOfInputs * numberOfFilters, 1);
allN = kron(inputLengths, ones(numberOfFilters, 1));
allM = repmat(firLengths(:), numberOfInputs, 1);
allOps = allN .* allM;
allTimeMs = reshape(directMs.', [], 1);
allError = reshape(relativeError.', [], 1);

metrics = table(caseLabels, allN, allM, allOps, allError, allTimeMs, ...
    'VariableNames', {'Case', 'InputSamplesN', 'FilterTapsM', 'Ops', ...
    'RelativeError', 'TimeMs'});
writetable(metrics, fullfile(outputDir, 'timing.csv'));

% ------------------------------------------------------------------ figure
fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 980 400]);
firColors = [0.08 0.31 0.59; 0.20 0.55 0.30; 0.69 0.29 0.13];

ax = subplot(1, 2, 1);
hold(ax, 'on');
for j = 1:numberOfFilters
    plot(ax, inputLengths, directMs(:, j), '-o', ...
        'Color', firColors(j, :), 'MarkerFaceColor', firColors(j, :), ...
        'LineWidth', 1.3);
end
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Input length N (samples)');
ylabel(ax, 'Time per call (ms)');
title(ax, 'A. Cost versus N, one line per filter length M');
legend(ax, arrayfun(@(M) sprintf('M = %d', M), firLengths, ...
    'UniformOutput', false), 'Location', 'northwest', 'FontSize', 8);

ax = subplot(1, 2, 2);
bar(ax, allOps, allTimeMs, 1, 'FaceColor', [0.08 0.31 0.59], ...
    'EdgeColor', [0.05 0.20 0.40]);
set(ax, 'XScale', 'log', 'YScale', 'log');
grid(ax, 'on');
xlabel(ax, 'Operation count N*M');
ylabel(ax, 'Time per call (ms)');
title(ax, 'B. Time vs operation count: linear through origin');
xticks(ax, allOps);
xtickangle(ax, 45);

exportgraphics(fig, fullfile(outputDir, 'timing.png'), 'Resolution', 150);
close(fig);

fprintf('\ntable and figure written to %s\n\n', outputDir);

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
%REFERENCE_CONVOLUTION Ground truth, always a column (see check_time_convolution).
y = conv(x(:), h(:));
y = y(:);
end
% -------------------------------------------------------------------------
function seconds = stable_time(f, repeats)
%STABLE_TIME Minimum of several TIMEIT measurements of the same call.
if nargin < 2
    repeats = 5;
end
samples = zeros(1, repeats);
for k = 1:repeats
    samples(k) = timeit(f);
end
seconds = min(samples);
end
