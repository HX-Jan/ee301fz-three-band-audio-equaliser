function check_apply_equaliser()
%CHECK_APPLY_EQUALISER 成员 6 自检脚本（第 7–8 日版本，联调前用临时系数）
%   覆盖：IIR 稳定性、FIR/IIR 全平还原（误差 <= cfg.eval.flatErrorLimit）、
%         P1–P4 在三个验收频点方向正确、+12 dB 削波压力例。
%   运行前：addpath(genpath('src'))；联调后把临时 bank 换成成员 2/3 的
%   design_*_bank(cfg, ...) 再重跑本脚本。

cfg = project_config();
fprintf('== apply_equaliser 自检（Fs = %d Hz，MATLAB %s）==\n', ...
        cfg.fsHz, version);

% ---------- 临时 bank：联调后替换为成员 2/3 的 design_*_bank ----------
% 口径与成员 2 一致：hLow=h1, hMid=h2-h1, hHigh=delta-h2
nFIR = cfg.fir.baselineOrder;
h1 = fir1(nFIR, cfg.crossoverHz(1)  /(cfg.fsHz/2), hamming(nFIR+1));
h2 = fir1(nFIR, cfg.crossoverHz(2)  /(cfg.fsHz/2), hamming(nFIR+1));
h1 = h1(:);
h2 = h2(:);
delta = zeros(nFIR+1,1); delta(nFIR/2+1) = 1;
bankFIR.low = h1; bankFIR.mid = h2-h1; bankFIR.high = delta-h2;
bankFIR.delay = nFIR/2;

% 口径与成员 3 一致：butter 的 zp 输出 -> zp2sos，按 gain*sosfilt(sos,x) 过滤
[zL,pL,kL] = butter(cfg.iir.baselinePrototypeOrder, cfg.crossoverHz(1)  /(cfg.fsHz/2));
[zM,pM,kM] = butter(cfg.iir.baselinePrototypeOrder, cfg.crossoverHz      /(cfg.fsHz/2));
[zH,pH,kH] = butter(cfg.iir.baselinePrototypeOrder, cfg.crossoverHz(2)  /(cfg.fsHz/2), 'high');
bankIIR.low  = iir_sos(zL,pL,kL);
bankIIR.mid  = iir_sos(zM,pM,kM);
bankIIR.high = iir_sos(zH,pH,kH);

% ---------- 0. IIR 稳定性 ----------
pm = max([abs(bankIIR.low.p); abs(bankIIR.mid.p); abs(bankIIR.high.p)]);
assert(pm < 1, 'IIR 极点在单位圆外！');
fprintf('[通过] IIR 最大极点模 = %.4f < 1\n', pm);

% ---------- 1. 全平还原：P0 = [0 0 0] ----------
t = (0:cfg.fsHz-1)'/cfg.fsHz;
x = 0.5*sin(2*pi*440*t) + 0.2*sin(2*pi*3000*t);

[yF, ~] = apply_equaliser(x, [0 0 0], 'fir', bankFIR);
refF = [zeros(bankFIR.delay,1); x(1:end-bankFIR.delay)];
errF = max(abs(yF - refF));
assert(errF <= cfg.eval.flatErrorLimit, 'FIR 全平误差 %.3e 超过限值', errF);
fprintf('[通过] FIR 全平 = 延迟输入，误差 %.2e <= %.0e\n', errF, cfg.eval.flatErrorLimit);

[yI, ~] = apply_equaliser(x, [0 0 0], 'iir', bankIIR);
errI = max(abs(yI - x));
assert(errI <= cfg.eval.flatErrorLimit, 'IIR 全平误差 %.3e 超过限值', errI);
fprintf('[通过] IIR 全平 = 输入，     误差 %.2e <= %.0e\n', errI, cfg.eval.flatErrorLimit);

% 短输入的零填充应截断到输入长度。
shortX = x(1:2);
[yShort, shortInfo] = apply_equaliser(shortX, [0 0 0], 'fir', bankFIR);
assert(isequal(yShort,zeros(size(shortX))) && shortInfo.peakAbs == 0, ...
       'FIR 短输入时的等长延迟输出不正确。');
fprintf('[通过] FIR 短输入保持等长。\n');

% ---------- 2. P1–P4 在三个验收频点方向正确 ----------
for p = 1:numel(cfg.presetNames)
    gDb = cfg.presetsDb(p,:);
    for k = 1:numel(cfg.eval.anchorHz)
        check_band(cfg.eval.anchorHz(k), gDb, cfg.presetNames{p}, ...
                   bankFIR, bankIIR, cfg);
    end
end

% ---------- 3. 削波压力例（cfg.stress：100 Hz、峰值 0.95、低音 +12 dB） ----------
sigs = reference_signals(cfg);
[yc, infoC] = apply_equaliser(sigs.stressTone, cfg.stress.gainDb, 'fir', bankFIR);
assert(infoC.numOverFullScale > 0, '压力例未出现超 1 样点，检查输入峰值是否为 0.95');
fprintf('[通过] 削波压力例：峰值 %.3f，超 1 样点 %d 个（供削波演示/余量处理）\n', ...
        infoC.peakAbs, infoC.numOverFullScale);
% 余量处理演示：整段等比缩到 0.99
yMargin = yc * min(1, cfg.audio.playbackPeakLimit / infoC.peakAbs);
fprintf('       余量处理后峰值 %.3f（原始数值评测仍用处理函数输出 yc）\n', max(abs(yMargin)));

fprintf('== 全部自检通过 ==\n');
end

function s = iir_sos(z, p, k)
[sos, g] = zp2sos(z, p, k);
s = struct('sos', sos, 'gain', g, 'z', z, 'p', p);
end

function check_band(f0, gDb, tag, bankFIR, bankIIR, cfg)
% 单音稳态段幅度比较：只判定方向（提升/衰减），精确指标验收在评测阶段
Fs = cfg.fsHz;
tt = (0:2*Fs-1)'/Fs;
u = 0.5*sin(2*pi*f0*tt);
seg = (Fs+1):(2*Fs);              % 中间 1 s 稳态段
expect = gDb(1)*(f0 < cfg.crossoverHz(1)) ...
       + gDb(2)*(f0 >= cfg.crossoverHz(1) & f0 <= cfg.crossoverHz(2)) ...
       + gDb(3)*(f0 > cfg.crossoverHz(2));
for m = 1:2
    if m == 1
        y   = apply_equaliser(u, gDb, 'fir', bankFIR);
        ref = [zeros(bankFIR.delay,1); u(1:end-bankFIR.delay)];
        name = 'FIR';
    else
        y   = apply_equaliser(u, gDb, 'iir', bankIIR);
        ref = u;
        name = 'IIR';
    end
    ratioDb = 20*log10(tone_amp(y(seg), Fs, f0) / tone_amp(ref(seg), Fs, f0));
    ok = (expect == 0) || (expect > 0 && ratioDb > 0) || (expect < 0 && ratioDb < 0);
    assert(ok, '%s | %s @ %g Hz：方向错误（实测 %.2f dB，目标 %+d dB）', ...
           tag, name, f0, ratioDb, expect);
    fprintf('[通过] %s | %s @ %5g Hz：实测 %+6.2f dB，目标 %+d dB，方向正确\n', ...
            tag, name, f0, ratioDb, expect);
end
end

function a = tone_amp(seg, Fs, f0)
% 单音幅度：取 FFT 中距 f0 最近 bin 的幅度。1 s 段长使 100/1000/6000 Hz
% 均为整数周期，恰好落在 bin 上，无泄漏。
N = numel(seg);
X = fft(seg);
f = (0:N-1)*(Fs/N);
[~, i] = min(abs(f - f0));
a = 2*abs(X(i))/N;
end
