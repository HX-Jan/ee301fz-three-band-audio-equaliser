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

## 开始协作

获得仓库权限后，克隆仓库并创建自己的分支。

```sh
git clone https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser.git
cd ee301fz-three-band-audio-equaliser
git switch -c member-1/audio-analysis
```

把最后一行的分支名换成你的成员编号和模块。将 MATLAB 代码放在对应目录。每次交付注明运行入口、所需工具箱、测试输入和复现实验的步骤。推送分支后，向 `main` 发起 Pull Request。

成员 4 和 5 使用同一组输入与 FIR 系数，比较完整线性卷积输出。成员 2、3、6 和 7 共享采样率、频段边界和增益预设，便于联调和比较。

当前仓库处于初始化阶段。七个模块的目录已就绪，MATLAB 代码将按分工提交。
