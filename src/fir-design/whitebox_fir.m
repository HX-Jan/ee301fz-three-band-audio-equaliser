function taps=whitebox_fir(cfg,n,name)
%WHITEBOX_FIR Integrate a rectangular passband, delay by n/2 and taper.
assert(mod(n,2)==0 && n>0);
t=(0:n)';
switch name
    case 'rectangular', win=ones(size(t));
    case 'hann', win=.5-.5*cos(2*pi*t/n);
    case 'hamming', win=.54-.46*cos(2*pi*t/n);
    case 'blackman', win=.42-.5*cos(2*pi*t/n)+.08*cos(4*pi*t/n);
    otherwise, error('Unknown window');
end
W=2*cfg.crossoverHz/cfg.fsHz;
lp=win.*W.*sinc((t-n/2)*W);
lp=lp./sum(lp,1); % unity DC, before differences
taps=[lp(:,1) lp(:,2)-lp(:,1) double(t==n/2)-lp(:,2)];
end
