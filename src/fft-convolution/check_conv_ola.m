function results = check_conv_ola(verbose)
%CHECK_CONV_OLA Verify overlap-add convolution against member 4's reference.
%
%   results = CHECK_CONV_OLA() checks CONV_OLA, OLA_INIT and OLA_FRAME on
%   frame-aligned, non-frame-multiple, tiny and irregular inputs, and raises
%   an error if any case fails.
%
%   The reference is member 4's CONV_DIRECT when it is on the path, otherwise
%   the built-in CONV.  Two things are checked per case:
%     * the output has the complete length N+M-1, including the final M-1
%       tail samples that OLA must append after the last frame;
%     * the relative error norm(y - ref) / norm(ref) and the maximum
%       absolute tail error are both <= cfg.conv.normalizedErrorLimit
%       (the R3 acceptance text quotes 1e-12 for OLA).
%
%   Cases cover the frame boundary (N a multiple of the block), one sample
%   less and more, N shorter than the filter, block smaller than M, M = 1
%   with no tail, and an irregular stream that alternates frame lengths in
%   the middle of a file (the same idea as member 7's irregularFrames).
%
%   See also CONV_OLA, OLA_INIT, OLA_FRAME, CHECK_FFT_CONVOLUTION.

if nargin < 1 || isempty(verbose)
    verbose = true;
end

cfg = local_config();
% The R3 acceptance text quotes 1e-12 for OLA, which is stricter than the
% shared 1e-10 convolution limit, so the tighter of the two is used here.
tolerance = min(cfg.conv.normalizedErrorLimit, 1e-12);

if exist('conv_direct', 'file') == 2
    reference = @conv_direct;
    referenceName = 'member 4 conv_direct';
else
    reference = @(x, h) conv(x(:), h(:));
    referenceName = 'built-in conv';
end

% named cases: each is {name, N, M, block}
cases = { ...
    'hand-worked short pair',            3,    2,   4; ...
    'N = 1',                             1,   13, 17; ...
    'aligned N = 2 blocks',             96,   13, 48; ...
    'one sample short of a frame',      95,   13, 48; ...
    'one sample past a frame',          97,   13, 48; ...
    'N much shorter than M',            10,  257, 64; ...
    'M = 1 has no tail',               301,    1, 32; ...
    'default block 2048, non-multiple', 303,  513, 2048; ...
    'block smaller than filter',        303,  257, 16; ...
    'large non-multiple N = 48000+17', 48017, 513, 2048};

numberOfCases = size(cases, 1);
results = struct('name', {}, 'N', {}, 'M', {}, 'block', {}, ...
    'fullLengthError', {}, 'relativeError', {}, 'tailMaxAbs', {}, 'passed', {});

savedRng = rng;
restoreRng = onCleanup(@()rng(savedRng));
rng(301);
allPassed = true;

if verbose
    fprintf('\n%s\n', repmat('=', 1, 84));
    fprintf('Overlap-add checks | reference: %s | tolerance %.0e\n', ...
        referenceName, tolerance);
    fprintf('%s\n', repmat('=', 1, 84));
    fprintf('%-34s %6s %5s %6s %9s %12s %11s %5s\n', ...
        'case', 'N', 'M', 'block', 'len err', 'rel. error', 'tail max', 'pass');
    fprintf('%s\n', repmat('-', 1, 84));
end

for k = 1:numberOfCases
    name = cases{k, 1};
    N = cases{k, 2};
    M = cases{k, 3};
    block = cases{k, 4};

    x = randn(N, 1);
    h = randn(M, 1);
    if k == 1
        x = [1; 2; 3];
        h = [1; -1];
    end

    ref = reference(x, h);
    ref = ref(:);
    y = conv_ola(x, h, block);

    lengthError = numel(y) - numel(ref);
    relativeError = norm(y - ref) / norm(ref);
    if M > 1
        tailMaxAbs = max(abs(y(N+1:end) - ref(N+1:end)));
    else
        tailMaxAbs = 0;   % M = 1: there is no tail to compare
    end
    passed = lengthError == 0 && relativeError <= tolerance && ...
        tailMaxAbs <= tolerance;
    allPassed = allPassed && passed;

    if verbose
        fprintf('%-34s %6d %5d %6d %9d %12.3e %11.3e %5s\n', name, N, M, ...
            block, lengthError, relativeError, tailMaxAbs, pass_text(passed));
    end

    results(k).name = name;
    results(k).N = N;
    results(k).M = M;
    results(k).block = block;
    results(k).fullLengthError = lengthError;
    results(k).relativeError = relativeError;
    results(k).tailMaxAbs = tailMaxAbs;
    results(k).passed = passed;
end

% --------------------------------------------- irregular streaming frames
x = randn(5000, 1);
h = randn(257, 1);
ref = reference(x, h);
ref = ref(:);
lengths = [1 17 2048 127 511 43];
state = ola_init(h, max(lengths));
y = zeros(numel(x) + numel(h) - 1, 1);
first = 1;
i = 1;
while first <= numel(x)
    idx = first:min(first + lengths(i) - 1, numel(x));
    [blockOutput, state] = ola_frame(x(idx), state);
    assert(numel(blockOutput) == numel(idx), 'Unexpected OLA block length.');
    y(idx) = blockOutput;
    first = idx(end) + 1;
    i = mod(i, numel(lengths)) + 1;
end
assert(numel(state.tail) == numel(h)-1, 'Unexpected OLA tail length.');
y(first:end) = state.tail;
streamError = norm(y - ref) / norm(ref);
streamTail = max(abs(y(first:end) - ref(first:end)));
streamPassed = numel(y) == numel(ref) && streamError <= tolerance && streamTail <= tolerance;
results(end+1) = struct('name','irregular frames','N',numel(x),'M',numel(h), ...
    'block',max(lengths),'fullLengthError',numel(y)-numel(ref), ...
    'relativeError',streamError,'tailMaxAbs',streamTail,'passed',streamPassed);
allPassed = allPassed && streamPassed;

if verbose
    fprintf('%s\n', repmat('-', 1, 84));
    fprintf('irregular frames [1 17 2048 127 511 43] x 5000, M=257: %.3e  %s\n', ...
        streamError, pass_text(streamPassed));
    if allPassed
        fprintf('ALL OLA CHECKS PASSED (%d + stream)\n', numberOfCases);
    else
        fprintf('FAILURES PRESENT\n');
    end
    fprintf('%s\n\n', repmat('=', 1, 84));
end

if ~allPassed
    error('check_conv_ola:failed', ...
        'At least one OLA case exceeded the %.0e tolerance.', tolerance);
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
function s = pass_text(tf)
if tf
    s = 'yes';
else
    s = 'NO';
end
end
