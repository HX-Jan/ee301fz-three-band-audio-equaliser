# EE301FZ 三频段音频均衡器

**FIR and IIR Three-Band Audio Equaliser** 是 EE301FZ 小组项目。项目使用 MATLAB 实现低音、中音和高音可独立调节的 FIR 与 IIR 均衡器，用语音和音乐对比两套实现的频率响应、计算开销与延迟，并提供交互演示。

## MATLAB 快速开始

将 MATLAB 当前文件夹设为仓库根目录，然后运行以下命令。基础自检使用 MATLAB，设计滤波器和重采样需要 Signal Processing Toolbox。

```matlab
cfg = setup_project();
check_project_setup();
[speech, fsHz] = load_reference_audio(cfg, 'speech');
[music, ~] = load_reference_audio(cfg, 'music');
signals = reference_signals(cfg);
```

看到 `Foundation checks passed.` 后，即可使用相同的语音、音乐和测试序列开发各模块。两段 WAV 均为 48 kHz、单声道、10 秒，来源和重制方式见 [参考音频](assets/audio/README.md)。

- [公共配置](src/evaluation/project_config.m)提供采样率、分界频率、预设、候选参数和验收阈值。模块从 `cfg` 读取这些约定。
- [工程约定](docs/project-conventions.md)给出符号、频谱标度、滤波结构、函数接口、卷积长度和评测口径。
- [音频与频谱实验](docs/member-1-audio-analysis.md)提供两段参考音频的实测图表、频谱泄漏实验和均衡器输出对比的运行方法。
- [IIR 滤波器与阶数实验](docs/member-3-iir-design.md)提供三支路 SOS、稳定性与频响验证、成员交接接口和复现实验命令。
- [直接时域卷积](docs/results/time-convolution/report_section.md)提供逐位移手算、正确性核验、九组 `timeit` 实测数据和成员 5／6 交接接口。

- [频域卷积与循环混叠](docs/member-5-fft-convolution.md)提供补零实验、与时域结果的误差对照、计时表和 FFT 何时更快的交叉点数据。

从仓库根目录运行 `run_equaliser_demo` 打开三频段交互界面。FIR 可切换直接时域卷积与 FFT 频域卷积，IIR 使用 SOS 递推。三条路径的音频对照、削波演示和组内验收步骤见 [整机演示与验收](docs/equaliser-demo.md)。

## 模块分工

| 成员 | 目录 | 交付内容 |
| --- | --- | --- |
| 1 | [`src/audio-analysis/`](src/audio-analysis/) | 音频读取、波形、频谱和频谱泄漏实验 |
| 2 | [`src/fir-design/`](src/fir-design/) | FIR 三个分支的设计、系数和参数实验 |
| 3 | [`src/iir-design/`](src/iir-design/) | IIR 三个分支的设计、系数和稳定性分析 |
| 4 | [`src/time-convolution/`](src/time-convolution/) | 直接卷积、手算与数值验证、运行时间 |
| 5 | [`src/fft-convolution/`](src/fft-convolution/) | FFT 卷积、补零实验及与时域结果的比较 |
| 6 | [`src/equaliser/`](src/equaliser/) | 三频段组合、增益控制、削波实验和交互演示 |
| 7 | [`src/evaluation/`](src/evaluation/) | 公共评测、频响误差、延迟、计时和参数选择 |

## 执行计划与协作

- [12 月 7–21 日项目执行计划](docs/project-plan-2026-12-07-to-21.md)包含公共参数、每天的交接、七个模块的 MATLAB 操作步骤和验收标准。
- [GitHub 协作指南](CONTRIBUTING.md)包含接受邀请、创建个人分支、提交代码、发起 Pull Request 和维护者合并的具体步骤。

源码仓库公开可读。组员接受协作邀请后，在个人分支开发并向 `main` 发起 Pull Request。仓库所有者 [@HX-Jan](https://github.com/HX-Jan) 负责审核和合并。公共框架和参考输入由各模块共用，均衡器界面与完整评测按分工交付。

## 成员2：FIR设计与验证

运行 `run_member2` 完成公共配置下的候选扫描、公共音频验证及真实整机接口检查。设计接口为 `design_fir_bank(cfg, order, windowName)`。详见 [成员2交付说明](docs/member-2-fir-design.md)。
