function metrics = run_equaliser_path_comparison(outputDir)
%RUN_EQUALISER_PATH_COMPARISON Compare three paths on the same reference audio.
%   Pass an output directory to save audio-path-comparison.csv.
if nargin < 1
    outputDir = tempname;
end
cfg = setup_project();
fir = design_fir_bank(cfg,cfg.fir.baselineOrder,cfg.fir.baselineWindow);
iir = design_iir_bank(cfg,cfg.iir.baselinePrototypeOrder);

audio = ["speech"; "music"];
presets = ["P2"; "P1"];
targetBand = [2; 1];
bandNames = string(cfg.bandNames(:));
methods = strings(6,1);
modes = repmat(["FIR"; "FIR"; "IIR"],2,1);
counts = zeros(6,1);
delays = zeros(6,1);
changesDb = zeros(6,1);
firRelativeError = nan(6,1);

for i = 1:numel(audio)
    x = load_reference_audio(cfg,char(audio(i)));
    gains = cfg.presetsDb(strcmp(cfg.presetNames,presets(i)),:);
    [yTime,timeInfo] = apply_equaliser(x,gains,'fir',fir,'time');
    [yFft,fftInfo] = apply_equaliser(x,gains,'fir',fir,'fft');
    [yIir,iirInfo] = apply_equaliser(x,gains,'iir',iir);
    assert(isequal(size(yTime),size(yFft),size(yIir),size(x)), ...
        'All three audio paths must return the full input length.');
    assert(all(isfinite([yTime; yFft; yIir])), 'Audio output contains invalid samples.');
    relativeError = max(abs(yTime-yFft))/max(1,max(abs(yTime)));
    assert(relativeError <= cfg.conv.normalizedErrorLimit, ...
        'FIR time/FFT output mismatch for %s: %.3g.',audio(i),relativeError);

    delay = fir.delay;
    idx = analysis_frame_indices(numel(x)-delay,cfg.fsHz);
    frames = [x(idx),yTime(idx+delay),yFft(idx+delay),yIir(idx)];
    win = hann(numel(idx),'periodic');
    power = audio_band_powers(frames,cfg.fsHz,win,2^nextpow2(numel(idx)),cfg.crossoverHz);
    band = targetBand(i);
    rows = (3*i-2):(3*i);
    changesDb(rows) = 10*log10(power(2:end,band)/power(1,band));
    methods(rows) = string({timeInfo.convMethod;fftInfo.convMethod;iirInfo.convMethod});
    counts(rows) = numel(x);
    delays(rows) = [timeInfo.delayApplied;fftInfo.delayApplied;iirInfo.delayApplied];
    firRelativeError(rows(2)) = relativeError;
end
metrics = table(repelem(audio,3),repelem(presets,3),modes,methods,counts,delays, ...
    repelem(bandNames(targetBand),3),changesDb,firRelativeError, ...
    'VariableNames',{'Audio','Preset','Mode','Method','OutputSamples','FixedDelaySamples', ...
                     'TargetBand','BandChangeDb','RelativeErrorVsFirTime'});
if ~isfolder(outputDir)
    mkdir(outputDir);
end
file = fullfile(outputDir,'audio-path-comparison.csv');
writetable(metrics,file,'Encoding','UTF-8');
fprintf('Audio path comparison saved to %s\n',file);
end
