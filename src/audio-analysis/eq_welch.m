function [db,f,delta]=eq_welch(pair,cfg)
%EQ_WELCH Compare aligned input/output, integrating PSD in linear units.
L=min(4096,size(pair,1));
[P,f]=pwelch(pair,hann(L,'periodic'),floor(L/2),4096,cfg.fsHz);
db=10*log10(max(P,1e-16));
edges=[0 cfg.crossoverHz Inf];
delta=zeros(1,3);
for k=1:3
    band=f>=edges(k) & f<edges(k+1);
    power=sum(P(band,:),1)*(f(2)-f(1));
    delta(k)=10*log10(max(power(2),1e-16)/max(power(1),1e-16));
end
end
