function [out,state] = ola_frame(frame,state)
%OLA_FRAME Emit a complete frame. Only H and the unconsumed tail persist.
n=numel(frame);
m=numel(state.tail);
assert(n>0 && n+m<=numel(state.H),'Frame does not fit the OLA transform.');
v=ifft(fft(frame(:),numel(state.H),1).*state.H,[],1,'symmetric');
if m>0, v(1:m)=v(1:m)+state.tail; end
out=v(1:n);
state.tail=v(n+1:n+m); % includes prior overlap even for n < m
end
