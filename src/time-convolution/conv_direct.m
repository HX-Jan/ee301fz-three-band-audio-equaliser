function y = conv_direct(x, h)
%CONV_DIRECT Full linear convolution of two real column vectors (time domain).
%
%   y = CONV_DIRECT(x, h) returns the complete linear convolution of x and h,
%   that is numel(x)+numel(h)-1 samples, computed by the classic direct
%   sliding-sum algorithm.  The built-in CONV is deliberately NOT used.
%
%   Algorithm (matches the hand-worked fixture [1;2;3] * [1;-1] = [1;1;1;-3]):
%       An output buffer of length N+M-1 is preallocated once.  Every filter
%       coefficient h(k) (k = 0 .. M-1) is then taken one at a time: the
%       input x is multiplied by h(k), the scaled copy is slid (shifted) so
%       that x(1) lands on output position k+1, and all M scaled copies are
%       added into the buffer.  Because the convolution sum
%
%           y(n) = sum_k h(k) * x(n-k),    n = 0 .. N+M-2
%
%       is separable over k, processing the coefficients one by one reproduces
%       exactly the sliding overlap that the hand calculation draws by hand:
%       at output index n every pair (k, n-k) whose indices are both inside
%       range contributes h(k)*x(n-k).
%
%   Output length.  The shifted copies occupy positions 1..N, 2..N+1, ...,
%   M..N+M-1; their union is the interval 1..N+M-1, so y always has
%   N+M-1 samples.  y is a column vector.  The output is causal but it is
%   NOT truncated to the input length: callers that need an equal-length
%   causal signal keep the first N samples themselves (see the equaliser,
%   member 6; the agreed interface documents this explicitly).
%
%   Both inputs must be non-empty real column vectors; they are converted to
%   double without changing their shape.
%
%   Example
%       x = [1;2;3];
%       h = [1;-1];
%       y = conv_direct(x, h)     % -> [1;1;1;-3], length 3+2-1 = 4
%
%   See also CHECK_TIME_CONVOLUTION, RUN_CONV_TIMING, CONV_FFT.

narginchk(2, 2);

validateattributes(x, {'double','single'}, {'column','nonempty','real'}, ...
    mfilename, 'x', 1);
validateattributes(h, {'double','single'}, {'column','nonempty','real'}, ...
    mfilename, 'h', 2);

x = double(x);
h = double(h);

N = numel(x);
M = numel(h);

% Preallocate the complete output buffer once; nothing is grown in a loop.
y = zeros(N + M - 1, 1);

% One scaled, shifted copy of x per filter coefficient h(k).
for k = 1:M
    y(k:k + N - 1) = y(k:k + N - 1) + h(k) * x;
end

end
