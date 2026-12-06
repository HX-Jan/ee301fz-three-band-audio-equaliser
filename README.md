# EE301FZ 三频段音频均衡器

**FIR and IIR Three-Band Audio Equaliser** 是 EE301FZ 小组项目。项目使用 MATLAB 实现低音、中音和高音可独立调节的 FIR 与 IIR 均衡器，用语音和音乐对比两套实现的频率响应、计算开销与延迟，并提供交互演示。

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

源码仓库公开可读。组员接受协作邀请后，在个人分支开发并向 `main` 发起 Pull Request。仓库所有者 [@HX-Jan](https://github.com/HX-Jan) 负责审核和合并。七个模块的目录已建立，MATLAB 代码按执行计划交付。
