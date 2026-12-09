function [figurePaths, summary] = run_audio_comparisons(firBank, iirBank, outputDir, exportListening)
%RUN_AUDIO_COMPARISONS Export the two planned audio cases and band measurements.
% Pass true as the fourth argument to also write matched listening WAVs.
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

if nargin < 4
    exportListening = false;
end
validateattributes(exportListening, {'logical'}, {'scalar'}, mfilename, 'exportListening');
if exportListening
    listeningDir = fullfile(outputDir, 'listening');
    if ~isfolder(listeningDir)
        mkdir(listeningDir);
    end
    clipModes = ["original","fir","iir"];
    clipPeaks = zeros(numel(audio),1);
    clipScales = ones(numel(audio),1);
end

for i = 1:numel(audio)
    x = load_reference_audio(cfg, char(audio(i)));
    gainDb = cfg.presetsDb(strcmp(cfg.presetNames,presets(i)),:);
    yFir = apply_equaliser(x, gainDb, 'fir', firBank);
    yIir = apply_equaliser(x, gainDb, 'iir', iirBank);
    [path, bandChangesDb, frames] = compare_reference_audio(char(audio(i)), ...
        char(presets(i)), yFir, yIir, firBank.delay, outputDir);
    figurePaths(i) = path;
    rawOutputs = [yFir, yIir];
    rows = (2*i-1):(2*i);
    values(rows,:) = [bandChangesDb, max(abs(rawOutputs),[],1).', ...
        sum(abs(rawOutputs)>1,1).'];

    if exportListening
        clipPeaks(i) = max(abs(frames),[],'all');
        if clipPeaks(i) > cfg.audio.playbackPeakLimit
            clipScales(i) = cfg.audio.playbackPeakLimit / clipPeaks(i);
        end
        for j = 1:numel(clipModes)
            filename = sprintf('%s-%s-%s.wav',audio(i),lower(presets(i)),clipModes(j));
            audiowrite(fullfile(listeningDir,filename), frames(:,j)*clipScales(i), ...
                cfg.fsHz,'BitsPerSample',cfg.audio.bitsPerSample);
        end
    end
end

summary = table(repelem(audio,2), repelem(presets,2), modes, ...
    values(:,1), values(:,2), values(:,3), values(:,4), values(:,5), ...
    'VariableNames',{'Audio','Preset','Mode','LowChangeDb','MidChangeDb', ...
    'HighChangeDb','FullClipPeak','SamplesOverFullScale'});
writetable(summary, fullfile(outputDir,'comparison-metrics.csv'));
if exportListening
    listening = table(audio, presets, clipPeaks, clipScales, ...
        'VariableNames',{'Audio','Preset','PeakBeforeScaling','ScaleApplied'});
    writetable(listening, fullfile(listeningDir,'clip-info.csv'));
end
end
