function [figurePath, bandChangesDb, frames] = compare_reference_audio(kind, preset, yFir, yIir, firDelaySamples, outputDir)
%COMPARE_REFERENCE_AUDIO Export a matched original/FIR/IIR comparison.
% bandChangesDb has FIR and IIR rows, each measured against the original.
% frames contains the original, delay-aligned FIR and IIR columns shown in the plot.
cfg = project_config();
kind = validatestring(kind, {'speech','music'});
preset = validatestring(preset, cfg.presetNames);
if nargin < 6
    outputDir = fullfile(cfg.root, 'docs', 'results', 'audio-analysis');
end

[x, fsHz] = load_reference_audio(cfg, kind);
validateattributes(yFir, {'double'}, {'real','finite','size',size(x)});
validateattributes(yIir, {'double'}, {'real','finite','size',size(x)});
validateattributes(firDelaySamples, {'numeric'}, ...
    {'real','finite','integer','scalar','nonnegative','<',numel(x)});

% Delay alignment is for these comparison plots only.
idx = analysis_frame_indices(numel(x)-firDelaySamples, fsHz);
frames = [x(idx), yFir(idx+firDelaySamples), yIir(idx)];
window = hann(numel(idx),'periodic');
fftLength = 2^nextpow2(numel(idx));
if nargout > 1
    bandPowers = audio_band_powers(frames, fsHz, window, fftLength, cfg.crossoverHz);
    bandChangesDb = pow2db(bandPowers(2:3,:) ./ bandPowers(1,:));
end
timeSec = (idx-1) / fsHz;
labels = {'Original','FIR, delay aligned','IIR'};
gainDb = cfg.presetsDb(strcmp(preset,cfg.presetNames),:);

if ~isfolder(outputDir)
    mkdir(outputDir);
end
fig = figure('Visible','off','Color','white','Position',[100 100 950 630]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
color = [0.27 0.29 0.31; 0.08 0.31 0.59; 0.69 0.29 0.13];

ax = nexttile(layout);
colororder(ax,color);
hold(ax,'on');
curves = plot(ax,timeSec,frames);
curves(2).LineStyle = '--';
curves(3).LineStyle = ':';
xlim(ax,[timeSec(1), timeSec(end)+1/fsHz]);
xlabel(ax,'Time (s)');
ylabel(ax,'Amplitude');
legend(ax,labels,'Location','best');
grid(ax,'on');

ax = nexttile(layout);
colororder(ax,color);
hold(ax,'on');
styles = {'-','--',':'};
for i = 1:size(frames,2)
    [f,a] = audio_amplitude_spectrum(frames(:,i), fsHz, window, fftLength);
    semilogx(ax,f(2:end),mag2db(max(a(2:end),1e-6)),styles{i});
end
set(ax,'XScale','log');
xlim(ax,[20 20000]);
xline(ax,cfg.crossoverHz,':','HandleVisibility','off');
xlabel(ax,'Frequency (Hz)');
ylabel(ax,'Peak amplitude (dBFS)');
legend(ax,labels,'Location','best');
grid(ax,'on');
title(layout,sprintf('%s | %s [%+g, %+g, %+g] dB | 2.0 to 3.0 s',kind,preset,gainDb));

figurePath = fullfile(outputDir,sprintf('%s-%s-equaliser-comparison.png',kind,lower(preset)));
exportgraphics(fig,figurePath,'Resolution',160);
end
