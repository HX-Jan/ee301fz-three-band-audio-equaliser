# 组员 1 异机复现和小组试听验收

> 使用[双语版 R4 完整包](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/download/astra-eq-2026.12.17-r4/EE301FZ-Equaliser-R4.zip)中的 `Evidence/baseline` 做原方案试听，保留配套音频和空白记录表。完整异机验收另按[交接表](../astra-team-handoff.md)执行，保留真实记录。 [当前设计与复验](../astra-design.md) · [定版计时](../results/design/timing.csv)

## 异机复现

由组员 1 或 7 在另一台电脑执行。需要 Git、MATLAB 和 Signal Processing Toolbox。公共语音和音乐随仓库下载。

在 PowerShell 运行：

```powershell
git clone --branch astra-eq-2026.12.17-r4 https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser.git ee301fz-acceptance-r4
if ($LASTEXITCODE) { throw 'R4 克隆失败，请检查网络和目录' }
Set-Location -LiteralPath ee301fz-acceptance-r4
git rev-parse HEAD
Get-Location
```

将提交号与完整包 `START-HERE.txt` 中的 R4 提交号核对。打开 MATLAB，将当前文件夹设为 `Get-Location` 打印的目录，在 **MATLAB 命令窗口**运行：

```matlab
ver('signal')
setup_project();
outputDir = tempname;
run_member1_acceptance(outputDir);
disp(outputDir);
```

看到 `MEMBER 1 MACHINE CHECKS PASSED` 后，打开输出目录。机器检查会生成以下结果。

| 文件或检查 | 预期 |
| --- | --- |
| `machine-checks.txt` | 有 MATLAB 版本、机器检查结果和 WAV 回读误差。提交号填入下表。 |
| `spectrum/` 和 `comparison-metrics.csv` | 三张频谱数据表和四组实录测量与仓库记录一致。 |
| `listening/` | 9 个 1 秒 WAV，48 kHz、单声道、16-bit PCM。每组用同一段 2.0–3.0 s，FIR 补偿 256 个样点，`clip-info.csv` 记录每组倍率。 |
| `listening-player.html` 和 `listening-record.csv` | 离线试听页和空白记录表，与 `listening/` 放在同一目录。 |
| MATLAB 控制台和 `evaluation/` | 直接卷积和 FFT 卷积各通过 5 项，能看到二者的交叉误差。7 套候选与 105 个代表频点通过复现。运行时间随设备变化。 |

用实际验收设备打开输出目录中的 `listening-player.html`，逐个案例播放三段。也可直接用系统播放器打开九个 WAV。固定设备音量，记录每组是否可完整播放、是否出现破音或异常音量跳变。最后回到 PowerShell 运行 `git status --short`，预期没有输出。遇到错误时保存第一条报错与对应文件名，异机记录填“待复现”或“失败”，并保留实际通过的检查项。

| 异机记录 | 填写 |
| --- | --- |
| 日期、执行者代号 | |
| Git 提交号、系统、MATLAB / Toolbox 版本 | |
| 设备、耳机或扬声器、音量 | |
| 机器检查结果和 `machine-checks.txt` 路径 | |
| 音乐 P1、语音 P2、音乐 P3 实际播放结果 | |
| 异常、复现步骤和负责跟进人 | |

## 小组试听

至少三位组员参加，使用同一播放设备、耳机或扬声器和固定音量。完整解压配套验收包，或打开异机生成的输出目录。双击 `listening-player.html`，按试听代号和案例点击“按顺序播放”。页面依次播放原音与两个处理版本，主持人可单独重听片段。保留同目录的 `listening/`。

手动播放时照下表操作。A 对应 FIR，B 对应 IIR。收齐记录前只向听众报原音、A、B。关闭播放器的自动音量均衡，保留 `clip-info.csv` 中的组内统一倍率。

| 案例 | 文件名前缀 | 主持人播放内容 |
| --- | --- | --- |
| 音乐 P1，低频 +6 dB | `music-p1-` | `original.wav`、`fir.wav`、`iir.wav` |
| 语音 P2，中频 −6 dB | `speech-p2-` | `original.wav`、`fir.wav`、`iir.wav` |
| 音乐 P3，高频 +6 dB | `music-p3-` | `original.wav`、`fir.wav`、`iir.wav` |

| 试听代号 | P1 原音后 | P2 原音后 | P3 原音后 |
| --- | --- | --- | --- |
| L01 | A → B | B → A | A → B |
| L02 | B → A | A → B | B → A |
| L03 | A → B | B → A | A → B |

发一份 [试听记录表](listening-record.csv)，每人每个案例记录一行。先写与原音相比最明显的变化，例如低频更重、人声变化、高频更亮、无明显差别或说不准。再填更偏好的 A、B、原音或“无偏好”，记下破音或突跳出现在原音、A、B，或者记为“无”。出现异常时用相同音量重播并记录能否复现。主持人收表后对照 A/B 汇总。验收须有三位组员的九行完整记录及异常处置，偏好一致与否如实保留。

试听素材来自 Michael Scherer 为 LibriVox 朗读的《葛底斯堡演说》和 Kevin MacLeod 的《Funk Game Loop》（CC BY 4.0）。素材经过裁剪、重采样和峰值调整，处理版本另施加均衡器。[原始素材与授权](../../assets/audio/README.md)
