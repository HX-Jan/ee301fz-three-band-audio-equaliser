function [audioMetrics, toneMetrics, windowMetrics] = run_spectrum_demo(outputDir)
%RUN_SPECTRUM_DEMO Export reference audio plots and window experiments.
cfg = project_config();
if nargin == 0
    outputDir = fullfile(cfg.root, 'docs', 'results', 'audio-analysis');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

audioMetrics = plotReferenceAudio(cfg, outputDir);
[toneMetrics, windowMetrics] = plotLeakageExperiments(cfg, outputDir);
writetable(audioMetrics, fullfile(outputDir, 'audio-metrics.csv'), 'WriteRowNames', true);
writetable(toneMetrics, fullfile(outputDir, 'tone-alignment.csv'));
writetable(windowMetrics, fullfile(outputDir, 'window-comparison.csv'));
fprintf('Audio analysis exported to %s.\n', outputDir);
end

function metrics = plotReferenceAudio(cfg, outputDir)
names = {'speech', 'music'};
labels = {'Speech | Gettysburg Address', 'Music | Funk Game Loop'};
lineColors = [0.08 0.31 0.59; 0.69 0.29 0.13];
waveFig = figure('Visible','off','Color','white','Position',[100 100 940 560]);
waveCleanup = onCleanup(@() close(waveFig));
waveLayout = tiledlayout(waveFig,2,1,'TileSpacing','compact','Padding','compact');
specFig = figure('Visible','off','Color','white','Position',[100 100 940 590]);
specCleanup = onCleanup(@() close(specFig));
specLayout = tiledlayout(specFig,2,1,'TileSpacing','compact','Padding','compact');
stats = zeros(2,7);

for i = 1:numel(names)
    [x, fsHz] = load_reference_audio(cfg, names{i});
    timeSec = (0:numel(x)-1).' / fsHz;
    ax = nexttile(waveLayout);
    plot(ax, timeSec, x, 'Color',lineColors(i,:));
    xlim(ax,[0 numel(x)/fsHz]);
    ylim(ax,1.1 * [-cfg.audio.inputPeak cfg.audio.inputPeak]);
    ylabel(ax,'Amplitude');
    title(ax,labels{i});
    grid(ax,'on');

    idx = analysis_frame_indices(numel(x), fsHz);
    frame = x(idx);
    window = hann(numel(frame),'periodic');
    fftLength = 2^nextpow2(numel(frame));
    [fHz, amplitude] = audio_amplitude_spectrum(frame, fsHz, window, fftLength);
    ax = nexttile(specLayout);
    positive = fHz > 0;
    semilogx(ax,fHz(positive),mag2db(max(amplitude(positive),1e-6)), ...
        'Color',lineColors(i,:));
    xline(ax,cfg.crossoverHz(1),':','250 Hz','LabelOrientation','horizontal');
    xline(ax,cfg.crossoverHz(2),':','2.5 kHz','LabelOrientation','horizontal');
    xlim(ax,[20 20000]);
    ylim(ax,[-100 0]);
    ylabel(ax,'Peak amplitude (dBFS)');
    title(ax,labels{i});
    grid(ax,'on');

    [psd,fPsd] = periodogram(frame, window, fftLength, fsHz);
    low = fPsd < cfg.crossoverHz(1);
    high = fPsd >= cfg.crossoverHz(2);
    bandShare = 100 * [sum(psd(low)), sum(psd(~low & ~high)), ...
        sum(psd(high))] / sum(psd);
    stats(i,:) = [numel(x)/fsHz, max(abs(x)), sqrt(mean(x.^2)), ...
        sqrt(mean(frame.^2)), bandShare];
end

xlabel(waveLayout,'Time (s)');
title(waveLayout,'Reference audio waveforms');
xlabel(specLayout,'Frequency (Hz)');
title(specLayout,'Reference audio spectra | 2.0 to 3.0 s, Hann window');
exportgraphics(waveFig,fullfile(outputDir,'reference-waveforms.png'),'Resolution',160);
exportgraphics(specFig,fullfile(outputDir,'reference-spectra.png'),'Resolution',160);
metrics = array2table(stats, 'RowNames',names, 'VariableNames', ...
    {'DurationSec','Peak','FullClipRms','FrameRms','LowPowerPct','MidPowerPct','HighPowerPct'});
end

function [toneMetrics, windowMetrics] = plotLeakageExperiments(cfg, outputDir)
signals = reference_signals(cfg);
fsHz = cfg.fsHz;
frameLengths = cfg.spectrum.frameSamples;
shortLength = frameLengths(1);
longLength = frameLengths(2);
fftLength = cfg.spectrum.plotFftLength;
toneHz = cfg.spectrum.leakageToneHz(:);
rectWindow = ones(shortLength,1);
shortHann = hann(shortLength,'periodic');
longHann = hann(longLength,'periodic');
offBinShort = signals.leakageTones(1:shortLength,2);
offBinLong = signals.leakageTones(1:longLength,2);
colors = [0.08 0.31 0.59; 0.69 0.29 0.13];

fig = figure('Visible','off','Color','white','Position',[100 100 980 940]);
figCleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig,3,1,'TileSpacing','compact','Padding','compact');
ax = nexttile(layout);
hold(ax,'on');
toneResults = zeros(numel(toneHz),3);
labels = cell(1,numel(toneHz));
for i = 1:numel(toneHz)
    x = signals.leakageTones(1:shortLength,i);
    [f,a] = audio_amplitude_spectrum(x, fsHz, rectWindow, shortLength);
    [peak,idx] = max(a);
    pxx = periodogram(x, rectWindow, shortLength, fsHz);
    otherBins = (1:numel(pxx)).' ~= idx;
    toneResults(i,:) = [f(idx), peak, 100 * sum(pxx(otherBins)) / sum(pxx)];
    binDb = mag2db(max(a,1e-6));
    visible = abs(f-toneHz(2)) <= 120 & binDb > -85;
    stem(ax,f(visible),binDb(visible),'BaseValue',-85, ...
        'Color',colors(i,:),'MarkerSize',4,'LineWidth',1);
    labels{i} = sprintf('%g Hz',toneHz(i));
end
title(ax,sprintf('A. Tone alignment | unpadded FFT, %g Hz bin spacing',fsHz/shortLength));
formatLeakageAxes(ax, toneHz(2), labels, 'Amplitude (dB re 1)');
toneMetrics = table(toneHz,toneResults(:,1),toneResults(:,2),toneResults(:,3), ...
    'VariableNames',{'ToneHz','PeakBinHz','PeakAmplitude','PowerOutsidePeakPct'});

windowInputs = {offBinShort, offBinShort, offBinLong};
windows = {rectWindow, shortHann, longHann};
windowNames = {'Rectangular'; 'Hann'; 'Hann'};
nSamples = [shortLength; shortLength; longLength];
spectrumDb = cell(3,1);
windowStats = zeros(3,2);
for i = 1:numel(windows)
    [f,a] = audio_amplitude_spectrum(windowInputs{i}, fsHz, windows{i}, fftLength);
    [peak,idx] = max(a);
    spectrumDb{i} = mag2db(max(a/peak,1e-6));
    distanceHz = abs(f-toneHz(2));
    shoulder = distanceHz >= 50 & distanceHz <= 120;
    windowStats(i,:) = [peakWidthHz(f,a,idx), max(spectrumDb{i}(shoulder))];
end

ax = nexttile(layout);
hold(ax,'on');
plot(ax,f,spectrumDb{1},'Color',colors(1,:),'LineWidth',1.2);
plot(ax,f,spectrumDb{2},'Color',colors(2,:),'LineWidth',1.2);
title(ax,sprintf('B. Window shape | %g Hz, %d samples',toneHz(2),shortLength));
formatLeakageAxes(ax, toneHz(2), {'Rectangular','Hann'}, 'Level (dB re peak)');

ax = nexttile(layout);
hold(ax,'on');
plot(ax,f,spectrumDb{2},'Color',colors(1,:),'LineWidth',1.2);
plot(ax,f,spectrumDb{3},'Color',colors(2,:),'LineWidth',1.2);
title(ax,sprintf('C. Observation length | %g Hz, Hann window',toneHz(2)));
formatLeakageAxes(ax, toneHz(2), ...
    {sprintf('%d samples',shortLength),sprintf('%d samples',longLength)}, 'Level (dB re peak)');
xlabel(layout,'Frequency (Hz)');
title(layout,'Spectral leakage and frequency resolution');
exportgraphics(fig,fullfile(outputDir,'spectral-leakage.png'),'Resolution',160);

windowMetrics = table(windowNames,nSamples,nSamples/fsHz,fsHz./nSamples, ...
    windowStats(:,1),windowStats(:,2),'VariableNames', ...
    {'Window','Samples','DurationSec','UnpaddedBinSpacingHz','WidthAtMinus3DbHz','MaxLevel50To120HzDb'});
end

function width = peakWidthHz(f, a, peakIndex)
threshold = a(peakIndex) * db2mag(-3);
left = find(a(1:peakIndex-1) < threshold,1,'last');
right = peakIndex + find(a(peakIndex+1:end) < threshold,1,'first');
leftHz = interp1(a(left:left+1),f(left:left+1),threshold);
rightHz = interp1(flip(a(right-1:right)),flip(f(right-1:right)),threshold);
width = rightHz - leftHz;
end

function formatLeakageAxes(ax, toneHz, labels, levelLabel)
xlim(ax,toneHz + [-120 120]);
ylim(ax,[-85 4]);
ylabel(ax,levelLabel);
legend(ax,labels,'Location','northeast');
grid(ax,'on');
end
