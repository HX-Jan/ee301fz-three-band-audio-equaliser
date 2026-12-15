function plot_candidates_compare(outDir)
%PLOT_CANDIDATES_COMPARE 7 个候选同台对比:落选理由的可视化
%   上图:FIR 各候选的中频(带通)分支幅频响应 —— 阶数越高过渡带越窄;
%   下图:IIR 各候选的整机 P1(低音+6 dB)在 250 Hz 交界附近 —— 阶数越高凹陷越深。
%   仅重算频响(不涉及计时),输出 docs/results/evaluation/matlab/candidates-compare.png
%
%   运行:cfg = setup_project(); plot_candidates_compare();
%   或    plot_candidates_compare(fullfile(tempdir, 'ee301fz-eval'));
if nargin < 1 || isempty(outDir)
    here = fileparts(mfilename('fullpath'));            % .../src/evaluation
    outDir = fullfile(fileparts(fileparts(here)), ...
        'docs', 'results', 'evaluation', 'matlab');
end
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
cfg = setup_project();
gridHz = unique([logspace(log10(20), log10(20000), 3000), cfg.crossoverHz]).';

fig = figure('Visible', 'off', 'Position', [80 80 640 540]);

% ---- (a) FIR 候选:中频(带通)分支 ----
subplot(2, 1, 1); hold on;
firSpec = { ...
    256,  'hamming', [0.85 0.33 0.10], '-'; ...
    512,  'hamming', [0.00 0.45 0.74], '-'; ...
    1024, 'hamming', [0.47 0.67 0.19], '-'; ...
    512,  'hann',    [0.45 0.45 0.45], ':'};
leg = cell(1, size(firSpec, 1));
for r = 1:size(firSpec, 1)
    bank = design_fir_bank(cfg, firSpec{r, 1}, firSpec{r, 2});
    H = firRespH(bank.mid, gridHz, cfg.fsHz);
    plot(gridHz, 20 * log10(abs(H) + realmin), firSpec{r, 4}, ...
        'Color', firSpec{r, 3}, 'LineWidth', 1.1);
    leg{r} = sprintf('%s %d 阶', firSpec{r, 2}, firSpec{r, 1});
end
set(gca, 'XScale', 'log');
xlim([20 20000]); ylim([-90 6]);
for e = cfg.crossoverHz
    xline(e, '--', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
end
grid on;
xlabel('频率 (Hz)'); ylabel('幅度 (dB)');
title('FIR 候选:中频(带通)分支 —— 阶数越高过渡带越窄');
legend(leg, 'Location', 'southeast', 'FontSize', 7);

% ---- (b) IIR 候选:整机 P1 在低频交界附近 ----
subplot(2, 1, 2); hold on;
fz = logspace(log10(80), log10(1500), 1500);
iirSpec = {2, [0.00 0.45 0.74]; 3, [0.85 0.33 0.10]; 4, [0.75 0.00 0.00]};
for r = 1:size(iirSpec, 1)
    n = iirSpec{r, 1};
    bank = design_iir_bank(cfg, n);
    Hlow = iirRespH(bank.low, fz, cfg.fsHz);
    Heq = 1 + (10^(6/20) - 1) * Hlow;                   % P1: 只有低音旋钮非零
    plot(fz, 20 * log10(abs(Heq) + realmin), '-', ...
        'Color', iirSpec{r, 2}, 'LineWidth', 1.2);
    v250 = 20 * log10(abs(1 + (10^(6/20) - 1) * ...
        iirRespH(bank.low, 250, cfg.fsHz)));
    text(258, v250, sprintf(' %d 阶: %.1f dB', n, v250), ...
        'FontSize', 8, 'Color', iirSpec{r, 2});
end
xline(250, '--', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
set(gca, 'XScale', 'log');
xlim([80 1500]);
grid on;
xlabel('频率 (Hz)'); ylabel('整机增益 (dB)');
title('IIR 候选:整机 P1(低音+6 dB)在 250 Hz 交界 —— 阶数越高凹陷越深');
legend({'原型 2 阶', '原型 3 阶', '原型 4 阶'}, 'Location', 'northwest', 'FontSize', 7);

exportgraphics(fig, fullfile(outDir, 'candidates-compare.png'), 'Resolution', 200);
close(fig);
fprintf('  -> candidates-compare.png\n');
end

function H = firRespH(b, fHz, fsHz)
z = exp(-1i * 2 * pi * fHz(:) / fsHz);
H = polyval(b(end:-1:1), z);
end

function H = iirRespH(branch, fHz, fsHz)
z = exp(-1i * 2 * pi * fHz(:) / fsHz);
qP = [ones(size(z)), z, z.^2];
H = branch.gain * prod((qP * branch.sos(:, 1:3).') ./ (qP * branch.sos(:, 4:6).'), 2);
end
