function [z,p]=eq_roots(mode,b,g)
%EQ_ROOTS Whole-system zeros and poles, omitting muted branches.
% Parallel zeros via state-space determinant lemma, avoiding expansion
% of a high-order common denominator near z = 1.
z=[]; p=[];
switch mode
    case 'fir'
        h=combined_fir(b,g);
        h(abs(h)<eps(max(abs(h)))*8)=0;
        h=h(1:find(h,1,'last'));
        z=roots(h);
        p=zeros(numel(h)-1,1);
    case 'iir-cascade'
        for i=find(g(:).'~=0)
            z=[z;roots(b.sos(i,1:3))];
            p=[p;roots(b.sos(i,4:6))];
        end
    case 'iir'
        A=[]; B=[]; C=[]; D=1;
        parts={b.low b.mid b.high};
        for i=find(g(:).'~=0)
            r=parts{i};
            % Simple-pole partial fractions in z, with a direct term k.
            weight=(10^(g(i)/20)-1)*r.k;
            D=D+weight;
            for j=1:numel(r.p)
                pole=r.p(j);
                others=r.p;
                others(j)=[];
                residue=weight*prod(pole-r.z)/prod(pole-others);
                A=[A;pole]; B=[B;1]; C=[C residue];
            end
        end
        p=A;
        if ~isempty(A)
            z=eig([diag(A) B;C D],diag([B;0]));
            z=z(isfinite(z));
        end
end
end
