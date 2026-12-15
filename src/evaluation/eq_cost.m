function mac=eq_cost(bank,path,N)
%EQ_COST Real multiply equivalents per input sample, excluding design and I/O.
% Full complex radix 2: K/2 butterflies/stage x 4 real multiplies.
switch path
    case 'iir'
        sections=size(bank.low.sos,1)+size(bank.mid.sos,1)+size(bank.high.sos,1);
        mac=5*sections+6; % three branch gains + three mix weights
    case 'iir-cascade'
        mac=15;
    case 'time'
        mac=3*(bank.order+1)+3;
    case {'fft','fft-combined','ola'}
        combined=~strcmp(path,'fft');
        B=N;
        if strcmp(path,'ola'), B=2048; end
        K=2^nextpow2(B+bank.order);
        frames=ceil(N/B);
        transforms=1+2*frames;
        work=2*K*log2(K)*transforms+4*K*frames;
        if combined
            mac=(work+3*(bank.order+1))/N;
        else
            mac=3*work/N+3;
        end
    otherwise
        error('Unknown DSP path');
end
end
