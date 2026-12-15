function T=run_extended_evaluation(out,doTiming)
%RUN_EXTENDED_EVALUATION Keep all historical branch metrics separate.
cfg=project_config();
if nargin<1 || isempty(out), out=fullfile(cfg.root,'docs','results','evaluation','extended'); end
if nargin<2, doTiming=true; end
if ~isfolder(out), mkdir(out); end
writetable(check_extended_dsp(),fullfile(out,'whitebox.csv'));
G=[cfg.presetsDb;6 6 6];
names=[cfg.presetNames {'All6'}];
cases={};
for n=cfg.fir.orders
    for win={'rectangular','hann','hamming','blackman'}
        cases(end+1,:)={'fir',n,win{1}};
    end
end
for n=cfg.iir.prototypeOrders, cases(end+1,:)={'iir',n,'butter'}; end
cases(end+1,:)={'iir-cascade',6,'shelf-peak'};
rows={}; bands={}; audio={};
H=[]; delayMs=[]; ola={}; taps={};
probe=load_reference_audio(cfg,'speech');
probe=probe(1:8977);
for i=1:size(cases,1)
    [mode,n,win]=cases{i,:};
    switch mode
        case 'fir'
            b=design_fir_bank(cfg,n,win);
            taps{end+1}=[b.low b.mid b.high];
            ola{end+1}=conv_ola(probe,combined_fir(b,G(5,:)));
        case 'iir'
            b=design_iir_bank(cfg,n);
    end
    for j=1:size(G,1)
        g=G(j,:);
        if strcmp(mode,'iir-cascade'), b=design_iir_cascade(cfg,g); end
        r=eq_response(mode,b,g,cfg.fsHz);
        f=r.f;
        assert(all(isfinite(r.ms)) && r.radius<1);
        if strcmp(mode,'fir')
            assert(max(abs(r.ms-1000*b.delay/cfg.fsHz))<1e-10);
        elseif j==1
            assert(all(r.ms==0));
        else
            assert(range(r.ms)>1e-5);
        end
        H(:,end+1)=r.H;
        delayMs(:,end+1)=r.ms;
        key={mode,n,win,names{j}};
        for k=1:3
            c=cfg.eval.coreBandsHz(k,:);
            e=abs(r.db(f>=c(1) & f<=c(2))-g(k));
            a=r.db(f==cfg.eval.anchorHz(k));
            bands(end+1,:)=[key {cfg.eval.anchorHz(k),g(k),a,abs(a-g(k)),mean(e),max(e)}];
        end
        edge=[];
        for fc=cfg.crossoverHz
            v=r.db(f>=fc/sqrt(2) & f<=fc*sqrt(2));
            edge=[edge,r.db(f==fc),min(v),max(v),range(v)];
        end
        rows(end+1,:)=[key num2cell([edge range(r.db) min(r.ms) max(r.ms) range(r.ms) r.radius])];
        if j==5 && (strcmp(win,'shelf-peak') || (n==512 && strcmp(win,'hamming')) || n==4)
            for source={'speech','music'}
                x=load_reference_audio(cfg,source{1});
                [y,info]=apply_equaliser(x,g,mode,b);
                d=info.delayApplied;
                [~,~,change]=eq_welch([x(1:end-d) y(1+d:end)],cfg);
                audio(end+1,:)=[key source num2cell(change)];
            end
        end
    end
end
fields={'Mode','Order','Design','Preset'};
T=cell2table(rows,'VariableNames',[fields {'At250','Min250','Max250','Span250',...
    'At2500','Min2500','Max2500','Span2500','RippleDb','MinMs','MaxMs','SpanMs','Radius'}]);
writetable(T,fullfile(out,'systems.csv'));
writetable(cell2table(bands,'VariableNames',[fields {'AnchorHz','TargetDb','MeasuredDb','ErrorDb','CoreMAE','CoreMax'}]),fullfile(out,'bands.csv'));
writetable(cell2table(audio,'VariableNames',[fields {'Audio','LowDb','MidDb','HighDb'}]),fullfile(out,'power.csv'));
save(fullfile(out,'responses.mat'),'H','delayMs','f','G','ola','taps','-v7');
if doTiming, benchmark_extended(out); end
fprintf('Extended evaluation passed: %d responses, %d band records.\n',height(T),size(bands,1));
end
