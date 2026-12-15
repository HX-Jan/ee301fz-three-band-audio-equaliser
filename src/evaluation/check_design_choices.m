function T=check_design_choices(cfg,out)
%CHECK_DESIGN_CHOICES Compare whole systems with identical gains and test grid.
G=[cfg.presetsDb;6 6 6];
cases={};
for n=cfg.fir.orders
    for w={'rectangular','hann','hamming','blackman'}
        cases(end+1,:)={'fir',n,w{1},NaN,design_fir_bank(cfg,n,w{1})};
    end
end
for n=cfg.iir.prototypeOrders
    cases(end+1,:)={'iir',n,'butter',NaN,design_iir_bank(cfg,n)};
end
for q=[.2 .3 .35 .4 .5 .7 1 2]
    cases(end+1,:)={'iir-cascade',6,'shelf-peak',q,[]};
end
rows={};
probe=[1;zeros(cfg.fsHz/5-1,1)];
for i=1:size(cases,1)
    [mode,n,w,q,b]=cases{i,:};
    anchor=0; core=0; radius=0; impulseError=0; span=0;
    for j=1:size(G,1)
        g=G(j,:);
        if strcmp(mode,'iir-cascade'), b=design_iir_cascade(cfg,g,q); end
        r=eq_response(mode,b,g,cfg.fsHz);
        measured=fft(apply_equaliser(probe,g,mode,b));
        impulseError=max(impulseError,max(abs(measured(1+r.f/5)-r.H)));
        radius=max(radius,r.radius);
        span=max(span,range(r.ms));
        for k=1:3
            band=cfg.eval.coreBandsHz(k,:);
            anchor=max(anchor,abs(r.db(r.f==cfg.eval.anchorHz(k))-g(k)));
            core=max(core,max(abs(r.db(r.f>=band(1) & r.f<=band(2))-g(k))));
        end
        if j==2, at250=r.db(r.f==250); end
    end
    % The final case is All6. P0 and uniform gain have different invariants.
    assert(impulseError<1e-10 && radius<1);
    rows(end+1,:)={mode,n,w,q,anchor,core,at250,range(r.db),span,radius,impulseError};
end
T=cell2table(rows,'VariableNames',{'Mode','Order','Design','Q','WorstAnchorDb',...
    'WorstCoreDb','P1At250Db','All6RippleDb','WorstDelaySpanMs','MaxRadius','ImpulseComplexError'});
T.AnchorPass=T.WorstAnchorDb<=cfg.eval.anchorErrorLimitDb;
chosen=strcmp(T.Mode,'fir') & T.Order==cfg.fir.baselineOrder & strcmp(T.Design,cfg.fir.baselineWindow);
assert(nnz(chosen)==1 && T.AnchorPass(chosen) && T.All6RippleDb(chosen)<1e-10);
parallel=strcmp(T.Mode,'iir') & T.Order==cfg.demo.parallelOrder;
cascade=T.Q==cfg.demo.peakQ;
assert(nnz(cascade)==1 && abs(T.P1At250Db(cascade)-3)<1e-10 && T.P1At250Db(parallel)<-10);
writetable(T,fullfile(out,'candidates.csv'));

% Each section depends only on its own gain. Exercise every discrete setting
% independently, including both Q endpoints, and check complex inversion.
rows={};
for q=[.2 .3 .35 .4 .5 .7 1 2]
    for db=cfg.gainLimitsDb(1):cfg.gainStepDb:cfg.gainLimitsDb(2)
        g=db*ones(1,3);
        a=design_iir_cascade(cfg,g,q);
        z=design_iir_cascade(cfg,-g,q);
        ra=eq_response('iir-cascade',a,g,cfg.fsHz);
        rz=eq_response('iir-cascade',z,-g,cfg.fsHz);
        err=max(abs(ra.H.*rz.H-1));
        assert(err<1e-10 && a.maxPoleRadius<1);
        rows(end+1,:)={q,db,a.maxPoleRadius,err};
    end
end
sweep=cell2table(rows,'VariableNames',{'Q','GainPerSectionDb','MaxRadius','InverseError'});
writetable(sweep,fullfile(out,'stability.csv'));
fprintf('Design checks passed for %d candidates and %d Q/gain settings.\n',height(T),height(sweep));
end
