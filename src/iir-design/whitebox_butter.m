function [p,H]=whitebox_butter(cfg,n,band,f)
%WHITEBOX_BUTTER Left-half-plane roots of the normalised Butterworth prototype.
u=exp(1i*pi*(2*(1:n)'-1+n)/(2*n));
T=2*cfg.fsHz;
edge=T*tan(pi*cfg.crossoverHz/cfg.fsHz);
% LP: s/Omega1. HP: Omega2/s. BP: (s^2+Omega0^2)/(B*s).
switch band
    case 'low'
        a=u*edge(1); z=-ones(n,1); gain=edge(1)^n;
    case 'high'
        a=edge(2)./u; z=ones(n,1); gain=T^n;
    case 'mid'
        B=diff(edge);
        c=B*u/2;
        d=sqrt(c.^2-prod(edge));
        a=[c+d;c-d]; z=[ones(n,1);-ones(n,1)]; gain=(B*T)^n;
end
% s=T*(z-1)/(z+1). Each pole contributes a factor T-a to the denominator.
p=(T+a)./(T-a);
k=real(gain/prod(T-a));
q=exp(2i*pi*f(:)/cfg.fsHz);
H=k*prod(q-z.',2)./prod(q-p.',2);
end
