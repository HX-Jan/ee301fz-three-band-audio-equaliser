function [y, info] = apply_equaliser(x, gainDb, mode, bank, firMethod)
%APPLY_EQUALISER 三频段音频均衡器核心处理函数（成员 6：整机、控件和演示）
%   [y, info] = apply_equaliser(x, gainDb, mode, bank, firMethod)
%
%   输入
%     x      : double 列向量，48 kHz 单声道音频
%     gainDb : [低, 中, 高] 三段增益，单位 dB（-12..+12，步长 1）
%     mode   : 'fir', 'iir' 或 'iir-cascade' (design_iir_cascade)
%     bank   : 'fir' → 成员 2 的 design_fir_bank 输出
%              （bank.low/mid/high 为系数列向量，bank.delay 为整数样点）
%              'iir' → 成员 3 的 design_iir_bank 输出
%              （bank.low/mid/high 各含 sos、gain、z、p 字段）
%     firMethod（仅 FIR）: 'time' 调用 conv_direct，'fft' 调用 conv_fft，'fft-combined' / 'ola' 先合成。
%              省略或传入 'auto' 时优先用 FFT，兼容早期的内置 conv 回退。
%
%   输出
%     y      : 因果等长输出。不额外调整电平，可能超过 1，
%              余量处理由界面/导出负责（计划约定）
%     info   : 结构体，含 mode、gainDb、线性增益、峰值、超 1 样点数、卷积方式
%
%   组合公式（与计划一致）：
%     y = x_ref + (gLow-1)*yLow + (gMid-1)*yMid + (gHigh-1)*yHigh
%   FIR 时 x_ref 为延迟 D=order/2 的输入，与三个 FIR 分支对齐；
%   并联 IIR 时 x_ref = x。串联 IIR 直接级联三级二阶节，无干声相加。
%
%   全设为 0 dB 时：FIR 输出 = 延迟后的输入，IIR 输出 = 输入。
%
%   示例：
%     cfg = project_config();                                  % 成员 7
%     bankFIR = design_fir_bank(cfg, 512, 'hamming');          % 成员 2
%     bankIIR = design_iir_bank(cfg, 2);                       % 成员 3
%     [y, info] = apply_equaliser(x, [6 -3 3], 'fir', bankFIR);

% ---------- 输入检查 ----------
validateattributes(x, {'double'}, {'real','finite','column','nonempty'}, mfilename, 'x');
validateattributes(gainDb, {'double'}, {'real','finite','vector','numel',3}, mfilename, 'gainDb');
mode = lower(mode);
if ~any(strcmp(mode, {'fir','iir','iir-cascade'}))
    error('apply_equaliser:BadMode', 'Expected fir, iir or iir-cascade.');
end
if nargin < 5
    firMethod = 'auto';
elseif ~strcmp(mode,'fir')
    error('apply_equaliser:UnexpectedFirMethod', 'IIR 走 SOS 递推，请省略 FIR 卷积参数。');
end

x  = x(:);
N  = numel(x);
g  = 10.^(gainDb/20);          % dB → 线性幅度增益（低/中/高）
info = struct('mode', mode, 'gainDb', gainDb(:).', 'gains', g);

% ---------- 三个分支 + 参考支路 ----------
switch mode
    case 'fir'
        D = bank.delay;
        if ~isnumeric(D) || ~isscalar(D) || ~isreal(D) || ~isfinite(D) || D < 0 || mod(D,1) ~= 0
            error('apply_equaliser:BadDelay', 'FIR bank.delay 必须是非负整数样点。');
        end
        referenceDelay = min(D,N);
        xRef = [zeros(referenceDelay,1); x(1:N-referenceDelay)];

        if any(strcmpi(firMethod,{'fft-combined','ola'}))
            h = combined_fir(bank,gainDb);
            if strcmpi(firMethod,'ola')
                convolve = @conv_ola;
            else
                convolve = @conv_fft;
            end
            info.convMethod = [func2str(convolve) ' (combined)'];
            y = fir_branch(x,h,convolve);
            if all(g==1), y = xRef; end
        else
            [convolve, info.convMethod] = select_fir_convolution(firMethod);
            yLow  = fir_branch(x, bank.low,  convolve);
            yMid  = fir_branch(x, bank.mid,  convolve);
            yHigh = fir_branch(x, bank.high, convolve);
            y = xRef + (g(1)-1)*yLow + (g(2)-1)*yMid + (g(3)-1)*yHigh;
        end
        info.delayApplied = D;
        info.xRef = 'delayed input (D = order/2)';

    case 'iir-cascade'
        assert(isequal(bank.gainDb,gainDb(:).'),'Redesign the cascade for the requested gains.');
        y = x;
        if any(gainDb), y = sosfilt(bank.sos,x); end
        info.convMethod = 'sosfilt (cascade)';
        info.delayApplied = 0;
        info.xRef = 'input';

    case 'iir'
        xRef = x;
        yLow  = iir_branch(x, bank.low );
        yMid  = iir_branch(x, bank.mid );
        yHigh = iir_branch(x, bank.high);
        info.convMethod = 'sosfilt (成员3)';
        info.delayApplied = 0;
        info.xRef = 'input';
        y = xRef + (g(1)-1)*yLow + (g(2)-1)*yMid + (g(3)-1)*yHigh;
end
y = y(:);

info.peakAbs = max(abs(y));
info.numOverFullScale = nnz(abs(y) > 1);
% Retain the field names used in the first integration version.
info.peak = info.peakAbs;
info.nOver = info.numOverFullScale;
end

function [convolve, method] = select_fir_convolution(firMethod)
firMethod = validatestring(firMethod, {'auto','time','fft'}, mfilename, 'firMethod');
if strcmp(firMethod,'time')
    if exist('conv_direct','file') ~= 2
        error('apply_equaliser:MissingDirectConvolution', '运行 setup_project 以加载 conv_direct。');
    end
    convolve = @conv_direct;
    method = 'conv_direct (成员4)';
elseif exist('conv_fft','file') == 2
    convolve = @conv_fft;
    method = 'conv_fft (成员5)';
elseif strcmp(firMethod,'fft')
    error('apply_equaliser:MissingFFTConvolution', '运行 setup_project 以加载 conv_fft。');
else
    convolve = @conv;
    method = 'conv (临时回退)';
end
end

function yb = fir_branch(x, h, convolve)
validateattributes(h, {'double'}, {'real','finite','vector','nonempty'});
yc = convolve(x,h(:));
yb = yc(1:numel(x));           % 完整线性卷积取前 N 点，保留因果等长输出
end

function yb = iir_branch(x, branch)
% IIR 分支：成员 3 口径 gain * sosfilt(sos, x)，计入 SOS 整体增益
yb = branch.gain * sosfilt(branch.sos, x);
end
