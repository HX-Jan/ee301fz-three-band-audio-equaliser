function state=ola_init(h,block)
%OLA_INIT Start a stream. Append state.tail exactly once after the last call.
if nargin<2, block=2048; end
validateattributes(h,{'double','single'},{'vector','nonempty','real','finite'});
validateattributes(block,{'double'},{'scalar','positive','integer','finite'});
state.H=fft(double(h(:)),2^nextpow2(block+numel(h)-1),1);
state.tail=zeros(numel(h)-1,1);
end
