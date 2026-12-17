# 三频段音频均衡器设计与复现

**使用版本**　[双语版 R5 完整验收包](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/download/astra-eq-2026.12.17-r5/EE301FZ-Equaliser-R5.zip)与[开发协作](../CONTRIBUTING.md)分开使用。组员开发从最新 `origin/main` 新建分支，复现实验时使用[交接表](astra-team-handoff.md)指定的标签。

**溯源记录**　以下提交仅用于追溯实验。本机在独立克隆中验证的 DSP 与验收代码为 `bab947755156c8f63e4dbb8899babb63b41a9fa6`。基线为 `7c23380`，直接卷积和接口测试取自 Zhifeng0419 的 [PR #24](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/pull/24) 提交 `f22fdfb`。两份源码按原样纳入，历史结果和报告保留原版。组员可直接使用解压后的项目根目录，无须切换 Git 分支。

## 先运行

在 MATLAB 中将当前目录设到含 `setup_project.m` 的文件夹，运行 `run_equaliser_demo()`。默认中文，点右上角 EN 切到全英文，切换前后样本和设置保持不变。启动后默认显示语音、P4、512 阶 Hamming FIR、合成 FFT 和峰值保护。操作和截图见[交互演示](equaliser-demo.md)。

完整复验需要 MATLAB 和 Signal Processing Toolbox、Python、NumPy 和 SciPy。本机使用 MATLAB R2024b Update 3、Python 3.13 和 SciPy 1.17。PowerShell 在项目根目录执行下列命令，按本机安装位置调整两条路径。如果两个程序已加入 PATH，可省略路径参数。

```powershell
.\verify_astra.ps1 -Matlab 'E:\MATLAB\bin\matlab.exe' -Python 'D:\python\python.exe'
```

看到 `ASTRA MATLAB PASS`、`ASTRA SCIPY PASS` 和 `timeit rows 32` 后打开末行的 `verified.json`。每次都在系统临时目录新建独立文件夹，需留存时复制整个目录。加 `-Quick` 可略过扩展计时，此时计时行数为 0。若运行策略限制脚本，在 MATLAB 中执行以下两行。

```matlab
out = run_design_acceptance();
disp(out)
```

在同一项目根目录用 PowerShell 运行独立复核和可选绘图。画图需要 Matplotlib。下列两条 Python 命令共用上面显示的输出目录。

```powershell
$out = Read-Host '粘贴 MATLAB 显示的输出目录'
& 'D:\python\python.exe' -B src/evaluation/verify_design.py $out
if ($LASTEXITCODE) { throw '独立复核失败' }
& 'D:\python\python.exe' -B src/evaluation/plot_design.py $out
if ($LASTEXITCODE) { throw '选型图生成失败' }
```

若 MATLAB 找不到函数，先核对当前目录和 `which setup_project -all`。若缺少 `fir1`、`sosfilt` 或 `pwelch`，用 `ver('signal')` 检查工具箱。若提示目录已存在，改用自动创建的新目录。运行失败时保留控制台首个报错和输出目录，避免跨轮混用结果。

## 参数决定

取样率 48 kHz，单声道。分界为 250 和 2500 Hz，三段各自可在 ±12 dB 内以 1 dB 步进调节。P4 为 [+6, −3, +3] dB。默认参数在 [project_config.m](../src/evaluation/project_config.m) 中。以下选型以 P0–P4 和 All6 六种设置、20 Hz 至 20 kHz 的 5 Hz 网格为准。

| 用途 | 选型 | 决定依据 |
| --- | --- | --- |
| 主演示和波形对照 | 512 阶 Hamming FIR，513 抽头，合成 FFT | 256、512、1024 阶 Hamming 的最坏核心带误差分别为 1.155、0.376、0.021 dB，固定延迟分别为 2.67、5.33、10.67 ms。512 阶在同阶四窗中核心带误差最小，延迟为 1024 阶的一半。 |
| 低计算量对照 | 低架、峰值、高架各一节二阶 IIR，中频 790.57 Hz，Q=0.35 | 8 个采样 Q 值中，0.35 的最坏核心带误差最小，为 1.484 dB。Q=0.5 的代表点误差更小，但核心带最坏误差升至约 2.25 dB。Q=0.35 的 All6 峰峰纹波仍为 1.278 dB。 |
| 并联参照 | 二阶保留原试听方案，四阶用于分界相消演示，三阶可切换 | P1 在 250 Hz，四阶并联为 −10.57 dB，串联为 +3.00 dB。三种并联方案均需观察分界附近的整机曲线。 |
| 卷积与分块 | 直接法为数值参考，三路 FFT 为旧接口默认，合成 FFT 为界面默认，OLA 默认每帧 2048 点 | 保留四种路径用于同条件比较。OLA 接收不等长帧，结束时读取一次尾部。界面按文件离线处理，未测声卡实时端到端延时。 |

![阶数与窗型、串联 Q、分界相消与输入能量分布](results/design/choices.png)

[23 个候选](results/design/candidates.csv)包含 12 个 FIR、3 个并联和 8 个串联 Q 值。代表点为 100、1000、6000 Hz，核心带为 60–150、600–1600、5000–10000 Hz。`AnchorPass` 对这六种设置取最坏代表点误差，以 1.5 dB 为界。Q=0.2 和 2 超出该界限，保留作对照。旧评测的 7 个候选仅覆盖 P0–P4。扩展评测固定 Q=0.35，共 16 个候选 × 6 个设置，得到 96 条响应和 288 行分频段结果。

## 信号路径

```mermaid
flowchart TD
  A[参考 WAV / 压力单音 / 导入 WAV、MP3、M4A、FLAC] --> B[下混单声道并重采样到 48 kHz]
  B --> C{架构与三段增益}
  C --> F[FIR 互补低中高三路]
  F --> J[三路直接法或 FFT / 合成 FFT 或 OLA]
  J --> K[离线补零并裁去 D 点延迟]
  C --> P[并联 Butterworth SOS 与干声加权相加]
  C --> S[低架 → 峰值 → 高架 SOS]
  K --> R[等长原始输出]
  P --> R
  S --> R
  C --> T[整机复响应 → 幅相与群延迟]
  R --> U[保护前峰值与越界计数]
  R --> M{输出保护}
  B -->|原音参考| M
  M -->|共用倍率| L[峰值不超过 0.99]
  M -->|硬削波| H[限幅到正负 1]
  H --> V[波形 / 频谱 / Welch / STFT]
  L --> V
  V --> W[全段或时间片试听]
  V --> X[处理后全段导出为 24 位 WAV]
```

原始因果接口 `apply_equaliser` 保留前 N 点。界面和技术音频调用 [eq_aligned](../src/equaliser/eq_aligned.m) 保留首尾对齐后的 N 点，再用 [eq_protect](../src/equaliser/eq_protect.m) 处理电平。频响和群延迟始终按保护前的线性系统计算。音乐 All6 串联时原始峰值 1.00566，1 点越界，完整播放对的倍率降至 0.98443。硬削波用于压力演示，切换前先调低设备音量。

## 逐项验收与口头自检

| 模块 | 可复核的结果与跨模块问题 |
| --- | --- |
| 1 音频 | [原始素材、截取区间和哈希](../assets/audio/README.md)已核对。0.1 s 矩形窗的频点间距为 10 Hz，997 Hz 单音有 26.36% 功率落在峰值格以外。为什么音乐串联 P4 中频仅降 0.24 dB？[分段积分](results/design/middle.csv)显示其输入中频功率的 72.35% 集中在 250–400 Hz，这段实际升了 0.29 dB。应在线性域累加输出功率再换算 dB。 |
| 2 FIR | [四窗数据](results/evaluation/extended/windows.csv)中，512 阶 2500 Hz 低通的矩形窗与 Blackman 窗过渡宽度约 83 和 222 Hz。为什么 P0 和 All6 都平坦？三路相加只留下延迟冲激，等权缩放只改变幅度。 |
| 3 IIR | [200 组稳定性与互逆检查](results/design/stability.csv)覆盖 8 个 Q 和每节 −12 至 +12 dB 的 25 档同增益设置，最大极点模约 0.98957。为什么四阶并联会凹陷？截止处低通复响应为负实数，干湿相消。[推导](extended-evaluation.md)还说明了正负增益如何交换分子分母。 |
| 4 直接卷积 | `conv_direct` 要求两个非空实列向量，行向量先写 `x(:)`。短例 [1,2,3] 与 [1,−1] 逐项相加得到 [1,1,1,−3]。为何整机只有 N 点？滤波器先产生 N+M−1 点，整机因果接口取前 N 点。内置 conv 仅作独立对照。 |
| 5 FFT 与 OLA | [36 组同输入比对](results/design/convolution.csv)以两段音频的第 2 至 3 秒分别从零状态开始，覆盖三阶数和六设置。短例只用 3 点 FFT 会把末项折回首项得到 [−2,1,1]。2048 点采集时间为 42.67 ms，滤波群延迟与 [timeit 耗时](results/design/timing.csv)另计。 |
| 6 整机 | 用压力单音提升低频 12 dB，分别看保护后的平顶和 300、500、700 Hz 谐波。为什么峰值可大于 1 但波形不越界？仪表保留保护前读数，波形和导出使用保护后的样点。自动验证覆盖双语切换、四种格式的 44.1 kHz 立体声导入、下混、重采样和 48 kHz / 24 位 WAV 回读。 |
| 7 复核 | [验证摘要](results/design/verified.json)记录 MATLAB 与 SciPy 实测差值。[48 行功率与峰值](results/design/audio.csv)使用整段十秒对齐音频，Welch 采用 4096 点周期 Hann 窗、50% 重叠。为什么组内技术片段的倍率可能不同？[60 条片段记录](results/design/clips.csv)只用第 2 至 3 秒，同组五条共用一个倍率。 |

卷积表中 `Full` 为完整输出相对二范数误差，`N` 后缀为因果等长误差，`TailMaxAbs` 为尾部最大绝对误差。直接法、三路 FFT、合成 FFT 和 OLA 均以同一组合冲激响应的自编直接法为参考，门限 1e−12。流式调用示例见 [irregularFrames](../src/evaluation/check_convolution_paths.m)。

## 文件使用边界

验收目录的 `clips` 含标明架构的技术对照片段。每组为原音、FIR、二阶并联、四阶并联和串联，顺序与名称见 `clips.csv`。原有 `baseline/listening-player.html` 必须和同级 `listening` 文件夹一起保留，里面的九条只比较原音、FIR 和二阶并联。技术数据不填入真人反馈表。独立克隆验证仅代表同机复现，第二台电脑、实际设备出声和个人答辩仍需本人确认。

音频随包保留署名。[Michael Scherer 朗读的 Gettysburg Address](https://commons.wikimedia.org/wiki/File:LibriVox_-_Everrett_Copy_of_the_Gettysburg_Address_-_Michael_Scherer.ogg) 的来源页标为公有领域。[Funk Game Loop](https://www.incompetech.com/music/royalty-free/index.html?isrc=USUAN1100839) 由 Kevin MacLeod (incompetech.com) 创作，采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。对照片段经过裁剪、单声道转换、重采样和电平调整，处理版另加均衡。
