# 音频信号与频谱分析

> 模块实验记录。原录音对照使用二阶并联 IIR。整机技术对照覆盖四种处理配置。 [当前设计与复验](astra-design.md) · [定版计时](results/design/timing.csv)

## 输入和运行方式

在仓库根目录打开 MATLAB。该实验使用 Signal Processing Toolbox 的 Hann 窗和周期图。

```matlab
cfg = setup_project();
check_project_setup();
[audioMetrics, toneMetrics, windowMetrics] = run_spectrum_demo();
```

输出保存在 [results/audio-analysis](results/audio-analysis/)。如需保留现有结果，向 `run_spectrum_demo` 传入另一个输出目录。

语音为 Michael Scherer 的《葛底斯堡演说》朗读（原录音 14–24 s）。音乐为 Kevin MacLeod 的《Funk Game Loop》（原曲 40–50 s）。两段 WAV 均为 48 kHz、单声道、10 秒，共 480000 个样点，峰值为 0.5。[原始音频与授权](../assets/audio/README.md)

## 波形和频谱

时域图使用完整的 10 秒音频，采样时刻由样点编号除以采样率得到。频域对比统一取输入的 2.0–3.0 s，使用 48000 点周期型 Hann 窗和 65536 点 FFT。频率轴的第 k 个点为 `k*Fs/K` Hz，其中 K 为 FFT 点数。幅度由 FFT 模值除以窗系数和得到，存在负频率镜像的正频点乘 2。纵轴以满刻度幅度 1 为基准，单位为 dBFS。两段音频使用相同的纵轴与 250 Hz、2.5 kHz 分界线。DFT 的幅度换算参考 [MathWorks FFT 文档](https://www.mathworks.com/help/matlab/ref/fft.html)。

![语音和音乐的时域波形](results/audio-analysis/reference-waveforms.png)

![参考音频的单边频谱](results/audio-analysis/reference-spectra.png)

用同一秒的 Hann 窗周期图估计三个频段的功率占比。低频取 250 Hz 以下，中频取 250–2500 Hz，高频从 2500 Hz 起。每个频点只计入一个频段。[完整测量数据](results/audio-analysis/audio-metrics.csv)

| 输入 | 全段 RMS | 分析帧 RMS | 低频功率 | 中频功率 | 高频功率 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 语音 | 0.0523 | 0.0688 | 29.71% | 69.64% | 0.64% |
| 音乐 | 0.0814 | 0.0660 | 73.44% | 18.39% | 8.17% |

本次分析帧的人声以中频为主，适合展示中频衰减。音乐帧的低频占比较高，适合展示低频提升。功率占比描述的是选定的 1 秒片段，同一录音在其他时间区间会有变化。

## 频谱泄漏实验

![频点对齐、窗型和观测长度对比](results/audio-analysis/spectral-leakage.png)

**图 A 对比频点对齐。** 4800 点数据对应 0.1 s，未补零的 FFT 每 10 Hz 有一个频点。单位幅度的 1000 Hz 正弦正好对齐，实测峰值为 1，峰外功率在数值误差范围内。997 Hz 正弦的最高频点仍为 1000 Hz，表观峰值降至 0.85784，约 26.36% 的功率落在峰值频点之外。[频点对齐数据](results/audio-analysis/tone-alignment.csv)

**图 B 对比窗型。** 固定 997 Hz 和 4800 个样点。矩形窗和 Hann 窗在距单音频率 50–120 Hz 范围内的最大相对电平分别为 −24.65 dB 和 −53.93 dB。Hann 窗压低这一带的旁瓣约 29.28 dB，同时 −3 dB 峰宽从 8.83 Hz 增为 14.41 Hz。

**图 C 对比观测时长。** 固定 997 Hz 和 Hann 窗，帧长由 4800 提至 9600 点，未补零的频点间隔由 10 Hz 变为 5 Hz，实测 −3 dB 峰宽由 14.41 Hz 收窄至 7.21 Hz。图 B、C 均用 16384 点 FFT 绘图，因此拥有相同的绘图频点间隔。峰宽收窄来自观测时间加倍。[窗型和时长数据](results/audio-analysis/window-comparison.csv)

F. J. Harris 的窗函数综述讨论了主瓣宽度、旁瓣和弱分量检测之间的取舍。这里用两种窗和两个观测长度对照其结论。Hann 窗适用于观察音频中较弱的分量。分析临近的单音时，应同时考虑加长观测记录来缩窄主瓣。[F. J. Harris, “On the use of windows for harmonic analysis with the discrete Fourier transform,” *Proceedings of the IEEE*, vol. 66, no. 1, pp. 51–83, 1978](https://doi.org/10.1109/PROC.1978.10837)

## 均衡器输出对比

`run_audio_comparisons` 接收两套滤波器系数，批量运行语音 P2（中频 −6 dB）和音乐 P1（低频 +6 dB）。每张图比较原音、FIR 和 IIR 的波形及单边幅度谱。三条曲线统一取 2.0–3.0 s、周期型 Hann 窗、65536 点 FFT。FIR 曲线补偿滤波器组的共同延迟。

指标表的频段变化使用相同对齐帧的功率比 `10*log10(Pout/Pin)`。低、中、高三个频段使用公共分界频率。整段峰值及超满刻度样点数从处理函数的原始输出读取，用于核对试听余量。

### 推荐候选的实录对比

复测使用 [成员 7 的推荐候选](member-7-evaluation.md#验收与选型结果)，即 512 阶 Hamming FIR 和 2 阶原型 Butterworth IIR。结果基于主分支提交 `d8bc4ab`，在 MATLAB R2024b Update 3 和 Signal Processing Toolbox 24.2 生成。FIR 走成员 5 的 `conv_fft`，IIR 走带整体增益的 SOS 实现。FIR 绘图与频段测量补偿 256 个样点（约 5.33 ms），IIR 使用原时间索引。

| 参考音频和预设 | 测量频段 | FIR 功率变化 | IIR 功率变化 |
| --- | --- | ---: | ---: |
| 语音 P2（中频 −6 dB） | 中频 | −5.64 dB | −3.27 dB |
| 音乐 P1（低频 +6 dB） | 低频 | +5.91 dB | +5.64 dB |

![语音 P2 的原音、FIR 和 IIR 对比](results/audio-analysis/equaliser-comparison/speech-p2-equaliser-comparison.png)

![音乐 P1 的原音、FIR 和 IIR 对比](results/audio-analysis/equaliser-comparison/music-p1-equaliser-comparison.png)

四组 10 秒原始输出峰值中的最大值为 0.81144，超满刻度样点数均为 0。语音中频衰减和音乐低频提升均符合预设方向。频段积分实测值受片段自身的能量分布、交界附近的响应及支路叠加影响。验收频点增益请查阅成员 7 的评测表。[完整测量数据](results/audio-analysis/equaliser-comparison/comparison-metrics.csv) · [频点评测](results/evaluation/matlab/anchor-gains.csv) · [英文报告小节](member-1/report-section-en.md)

在仓库根目录打开 MATLAB，运行以下命令复现。两张 PNG 和一张 CSV 会写入 `docs/results/audio-analysis/equaliser-comparison/`。如需保留现有结果，给 `run_audio_comparisons` 传入第三个参数指定输出目录。

```matlab
cfg = setup_project();
check_project_setup();
firBank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
iirBank = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);
[figurePaths, metrics] = run_audio_comparisons(firBank, iirBank);
```

复测同时核对了三个基础频谱 CSV 和两段公共 WAV 的 SHA-256。两案例中，FIR 与 MATLAB `conv` 的输出最大逐点差为 8.88×10⁻¹⁶，IIR 与逐节 `filter` 的最大逐点差为 2.06×10⁻¹⁴，频段功率变化与直接求和单边 FFT 功率的最大差为 2.31×10⁻¹⁴ dB。

### 演示与个人答辩

异机运行、小组 P1–P3 试听顺序和记录表见 [验收说明](member-1/acceptance.md)。

从仓库根目录运行下面的命令，导出录屏或试听可直接使用的 WAV。

```matlab
cfg = setup_project();
firBank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
iirBank = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);
outputDir = fullfile(tempdir, 'ee301fz-audio-review');
run_audio_comparisons(firBank, iirBank, outputDir, true);
disp(fullfile(outputDir, 'listening'));
```

打开 MATLAB 打印的目录。每个案例有原音、FIR、IIR 三个 WAV，文件名分别以 `-original`、`-fir`、`-iir` 结尾。六个文件都是 48 kHz、单声道、16-bit PCM、1 秒，样点取自图中的同一段 2.0–3.0 s。FIR 已按固定延迟对齐。若一组三个片段中的最高峰值超过 0.99，三段乘同一个系数。`clip-info.csv` 记录缩放前峰值和实际倍率。报告的功率比和整段峰值继续使用未缩放数据。

录屏前先播放语音 P2，再播放音乐 P1。每组可依次播原音、FIR、IIR，试听时可交换 FIR 和 IIR 的顺序。设备音量保持一致，画面标明版本、预设和片段区间。异机验收时从干净克隆运行同样的命令，确认能加载六个片段，记录 MATLAB 版本、设备和实际播放情况。然后执行 `check_time_convolution()` 与 `check_fft_convolution()`，两项各应有 5 个用例通过，并在 FFT 检查中看到与 `conv_direct` 的误差输出。

- **FFT 横轴为什么能用 Hz？** K 点 FFT 把采样频率等分成 K 份。第 k 个格对应 k Fs/K Hz，本次音频频谱的绘图间隔约 0.732 Hz。
- **为什么 997 Hz 会泄漏？** 0.1 秒内是 99.7 个周期，按 DFT 的周期延拓拼接时边界不连续，能量分散到多个格。1000 Hz 在同样时长内是 100 个周期，正好落到一个格。
- **为什么用 Hann 窗？** 它降低旁瓣，有利于观察强分量附近的弱成分，同时让主瓣变宽。图 B 展示这个代价，图 C 展示延长实际记录后主瓣变窄。
- **为什么补了零还要延长记录？** 补零让频响取样更密。延长实际记录才增加观测信息，图 C 的两条曲线使用相同 FFT 长度仍能看到不同峰宽。
- **为什么语音 IIR 测得约 −3.27 dB？** 这里对语音实际占据的整个中频区间做功率积分。中频分支的响应随频率变化，靠近分界的语音能量受到的衰减与代表频点上的标称 −6 dB 有差别。

### 整机核心联调预览

预览使用组员 6 在 PR #5 提供的整机核心，固定源提交 `f63621b`。系数由 [预览脚本](results/audio-analysis/integration-preview/run_audio_integration_preview.m) 按公共参数生成，包括 512 阶 Hamming 窗 FIR 和 2 阶原型 Butterworth IIR。本次 FIR 走整机核心的内置 `conv` 路径。正式结果使用两个滤波器模块交付的系数重新生成。[整机核心提交](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/commit/f63621b6ae138df0d50b60961a946e3fd09fa449)

| 参考音频和预设 | 测量频段 | FIR 功率变化 | IIR 功率变化 |
| --- | --- | ---: | ---: |
| 语音 P2（中频 −6 dB） | 中频 | −5.64 dB | −3.27 dB |
| 音乐 P1（低频 +6 dB） | 低频 | +5.91 dB | +5.64 dB |

两种处理的目标频段都按预设方向变化。表中的变化是该音频片段在整个频段上的功率比，受片段频谱、频段交界和滤波器响应共同影响。四组原始输出均没有绝对值超过 1 的样点。在 MATLAB R2024b 完成此轮联调，同时复测了原始音频频谱数据。[语音预览图](results/audio-analysis/integration-preview/speech-p2-equaliser-comparison.png) · [音乐预览图](results/audio-analysis/integration-preview/music-p1-equaliser-comparison.png) · [完整数据](results/audio-analysis/integration-preview/comparison-metrics.csv)

复现预览时，在项目根目录用 PowerShell 检出该核心。

```powershell
git fetch origin refs/pull/5/head
git worktree add --detach ../ee301fz-core-preview f63621b6ae138df0d50b60961a946e3fd09fa449
```

在项目根目录打开 MATLAB，运行：

```matlab
cfg = setup_project();
addpath(fullfile(fileparts(cfg.root),'ee301fz-core-preview','src','equaliser'));
addpath(fullfile(cfg.root,'docs','results','audio-analysis','integration-preview'));
[figurePaths, metrics] = run_audio_integration_preview();
```
