function results = check_time_convolution(verbose, outputDir)
%CHECK_TIME_CONVOLUTION Acceptance checks for CONV_DIRECT.
%
%   results = CHECK_TIME_CONVOLUTION() runs the agreed cases and raises an
%   error if any of them fails.  results is a struct array with one entry per
%   case: name, N, M, expectedLength, relativeError, passed.
%
%   Ground truth is the built-in CONV, compared point by point with the shared
%   metric
%       err = max(abs(y - yRef)) / max(1, max(abs(yRef)))
%   and every case must satisfy err <= cfg.conv.normalizedErrorLimit (1e-10),
%   the double-precision limit fixed by the group acceptance table.
%
%   Cases (member 4, tasks 1-2 of the execution plan):
%     1. hand-worked short pair        [1;2;3] * [1;-1] -> [1;1;1;-3]
%                                      (also verified sample by sample against
%                                      the expected values, not only against conv)
%     2. unit impulse input           delta_n convolved with h reproduces h
%     3. fixed random input           rng(301) stream, N = 1024/8192/48000
%     4. member 2's baseline FIR      513-tap low branch design_fir_bank,
%                                      full 48000-sample benchmark input;
%                                      included in the impulse test and the
%                                      optional member 5 cross-check export.
%
%   If MEMBER 2's DESIGN_FIR_BANK is on the path its baseline low branch is
%   used as h; otherwise an identical local FIR1 design is used and the
%   substitution is reported.
%
%   Example
%       cfg = setup_project();      % or add src to the path yourself
%       results = check_time_convolution();
%
%   Pass a second argument to verify and write the member 5 MAT fixture in
%   that output directory. A normal check leaves the committed evidence intact.
%
%   See also CONV_DIRECT, RUN_CONV_TIMING.

if nargin < 1 || isempty(verbose)
    verbose = true;
end

cfg = local_config();
signals = reference_signals(cfg);
tolerance = cfg.conv.normalizedErrorLimit;

[hFir, firSource] = baseline_fir(cfg);

randomInput = signals.benchmarkInput;
shortRandom = randomInput(1:cfg.conv.inputLengths(1));
mediumRandom = randomInput(1:cfg.conv.inputLengths(2));
fullRandom = randomInput(1:max(cfg.conv.inputLengths));
impulseInput = signals.impulse(1:cfg.conv.inputLengths(1));

% --------------------------------------------------------------- test cases
names = { ...
    'hand-worked [1;2;3]*[1;-1]'; ...
    'unit impulse * 513-tap FIR'; ...
    'fixed random, N=1024, M=257'; ...
    'fixed random, N=8192, M=513'; ...
    'fixed random, N=48000, M=1025'};
inputs = {signals.conv.x, impulseInput, shortRandom, mediumRandom, fullRandom};
filters = {signals.conv.h, hFir, ...
    local_fir(cfg, cfg.conv.firLengths(1)), ...
    local_fir(cfg, cfg.conv.firLengths(2)), ...
    local_fir(cfg, cfg.conv.firLengths(3))};

numberOfCases = numel(names);
results = struct('name', {}, 'N', {}, 'M', {}, 'expectedLength', {}, ...
    'relativeError', {}, 'passed', {});

if verbose
    fprintf('\n%s\n', repmat('=', 1, 80));
    fprintf('Direct time-domain convolution checks   |   tolerance %.0e\n', tolerance);
    fprintf('h source: %s\n', firSource);
    fprintf('%s\n', repmat('=', 1, 80));
    fprintf('%-34s %7s %6s %9s %12s %6s\n', ...
        'case', 'N', 'M', 'N+M-1', 'rel. error', 'pass');
    fprintf('%s\n', repmat('-', 1, 80));
end

allPassed = true;

for k = 1:numberOfCases
    x = inputs{k};
    h = filters{k};

    y = conv_direct(x, h);
    yRef = reference_convolution(x, h);

    N = numel(x);
    M = numel(h);
    linearLength = N + M - 1;

    assert(iscolumn(y), 'conv_direct must return a column vector.');
    assert(numel(y) == linearLength, ...
        'conv_direct returned %d samples, expected N+M-1 = %d.', ...
        numel(y), linearLength);

    relativeError = max(abs(y - yRef)) / max(1, max(abs(yRef)));
    passed = relativeError <= tolerance;
    allPassed = allPassed && passed;

    if verbose
        fprintf('%-34s %7d %6d %9d %12.3e %6s\n', names{k}, N, M, ...
            linearLength, relativeError, pass_text(passed));
    end

    results(k).name = names{k};
    results(k).N = N;
    results(k).M = M;
    results(k).expectedLength = linearLength;
    results(k).relativeError = relativeError;
    results(k).passed = passed;
end

% ------------------------------------------ exact values of the hand case
% Not only compared with CONV: each sample is checked against the values the
% team derived by hand (n=0..3 of y = [1;1;1;-3]).
yShort = conv_direct(signals.conv.x, signals.conv.h);
errorShort = max(abs(yShort - signals.conv.expectedLinear));
assert(errorShort <= tolerance, ...
    'conv_direct([1;2;3],[1;-1]) must be [1;1;1;-3].');

% Enforce the agreed non-empty column-vector interface in both positions.
invalidCalls = { ...
    @() conv_direct([], [1; -1]), ...
    @() conv_direct([1, 2, 3], [1; -1]), ...
    @() conv_direct([1; 2; 3], []), ...
    @() conv_direct([1; 2; 3], [1, -1])};
for k = 1:numel(invalidCalls)
    rejected = false;
    try
        invalidCalls{k}();
    catch
        rejected = true;
    end
    assert(rejected, ...
        'conv_direct must reject empty inputs and row vectors.');
end

if verbose
    fprintf('\nhand-worked result      : %s\n', format_vector(yShort));
    fprintf(['hand derivation:  y(0)=1*1=1\n' ...
        '                   y(1)=1*(-1)+2*1=1\n' ...
        '                   y(2)=2*(-1)+3*1=1\n' ...
        '                   y(3)=3*(-1)=-3\n']);
end

% Check the full input with the agreed baseline before exporting any fixture.
yFull = conv_direct(fullRandom, hFir);
yRef = reference_convolution(fullRandom, hFir);
crossError = max(abs(yFull - yRef)) / max(1, max(abs(yRef)));
assert(crossError <= tolerance, ...
    'The baseline FIR cross-check exceeded the %.0e tolerance.', tolerance);

% ------------------------------------------------------------------ summary
if verbose
    fprintf('%s\n', repmat('-', 1, 80));
    if allPassed
        fprintf('ALL CHECKS PASSED (%d/%d, tolerance %.0e)\n', ...
            numberOfCases, numberOfCases, tolerance);
    else
        fprintf('FAILURES PRESENT -- see the table above\n');
    end
    fprintf('%s\n\n', repmat('=', 1, 80));
end

if ~allPassed
    error('check_time_convolution:failed', ...
        'At least one conv_direct case exceeded the %.0e tolerance.', tolerance);
end

if nargin >= 2 && ~isempty(outputDir)
    run_cross_check_data(outputDir, cfg, hFir, fullRandom, yFull, crossError, firSource, verbose);
end
end

% -------------------------------------------------------------------------
function cfg = local_config()
%LOCAL_CONFIG Return the shared settings, adding the modules to the path if
%the caller has not done so yet, so the check also runs from a bare prompt.
if exist('project_config', 'file') ~= 2
    moduleDir = fileparts(mfilename('fullpath'));
    addpath(genpath(fullfile(moduleDir, '..', '..', 'src')));
end
cfg = project_config();
end
% -------------------------------------------------------------------------
function [h, source] = baseline_fir(cfg)
%BASELINE_FIR Member 2's baseline low branch when available, else identical.
if exist('design_fir_bank', 'file') == 2
    bank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
    h = bank.low(:);
    source = sprintf('design_fir_bank (member 2), low branch, order %d, %s', cfg.fir.baselineOrder, cfg.fir.baselineWindow);
else
    h = fir1(cfg.fir.baselineOrder, cfg.crossoverHz(1) / (cfg.fsHz / 2), ...
        'low', hamming(cfg.fir.baselineOrder + 1));
    h = h(:);
    source = 'local fir1 fallback, member 2 design_fir_bank not on path';
end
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
%   with CONV_DIRECT directly can produce an N-by-N broadcast instead of an
%   element-wise difference.  Forcing both operands to columns, and the
%   result too, removes that trap.
y = conv(x(:), h(:));
y = y(:);
end
% -------------------------------------------------------------------------
function run_cross_check_data(outDir, cfg, hFir, xFull, yFull, crossError, firSource, verbose)
%RUN_CROSS_CHECK_DATA Export one shared (input, filter, output) triple for
%member 5.  The .mat file is the hand-off artefact named in the plan:
%member 4 sends member 5 the same input and coefficients for
%cross-validation.
if ~isfolder(outDir)
    mkdir(outDir);
end

% Save one shared (input, filter, output) triple for member 5.
x = xFull(:);
h = hFir(:);
y = yFull(:);
seed = cfg.conv.randomSeed;
meta = struct('note', ...
    'Shared by member 4 (time-convolution) to member 5 (fft-convolution). ' ...
    , 'N', numel(x), 'M', numel(h), 'expectedLength', numel(y), ...
    'randomSeed', seed, 'filterDesign', firSource, ...
    'relErrorVsBuiltInConv', crossError);

matFile = fullfile(outDir, 'cross_check_data_member5.mat');
save(matFile, 'x', 'h', 'y', 'seed', 'meta');

if verbose
    fprintf('cross-check data for member 5 (N=%d, M=%d):\n', meta.N, meta.M);
    fprintf('  %s\n', matFile);
    fprintf('  rel. error vs built-in conv %.3e\n\n', crossError);
end
end
% -------------------------------------------------------------------------
function text = pass_text(passed)
if passed
    text = 'yes';
else
    text = 'NO';
end
end
% -------------------------------------------------------------------------
function text = format_vector(v)
%FORMAT_VECTOR Print a short column vector as [a; b; c].
parts = arrayfun(@(value) sprintf('%g', value), v(:).', 'UniformOutput', false);
text = ['[' strjoin(parts, '; ') ']'];
end
