function T=check_design_audio(cfg,out)
%CHECK_DESIGN_AUDIO Measure 10 s raw outputs, export named 2-3 s diagnostics.
dest=fullfile(out,'clips');
mkdir(dest);
G=[cfg.presetsDb;6 6 6];
names=[cfg.presetNames {'All6'}];
labels={'original','fir512','parallel2','parallel4','cascade'};
paths={cfg.demo.firMethod,'iir','iir','iir-cascade'};
banks={design_fir_bank(cfg,cfg.fir.baselineOrder,cfg.fir.baselineWindow),...
    design_iir_bank(cfg,cfg.iir.baselinePrototypeOrder),design_iir_bank(cfg,cfg.demo.parallelOrder),[]};
rows={}; clips={};
for source={'speech','music'}
    x=load_reference_audio(cfg,source{1});
    idx=analysis_frame_indices(numel(x),cfg.fsHz);
    for j=1:size(G,1)
        g=G(j,:);
        banks{4}=design_iir_cascade(cfg,g,cfg.demo.peakQ);
        raw=zeros(numel(x),5);
        raw(:,1)=x;
        for k=1:4
            y=eq_aligned(x,g,banks{k},paths{k});
            assert(isequal(size(y),size(x)) && all(isfinite(y)));
            if ~any(g), assert(isequal(x,y)); end
            raw(:,k+1)=y;
            [~,~,change]=eq_welch([x y],cfg);
            [pair,scale]=eq_protect([x y],'limit',cfg.audio.playbackPeakLimit);
            assert(max(abs(pair),[],'all')<=cfg.audio.playbackPeakLimit+eps);
            rows(end+1,:)=[{source{1},names{j},labels{k+1}} num2cell(change(:).') ...
                {max(abs(y)),nnz(abs(y)>1),scale}];
        end
        % Keep the five diagnostic clips directly comparable. No blind labels.
        [frame,scale]=eq_protect(raw(idx,:),'limit',cfg.audio.playbackPeakLimit);
        for k=1:5
            name=sprintf('%s-%s-%s.wav',source{1},names{j},labels{k});
            file=fullfile(dest,name);
            audiowrite(file,frame(:,k),cfg.fsHz,'BitsPerSample',cfg.audio.bitsPerSample);
            [pcm,fs]=audioread(file);
            meta=audioinfo(file);
            err=max(abs(pcm-frame(:,k)));
            assert(fs==cfg.fsHz && isequal(size(pcm),[fs 1]) && meta.BitsPerSample==cfg.audio.bitsPerSample);
            assert(err<=2^(1-cfg.audio.bitsPerSample));
            clips(end+1,:)={name,idx(1),idx(end),scale,err};
        end
    end
end
T=cell2table(rows,'VariableNames',{'Source','Preset','System','LowDb','MidDb','HighDb','Peak','Over','PairScale'});
writetable(T,fullfile(out,'audio.csv'));
C=cell2table(clips,'VariableNames',{'File','FirstSample','LastSample','GroupScale','PCMError'});
writetable(C,fullfile(out,'clips.csv'));
fprintf('Audio checks passed for %d systems/presets/sources and %d PCM clips.\n',height(T),height(C));
end
