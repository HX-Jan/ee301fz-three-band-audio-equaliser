function y = conv_ola(x,h,block)
%CONV_OLA Full linear convolution, including the final M-1 samples.
if nargin<3, block=2048; end
validateattributes(x,{'double','single'},{'vector','nonempty','real','finite'});
validateattributes(h,{'double','single'},{'vector','nonempty','real','finite'});
validateattributes(block,{'double'},{'scalar','positive','integer','finite'});
x=double(x(:));
h=double(h(:));
state.H=fft(h,2^nextpow2(block+numel(h)-1),1);
state.tail=zeros(numel(h)-1,1);
y=zeros(numel(x)+numel(state.tail),1);
for first=1:block:numel(x)
    idx=first:min(first+block-1,numel(x));
    [y(idx),state]=ola_frame(x(idx),state);
end
y(numel(x)+1:end)=state.tail;
end
