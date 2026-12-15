function T=benchmark_extended(out)
%BENCHMARK_EXTENDED Time P4 processing for both complete 10 s recordings.
cfg=project_config();
if nargin<1, out=fullfile(cfg.root,'docs','results','evaluation','extended'); end
if ~isfolder(out), mkdir(out); end
g=cfg.presetsDb(5,:);
rows={};
for source={'speech','music'}
    x=load_reference_audio(cfg,source{1});
    for n=cfg.fir.orders
        b=design_fir_bank(cfg,n,'hamming');
        ref=apply_equaliser(x,g,'fir',b,'fft');
        for method={'fft','fft-combined','ola','time'}
            path=method{1};
            measure(@()apply_equaliser(x,g,'fir',b,path),n);
        end
    end
    ref=[];
    for n=cfg.iir.prototypeOrders
        path='iir';
        b=design_iir_bank(cfg,n);
        measure(@()apply_equaliser(x,g,path,b),n);
    end
    path='iir-cascade';
    b=design_iir_cascade(cfg,g);
    measure(@()apply_equaliser(x,g,path,b),6);
end
T=cell2table(rows,'VariableNames',{'Source','Path','Order','Samples','MACeq','TimeMs','Matlab','Platform'});
writetable(T,fullfile(out,'timing.csv'));
    function measure(fn,order)
        y=fn();
        if ~isempty(ref), assert(norm(y-ref)/norm(ref)<1e-12); end
        ms=timeit(fn)*1000;
        fprintf('%s %s %d %.3f ms\n',source{1},path,order,ms);
        rows(end+1,:)={source{1},path,order,numel(x),eq_cost(b,path,numel(x)),ms,version,computer};
    end
end
