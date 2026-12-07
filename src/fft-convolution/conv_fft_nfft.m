function y = conv_fft_nfft(x, h, fftLength)
%CONV_FFT_NFFT K-point FFT circular convolution, truncated to N+M-1 samples.
%
%   y = CONV_FFT_NFFT(x, h, K) multiplies the K-point DFTs of the two real
%   vectors and transforms back.  It is the shared building block of
%   CONV_FFT, which always passes a safe K >= N+M-1, and of RUN_ALIAS_DEMO,
%   which deliberately passes a K that is too small.
%
%   When K < N+M-1 the samples that do not fit in K points are not lost:
%   they are added, modulo K, onto the first samples of the result.  That is
%   CIRCULAR ALIASING, and it is the whole reason the zero-padding experiment
%   exists.  The folded contribution at output index i is
%   sum over j of yLinear(i + j*K).
%
%   K must still be >= max(N,M): an FFT shorter than its input silently
%   truncates that input before the multiplication, which is a different and
%   much more confusing error.  Such a call raises an identifier error.
%
%   y has min(K, N+M-1) samples: the full circular result when K is too
%   small, the full linear result when K is large enough.  Reading the
%   returned length is therefore the quickest way to see whether a call was
%   aliased.
%
%   See also CONV_FFT, RUN_ALIAS_DEMO.

narginchk(3, 3);

validateattributes(x, {'double','single'}, {'vector','nonempty','real'}, ...
    mfilename, 'x', 1);
validateattributes(h, {'double','single'}, {'vector','nonempty','real'}, ...
    mfilename, 'h', 2);
validateattributes(fftLength, {'numeric'}, {'scalar','integer','positive'}, ...
    mfilename, 'fftLength', 3);

x = double(x(:));
h = double(h(:));

N = numel(x);
M = numel(h);
linearLength = N + M - 1;

if fftLength < max(N, M)
    error('conv_fft_nfft:fftTooShort', ...
        ['FFT length %d is shorter than the longest input (%d samples). ' ...
         'The transform would truncate the input itself, not merely fold ' ...
         'the convolution tail.'], fftLength, max(N, M));
end

X = fft(x, fftLength);
H = fft(h, fftLength);

y = ifft(X .* H);

% Real inputs: the exact answer is real, so anything imaginary is round-off.
y = real(y);

% A too-short K returns the K-sample circular result, with the tail already
% folded back.  A long-enough K returns the linear result.
y = y(1:min(fftLength, linearLength));

end
