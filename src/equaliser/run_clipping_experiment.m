function results = run_clipping_experiment(outputDir)
%RUN_CLIPPING_EXPERIMENT 成员 6：削波与余量处理实验（执行计划 12 月 15 日）
%   RESULTS = RUN_CLIPPING_EXPERIMENT(OUTPUTDIR) 分两部分：
%
%   1) 预设批处理：P0–P4 × 语音/音乐 × FIR/IIR（20 组）。
%      每组记录处理函数的原始峰值 peakAbs 与超满刻度样点数 numOverFullScale，
%      写入 clipping-summary.csv；并校验 P0（全平）不会触发余量处理。
%
%   2) 削波压力单音（cfg.stress：100 Hz、输入峰值 0.95、低频 +12 dB）× FIR/IIR：
%      用 MAT 保存原始浮点输出 y、采样率 fsHz 与 info，供数值评测。
%      clip WAV 用于故意硬削波演示，margin WAV 用于余量播放验证。
%      自动验证余量版峰值不超过 0.99，并导出对比图 clipping-comparison.png。
%
%   运行（仓库根目录，先 addpath）：
%      cfg = setup_project();
%      run_clipping_experiment          % 默认输出 docs/results/member-6

cfg = setup_project();
if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'member-6');
end
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

speech  = load_reference_audio(cfg, 'speech');
music   = load_reference_audio(cfg, 'music');
signals = reference_signals(cfg);
bankFIR = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
bankIIR = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);

% ---------- 1. 预设批处理 P0–P4 × 语音/音乐 × FIR/IIR ----------
nRows = numel(cfg.presetNames) * 2 * 2;
audioName  = strings(nRows, 1);
modeName   = strings(nRows, 1);
presetName = strings(nRows, 1);
gainDb     = zeros(nRows, 3);
peakAbs    = zeros(nRows, 1);
numOver    = zeros(nRows, 1);
r = 0;
for srcIdx = 1:2
    if srcIdx == 1
        x = speech; srcName = "speech";
    else
        x = music;  srcName = "music";
    end
    for modeIdx = 1:2
        if modeIdx == 1
            mode = "fir"; modeTag = "FIR"; bank = bankFIR;
        else
            mode = "iir"; modeTag = "IIR"; bank = bankIIR;
        end
        for p = 1:numel(cfg.presetNames)
            [~, info] = apply_equaliser(x, cfg.presetsDb(p,:), mode, bank);
            r = r + 1;
            audioName(r)  = srcName;
            modeName(r)   = modeTag;
            presetName(r) = string(cfg.presetNames{p});
            gainDb(r,:)   = cfg.presetsDb(p,:);
            peakAbs(r)    = info.peakAbs;
            numOver(r)    = info.numOverFullScale;
        end
    end
end
summaryFile = fullfile(outputDir, 'clipping-summary.csv');
T = table(audioName, modeName, presetName, ...
    gainDb(:,1), gainDb(:,2), gainDb(:,3), peakAbs, numOver, ...
    'VariableNames', {'audio','mode','preset','gainLowDb','gainMidDb','gainHighDb', ...
                      'peakAbs','numOverFullScale'});
writetable(T, summaryFile);

% P0 是全平预设：正常音频不应触发余量处理
p0peak = peakAbs(presetName == "P0");
assert(all(p0peak <= cfg.audio.playbackPeakLimit), ...
    'P0 出现峰值 %.3f > %.2f，请检查处理链路', max(p0peak), cfg.audio.playbackPeakLimit);
fprintf('[通过] P0 峰值最大 %.3f <= %.2f：正常音频不触发余量处理\n', ...
    max(p0peak), cfg.audio.playbackPeakLimit);
fprintf('       批处理表已写入 %s（20 行）\n', summaryFile);

% ---------- 2. 削波压力单音 × FIR/IIR ----------
results = struct('summaryFile', summaryFile);
for modeIdx = 1:2
    if modeIdx == 1
        mode = "fir"; modeTag = "FIR"; tag = 'fir'; bank = bankFIR;
    else
        mode = "iir"; modeTag = "IIR"; tag = 'iir'; bank = bankIIR;
    end
    [y, info] = apply_equaliser(signals.stressTone, cfg.stress.gainDb, mode, bank);

    yClip   = max(-1, min(1, y));                                  % 故意硬削波（演示）
    scale   = min(1, cfg.audio.playbackPeakLimit / info.peakAbs);
    yMargin = y * scale;                                           % 整段等比缩到 0.99

    assert(info.numOverFullScale > 0, ...
        '%s 压力例未出现超满刻度样点，检查输入峰值是否为 0.95', modeTag);
    assert(max(abs(yMargin)) <= cfg.audio.playbackPeakLimit + 1e-12, ...
        '%s 余量版峰值 %.4f 超过 %.2f', modeTag, max(abs(yMargin)), cfg.audio.playbackPeakLimit);

    fsHz = cfg.fsHz;
    save(fullfile(outputDir, sprintf('stress-%s-raw.mat', tag)), 'y', 'fsHz', 'info');
    audiowrite(fullfile(outputDir, sprintf('stress-%s-clip.wav',   tag)), yClip,   cfg.fsHz, 'BitsPerSample', 16);
    audiowrite(fullfile(outputDir, sprintf('stress-%s-margin.wav', tag)), yMargin, cfg.fsHz, 'BitsPerSample', 16);
    fprintf('[%s] 峰值 %.3f，超满刻度 %d/%d 点，余量倍率 %.4f；原始 MAT 和两种播放 WAV 已保存\n', ...
        modeTag, info.peakAbs, info.numOverFullScale, numel(y), scale);

    results.(tag) = struct('peakAbs', info.peakAbs, ...
        'numOverFullScale', info.numOverFullScale, 'marginScale', scale);
    if modeIdx == 1
        plotData = struct('yRaw', y, 'yClip', yClip, 'yMargin', yMargin, ...
            'scale', scale, 'fs', cfg.fsHz);
    end
end

% ---------- 3. 削波对比图（FIR 压力例，0.02–0.03 秒局部）----------
fig = figure('Visible', 'off', 'Position', [100 100 900 620]);
tl = tiledlayout(fig, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
data   = {plotData.yRaw, plotData.yClip, plotData.yMargin};
labels = {'原始输出（数值评测用）', ...
          '硬削波版（演示削波听感）', ...
          sprintf('余量版（整段等比 x%.4f，峰值 <= 0.99）', plotData.scale)};
idx = round(0.02*plotData.fs)+1 : round(0.03*plotData.fs);
t = (idx-1) / plotData.fs;
for k = 1:3
    nexttile(tl);
    plot(t, data{k}(idx), 'b-');
    hold on;
    yline( 1, '--');  yline(-1, '--');
    peak = 1.05 * max(1,max(abs(data{k})));
    ylim([-peak peak]); grid on;
    ylabel('幅度'); title(labels{k});
end
xlabel(tl, '时间（秒）');
title(tl, sprintf('削波压力单音：FIR，%g Hz，输入峰值 %.2f，增益 [%+d %+d %+d] dB', ...
    cfg.stress.toneHz, cfg.stress.inputPeak, cfg.stress.gainDb(1), ...
    cfg.stress.gainDb(2), cfg.stress.gainDb(3)));
pngFile = fullfile(outputDir, 'clipping-comparison.png');
exportgraphics(fig, pngFile, 'Resolution', 150);
close(fig);
results.comparisonFigure = pngFile;

fprintf('\n全部结果已写入 %s\n', outputDir);
end
