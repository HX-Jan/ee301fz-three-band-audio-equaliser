function result = run_fir_audio_validation(referenceRoot)
%RUN_FIR_AUDIO_VALIDATION Validate against member 1's checked-in speech and music.
% run_fir_audio_validation() uses the current group checkout and its shared audio.
% run_fir_audio_validation('/path/to/group/repository') uses an actual group checkout.
    root=fileparts(mfilename('fullpath'));
    if nargin<1, referenceRoot=root; end
    addpath(referenceRoot);
    addpath(genpath(fullfile(referenceRoot,'src')));
    addpath(fullfile(root,'src','fir-design'));
    % setup_project computes root from its own file location.
    cfg=setup_project();
    check_project_setup();
    local=fir_public_config(cfg);
    out=fullfile(root,'docs','results','fir-design','audio');
    if ~exist(out,'dir'), mkdir(out); end
    diary(fullfile(out,'matlab_audio_run.txt'));
    cleanup=onCleanup(@()diary('off'));
    sweep=run_fir_sweep(local,fullfile(out,'public_config_data'));
    kinds={'speech','music'};
    metrics=cell(0,14); exports=cell(0,5); tests=cell(0,4);
    plotData=cell(2,1);
    maxDelay=max(cfg.fir.orders)/2;
    for q=1:2
        [x,fs]=load_reference_audio(cfg,kinds{q});
        N=numel(x); keep=(maxDelay+1:N-maxDelay).';
        frame=(2*fs+1:3*fs).';
        win=hann(numel(frame),'periodic'); K=65536;
        [f,ampIn]=audio_amplitude_spectrum(x(frame),fs,win,K);
        [Pxx,pf]=periodogram(x(frame),win,K,fs);
        baseOutputs=zeros(N,5);
        for c=1:4
            bank=sweep.banks{c};
            % Also exercise the public config directly at the design interface.
            publicBank=design_fir_bank(cfg,bank.order,bank.window);
            assert(isequal(publicBank.low,bank.low));
            parts=[filter(bank.low,1,x),filter(bank.mid,1,x),filter(bank.high,1,x)];
            ref=zeros(N,1);ref(bank.delay+1:end)=x(1:N-bank.delay);
            flat=sum(parts,2);
            err=max(abs(flat-ref));
            tests(end+1,:)={kinds{q},sweep.labels{c},err,err<=cfg.eval.flatErrorLimit}; %#ok<AGROW>
            assert(err<=cfg.eval.flatErrorLimit,'FIR:AudioFlat','Audio reconstruction failed.');
            for p=1:5
                y=ref+parts*(10.^(cfg.presetsDb(p,:)/20)-1).';
                assert(isreal(y)&&all(isfinite(y))&&isequal(size(y),size(x)));
                alignedFrame=y(frame+bank.delay);
                [Pyy,~]=periodogram(alignedFrame,win,K,fs);
                gains=zeros(1,3);
                for j=1:3
                    mask=pf>=cfg.eval.coreBandsHz(j,1)&pf<=cfg.eval.coreBandsHz(j,2);
                    gains(j)=10*log10(sum(Pyy(mask))/sum(Pxx(mask)));
                end
                metrics(end+1,:)={kinds{q},sweep.labels{c},cfg.presetNames{p},bank.order, ...
                    bank.delay,1000*bank.delay/fs,max(abs(y)),sum(abs(y)>1), ...
                    sqrt(mean(y.^2)),gains(1),gains(2),gains(3),err,numel(y)}; %#ok<AGROW>
                if c==2, baseOutputs(:,p)=y; end
            end
        end
        % One common scale for original and ALL presets of this input.
        % Preserve raw doubles separately; WAVs are explicitly listening copies.
        aligned=baseOutputs(keep+cfg.fir.baselineOrder/2,:);
        reference=x(keep);
        scale=min(1,cfg.audio.playbackPeakLimit/max(abs([reference aligned]),[],'all'));
        audioDir=fullfile(out,'listening');if ~exist(audioDir,'dir'), mkdir(audioDir); end
        audiowrite(fullfile(audioDir,[kinds{q} '_original.wav']),reference*scale,fs,'BitsPerSample',24);
        for p=1:5
            name=[kinds{q} '_' cfg.presetNames{p} '_FIR512.wav'];
            audiowrite(fullfile(audioDir,name),aligned(:,p)*scale,fs,'BitsPerSample',24);
            exports(end+1,:)={kinds{q},cfg.presetNames{p},scale,max(abs(aligned(:,p)*scale)),numel(keep)/fs}; %#ok<AGROW>
        end
        gainDb=cfg.presetsDb;
        save(fullfile(out,[kinds{q} '_raw_outputs.mat']),'baseOutputs','x','fs','gainDb','-v7');
        a.kind=kinds{q};a.fs=fs;a.frequencyHz=f;a.inputSpectrum=ampIn;
        a.frameSeconds=(frame-1)/fs;a.frameInput=x(frame);
        a.frameOutputs=baseOutputs(frame+cfg.fir.baselineOrder/2,:);
        a.outputSpectra=zeros(numel(f),5);
        for p=1:5
            [~,a.outputSpectra(:,p)]=audio_amplitude_spectrum(a.frameOutputs(:,p),fs,win,K);
        end
        idx=keep(1:24:end);
        a.waveSeconds=(idx-1)/fs;a.waveInput=x(idx);
        a.waveOutputs=baseOutputs(idx+cfg.fir.baselineOrder/2,:);
        a.playbackScale=scale;a.originalPeak=max(abs(x));a.duration=N/fs;
        plotData{q}=a;
    end
    result.metrics=cell2table(metrics,'VariableNames',{'Audio','Candidate','Preset','Order','DelaySamples', ...
        'DelayMs','RawPeak','SamplesOverOne','RawRms','LowCorePowerGainDb', ...
        'MidCorePowerGainDb','HighCorePowerGainDb','FlatReconstructionError','OutputSamples'});
    result.playback=cell2table(exports,'VariableNames',{'Audio','Preset','CommonScale','PlaybackPeak','Seconds'});
    result.checks=cell2table(tests,'VariableNames',{'Audio','Candidate','MaxReconstructionError','Pass'});
    result.plotData=plotData; result.publicConfig=cfg;
    writetable(result.metrics,fullfile(out,'real_audio_metrics.csv'));
    writetable(result.playback,fullfile(out,'playback_scales.csv'));
    writetable(result.checks,fullfile(out,'audio_reconstruction_checks.csv'));
    save(fullfile(out,'audio_plot_data.mat'),'plotData','-v7');
    disp(result.checks);
    disp(result.metrics(strcmp(result.metrics.Candidate,'Hamming 512'),:));
    fprintf('40 real-audio cases and 8 reconstruction cases passed.\n');
end
