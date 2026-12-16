# MATLAB 工程约定

本页供七个模块实现和联调使用。采样率、频段、候选阶数、测试预设及阈值以 [`project_config.m`](../src/evaluation/project_config.m) 为准。上游参数变化时，在同一个 PR 更新配置、受影响的说明及自检，并注明哪些对照实验需要重跑。

## 当前配置

以[设计定版](astra-design.md)和[本版选型表](results/design/candidates.csv)为准。演示默认 P4、512 阶 Hamming、合成 FFT；串联 Q=0.35，并联演示原型四阶。原盲听仍用二阶并联。选型表的 23 个候选包含 8 种 Q 值，扩展评测固定 Q 后有 16 个候选。历史七候选只用于回归。

## 公共输入和结果

- `cfg = setup_project()` 注册 `src` 模块并返回配置。`check_project_setup()` 核验两个 WAV、测试信号的形状和短卷积的期望结果。
- `load_reference_audio(cfg, 'speech')` 和 `load_reference_audio(cfg, 'music')` 读取 48 kHz、单声道的公共音频。每段 10 秒，共 480000 样点，`audioread` 返回 `double` 列向量。[音频来源与重制步骤](../assets/audio/README.md)
- `signals = reference_signals(cfg)` 提供卷积短例 `signals.conv`、单位冲激 `signals.impulse`、三个验收频率的 `signals.anchorTones`、两列泄漏实验正弦 `signals.leakageTones`、计时输入 `signals.benchmarkInput` 及削波测试音 `signals.stressTone`。
- 音频、系数和单路输出均用实数 `double` 列向量。测试矩阵的一列对应一个信号或频率。三个频段和增益向量始终按 **low、mid、high** 排列，增益预设矩阵每行一个预设。

## 符号、单位和索引

| 符号 | MATLAB 名称 | 含义和单位 |
| --- | --- | --- |
| Fₛ | `cfg.fsHz` | 采样率，Hz |
| f、ω | `fHz`、`omegaRadPerSample` | 频率 Hz、数字角频率 rad/sample，换算为 `omegaRadPerSample = 2*pi*fHz/cfg.fsHz` |
| n、k | MATLAB 索引写为 `n+1`、`k+1` | 公式的时域样点、DFT 频点均从 0 数起 |
| N、M、K | `N`、`M`、`fftLength` | 输入样点数、FIR 抽头数、FFT 长度 |
| D | `bank.delay` | FIR 的共同延迟，样点。换算成毫秒为 `1000*D/cfg.fsHz` |
| Gᵢ、gᵢ | `gainDb(i)`、`gainLinear(i)` | 第 i 个频段的用户增益，dB 和线性幅度倍率 |
| x[n]、hᵢ[n]、yᵢ[n] | `x`、`h`、`yBand` | 输入、分支冲激响应、分支输出 |
| Hᵢ(f)、H(f) | `HBand`、`HTotal` | 分支和整体的复数频率响应 |

## 滤波与卷积接口

| 负责人 | 约定入口 | 返回值 |
| --- | --- | --- |
| 2 | `bank = design_fir_bank(cfg, order, windowName)` | `bank.low`、`bank.mid`、`bank.high` 为相同长度的系数列向量，`bank.delay` 为整数延迟。 |
| 3 | `bank = design_iir_bank(cfg, protoOrder)` | 三个分支各有 `sos`、`gain`、`z`、`p`，且各支路均满足 `max(abs(p)) < 1`。时域使用 `gain*sosfilt(sos,x)`，频响同样计入整体增益。 |
| 3 | `bank = design_iir_cascade(cfg,gainDb,Q)` | 低架、峰值、高架串联。增益或 Q 改变时重建 SOS，直接级联，无干声相加。 |
| 4 和 5 | `y = conv_direct(x,h)`、`y = conv_fft(x,h)`、`y = conv_ola(x,h,block)` | 都返回完整线性卷积，共 `N+M-1` 点。 |
| 6 | `[y,info] = apply_equaliser(x,gainDb,mode,bank)` | 模式值为 `'fir'`、`'iir'` 或 `'iir-cascade'`。`y` 为零初始条件下的因果、等长、未归一化输出，`info` 提供 `mode`、`gainDb`、`peakAbs` 和 `numOverFullScale`（绝对值超过 1 的样点数）。 |

FIR 支持 rectangular、hann、hamming 和 blackman。整机第五参数仅限 FIR，省略时保留三路 FFT 默认；指定 `time`、`fft`、`fft-combined` 或 `ola` 可切换实现。GUI 由 `cfg.demo.firMethod` 选择合成 FFT。流式 OLA 使用 `ola_init` 和 `ola_frame`，结束后追加一次 `state.tail`。

成员 2 用相同窗和偶数阶分别设计 `L1` 和 `L2` 两个 FIR 低通。令 `d` 为第 `D+1` 个样点等于 1 的延迟冲激，三个分支为 `L1`、`L2-L1`、`d-L2`，因此系数和等于 `d`。512 阶基线有 **513 个抽头**，共同延迟为 **256 样点（约 5.33 ms）**。IIR 基线原型为 2 阶，低通和高通各为 2 阶，带通实际为 4 阶。

FIR 和并联 IIR 使用 `gainLinear = 10.^(gainDb/20)`。以参考信号 `xRef` 为基础，加入三个分支的改变量 `(gainLinear(i)-1)*yBand(:,i)`。FIR 的 `xRef` 是输入延迟 D 点后取前 N 点，IIR 的 `xRef` 等于输入。P0 全平时，这两套实现分别与自己的 `xRef` 比较。整体频响使用相同的复数加法，FIR 的参考响应是 `exp(-1j*2*pi*fHz*D/cfg.fsHz)`，IIR 的参考响应为 1。

FFT 卷积用 `K >= N+M-1`，默认取下一档 2 的幂。对实输入用 IFFT 结果的实部，再截取前 `N+M-1` 点。均衡器要等长输出时才取前 N 点。公共短例的完整结果为 `[1;1;1;-3]`，用 3 点 FFT 观察循环卷积时结果为 `[-2;1;1]`。测试时以 `yRef = conv(x,h)` 为参考，统一记录 `max(abs(y-yRef))/max(1,max(abs(yRef)))`，阈值为 `1e-10`。

定版[卷积对照](results/design/convolution.csv)另以自编直接法为参考，检查完整卷积、因果前 N 点相对二范数误差及尾部最大绝对误差，阈值为 `1e-12`。传统五项回归保留原阈值。

## 频谱和评测口径

1. **显示单边幅度谱。** 对实际 N 点数据加长度为 N 的窗，用 `sum(window)` 做相干增益补偿，再做 K 点 FFT。频率轴用 `(0:floor(K/2))*cfg.fsHz/K`。除 DC 和偶数 K 的奈奎斯特频点外，其余保留项的幅度乘 2。用 `20*log10` 转换幅度，记录频谱参考幅值。比较矩形窗和 Hann 窗时固定同一段输入，比较 4800 和 9600 点时固定窗型。对照图统一用 16384 点 FFT，补零用于增加绘图频点。
2. **评估实际增益。** 对 P0–P4 在 100、1000、6000 Hz 分别比较目标与实测幅度，误差取绝对值，阈值为 1.5 dB。扩展评测与选型处理 P0–P4 及 All6，在 20–20000 Hz 的 5 Hz 网格计算核心带误差。旧七候选使用公共对数网格。分界过渡区保留在整条响应图上。
3. **报告群延迟。** 沿递增频率展开相位并计算 `-dφ/dω`，单位为样点。同时给出毫秒值。低于配置中 −60 dB 的响应点从群延迟统计中排除。滤波延迟和程序计算耗时使用不同列。
4. **比较耗时。** 同机、同 MATLAB 版本、同输入、同系数及同长度区间，先运行一次预热，再用 `timeit`。卷积主表计入每次 FFT 所需的滤波器变换，复用系数 FFT 的结果单独标注。整机处理计时排除文件读取、设计系数、绘图、保存和播放。
5. **区分原始输出与试听。** 原始输出保留因果延迟和电平，用于频响和误差核验。当前 GUI 和定版音频先给 FIR 输入补 D 个零，再去掉开头 D 点，保留全长。输出峰值超过 0.99 时，对试听或导出版本整体缩放到 0.99 并记录倍率。硬截幅样例用于削波实验。

实验记录包含输入文件、预设名、模式、滤波器参数、MATLAB 版本和代码提交。提交前按 [协作指南](../CONTRIBUTING.md) 附上可复现入口与主要结果。
