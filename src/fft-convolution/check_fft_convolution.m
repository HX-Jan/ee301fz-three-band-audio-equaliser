function results = check_fft_convolution(verbose)
%CHECK_FFT_CONVOLUTION Acceptance checks for CONV_FFT and CONV_FFT_NFFT.
%
%   results = CHECK_FFT_CONVOLUTION() runs the agreed cases and raises an
%   error if any of them fails.  results is a struct array with one entry per
%   case: name, N, M, fftLength, relativeError, passed.
%
%   Every case is compared with CONV, the ground truth, using the shared
%   metric
%       err = max(abs(y - yRef)) / max(1, max(abs(yRef)))
%   and must satisfy err <= cfg.conv.normalizedErrorLimit (1e-10).
%
%   Cases
%     1. hand-worked short pair        [1;2;3] * [1;-1] -> [1;1;1;-3]
%     2. unit impulse                  convolution with a delay reproduces h
%     3. fixed random input            rng(301) stream, one column per case
%     4. baseline FIR, short input     257-tap and 513-tap coefficients
%     5. baseline FIR, full 10 s audio 48000 samples, 1025 taps
%     6. circular aliasing             K = 3 -> [-2;1;1], K = 4 -> linear
%
%   If MEMBER 4's CONV_DIRECT is on the MATLAB path it is exercised on the
%   same inputs, so the direct and the frequency-domain implementations are
%   shown to agree point by point.  If MEMBER 2's DESIGN_FIR_BANK is present
%   its baseline low branch is used as h; otherwise an identical local FIR1
%   design is used and the substitution is reported.
%
%   Example
%       cfg = setup_project();      % or add src to the path yourself
%       results = check_fft_convolution();
%
%   See also CONV_FFT, CONV_FFT_NFFT, RUN_ALIAS_DEMO, RUN_FFT_TIMING.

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
    'unit impulse with 513-tap FIR'; ...
    'fixed random, N=1024, M=257'; ...
    'fixed random, N=8192, M=513'; ...
    'fixed random, N=48000, M=1025'};
inputs = {signals.conv.x, impulseInput, shortRandom, mediumRandom, fullRandom};
filters = {signals.conv.h, hFir, ...
    local_fir(cfg, cfg.conv.firLengths(1)), ...
    local_fir(cfg, cfg.conv.firLengths(2)), ...
    local_fir(cfg, cfg.conv.firLengths(3))};

numberOfCases = numel(names);
results = struct('name', {}, 'N', {}, 'M', {}, 'fftLength', {}, ...
    'relativeError', {}, 'passed', {});

if verbose
    fprintf('\n%s\n', repmat('=', 1, 80));
    fprintf('FFT convolution checks   |   tolerance %.0e\n', tolerance);
    fprintf('h source: %s\n', firSource);
    fprintf('%s\n', repmat('=', 1, 80));
    fprintf('%-34s %7s %6s %9s %12s %6s\n', ...
        'case', 'N', 'M', 'K', 'rel. error', 'pass');
    fprintf('%s\n', repmat('-', 1, 80));
end

allPassed = true;

for k = 1:numberOfCases
    x = inputs{k};
    h = filters{k};

    y = conv_fft(x, h);
    yRef = reference_convolution(x, h);

    N = numel(x);
    M = numel(h);
    linearLength = N + M - 1;
    fftLength = 2^nextpow2(linearLength);

    assert(iscolumn(y), 'conv_fft must return a column vector.');
    assert(numel(y) == linearLength, ...
        'conv_fft returned %d samples, expected N+M-1 = %d.', ...
        numel(y), linearLength);

    relativeError = max(abs(y - yRef)) / max(1, max(abs(yRef)));
    passed = relativeError <= tolerance;
    allPassed = allPassed && passed;

    if verbose
        fprintf('%-34s %7d %6d %9d %12.3e %6s\n', names{k}, N, M, ...
            fftLength, relativeError, pass_text(passed));
    end

    results(k).name = names{k};
    results(k).N = N;
    results(k).M = M;
    results(k).fftLength = fftLength;
    results(k).relativeError = relativeError;
    results(k).passed = passed;
end

% ------------------------------------------- exact values of the short pair
yShort = conv_fft(signals.conv.x, signals.conv.h);
errorShort = max(abs(yShort - signals.conv.expectedLinear));
assert(errorShort <= tolerance, ...
    'conv_fft([1;2;3],[1;-1]) must be [1;1;1;-3].');

if verbose
    fprintf('\nhand-worked result      : %s\n', format_vector(yShort));
end

% -------------------------- circular aliasing: the zero-padding lesson
fftShort = numel(signals.conv.expectedLinear);   % 4 = N+M-1 for the fixture
yCircular = conv_fft_nfft(signals.conv.x, signals.conv.h, fftShort - 1);
yLinear = conv_fft_nfft(signals.conv.x, signals.conv.h, fftShort);

assert(max(abs(yCircular - signals.conv.expectedCircular3)) <= tolerance, ...
    'A 3-point FFT must produce the circular result [-2;1;1].');
assert(max(abs(yLinear - signals.conv.expectedLinear)) <= tolerance, ...
    'A 4-point FFT must produce the linear result [1;1;1;-3].');
assert(numel(yCircular) == fftShort - 1, ...
    'An aliased call must return K samples, not N+M-1.');

if verbose
    fprintf('3-point FFT (K < N+M-1) : %s   <- tail folded onto the head\n', ...
        format_vector(yCircular));
    fprintf('4-point FFT (K = N+M-1) : %s   <- linear convolution\n', ...
        format_vector(yLinear));
end

% ------------------------------- optional cross-check with member 4's code
if exist('conv_direct', 'file') == 2
    x = mediumRandom;
    h = local_fir(cfg, cfg.conv.firLengths(2));
    yFreq = conv_fft(x, h);
    yTime = conv_direct(x, h);
    crossError = max(abs(yFreq - yTime)) / max(1, max(abs(yTime)));
    if verbose
        fprintf('\ncross-check vs member 4 conv_direct: rel. error %.3e\n', ...
            crossError);
    end
    assert(crossError <= tolerance, ...
        'conv_fft and conv_direct disagree by %.3e.', crossError);
elseif verbose
    fprintf(['\n[note] conv_direct is not on the path yet, so the direct vs\n' ...
        '       frequency-domain point-by-point check was skipped.\n']);
end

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
    error('check_fft_convolution:failed', ...
        'At least one conv_fft case exceeded the %.0e tolerance.', tolerance);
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
%BASELINE_FIR Baseline 513-tap low branch, from member 2 when available.
if exist('design_fir_bank', 'file') == 2
    bank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
    h = bank.low(:);
    source = 'design_fir_bank (member 2), low branch';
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
%   with CONV_FFT directly can produce an N-by-N broadcast instead of an
%   element-wise difference.  Forcing both operands to columns, and the
%   result too, removes that trap.
y = conv(x(:), h(:));
y = y(:);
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
