function app_vs_eval_check(outDir)
%APP_VS_EVAL_CHECK R4 App 实测对账:用三音测试信号驱动演示程序,
%   与评测预测值(docs/results/evaluation/matlab/anchor-gains.csv)逐项对账。
%   三音 = 100 Hz + 1000 Hz + 6000 Hz 纯音等幅叠加(48 kHz, 4 s):
%   整数周期采样, DFT 投影测增益无泄漏。
%   另测滤波延迟(xcorr 峰值)与载入/重处理耗时(含绘图, 上界)。
%
%   运行:cfg = setup_project(); app_vs_eval_check();
%   输出 docs/results/app-vs-eval/{app-vs-eval-check.csv, app-check-delay-timing.csv}
%
%   口径说明:
%   - App 的 FIR 输出默认已补偿 256 样点物理延迟, 故 xcorr 延迟为 0;
%     评测表记录的 5.33 ms 为补偿前的物理延迟, 两种口径均有效且分列。
%   - IIR 级联 P4 的 xcorr 峰值为负, 与成员 3 记录的中频负群延迟一致, 系统仍因果。
%   - App 的串联 IIR(iir-cascade, 带 Q)为另一架构, 不与并联评测对账。

here = fileparts(mfilename('fullpath'));                % .../Project/src/evaluation
root = fileparts(fileparts(here));                      % .../Project
evid = fullfile(root, 'docs', 'results', 'evaluation', 'matlab');
if nargin < 1 || isempty(outDir)
    out = fullfile(root, 'docs', 'results', 'app-vs-eval');
else
    out = outDir;
end
if ~exist(out, 'dir'); mkdir(out); end
addpath(root);                                          % 保证 setup_project 可解析
cd(root); setup_project();
cfg = project_config();
fs = cfg.fsHz;

% ---- 1. 合成三音测试信号 ----
t = (0:fs*4-1)'/fs;
x = 0.3 * (sin(2*pi*100*t) + sin(2*pi*1000*t) + sin(2*pi*6000*t));
nf = round(0.005*fs);
fade = [linspace(0,1,nf)'; ones(numel(t)-2*nf,1); linspace(1,0,nf)'];
x = x .* fade;
wavfile = fullfile(out, 't3tone.wav');
audiowrite(wavfile, x, fs, 'BitsPerSample', 16);
fprintf('三音测试信号已生成: %s\n', wavfile);

% ---- 2. 启动隐藏 App 并载入 ----
fig = run_equaliser_demo('off');
api = fig.UserData;
fprintf('App 启动 OK(隐藏界面)\n');
tLoad = timeit(@() api.loadAudio(wavfile));
api.loadAudio(wavfile);
dur = getByTag(fig, 'listen'); dur.Value = 'full'; fire(dur);
smp = api.samples();
fprintf('载入完成: %d 样本 x %d 列 | loadAudio 耗时(含处理与绘图, 上界) %.1f ms\n', ...
    size(smp, 1), size(smp, 2), tLoad * 1000);

anchors = [100 1000 6000];
bands = {'low', 'mid', 'high'};
G = cfg.presetsDb;
T = readtable(fullfile(evid, 'anchor-gains.csv'));

rows = struct('Config', {}, 'Preset', {}, 'Band', {}, 'FreqHz', {}, ...
    'TargetDb', {}, 'EvalPredictedDb', {}, 'AppMeasuredDb', {}, ...
    'AbsDiffVsEvalDb', {}, 'ErrVsTargetDb', {}, 'PassSpec', {}, 'PassConsistency', {});
meta = struct('Config', {}, 'Preset', {}, 'DelaySamples', {}, 'DelayMs', {}, 'ReprocessMsUpper', {});

% 每行: mode设置值, 显示名, 窗设置值, 窗下拉Tag, 阶设置值, 阶下拉Tag, 阶数值
cfgs = { ...
    'fir',         'FIR hamming 512 阶', 'hamming', 'window',    512, 'order',     512; ...
    'iir',         'IIR 并联 原型 2 阶', '',        'prototype', 2,   'prototype', 2};

for ci = 1:size(cfgs, 1)
    modeVal = cfgs{ci, 1}; label = cfgs{ci, 2};
    winVal = cfgs{ci, 3}; winTag = cfgs{ci, 4};
    setVal = cfgs{ci, 5}; setTag = cfgs{ci, 6}; numVal = cfgs{ci, 7};

    m = getByTag(fig, 'mode'); m.Value = modeVal; fire(m);
    if ~isempty(winVal)
        w = getByTag(fig, winTag); w.Value = winVal; fire(w);
    end
    sv = getByTag(fig, setTag); sv.Value = setVal; fire(sv);

    for pIdx = 1:5
        pname = sprintf('P%d', pIdx - 1);
        pd = getByTag(fig, 'preset'); pd.Value = pname;
        tt = timeit(@() fire(pd));              % 重处理耗时(含绘图, 上界)
        smp = api.samples();
        n = size(smp, 1);
        x = double(smp(:, 1)); p = double(smp(:, 2));
        d = xcorrDelay(p, x, 600);
        meta(end+1) = struct('Config', label, 'Preset', pname, ...
            'DelaySamples', d, 'DelayMs', d / fs * 1000, 'ReprocessMsUpper', tt * 1000); %#ok<AGROW>
        for k = 1:3
            f = anchors(k);
            gx = toneGain(x, f, fs); gp = toneGain(p, f, fs);
            gApp = 20 * log10(gp / gx);
            target = G(pIdx, k);
            pred = evalPredicted(T, modeVal, pname, bands{k});
            diffDb = abs(gApp - pred);
            rows(end+1) = struct('Config', label, 'Preset', pname, ...
                'Band', bands{k}, 'FreqHz', f, 'TargetDb', target, ...
                'EvalPredictedDb', pred, 'AppMeasuredDb', gApp, ...
                'AbsDiffVsEvalDb', diffDb, 'ErrVsTargetDb', gApp - target, ...
                'PassSpec', abs(gApp - target) <= 1.5, 'PassConsistency', diffDb <= 0.3); %#ok<AGROW>
        end
        fprintf('%s %s: 最大|App-评测| = %.3f dB | xcorr延迟 %d 样点\n', ...
            label, pname, max([rows(end-2:end).AbsDiffVsEvalDb]), d);
    end
end

% ---- 3. 写出结果 ----
Tres = struct2table(rows);
Tm = struct2table(meta);
writetable(Tres, fullfile(out, 'app-vs-eval-check.csv'));
writetable(Tm, fullfile(out, 'app-check-delay-timing.csv'));

fprintf('\n===== 对账汇总 =====\n');
fprintf('App 实测 vs 评测预测 最大偏差: %.4f dB(一致性阈值 0.3 dB)\n', max(Tres.AbsDiffVsEvalDb));
fprintf('App 实测 vs 目标 最大误差: %.3f dB(规格阈值 1.5 dB)\n', max(abs(Tres.ErrVsTargetDb)));
fprintf('30 组全部通过规格: %d | 全部与评测一致: %d\n', all(Tres.PassSpec), all(Tres.PassConsistency));
fprintf('结果已写入 %s\n', out);
end

% ---------- 局部函数 ----------
function c = getByTag(fig, tag)
all = findall(fig, 'Type', 'uidropdown');
for k = 1:numel(all)
    if strcmp(all(k).Tag, tag)
        c = all(k); return;
    end
end
error('找不到 Tag=%s 的控件', tag);
end

function fire(c)
fh = c.ValueChangedFcn;
try
    feval(fh);
catch
    feval(fh, c, []);
end
drawnow;
end

function g = toneGain(x, f, fs)
t = (0:numel(x)-1)'/fs;
v = exp(-1i*2*pi*f*t);
g = 2 * abs(v' * x) / numel(x);
end

function d = xcorrDelay(p, x, maxlag)
[R, lg] = xcorr(double(p), double(x), maxlag);
[~, i] = max(abs(R));
d = lg(i);
end

function v = evalPredicted(T, modeVal, pname, band)
if contains(modeVal, 'fir')
    r = T(strcmp(T.Mode, 'fir') & strcmp(T.WindowName, 'hamming') & T.Order == 512 & ...
        strcmp(T.Preset, pname) & strcmp(T.Band, band), :);
else
    r = T(strcmp(T.Mode, 'iir') & T.Order == 2 & ...
        strcmp(T.Preset, pname) & strcmp(T.Band, band), :);
end
if isempty(r)
    v = NaN;
else
    v = r.MeasuredDb(1);
end
end
