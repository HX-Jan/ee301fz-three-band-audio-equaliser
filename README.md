# EE301FZ 三频段音频均衡器

**双语版 R5** · [下载完整包 EE301FZ-Equaliser-R5.zip](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/download/astra-eq-2026.12.17-r5/EE301FZ-Equaliser-R5.zip) · [发布说明与校验值](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/tag/astra-eq-2026.12.17-r5) · [七人分工与截止时间](docs/astra-team-handoff.md) · [23 项任务表](docs/astra-tasks.csv)

**首次运行**　将 ZIP 完整解压到新目录，在 MATLAB 中进入 `EE301FZ-Equaliser-R5/Project`。使用 Git 的同学进入仓库根目录。运行 `run_equaliser_demo()`，应看到「三频段音频均衡器」和右上角的 EN 开关。切换后标题为 `THREE-BAND AUDIO EQUALISER`。如看不到开关，请按[版本核对步骤](docs/astra-team-handoff.md)排查旧路径。

[设计与复现说明](docs/astra-design.md)包含参数、信号流程和一键复验方法。另见[选型图](docs/results/design/choices.png)与[实测摘要](docs/results/design/verified.json)。

**技术验收**　[核验记录与复跑方法](docs/results/technical-acceptance-20261217/README.md) · [修正后的 FIR 路径与三批计时](docs/results/technical-acceptance-20261217/FIR路径与计时.csv) · [PR #24、#30 技术复核](docs/results/technical-acceptance-20261217/技术复核.md)

本版继承双语界面和原 DSP。完整包已加入验收工具，在解压后的 Project 运行 `out = check_release();`。成功标志为 `R5 TECHNICAL PASS 12/12`。仓库克隆用于开发，完整包还包含单独的 Evidence 和校验清单。

**盲听进度**　成员 2 已通过 [PR #33](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/pull/33) 提交[中英文摘要](docs/results/blind-listening-r4/README.md)和[分场景统计](docs/results/blind-listening-r4/preference-counts.csv)。R5 收录 R4 试听结果，三位听众各评三个场景。已有记录无需重填，个人原表留在组内。

**下一步**　18 日 20:00 前成员 1、6 复核九行原表与播放顺序，确认映射后交成员 7。18 日 22:00 前交报告合稿和有声样片，19 日完成异机实测。统一使用 `astra-eq-2026.12.17-r5`，第二台电脑出声与七人确认仍待记录。

**FIR and IIR Three-Band Audio Equaliser** 是 EE301FZ 小组项目。项目使用 MATLAB 实现低音、中音和高音可独立调节的 FIR 与 IIR 均衡器，用语音和音乐对比两套实现的频率响应、计算开销与延迟，并提供交互演示。

## 先选对版本

| 用途 | 从哪里开始 |
| --- | --- |
| 开发和提交 PR | 只从刚刚获取的 `origin/main` 新建分支。个人旧分支、历史压缩包和报告里的提交号仅供追溯。见[协作指南](CONTRIBUTING.md)。 |
| 运行与验收 | 使用上方完整包或签出交接标签。GUI 默认是 P4、512 阶 Hamming 和合成 FFT。串联 Q=0.35，四阶并联演示相消。 |
| 报告数据 | 使用[定版选型](docs/results/design/candidates.csv)、[32 组计时](docs/results/design/timing.csv)、[48 组音频](docs/results/design/audio.csv)及[整机响应](docs/results/evaluation/extended/systems.csv)。 |
| 原盲听 | 使用完整包中的 `Evidence/baseline/listening-player.html`，配套 FIR 与二阶并联 IIR。技术对照片段含架构名称，不能作为盲测输入。 |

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

## 双语演示与复核

英文报告和录屏使用 [EN 界面](docs/results/equaliser-demo-ui/en-topologies.png)。切换语言会保留当前音源、参数和处理样本。导入支持 WAV、MP3、M4A 和 FLAC，导出为 48 kHz、24 位单声道 WAV。正式评测统一使用仓库内的无损 WAV。

在仓库根目录运行 `run_equaliser_demo`。选音乐、P1，勾选“叠加三种架构”，观察 4 阶并联在 250 Hz 附近的凹陷。切换到串联 IIR（Cascaded IIR） 可听同一增益下的串联输出。FIR 支持四种窗和四种卷积实现。[演示脚本和截图](docs/equaliser-demo.md) · [整机指标与答辩推导](docs/extended-evaluation.md) · [五篇英文文献评述](docs/literature-review-5-articles.md)

在项目根目录用 PowerShell 运行完整复验，按实际安装位置指定 MATLAB 与 Python。输出写入新的临时目录。成功时显示 `ASTRA MATLAB PASS`、`ASTRA SCIPY PASS` 和 `timeit rows 32`。可用 `-Quick` 跳过扩展计时。

```powershell
.\verify_astra.ps1 -Matlab 'E:\MATLAB\bin\matlab.exe' -Python 'D:\python\python.exe'
```

仅使用 MATLAB 时运行 `out = run_design_acceptance(); disp(out)`。依赖和绘图方法见[复验步骤](docs/astra-design.md)。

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

## 历史实验与模块说明

下列文件保留各成员在不同阶段的环境和实测值。单模块重绘脚本可能覆盖原表，请在独立副本运行。原七候选评测使用 `run_evaluation(tempname)`。最新交付以[七人任务表](docs/astra-team-handoff.md)和上方定版数据为准。

[初始计划](docs/project-plan-2026-12-07-to-21.md) · [音频与频谱](docs/member-1-audio-analysis.md) · [FIR](docs/member-2-fir-design.md) · [并联 IIR](docs/member-3-iir-design.md) · [时域卷积](docs/results/time-convolution/report_section.md) · [FFT](docs/member-5-fft-convolution.md) · [七候选评测](docs/member-7-evaluation.md)
