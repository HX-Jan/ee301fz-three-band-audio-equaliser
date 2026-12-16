# 成员1公共音频的FIR验证

> 成员 2 的早期 FIR 实验快照。原数字仅代表对应模块和环境。 [当前设计与复验](../astra-design.md) · [定版计时](../results/design/timing.csv)

## 输入与版本

仓库：HX-Jan/ee301fz-three-band-audio-equaliser。
固定提交：`e3c271503b94266c5981c6bc5e4ebdedfbbb1e3d`。

使用该提交的 `assets/audio/speech.wav`、`music.wav`，各10秒、480000样点、48 kHz单声道、16-bit PCM、峰值0.5。SHA-256与成员1声明完全一致。保留原输入，不重新归一化或替换。随包 `docs/results/fir-design/provenance.json` 记录版本及来源文件哈希。

公共配置现用 `cfg.fsHz`。FIR设计已直接兼容该字段；旧 `cfg.Fs` 也可用，但两者若冲突则报错。完整评测通过 `fir_public_config` 映射字段，采用上游4096点对数频率网格并加入分频点和代表点。与早期均匀网格相比，核心区间平均/最大误差会略有变化；当前主数据和报告已同步更新，滤波系数与代表点结果不变。

## 方法

- 四个候选 × 两个文件 × P0–P4，共40个因果处理案例。原始输出与输入等长，使用MATLAB内置filter核对设计，未替代成员4、5的自编卷积。
- 每个候选、每个输入检查三分支相加能否重建延迟输入，共8项检查。
- 频谱沿用成员1：原音2–3秒，输出取对应的原时段加FIR延迟，48000点周期Hann窗，65536点FFT，相干增益补偿和正确的单边幅度标度。
- 波形图在2–3秒内，按原音能量自动选择100 ms片段；选择不依赖处理后结果。各面板使用真实幅度，不做独立归一化。
- 核心区间功率增益用同一帧输入/输出的周期图积分比，区间为60–150、600–1600、5000–10000 Hz。该指标是素材加权的频段变化，不等同于正弦代表点误差，不能把两者混为同一种验收。
- 试听统一对齐并裁去最大候选延迟对应的首尾边界，每段9.978667秒。同一素材原音与P0–P4共用一个播放缩放倍率；本次均为1。导出24-bit PCM，未缩放原始双精度结果。

## 实测结果

40个案例均输出有限、实数、等长信号。8项音频重建检查通过，所有候选最大重建误差约1.33e−15。

512阶Hamming基线的重点案例：

| 输入与预设 | 低频核心区间/dB | 中频核心区间/dB | 高频核心区间/dB | 原始输出峰值 |
|---|---:|---:|---:|---:|
| speech / P2 `[0 -6 0]` | −0.013004 | -5.994993 | +0.000005 | 0.26576（约） |
| music / P1 `[6 0 0]` | +5.9712（约） | +0.001405 | +0.000444 | 0.81144（约） |

上表为便于阅读的近似值，以 `real_audio_metrics.csv` 完整精度为准。基线十个案例均没有绝对值超过1的样点，但不意味着任何输入或+12 dB设置都不会削波。

原始结果、完整CSV、播放倍率、8项重建记录以及12个试听WAV均在 `docs/results/fir-design/audio/`。`speech_raw_outputs.mat` 和 `music_raw_outputs.mat` 的 `baseOutputs` 每列依次对应P0–P4，保留10秒因果输出，不含试听裁剪或额外电平调整。

## 可合入英文报告的补充

The FIR bank was additionally validated using the group's committed speech and music WAVs at repository revision e3c271503b94266c5981c6bc5e4ebdedfbbb1e3d. Both inputs contain 480000 mono samples at 48 kHz. All four candidates were applied to both inputs under P0–P4, giving 40 finite, equal-length output cases. Eight branch-sum reconstruction checks passed, with maximum absolute error approximately 1.33e-15. The 512th-order Hamming speech P2 case produced approximately -5.995 dB mid-core power gain; music P1 produced approximately +5.971 dB low-core power gain. These are periodogram band-power ratios for the aligned 2–3 s frame, not additional sinusoidal acceptance measurements. The same frame, periodic Hann window and FFT length were used before and after processing. Listening copies were delay-compensated, trimmed to a common valid interval and exported using a common scaling factor per source; that factor was one for both sources. Unscaled causal outputs and source hashes were retained. No human listening preference score or IIR comparison is inferred from these measurements.

## 来源与授权

完整来源说明保留在 `assets/audio/README.md`。语音为Michael Scherer朗读的Gettysburg Address（LibriVox）；音乐为Kevin MacLeod的Funk Game Loop，CC BY 4.0。本次FIR均衡和边界裁剪属于进一步修改，音乐作者、作品名、原链接及许可链接在试听报告中保留。

## 版本说明

上述为成员 2 在 f51f684 阶段的验证。当前版本已完成 GUI、自编卷积、同机计时和独立复核。真人听感与异机实际播放仍需单独记录。
