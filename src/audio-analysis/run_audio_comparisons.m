function [figurePaths, summary] = run_audio_comparisons(firBank, iirBank, outputDir)
%RUN_AUDIO_COMPARISONS Export the two planned audio cases and band measurements.
if exist('apply_equaliser','file') ~= 2
    error('EE301FZ:MissingEqualiser', 'Add the team apply_equaliser module to the MATLAB path.');
end
cfg = project_config();
if nargin < 3
    outputDir = fullfile(cfg.root, 'docs', 'results', 'audio-analysis', 'equaliser-comparison');
end

audio = ["speech"; "music"];
presets = ["P2"; "P1"];
modes = repmat(["FIR"; "IIR"], numel(audio), 1);
values = zeros(numel(modes),5);
figurePaths = strings(numel(audio),1);

for i = 1:numel(audio)
    x = load_reference_audio(cfg, char(audio(i)));
    gainDb = cfg.presetsDb(strcmp(cfg.presetNames,presets(i)),:);
    yFir = apply_equaliser(x, gainDb, 'fir', firBank);
    yIir = apply_equaliser(x, gainDb, 'iir', iirBank);
    [path, bandChangesDb] = compare_reference_audio(char(audio(i)), ...
        char(presets(i)), yFir, yIir, firBank.delay, outputDir);
    figurePaths(i) = path;
    rawOutputs = [yFir, yIir];
    rows = (2*i-1):(2*i);
    values(rows,:) = [bandChangesDb, max(abs(rawOutputs),[],1).', ...
        sum(abs(rawOutputs)>1,1).'];
end

summary = table(repelem(audio,2), repelem(presets,2), modes, ...
    values(:,1), values(:,2), values(:,3), values(:,4), values(:,5), ...
    'VariableNames',{'Audio','Preset','Mode','LowChangeDb','MidChangeDb', ...
    'HighChangeDb','FullClipPeak','SamplesOverFullScale'});
writetable(summary, fullfile(outputDir,'comparison-metrics.csv'));
end
