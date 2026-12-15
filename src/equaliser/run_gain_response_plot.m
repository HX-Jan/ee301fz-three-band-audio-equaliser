function results = run_gain_response_plot(outputDir)
%RUN_GAIN_RESPONSE_PLOT 成员 6：不同增益设置的整机频响对比图（报告/视频用）
%   按组合公式叠加"复数"频响：Htot = Href + (gL-1)HL + (gM-1)HM + (gH-1)HH
%     FIR: Href = exp(-j*w*D)（延迟参考支路）；IIR: Href = 1。
%   对 P1–P4 各画一条整机幅频曲线（P0 为全平 0 dB 直线），
%   标注 250 / 2500 Hz 设计分界与 100 / 1000 / 6000 Hz 验收频点，
%   并打印每个预设在这三个频点的"目标 dB vs 实测 dB"。
%
%   运行（仓库根目录）：cfg = setup_project();
%                        run_gain_response_plot   % 默认输出 docs/results/member-6

cfg = setup_project();
if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'member-6');
end
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

bankFIR = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
bankIIR = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);

fGrid = logspace(log10(20), log10(20000), 2400);
w = 2*pi*fGrid/cfg.fsHz;
anchors = cfg.eval.anchorHz;
colors = lines(4);

% ---------- 计算机整机复数频响 ----------
nP = numel(cfg.presetNames);
Htot = struct('fir', zeros(numel(fGrid), nP), 'iir', zeros(numel(fGrid), nP));
for p = 1:nP
    g = 10.^(cfg.presetsDb(p,:) / 20);   % [gL gM gH]
    % FIR 分支
    H1 = freqz(bankFIR.low , 1, w);
    H2 = freqz(bankFIR.mid , 1, w);
    H3 = freqz(bankFIR.high, 1, w);
    HrefF = exp(-1j*w*bankFIR.delay);
    Htot.fir(:,p) = HrefF + (g(1)-1)*H1 + (g(2)-1)*H2 + (g(3)-1)*H3;
    % IIR 分支（计入 zp2sos 整体增益）：SOS -> 传递函数，避免 freqz 歧义
    H1 = bankIIR.low.gain  * iir_branch_response(bankIIR.low , w);
    H2 = bankIIR.mid.gain  * iir_branch_response(bankIIR.mid , w);
    H3 = bankIIR.high.gain * iir_branch_response(bankIIR.high, w);
    Htot.iir(:,p) = 1 + (g(1)-1)*H1 + (g(2)-1)*H2 + (g(3)-1)*H3;
end

% ---------- 打印三个验收频点：目标 vs 实测 ----------
fprintf('== 整机频响验收频点（目标 vs 实测 dB）==\n');
for p = 2:nP   % P1–P4（P0 为全平）
    for a = anchors
        if a < cfg.crossoverHz(1)
            tgt = cfg.presetsDb(p,1);
        elseif a <= cfg.crossoverHz(2)
            tgt = cfg.presetsDb(p,2);
        else
            tgt = cfg.presetsDb(p,3);
        end
        [~, ia] = min(abs(fGrid - a));
        mF = 20*log10(abs(Htot.fir(ia,p)));
        mI = 20*log10(abs(Htot.iir(ia,p)));
        fprintf('%-3s @ %5g Hz | 目标 %+3d dB | FIR %+6.2f dB (偏差 %+5.2f) | IIR %+6.2f dB (偏差 %+5.2f)\n', ...
            cfg.presetNames{p}, a, tgt, mF, mF-tgt, mI, mI-tgt);
    end
end

% ---------- 画图 ----------
fig = figure('Visible', 'off', 'Position', [100 100 900 620]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
modeTags = {'FIR', 'IIR'};
for m = 1:2
    ax = nexttile(tl);
    hold(ax, 'on');
    for p = 2:nP
        HdB = 20*log10(abs(Htot.(lower(modeTags{m}))(:,p)));
        semilogx(ax, fGrid, HdB, 'LineWidth', 1.2, 'Color', colors(p-1,:), ...
            'DisplayName', sprintf('%s [%+d %+d %+d]', cfg.presetNames{p}, cfg.presetsDb(p,1:3)));
    end
    for xc = cfg.crossoverHz
        xline(ax, xc, '--', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
        text(ax, xc*1.05, ax.YLim(2)-1, sprintf('%g Hz', xc), 'Color', [0.4 0.4 0.4]);
    end
    for a = anchors
        xline(ax, a, ':', 'Color', [0.8 0.8 0.8], 'HandleVisibility', 'off');
    end
    hold(ax, 'off');
    grid(ax, 'on');
    xlim(ax, [20 20000]);
    ylim(ax, [-15 15]);
    ylabel(ax, '幅度 (dB)');
    title(ax, sprintf('整机频响 — %s（复数叠加，含相位影响）', modeTags{m}));
    legend(ax, 'Location', 'best');
end
xlabel(tl, '频率 (Hz)');
pngFile = fullfile(outputDir, 'gain-response-comparison.png');
exportgraphics(fig, pngFile, 'Resolution', 150);
close(fig);

results.figure = pngFile;
fprintf('\n对比图已保存：%s\n', pngFile);
end

function H = iir_branch_response(branch, w)
%IIR_BRANCH_RESPONSE 单支路复数频响：zp2sos 的 SOS 先转传递函数再求 freqz
[b, a] = sos2tf(branch.sos);
H = freqz(b, a, w);
H = H(:);
end
