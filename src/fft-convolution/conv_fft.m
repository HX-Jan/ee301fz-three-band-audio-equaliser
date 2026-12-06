function y = conv_fft(x, h)
%CONV_FFT Full linear convolution of two real vectors, computed with an FFT.
%
%   y = CONV_FFT(x, h) returns the complete linear convolution of x and h,
%   that is numel(x)+numel(h)-1 samples, evaluated in the frequency domain.
%
%   The transform length is K = 2^nextpow2(N+M-1), with N = numel(x) and
%   M = numel(h).  A K-point FFT realises the CIRCULAR convolution of the
%   two zero-padded sequences, so K >= N+M-1 is exactly the condition that
%   keeps the tail of the result from wrapping onto its head.  When it holds,
%   the first N+M-1 samples of the circular result equal the linear
%   convolution.  The smallest power of two satisfies it by construction.
%
%   y is a column vector of length N+M-1.  The output is causal but it is
%   NOT truncated to the input length: callers that need an equal-length
%   signal keep the first N samples themselves (see the equaliser, member 6).
%
%   Both inputs must be real vectors; they are converted to double and
%   flattened to columns.  For real inputs the exact answer is real, so the
%   imaginary residue left by round-off in the inverse transform is dropped.
%
%   Example
%       x = [1;2;3];
%       h = [1;-1];
%       y = conv_fft(x, h)     % -> [1;1;1;-3]
%
%   See also CONV_FFT_NFFT, CHECK_FFT_CONVOLUTION, RUN_ALIAS_DEMO.

narginchk(2, 2);

validateattributes(x, {'double','single'}, {'vector','nonempty','real'}, ...
    mfilename, 'x', 1);
validateattributes(h, {'double','single'}, {'vector','nonempty','real'}, ...
    mfilename, 'h', 2);

x = double(x(:));
h = double(h(:));

N = numel(x);
M = numel(h);

% Smallest power of two that avoids circular aliasing.
fftLength = 2^nextpow2(N + M - 1);

y = conv_fft_nfft(x, h, fftLength);

end
