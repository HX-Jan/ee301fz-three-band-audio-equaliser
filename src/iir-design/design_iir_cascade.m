function bank = design_iir_cascade(cfg,gainDb,Q)
%DESIGN_IIR_CASCADE Two monotone shelves (S=1) and a constant-Q peak.
% Bilinear substitution s=(1-z^-1)/(1+z^-1), K=tan(pi*f/Fs).
% A negative gain exchanges numerator and denominator before normalising.
if nargin<3, Q=0.35; end
validateattributes(Q,{'double'},{'scalar','positive','finite'});
validateattributes(gainDb,{'double'},{'real','finite','vector','numel',3});
fc=cfg.crossoverHz;
assert(0<fc(1) && fc(1)<fc(2) && fc(2)<cfg.fsHz/2);
freq=[fc(1) sqrt(prod(fc)) fc(2)];
sos=zeros(3,6);
poles=zeros(2,3);
for j=1:3
    K=tan(pi*freq(j)/cfg.fsHz);
    A=10^(abs(gainDb(j))/40);
    r=sqrt(2*A)*K;
    switch j
        case 1
            b=A*bilinearRow(1,r,A*K^2);
            a=bilinearRow(A,r,K^2);
        case 2
            b=bilinearRow(1,A*K/Q,K^2);
            a=bilinearRow(1,K/(A*Q),K^2);
        case 3
            b=A*bilinearRow(A,r,K^2);
            a=bilinearRow(1,r,A*K^2);
    end
    if gainDb(j)<0, [a,b]=deal(b,a); end
    if gainDb(j)==0, a=[1 0 0]; b=a; end
    sos(j,:)=[b a]/a(1);
    poles(:,j)=roots(a);
end
bank=struct('sos',sos,'gainDb',gainDb(:).','Q',Q,'order',6,'fsHz',cfg.fsHz,...
    'centresHz',freq,'p',poles(:),'maxPoleRadius',max(abs(poles(:))));
assert(bank.maxPoleRadius<1,'Unstable biquad');
end

function c=bilinearRow(u,v,w)
% Expand u*s^2 + v*s + w after clearing (1+z^-1)^2.
c=[u+v+w 2*(w-u) u-v+w];
end
