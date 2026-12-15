function r=eq_response(mode,bank,gainDb,fs)
%EQ_RESPONSE Whole causal EQ on a uniform 5 Hz grid (no playback alignment).
f=(20:5:20000)';
w=2*pi*f/fs;
switch mode
    case 'fir'
        h=combined_fir(bank,gainDb);
        v=fft(h,fs/5);
        H=v(f/5+1);
        radius=0;
    case 'iir'
        % Evaluate factored polynomials. Near dry/wet cancellation, forming
        % 1-2*cos(w)*z^-1+z^-2 loses precision before differentiation.
        z=exp(1i*w);
        H=ones(size(z));
        branches={bank.low bank.mid bank.high};
        for k=1:3
            b=branches{k};
            H=H+(10^(gainDb(k)/20)-1)*b.k*prod(z-b.z.',2)./prod(z-b.p.',2);
        end
        radius=max(abs([bank.low.p;bank.mid.p;bank.high.p]));
    case 'iir-cascade'
        assert(isequal(bank.gainDb,gainDb(:).'));
        z=exp(-1i*w);
        Z=[ones(size(z)) z z.^2];
        H=prod((Z*bank.sos(:,1:3)')./(Z*bank.sos(:,4:6)'),2);
        radius=bank.maxPoleRadius;
    otherwise
        error('Unknown topology');
end
phase=unwrap(angle(H));
ms=-gradient(phase,2*pi*5/fs)*1000/fs;
ms(abs(H)<1e-3)=NaN;
r=struct('f',f,'H',H,'db',20*log10(max(abs(H),realmin)), ...
    'phase',phase,'ms',ms,'radius',radius);
end
