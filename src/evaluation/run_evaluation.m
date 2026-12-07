function results = run_evaluation(outDir)
%RUN_EVALUATION 成员 7：自动评测、同机计时与选型证据
%   results = run_evaluation();         % 输出到 docs/results/evaluation/matlab/
%   results = run_evaluation(tmpdir);   % 或指定输出目录
%
% 对应执行计划成员 7 的第 1-3 步（公共配置见 project_config.m，本脚本负责评测与选型）。
% 全部指标口径以 docs/project-conventions.md 为准：
%   1) 整机复响应 H_EQ = H_ref + Σ(gi-1)*Hi；FIR 的 H_ref = exp(-j*2*pi*f*D/Fs)，IIR 的 H_ref = 1。
%   2) 验收：P0-P4 在 100/1000/6000 Hz 的实测增益与目标差 ≤ 1.5 dB（cfg.eval.anchorErrorLimitDb）。
%   3) 三核心区间（60-150 / 600-1600 / 5000-10000 Hz）的平均与最大绝对误差。
%   4) 群延迟：沿递增频率展开相位取 -dφ/dω，报告样点与毫秒，|H| 低于 -60 dB 的点屏蔽。
%   5) P0 全平：与各自 xRef 的时域最大误差 ≤ 1e-10（FIR 的 xRef 为延迟 D 点输入，IIR 为输入本身）。
%   6) IIR 三个分支极点模严格小于 1。
%   7) 同机计时：整机从内存输入到因果等长输出，先预热一次再用 timeit，增益取 P4，
%      输入为仓库公共语音与音乐；FIR 卷积方式按 apply_equaliser 实际使用者记录。
%
% 候选清单：
%   FIR：256/512/1024 阶 hamming，另加 512 阶 hann 对照。
%        design_fir_bank（成员 2）在路径上时直接调用；缺失时用本文件内的参考实现，
%        构造口径与成员 2 / 工程约定一致（两个同窗低通作差 + 冲激减低通）。
%   IIR：原型阶数 2/3/4，直接调用成员 3 已合并的 design_iir_bank。
%   FIR 分支卷积：apply_equaliser（成员 6，已合并）内部优先 conv_fft（成员 5），
%        成员 5 合并前回退 conv，计时表记录实际方式。
%
% 输出（写入 outDir）：
%   candidates.csv / anchor-gains.csv / core-errors.csv / group-delay.csv /
%   timing.csv / summary.md / branch-response.png / preset-response.png /
%   group-delay.png / runtime.png
%
% 独立复核：src/evaluation/verify_evaluation_scipy.py 用 SciPy 重算同一套指标，
% 输出 docs/results/evaluation/scipy/，两套结果应在数值噪声内一致。

% ---------- 0. 环境与输出目录 ----------
cfg = setup_project();
if nargin < 1 || isempty(outDir)
    outDir = fullfile(cfg.root, 'docs', 'results', 'evaluation', 'matlab');
end
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
signals = reference_signals(cfg);
gridHz = cfg.eval.gridHz(:);          % 升序，含两处分界与三个验收频点
anchorsHz = cfg.eval.anchorHz(:);
G = cfg.presetsDb;                    % 5×3，行序 P0..P4，列序 low/mid/high
[~, anchorIdx] = ismember(anchorsHz, gridHz);
assert(all(anchorIdx > 0), '验收频点必须在公共频率网格上。');

fprintf('== run_evaluation ==\nMATLAB %s\nSignal Processing Toolbox %s\n输出: %s\n', ...
    version, ver('signal').Version, outDir);

% 公共音频（已提交在 assets/audio，load_reference_audio 会核验格式）
xSpeech = loadAudio(cfg, 'speech');
xMusic = loadAudio(cfg, 'music');
nSamples = numel(xSpeech);

% ---------- 1. 构建候选 ----------
cands = buildCandidates(cfg);
nC = numel(cands);
fprintf('候选共 %d 个\n', nC);

listCand = {};
listAnchor = {};
listRegion = {};
listDelay = {};
listTime = {};

for i = 1:nC
    c = cands{i};
    fprintf('--- 评测 %s ---\n', c.name);
    [HB, HT] = bankResponses(c, gridHz, G, cfg);
    magDbAll = 20 * log10(abs(HT) + realmin);

    % ---- 验收频点（整机响应在网格上的精确点，网格已含 100/1000/6000 Hz） ----
    candMaxAnchor = 0;
    for p = 1:size(G, 1)
        for k = 1:3
            measuredDb = magDbAll(anchorIdx(k), p);
            targetDb = G(p, k);
            errDb = abs(measuredDb - targetDb);
            candMaxAnchor = max(candMaxAnchor, errDb);
            direction = true;
            if ismember(p, 2:4)            % P1-P3 要求被调频段方向正确
                adjBand = find(abs(G(p, :)) > 0, 1);
                if adjBand == k
                    direction = sign(measuredDb) == sign(targetDb) && measuredDb ~= 0;
                end
            end
            listAnchor{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
                'Order', c.order, 'Preset', cfg.presetNames{p}, ...
                'Band', cfg.bandNames{k}, 'FrequencyHz', anchorsHz(k), ...
                'TargetDb', targetDb, 'MeasuredDb', measuredDb, ...
                'AbsoluteErrorDb', errDb, ...
                'Passed', errDb <= cfg.eval.anchorErrorLimitDb, ...
                'DirectionCorrect', direction); %#ok<AGROW>
        end
    end

    % ---- 核心区间误差 + 该频段分支群延迟范围 ----
    worstRegion = 0;
    bands = {'low', 'mid', 'high'};
    for p = 1:size(G, 1)
        for k = 1:3
            idx = gridHz >= cfg.eval.coreBandsHz(k, 1) & gridHz <= cfg.eval.coreBandsHz(k, 2);
            targetDb = G(p, k);
            errVec = abs(magDbAll(idx, p) - targetDb);
            gdRegion = branchDelayMs(c, k, gridHz, cfg);
            gdRegion = gdRegion(idx);
            listRegion{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
                'Order', c.order, 'Preset', cfg.presetNames{p}, ...
                'Band', cfg.bandNames{k}, ...
                'StartHz', cfg.eval.coreBandsHz(k, 1), ...
                'EndHz', cfg.eval.coreBandsHz(k, 2), ...
                'GridPoints', nnz(idx), 'TargetDb', targetDb, ...
                'MeanAbsoluteErrorDb', mean(errVec), ...
                'MaxAbsoluteErrorDb', max(errVec), ...
                'MeanDelayMs', mean(gdRegion, 'omitnan'), ...
                'MinDelayMs', min(gdRegion, [], 'omitnan'), ...
                'MaxDelayMs', max(gdRegion, [], 'omitnan')); %#ok<AGROW>
            worstRegion = max(worstRegion, max(errVec));
        end
    end

    % ---- 全网格分支群延迟统计 ----
    for k = 1:3
        [gdS, mask] = branchDelaySamples(c, k, gridHz, cfg);
        listDelay{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
            'Order', c.order, 'Band', cfg.bandNames{k}, ...
            'MeanSamples', mean(gdS, 'omitnan'), ...
            'StdSamples', std(gdS, 'omitnan'), ...
            'MinSamples', min(gdS, [], 'omitnan'), ...
            'MaxSamples', max(gdS, [], 'omitnan'), ...
            'MeanMs', mean(gdS, 'omitnan') * 1000 / cfg.fsHz, ...
            'MaskedPercent', 100 * nnz(~mask) / numel(mask)); %#ok<AGROW>
    end

    % ---- P0 全平 + 冲激有限性（时域，走成员 6 的整机函数口径） ----
    flatSpeech = flatError(xSpeech, c);
    flatMusic = flatError(xMusic, c);
    [yImp, ~] = applyEq(signals.impulse, G(5, :), c.mode, c.bank);
    finiteImpulse = all(isfinite(yImp));

    % ---- 同机计时：预热一次 + timeit，P4 增益 ----
    [tSpeech, tMusic, convMethod] = timingCandidate(c, xSpeech, xMusic, G(5, :));
    listTime{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
        'Order', c.order, 'Input', 'speech', 'Samples', numel(xSpeech), ...
        'Seconds', tSpeech, 'FilterDelaySamples', c.delaySamples, ...
        'FilterDelayMs', c.delaySamples * 1000 / cfg.fsHz, ...
        'ConvMethod', convMethod); %#ok<AGROW>
    listTime{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
        'Order', c.order, 'Input', 'music', 'Samples', numel(xMusic), ...
        'Seconds', tMusic, 'FilterDelaySamples', c.delaySamples, ...
        'FilterDelayMs', c.delaySamples * 1000 / cfg.fsHz, ...
        'ConvMethod', convMethod); %#ok<AGROW>

    stableOK = isnan(c.maxPoleMod) || c.maxPoleMod < 1;   % FIR 无极点(NaN), 天然稳定
    meets = candMaxAnchor <= cfg.eval.anchorErrorLimitDb && ...
        flatSpeech <= cfg.eval.flatErrorLimit && ...
        flatMusic <= cfg.eval.flatErrorLimit && ...
        finiteImpulse && stableOK;

    listCand{end+1} = makeRow('Mode', c.mode, 'WindowName', c.windowName, ...
        'Order', c.order, 'TapsOrSections', c.tapsOrSections, ...
        'BankDelaySamples', c.delaySamples, ...
        'BankDelayMs', c.delaySamples * 1000 / cfg.fsHz, ...
        'MaxAnchorErrorDb', candMaxAnchor, ...
        'WorstRegionMaxErrorDb', worstRegion, ...
        'FlatMaxErrorSpeech', flatSpeech, 'FlatMaxErrorMusic', flatMusic, ...
        'FiniteImpulse', finiteImpulse, 'MaxPoleRadius', c.maxPoleMod, ...
        'MeetsAcceptance', meets, ...
        'RuntimeSpeechMs', tSpeech * 1000, 'RuntimeMusicMs', tMusic * 1000, ...
        'ConvMethod', convMethod, 'BankSource', c.source); %#ok<AGROW>
end

% ---------- 2. 写 CSV ----------
T_cand = writeTable(listCand, outDir, 'candidates.csv');
writeTable(listAnchor, outDir, 'anchor-gains.csv');
writeTable(listRegion, outDir, 'core-errors.csv');
writeTable(listDelay, outDir, 'group-delay.csv');
writeTable(listTime, outDir, 'timing.csv');

% ---------- 3. 选型 ----------
recommend = pickCandidates(T_cand, cfg);

% ---------- 4. 与成员 3 的 iir_bank_response 一致性抽查 ----------
crossCheck = crossCheckIir(cands, gridHz, G, cfg);

% ---------- 5. 图 ----------
makeFigures(cands, T_cand, gridHz, G, cfg, outDir);

% ---------- 6. summary.md ----------
summaryText = writeSummary(outDir, recommend, crossCheck, cfg, nSamples);
fprintf('%s\n', summaryText);

results = struct();
results.outDir = outDir;
results.candidates = T_cand;
results.anchorGains = struct2table([listAnchor{:}]);
results.coreErrors = struct2table([listRegion{:}]);
results.groupDelay = struct2table([listDelay{:}]);
results.timing = struct2table([listTime{:}]);
results.recommendation = recommend;
results.crossCheck = crossCheck;
results.summary = summaryText;
end

% ================= 局部函数 =================

function s = makeRow(varargin)
% makeRow('Field', value, ...) —— 字段名必须是合法 MATLAB 标识符
s = struct(varargin{:});
end

function T = writeTable(list, outDir, fileName)
if isempty(list)
    fprintf('  -> %s（空，跳过）\n', fileName);
    T = table();
    return;
end
T = struct2table([list{:}]);
writetable(T, fullfile(outDir, fileName));
fprintf('  -> %s\n', fileName);
end

function cands = buildCandidates(cfg)
cands = {};
for order = cfg.fir.orders
    cands{end+1} = makeFirCandidate(cfg, order, 'hamming'); %#ok<AGROW>
end
cands{end+1} = makeFirCandidate(cfg, cfg.fir.baselineOrder, 'hann'); %#ok<AGROW>
for n = cfg.iir.prototypeOrders
    cands{end+1} = makeIirCandidate(cfg, n); %#ok<AGROW>
end
end

function c = makeFirCandidate(cfg, order, winName)
bank = getFirBank(cfg, order, winName);
c = struct();
c.name = sprintf('FIR %s %d 阶', winName, order);
c.mode = 'fir';
c.windowName = winName;
c.order = order;
c.bank = bank;
c.tapsOrSections = sprintf('3 x %d taps', order + 1);
c.delaySamples = bank.delay;
c.maxPoleMod = NaN;                % FIR 全零点，天然稳定
c.source = bank.source;
end

function c = makeIirCandidate(cfg, n)
bank = getIirBank(cfg, n);
poles = [bank.low.maxPoleRadius, bank.mid.maxPoleRadius, bank.high.maxPoleRadius];
c = struct();
c.name = sprintf('IIR 原型 %d 阶', n);
c.mode = 'iir';
c.windowName = '';
c.order = n;
c.bank = bank;
c.tapsOrSections = sprintf('%d SOS (low %d / mid %d / high %d)', ...
    size(bank.low.sos, 1) + size(bank.mid.sos, 1) + size(bank.high.sos, 1), ...
    size(bank.low.sos, 1), size(bank.mid.sos, 1), size(bank.high.sos, 1));
c.delaySamples = 0;                % IIR 参考支路不延迟；群延迟由相位曲线给出
c.maxPoleMod = max(poles);
c.source = bank.source;
end

function bank = getFirBank(cfg, order, winName)
if exist('design_fir_bank', 'file') == 2
    bank = design_fir_bank(cfg, order, winName);
    bank.source = 'design_fir_bank (member 2)';
else
    bank = refFirBank(cfg, order, winName);
    bank.source = 'reference (member 7; auto-switch after member 2 merges)';
end
end

function bank = refFirBank(cfg, order, winName)
% 参考实现：与 docs/project-conventions.md 约定完全一致。
% 两个同窗同阶低通 L1/L2 作差得带通，单位冲激减 L2 得高通，系数和恒等于延迟冲激。
if mod(order, 2) ~= 0
    error('EE301FZ:FirOddOrder', 'FIR 阶数必须为偶数，保证整数公共延迟。');
end
switch lower(winName)
    case 'hamming'
        win = hamming(order + 1, 'symmetric');
    case 'hann'
        win = hann(order + 1, 'symmetric');
    otherwise
        error('EE301FZ:FirWindow', '支持的窗：hamming、hann。');
end
edge = double(cfg.crossoverHz(:).') / (double(cfg.fsHz) / 2);
h1 = fir1(order, edge(1), 'low', win, 'scale');
h2 = fir1(order, edge(2), 'low', win, 'scale');
h1 = double(h1(:));
h2 = double(h2(:));
delta = zeros(order + 1, 1);
delta(order / 2 + 1) = 1;
bank.low = h1;
bank.mid = h2 - h1;
bank.high = delta - h2;
bank.delay = double(order / 2);
bank.order = double(order);
bank.window = lower(winName);
bank.fsHz = double(cfg.fsHz);
end

function bank = getIirBank(cfg, n)
if exist('design_iir_bank', 'file') == 2
    bank = design_iir_bank(cfg, n);
    bank.source = 'design_iir_bank (member 3)';
else
    bank = refIirBank(cfg, n);
    bank.source = 'reference (member 7; same recipe as member 3)';
end
end

function bank = refIirBank(cfg, n)
% 参考实现：butter 取零极点增益后 zp2sos，与成员 3 的 designBranch 一致
edge = reshape(double(cfg.crossoverHz), 1, []) / (double(cfg.fsHz) / 2);
bank.fsHz = cfg.fsHz;
bank.crossoverHz = cfg.crossoverHz(:).';
bank.prototypeOrder = n;
bank.low = refIirBranch(n, edge(1), 'low');
bank.mid = refIirBranch(n, edge, 'bandpass');
bank.high = refIirBranch(n, edge(2), 'high');
bank.source = '';
end

function branch = refIirBranch(n, edge, filterType)
[z, p, k] = butter(n, edge, filterType);
[sos, gain] = zp2sos(z, p, k);
branch = struct('sos', sos, 'gain', gain, 'z', z(:), 'p', p(:), 'k', k, ...
    'order', numel(p), 'maxPoleRadius', max(abs(p)));
if ~all(isfinite([sos(:); gain])) || branch.maxPoleRadius >= 1
    error('EE301FZ:IirUnstable', '参考 IIR %s 支路不稳定或含非有限值。', filterType);
end
end

function H = branchH(branch, fHz, fsHz)
% 分支复响应：FIR 直接用系数多项式；IIR 用整体增益乘各 SOS 节传递函数。
% 与成员 3 的 iir_bank_response 数学口径一致（q = exp(-j*2*pi*f/Fs)）。
z = exp(-1i * 2 * pi * fHz(:) / fsHz);
if isnumeric(branch)
    H = polyval(branch(end:-1:1), z);
else
    qP = [ones(size(z)), z, z.^2];
    H = branch.gain * prod((qP * branch.sos(:, 1:3).') ./ (qP * branch.sos(:, 4:6).'), 2);
end
end

function [HB, HT] = bankResponses(c, fHz, G, cfg)
bands = {'low', 'mid', 'high'};
HB = zeros(numel(fHz), 3);
for k = 1:3
    HB(:, k) = branchH(c.bank.(bands{k}), fHz, cfg.fsHz);
end
if strcmp(c.mode, 'fir')
    Href = exp(-1i * 2 * pi * fHz(:) * c.bank.delay / cfg.fsHz);
else
    Href = ones(numel(fHz), 1);
end
HT = Href + HB * (10.^(G / 20) - 1).';
end

function [gdSamples, mask] = branchDelaySamples(c, bandIdx, fHz, cfg)
% 展开相位求 -dφ/dω，|H| 低于阈值的点屏蔽为 NaN
bands = {'low', 'mid', 'high'};
H = branchH(c.bank.(bands{bandIdx}), fHz, cfg.fsHz);
magDb = 20 * log10(abs(H) + realmin);
phi = unwrap(angle(H));
omega = 2 * pi * fHz(:) / cfg.fsHz;
gdSamples = -gradient(phi, omega);
mask = magDb >= cfg.eval.delayMaskDb;
gdSamples(~mask) = NaN;
end

function gdMs = branchDelayMs(c, bandIdx, fHz, cfg)
gdSamples = branchDelaySamples(c, bandIdx, fHz, cfg);
gdMs = gdSamples * 1000 / cfg.fsHz;
end

function err = flatError(x, c)
% P0 全平：输出与各自 xRef 的最大绝对误差（FIR: 延迟 D 的输入；IIR: 输入本身）
[y0, ~] = applyEq(x, [0, 0, 0], c.mode, c.bank);
N = numel(x);
if strcmp(c.mode, 'fir')
    D = min(c.bank.delay, N);
    xRef = [zeros(D, 1); x(1:N - D)];
else
    xRef = x;
end
err = max(abs(y0 - xRef));
end

function [tSpeech, tMusic, convMethod] = timingCandidate(c, xSpeech, xMusic, gainDb)
% 预热一次（同时记录卷积方式），再 timeit。整机口径：内存输入 → 因果等长输出。
[~, info] = applyEq(xSpeech, gainDb, c.mode, c.bank);
convMethod = info.convMethod;
tSpeech = timeit(@() applyEq(xSpeech, gainDb, c.mode, c.bank));
tMusic = timeit(@() applyEq(xMusic, gainDb, c.mode, c.bank));
end

function [y, info] = applyEq(x, gainDb, mode, bank)
if exist('apply_equaliser', 'file') == 2
    [y, info] = apply_equaliser(x, gainDb, mode, bank);
else
    [y, info] = refApplyEqualiser(x, gainDb, mode, bank);
end
end

function [y, info] = refApplyEqualiser(x, gainDb, mode, bank)
% 参考整机：与成员 6 / 工程约定一致的组合公式 y = xRef + Σ(gi-1)*yi
x = x(:);
N = numel(x);
g = 10.^(gainDb(:).' / 20);
bands = {'low', 'mid', 'high'};
switch mode
    case 'fir'
        D = min(bank.delay, N);
        xRef = [zeros(D, 1); x(1:N - D)];
        yB = cell(1, 3);
        for k = 1:3
            yc = conv(x, double(bank.(bands{k})(:)));
            yB{k} = yc(1:N);
        end
        convMethod = 'conv (fallback)';
        delayApplied = bank.delay;
    case 'iir'
        xRef = x;
        yB = cell(1, 3);
        for k = 1:3
            yB{k} = bank.(bands{k}).gain * sosfilt(bank.(bands{k}).sos, x);
        end
        convMethod = 'sosfilt';
        delayApplied = 0;
    otherwise
        error('EE301FZ:BadMode', 'mode 必须是 fir 或 iir。');
end
y = xRef + (g(1) - 1) * yB{1} + (g(2) - 1) * yB{2} + (g(3) - 1) * yB{3};
info = struct('mode', mode, 'gainDb', gainDb, 'convMethod', convMethod, ...
    'delayApplied', delayApplied, 'peakAbs', max(abs(y)));
end

function x = loadAudio(cfg, kind)
if exist('load_reference_audio', 'file') == 2
    x = load_reference_audio(cfg, kind);
else
    x = audioread(cfg.audio.files.(kind));
    if size(x, 2) > 1
        x = mean(x, 2);
    end
end
x = double(x(:));
end

function crossCheck = crossCheckIir(cands, gridHz, G, cfg)
% 用成员 3 的 iir_bank_response 独立重算 IIR 基线分支响应，抽查一致性
crossCheck.done = false;
crossCheck.maxAbsDiff = NaN;
crossCheck.note = 'iir_bank_response 不在路径上，跳过一致性抽查。';
if exist('iir_bank_response', 'file') ~= 2
    return;
end
for i = 1:numel(cands)
    c = cands{i};
    if strcmp(c.mode, 'iir') && c.order == cfg.iir.baselinePrototypeOrder
        HB3 = iir_bank_response(c.bank, gridHz);
        [HB, ~] = bankResponses(c, gridHz, G, cfg);
        crossCheck.maxAbsDiff = max(max(abs(HB - HB3)));
        crossCheck.done = true;
        crossCheck.note = sprintf( ...
            'IIR 基线分支复响应与 iir_bank_response 的最大差 %.3e（应接近机器精度）。', ...
            crossCheck.maxAbsDiff);
        fprintf('一致性抽查：%s\n', crossCheck.note);
        return;
    end
end
end

function recommend = pickCandidates(candT, cfg)
% 每族先看是否通过验收，再按计划口径优先联调基线，其次最小代价
recommend = struct('fir', '', 'iir', '', 'firNotes', '', 'iirNotes', '');
firRows = candT(strcmp(candT.Mode, 'fir'), :);
iirRows = candT(strcmp(candT.Mode, 'iir'), :);

firPass = firRows(firRows.MeetsAcceptance, :);
if ~isempty(firPass)
    base = firPass(firPass.Order == cfg.fir.baselineOrder & ...
        strcmp(firPass.WindowName, cfg.fir.baselineWindow), :);
    if ~isempty(base)
        recommend.fir = sprintf('FIR %s %d 阶（联调基线，通过验收）', ...
            base.WindowName{1}, base.Order(1));
    else
        [~, k] = min(firPass.Order);
        recommend.fir = sprintf('FIR %s %d 阶（通过验收的最小阶数）', ...
            firPass.WindowName{k}, firPass.Order(k));
    end
    passingList = cell(1, height(firPass));
    for r = 1:height(firPass)
        passingList{r} = sprintf('%s %d 阶(最大频点误差 %.2f dB)', ...
            firPass.WindowName{r}, firPass.Order(r), firPass.MaxAnchorErrorDb(r));
    end
    recommend.firNotes = sprintf('通过验收的 FIR 候选：%s。', strjoin(passingList, '；'));
else
    recommend.fir = '（无 FIR 候选通过验收，请检查配置或阈值）';
    recommend.firNotes = '';
end

iirPass = iirRows(iirRows.MeetsAcceptance, :);
if ~isempty(iirPass)
    base = iirPass(iirPass.Order == cfg.iir.baselinePrototypeOrder, :);
    if ~isempty(base)
        recommend.iir = sprintf('IIR 原型 %d 阶（联调基线，通过验收）', base.Order(1));
    else
        [~, k] = min(iirPass.Order);
        recommend.iir = sprintf('IIR 原型 %d 阶（通过验收的最小阶数）', iirPass.Order(k));
    end
    passingList = cell(1, height(iirPass));
    for r = 1:height(iirPass)
        passingList{r} = sprintf('原型 %d 阶(最大频点误差 %.2f dB)', ...
            iirPass.Order(r), iirPass.MaxAnchorErrorDb(r));
    end
    recommend.iirNotes = sprintf('通过验收的 IIR 候选：%s。', strjoin(passingList, '；'));
else
    recommend.iir = '（无 IIR 候选通过验收，请检查配置或阈值）';
    recommend.iirNotes = '';
end
end

function s = writeSummary(outDir, recommend, crossCheck, cfg, nSamples)
L = {};
L{end+1} = '# 评测自动摘要（run_evaluation 生成）';
L{end+1} = '';
L{end+1} = sprintf('- 时间：%s', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
L{end+1} = sprintf('- MATLAB：%s；Signal Processing Toolbox：%s', ...
    version, ver('signal').Version);
L{end+1} = sprintf('- 输入：assets/audio/speech.wav 与 music.wav（各 %d 样点 @ %g Hz），已读入内存', ...
    nSamples, cfg.fsHz);
L{end+1} = '- 计时口径：整机内存输入 → 因果等长输出，预热一次 + timeit 中位数，增益 P4';
L{end+1} = sprintf('- 规格：验收频点误差 ≤ %.1f dB；全平误差 ≤ %.0e；IIR 极点模 < 1', ...
    cfg.eval.anchorErrorLimitDb, cfg.eval.flatErrorLimit);
L{end+1} = '';
L{end+1} = '## 选型结论';
L{end+1} = sprintf('- %s', recommend.fir);
L{end+1} = sprintf('- %s', recommend.iir);
L{end+1} = sprintf('- %s', recommend.firNotes);
L{end+1} = sprintf('- %s', recommend.iirNotes);
L{end+1} = '';
L{end+1} = '## 滤波延迟与程序耗时';
L{end+1} = '- FIR 的滤波延迟 = 阶数/2 个样点（512 阶 → 256 样点 ≈ 5.33 ms），恒定且与实现无关；';
L{end+1} = '- IIR 参考支路不引入公共延迟，群延迟随频率变化（见 group-delay.csv，-60 dB 以下已屏蔽）；';
L{end+1} = '- 程序耗时在 timing.csv 单独一列，与滤波延迟分开报告，二者不可混用。';
L{end+1} = '';
L{end+1} = '## 一致性抽查';
L{end+1} = sprintf('- %s', crossCheck.note);
L{end+1} = '';
L{end+1} = '## 复跑说明';
L{end+1} = '```matlab';
L{end+1} = 'cfg = setup_project();';
L{end+1} = 'results = run_evaluation();';
L{end+1} = '```';
L{end+1} = '';
L{end+1} = '成员 2 的 design_fir_bank 与成员 5 的 conv_fft 合并后会自动被采用；';
L{end+1} = 'FIR 计时当前的卷积方式以 timing.csv 的 ConvMethod 列为准。';
s = strjoin(L, newline);
fid = fopen(fullfile(outDir, 'summary.md'), 'w', 'n', 'UTF-8');
fwrite(fid, s, 'char');
fclose(fid);
fprintf('  -> summary.md\n');
end

function makeFigures(cands, candT, gridHz, G, cfg, outDir)
bands = {'low', 'mid', 'high'};
bandColors = [0 0.45 0.74; 0.85 0.33 0.10; 0.47 0.67 0.19];

firBase = findCand(cands, 'fir', cfg.fir.baselineOrder, cfg.fir.baselineWindow);
iirBase = findCand(cands, 'iir', cfg.iir.baselinePrototypeOrder, '');
titles = {sprintf('FIR 基线（%d 阶 %s）', cfg.fir.baselineOrder, cfg.fir.baselineWindow), ...
    sprintf('IIR 基线（原型 %d 阶）', cfg.iir.baselinePrototypeOrder)};

% ---- 图 1：基线分支幅频响应 ----
fig = figure('Visible', 'off', 'Position', [100 100 900 700]);
for r = 1:2
    c = firBase;
    if r == 2
        c = iirBase;
    end
    [HB, ~] = bankResponses(c, gridHz, G, cfg);
    subplot(2, 1, r);
    hold on;
    for k = 1:3
        plot(gridHz, 20 * log10(abs(HB(:, k)) + realmin), ...
            'Color', bandColors(k, :), 'LineWidth', 1.2);
    end
    shadeRegions(gridHz, cfg, [-100 8]);
    for e = cfg.crossoverHz
        xline(e, '--', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
    end
    set(gca, 'XScale', 'log');
    ylim([-100 8]);
    grid on;
    xlabel('频率 (Hz)');
    ylabel('幅度 (dB)');
    title(titles{r});
    legend(bands, 'Location', 'southwest');
end
savePng(fig, outDir, 'branch-response.png');

% ---- 图 2：基线整机 P0-P4 响应 ----
fig = figure('Visible', 'off', 'Position', [100 100 900 700]);
for r = 1:2
    c = firBase;
    if r == 2
        c = iirBase;
    end
    [~, HT] = bankResponses(c, gridHz, G, cfg);
    subplot(2, 1, r);
    hold on;
    for p = 1:size(G, 1)
        plot(gridHz, 20 * log10(abs(HT(:, p)) + realmin), 'LineWidth', 1.1, ...
            'DisplayName', sprintf('%s [%g %g %g] dB', cfg.presetNames{p}, G(p, :)));
    end
    shadeRegions(gridHz, cfg, [-35 20]);
    for e = cfg.crossoverHz
        xline(e, '--', 'Color', [0.5 0.5 0.5], 'HandleVisibility', 'off');
    end
    set(gca, 'XScale', 'log');
    ylim([-35 20]);
    grid on;
    xlabel('频率 (Hz)');
    ylabel('整机增益 (dB)');
    title(titles{r});
    legend('Location', 'northwest', 'FontSize', 7);
end
savePng(fig, outDir, 'preset-response.png');

% ---- 图 3：基线分支群延迟 ----
fig = figure('Visible', 'off', 'Position', [100 100 900 700]);
for r = 1:2
    c = firBase;
    if r == 2
        c = iirBase;
    end
    subplot(2, 1, r);
    hold on;
    for k = 1:3
        gd = branchDelaySamples(c, k, gridHz, cfg);
        plot(gridHz, gd, 'Color', bandColors(k, :), 'LineWidth', 1.2);
    end
    if strcmp(c.mode, 'fir')
        yline(c.bank.delay, ':', sprintf('D = %d 样点', c.bank.delay), ...
            'HandleVisibility', 'off');
    end
    set(gca, 'XScale', 'log');
    grid on;
    xlabel('频率 (Hz)');
    ylabel('群延迟 (样点)');
    title(sprintf('%s（-60 dB 以下已屏蔽）', titles{r}));
    legend(bands, 'Location', 'best');
end
savePng(fig, outDir, 'group-delay.png');

% ---- 图 4：同机计时（语音输入，对数轴） ----
% candT 只有 candidates.csv 的行（无 Input 列），计时用 RuntimeSpeechMs
labels = {};
ms = [];
modes = {};
for r = 1:height(candT)
    if strcmp(candT.Mode{r}, 'fir')
        labels{end+1} = sprintf('FIR %s %d', candT.WindowName{r}, candT.Order(r)); %#ok<AGROW>
    else
        labels{end+1} = sprintf('IIR n=%d', candT.Order(r)); %#ok<AGROW>
    end
    ms(end+1) = candT.RuntimeSpeechMs(r); %#ok<AGROW>
    modes{end+1} = candT.Mode{r}; %#ok<AGROW>
end
fig = figure('Visible', 'off', 'Position', [100 100 900 450]);
b = bar(ms, 'FaceColor', 'flat');
for i = 1:numel(ms)
    if strcmp(modes{i}, 'fir')
        b.CData(i, :) = [0 0.45 0.74];
    else
        b.CData(i, :) = [0.85 0.33 0.10];
    end
end
set(gca, 'XTick', 1:numel(ms), 'XTickLabel', labels);
xtickangle(30);
ylim([0, max(ms) * 1.15]);
ylabel('整机处理耗时 (ms)，10 s 语音');
grid on;
title(sprintf('同机整机计时（timeit，预热一次；MATLAB %s）', version));
savePng(fig, outDir, 'runtime.png');
end

function c = findCand(cands, mode, order, winName)
c = [];
for i = 1:numel(cands)
    if strcmp(cands{i}.mode, mode) && cands{i}.order == order && ...
            strcmp(cands{i}.windowName, winName)
        c = cands{i};
        return;
    end
end
error('EE301FZ:NoBaseline', '未找到基线候选 %s %d %s。', mode, order, winName);
end

function shadeRegions(gridHz, cfg, yl)
% 核心评测区间底色 + 分界虚线位置说明（画在当前坐标区）
for k = 1:size(cfg.eval.coreBandsHz, 1)
    a = cfg.eval.coreBandsHz(k, 1);
    b = cfg.eval.coreBandsHz(k, 2);
    patch([a b b a], [yl(1) yl(1) yl(2) yl(2)], [0.2 0.7 0.3], ...
        'FaceAlpha', 0.06, 'EdgeColor', 'none', 'HandleVisibility', 'off');
end
end

function savePng(fig, outDir, fileName)
exportgraphics(fig, fullfile(outDir, fileName), 'Resolution', 200);
close(fig);
fprintf('  -> %s\n', fileName);
end
