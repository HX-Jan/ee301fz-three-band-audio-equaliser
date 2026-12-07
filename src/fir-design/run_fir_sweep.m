function result = run_fir_sweep(cfg, outputDir)
%RUN_FIR_SWEEP Generate all plan candidates, actual measurements and exports.
% result = run_fir_sweep(cfg, outputDir)
% Figure export is separate: plot_fir_results(result, figureDir).
    if nargin<1 || isempty(cfg), cfg=project_config(); end
    if isfield(cfg,'fsHz'), cfg=fir_public_config(cfg); end
    if nargin<2
        packageRoot=fileparts(fileparts(fileparts(mfilename('fullpath'))));
        outputDir=fullfile(packageRoot,'docs','results','fir-design','matlab');
    end
    if ~exist(outputDir,'dir'), mkdir(outputDir); end
    specs={256,'hamming';512,'hamming';1024,'hamming';512,'hann'};
    labels={'Hamming 256','Hamming 512','Hamming 1024','Hann 512'};
    banks=cell(4,1); analyses=cell(4,1);
    summary=cell(0,12); points=cell(0,8); core=cell(0,8); transitions=cell(0,5);
    bandNames={'Low','Mid','High'};
    for c=1:4
        b=design_fir_bank(cfg,specs{c,1},specs{c,2});
        a=analyse_fir_bank(b,cfg);
        banks{c}=b; analyses{c}=a;
        coreValues=a.coreMeanAbsErrorDb(2:end,:);
        summary(end+1,:)={labels{c},b.order,b.order+1,b.window,b.delay, ...
            1000*b.delay/cfg.Fs,a.maxPointErrorDb,mean(coreValues,'all'), ...
            max(a.coreMaxAbsErrorDb(2:end,:),[],'all'), ...
            a.transitionHz(1,3),a.transitionHz(2,3),a.pointPass}; %#ok<AGROW>
        for p=1:5
            for j=1:3
                points(end+1,:)={labels{c},cfg.presetNames{p},bandNames{j}, ...
                    cfg.markerHz(j),cfg.presetsDb(p,j),a.markerMeasuredDb(p,j), ...
                    a.pointErrorDb(p,j),abs(a.pointErrorDb(p,j))<=cfg.pointToleranceDb}; %#ok<AGROW>
                if p>1
                    core(end+1,:)={labels{c},cfg.presetNames{p},bandNames{j}, ...
                        cfg.coreBandsHz(j,1),cfg.coreBandsHz(j,2), ...
                        cfg.presetsDb(p,j),a.coreMeanAbsErrorDb(p,j),a.coreMaxAbsErrorDb(p,j)}; %#ok<AGROW>
                end
            end
        end
        for j=1:2
            transitions(end+1,:)={labels{c},cfg.crossoverHz(j), ...
                a.transitionHz(j,1),a.transitionHz(j,2),a.transitionHz(j,3)}; %#ok<AGROW>
        end
        ct=table((0:b.order).',b.low,b.mid,b.high,b.delta, ...
            'VariableNames',{'Sample','Low','Mid','High','DelayedImpulse'});
        writetable(ct,fullfile(outputDir,sprintf('coefficients_%s_%d.csv',b.window,b.order)));
    end
    result.cfg=cfg;
    result.banks=banks;
    result.analyses=analyses;
    result.labels=labels;
    result.summary=cell2table(summary,'VariableNames',{'Candidate','Order','Taps','Window', ...
        'DelaySamples','DelayMs','MaxPointErrorDb','MeanCoreErrorDb','MaxCoreErrorDb', ...
        'LowTransitionWidthHz','HighTransitionWidthHz','PointPass'});
    result.pointErrors=cell2table(points,'VariableNames',{'Candidate','Preset','Band', ...
        'FrequencyHz','TargetDb','MeasuredDb','ErrorDb','Pass'});
    result.coreErrors=cell2table(core,'VariableNames',{'Candidate','Preset','Band', ...
        'StartHz','EndHz','TargetDb','MeanAbsErrorDb','MaxAbsErrorDb'});
    result.transitions=cell2table(transitions,'VariableNames',{'Candidate','CrossoverHz', ...
        'Amplitude90Hz','Amplitude10Hz','WidthHz'});
    result.checks=verify_fir_module(cfg);
    result.environment.MATLAB=version;
    result.environment.SignalToolbox=ver('signal');
    result.environment.Computer=computer;
    result.environment.Generated=char(datetime('now','Format','yyyy-MM-dd HH:mm:ss'));
    writetable(result.summary,fullfile(outputDir,'candidate_summary.csv'));
    writetable(result.pointErrors,fullfile(outputDir,'point_errors.csv'));
    writetable(result.coreErrors,fullfile(outputDir,'core_errors.csv'));
    writetable(result.transitions,fullfile(outputDir,'transition_metrics.csv'));
    writetable(result.checks,fullfile(outputDir,'verification.csv'));
    fid=fopen(fullfile(outputDir,'config.json'),'w','n','UTF-8');
    cleanup=onCleanup(@()fclose(fid));
    fprintf(fid,'%s',jsonencode(cfg,'PrettyPrint',true));
    save(fullfile(outputDir,'fir_results.mat'),'result','-v7');
    baseline=banks{2};
    save(fullfile(outputDir,'fir_baseline.mat'),'baseline','cfg','-v7');
    save(fullfile(outputDir,'fir_candidates.mat'),'banks','labels','cfg','-v7');
    % Compact numeric MAT export for optional publication rendering in Python.
    frequencyHz=cfg.frequencyHz;
    branchResponse=cat(3,analyses{1}.branchResponse,analyses{2}.branchResponse, ...
        analyses{3}.branchResponse,analyses{4}.branchResponse);
    phaseRad=cat(3,analyses{1}.phaseRad,analyses{2}.phaseRad,analyses{3}.phaseRad,analyses{4}.phaseRad);
    groupDelaySamples=cat(3,analyses{1}.groupDelaySamples,analyses{2}.groupDelaySamples, ...
        analyses{3}.groupDelaySamples,analyses{4}.groupDelaySamples);
    eqDb=cat(3,analyses{1}.eqDb,analyses{2}.eqDb,analyses{3}.eqDb,analyses{4}.eqDb);
    save(fullfile(outputDir,'figure_data.mat'),'frequencyHz','branchResponse', ...
        'phaseRad','groupDelaySamples','eqDb','-v7');
    disp(result.summary);
    fprintf('Numerical checks: %d / %d passed.\n',sum(result.checks.Pass),height(result.checks));
end
