# 音频信号与频谱分析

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

`compare_reference_audio` 接收等长的 FIR、IIR 原始输出及 FIR 延迟样点数，自动对齐同一输入时段并导出原音与两路处理后的波形和频谱。只在绘图时补偿 FIR 的共同延迟，三条曲线使用相同的窗和幅度标度。接口已用已知延迟的测试信号核验。下例在整机模块合入后运行，语音用 P2（中频衰减），音乐用 P1（低频增强）。

```matlab
cfg = setup_project();
firBank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
iirBank = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);

x = load_reference_audio(cfg, 'speech');
gainDb = cfg.presetsDb(strcmp(cfg.presetNames, 'P2'), :);
yFir = apply_equaliser(x, gainDb, 'fir', firBank);
yIir = apply_equaliser(x, gainDb, 'iir', iirBank);
compare_reference_audio('speech', 'P2', yFir, yIir, firBank.delay);
```

音乐对比时，将上述 `speech` 改为 `music`，`P2` 改为 `P1`。将输出图中观察到的调节方向与组员 7 的整机频响数据一起用于最终报告。
