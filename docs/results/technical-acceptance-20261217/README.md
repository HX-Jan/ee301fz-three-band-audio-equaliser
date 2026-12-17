# R4 双语版 · 技术验收与计时修正

**当前下载**　[R5 完整包](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/download/astra-eq-2026.12.17-r5/EE301FZ-Equaliser-R5.zip) · [分工与异机验收](../../astra-team-handoff.md) · [修正数据](FIR路径与计时.csv)

以下为发布前在 R3 上获得的原始记录。R4 沿用相同 DSP、双语界面及测量数据，更新验收工具与交接说明。版本记录中的提交号、文件数及计时归属于原测批次。

2026-12-17 · MATLAB R2024b Update 3 · Signal Processing Toolbox 24.2 · Windows 64 位 · SciPy 1.17.0

**验收版本**　[主分支提交 420137f](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/commit/420137f825e1aff6bb063e6148659269a5cdfb86) 和 [R3 发布标签](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/tag/astra-eq-2026.12.16-r3) 一致。验收使用从 GitHub 下载并按当前发布摘要重新校验的完整包。以下检查保持原始 WAV、历史测量和主分支不变。

| 任务范围 | 独立完成的工作 | 证据 |
| --- | --- | --- |
| 02 组员 4 交接 | 核对 7 个变动文件的去向，复测 9 组时域卷积与 MAT 交接数据 | [PR 核对记录](技术复核.md) · [原测与复测](直接卷积九组复测.csv) |
| 03 组内版本 | 检查 405 个清单文件、275 个 Git 文件和 R3 版本号，核对界面默认值 | [版本记录](版本记录.json) · [GUI 输出](gui.log) |
| 17 运行复验 | 本机独立解压，语音和音乐各 6 条路径，端到端样本、语言切换、导出和播放接口 12/12 通过 | [整机测量](paths.csv) · [播放调用](playback.csv) · [运行环境](machine.json) |
| 18 版本及数据 | 独立重算 8 张技术表共 761 行，60 段技术 WAV 与 R3 的 SHA-256 全部一致。六张 1080p 截图匹配新版，四条 FIR 路径按实际菜单顺序核对 | [8 张表核对](复算核对.csv) · [FIR 三批计时](FIR路径与计时.csv) · [音频和截图哈希](文件核对.csv) |
| 19 集中验收的技术部分 | 完成 MATLAB 与 SciPy 检查。另对 PR #30 增量 OLA 测试独立运行和补查流式尾部 | [MATLAB 输出摘录](MATLAB.log) · [SciPy 复核](verified.json) · [OLA 边界值](ola.csv) · [36 组同输入误差](convolution.csv) |

本次用 `run_design_acceptance(...,false)` 重算功能与数值结果，另跑时域 9 组计时。保留 [R3 原始复测的 32 组 timeit](R3-timing.csv) 和 [原验收摘要](R3-verified.json)。计时受机器与负载影响，本轮未将不同批次拼成一次测量。

## 复核范围

- 每种音源均使用 480000 个采样点、48 kHz、P4 增益。FIR 使用 512 阶 Hamming，串联 Q 为 0.35，并联原型为 4 阶。FIR 用合成冲激响应与 MATLAB 内置 conv 独立复核，IIR 用逐节 filter 对照。保护后整机最大绝对差 2.407×10⁻¹³，24 位单声道 WAV 回读最大绝对差 1.190×10⁻⁷。
- MP3、M4A、FLAC 和 WAV 均在本机实测。切换中文、英文和中文后，12 组原音与处理样本逐点不变。
- 本机枚举到 3 个输出设备，使用默认设备，12 个导出文件各取 0.5 秒，按峰值 0.015 缩放并淡入淡出。播放 API 正常结束。未采集声场、未确认扬声器实际音量。机器记录中的 speakerTested=false 表示未确认物理出声。
- 本次没有代签其他成员的版本确认，没有把同机解压写成另一台电脑验收。保留组内集中确认和第二台电脑的实际出声结论给真实参与者。本批机器验收不含真人听评。后续[盲听汇总](../blind-listening-r4/README.md)见任务 13。

## 在 R5 中复跑

在完整包的 Project 目录运行 [check_release](../../../check_release.m)，返回临时输出目录。通过后可低音量运行 [check_playback](../../../check_playback.m)，会播放 12 个短片段。详见[异机验收步骤](../../astra-team-handoff.md#第二台电脑验收)。本目录的 ola.csv 为组员 5 原始 10 例，附加流式结果在 MATLAB.log。R4 的 [check_conv_ola](../../../src/fft-convolution/check_conv_ola.m) 另存第 11 行并断言逐帧长度、尾长及尾部误差。
