function checks=check_extended_dsp()
%CHECK_EXTENDED_DSP Independent constructions, identities and streaming tests.
cfg=project_config();
f=(20:5:20000)';
s=reference_signals(cfg);
x=s.benchmarkInput;
err=zeros(1,7);
for n=cfg.fir.orders
    for win={'rectangular','hann','hamming','blackman'}
        b=design_fir_bank(cfg,n,win{1});
        h=[b.low b.mid b.high];
        err(1)=max(err(1),max(abs(h-whitebox_fir(cfg,n,win{1})),[],'all'));
        err(2)=max([err(2),max(abs(h-flipud(h)),[],'all'),max(abs(sum(h,2)-b.delta))]);
        g=cfg.presetsDb(5,:);
        v=combined_fir(b,g);
        ref=conv_direct(x,v);
        y=conv_ola(x,v);
        err(3)=max(err(3),norm(y-ref)/norm(ref));
        for method={'fft-combined','ola'}
            y=apply_equaliser(x,g,'fir',b,method{1});
            err(3)=max(err(3),norm(y-ref(1:numel(x)))/norm(ref(1:numel(x))));
            assert(isequal(apply_equaliser(x,[0 0 0],'fir',b,method{1}),[zeros(n/2,1);x(1:end-n/2)]));
        end
    end
end
for L=[1 17 128 2048]
    for m=[1 13 257]
        ref=conv_direct(x(1:303),x(1:m));
        err(3)=max(err(3),norm(conv_ola(x(1:303),x(1:m),L)-ref)/norm(ref));
    end
end
for n=cfg.iir.prototypeOrders
    b=design_iir_bank(cfg,n);
    H=iir_bank_response(b,f);
    for j=1:3
        [p,v]=whitebox_butter(cfg,n,cfg.bandNames{j},f);
        ref=b.(cfg.bandNames{j}).p;
        dist=abs(p-ref.');
        err(4)=max([err(4),max(min(dist,[],1)),max(min(dist,[],2))]);
        err(5)=max(err(5),max(abs(v-H(:,j))));
    end
end
for Q=[.2 .35 1 2]
    for g=[cfg.presetsDb;6 6 6;12 -12 12; -12 -12 -12]'
        b=design_iir_cascade(cfg,g,Q);
        r=eq_response('iir-cascade',b,g,cfg.fsHz);
        v=eq_response('iir-cascade',design_iir_cascade(cfg,-g,Q),-g,cfg.fsHz);
        err(6)=max(err(6),max(abs(abs(r.H).*abs(v.H)-1)));
        err(7)=max(err(7),r.radius);
        % Test actual recurrence against theory, including the bypass case.
        impulse=apply_equaliser([1;zeros(9599,1)],g,'iir-cascade',b);
        H=fft(impulse);
        assert(max(abs(H(f/5+1)-r.H))<1e-10);
        if isequal(g(:).',[6 0 0])
            assert(abs(r.db(f==250)-3)<1e-10 && min(r.db)>-1e-10);
        end
        if ~any(g)
            assert(isequal(apply_equaliser(x,g,'iir-cascade',b),x) && all(r.H==1));
        end
    end
end
checks=array2table(err,'VariableNames',{'FirMax','SymmetrySum','ConvolutionRelative','PoleMax','ComplexMax','Reciprocity','Radius'});
disp(checks);
assert(all(err(1:2)<=1e-14) && all(err(3:5)<=1e-12) && err(6)<=1e-10 && err(7)<1);
end
