# EE301FZ 三频段音频均衡器

**12 月 16 日设计定版** · [下载含音频与验收结果的完整包](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/tag/astra-eq-2026.12.16) · [七人分工与截止时间](docs/astra-team-handoff.md) · [23 项任务表](docs/astra-tasks.csv)

完整包请解压后在 MATLAB 中进入 `Project` 文件夹，克隆仓库的同学直接进入仓库根目录。运行 `run_equaliser_demo()` 打开均衡器。[设计与复现说明](docs/astra-design.md)包含参数、信号流程和一键复验方法。另见[选型图](docs/results/design/choices.png)与[实测摘要](docs/results/design/verified.json)。

**下一步**　17 日 18:00 前各成员交英文小节和图表，18 日完成真人听评、报告合稿和有声样片，19 日完成异机实测。以上为组内节点，统一使用 `astra-eq-2026.12.16`。本机自动验收未覆盖真实设备出声和听感。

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

- [频域卷积与循环混叠](docs/member-5-fft-convolution.md)提供补零实验、与时域结果的误差对照、计时表和 FFT 何时更快的交叉点数据。

## Astra EQ 演示与复核

在仓库根目录运行 `run_equaliser_demo`。选音乐、P1，勾选“叠加三种架构”，观察 4 阶并联在 250 Hz 附近的凹陷。切换到 IIR-Cascade 可听同一增益下的串联输出。FIR 支持四种窗和四种卷积实现。[演示脚本和截图](docs/equaliser-demo.md) · [整机指标与答辩推导](docs/extended-evaluation.md) · [五篇英文文献评述](docs/literature-review-5-articles.md)

在 Windows PowerShell 从仓库根目录运行以下命令。其他机器请替换为本机 MATLAB 与 Python 路径。需要 Signal Processing Toolbox、NumPy、SciPy 和 Matplotlib。本次验证使用 MATLAB R2024b Update 3 与 SciPy 1.17。

```powershell
& 'E:\MATLAB\bin\matlab.exe' -batch "setup_project(); run_extended_evaluation(); check_equaliser_demo();"
if ($LASTEXITCODE) { throw 'MATLAB checks failed' }
& 'D:\python\python.exe' -B src/evaluation/verify_extended_scipy.py
if ($LASTEXITCODE) { throw 'SciPy comparison failed' }
& 'D:\python\python.exe' -B src/evaluation/plot_extended.py
if ($LASTEXITCODE) { throw 'Plot generation failed' }
```

扩展入口会重新生成 [测量表与报告图](docs/results/evaluation/extended/) 和 [GUI 截图](docs/results/equaliser-demo/)。计时会随机器负载变化。`run_extended_evaluation([],false)` 跳过计时并保留已有计时表。原 `run_evaluation(tempname)` 仍按 7 个候选评测。`verify_fir_module()` 使用旧版示例配置，只接受 Hann 和 Hamming，四窗设计请用 `cfg=setup_project()`。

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
