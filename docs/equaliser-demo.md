# 三频段音频均衡器 · Three-Band Audio Equaliser

将 MATLAB 当前文件夹设为仓库根目录，运行 `run_equaliser_demo`。初始为语音、P4、512 阶 Hamming FIR 与合成 FFT。左栏调参，上图显示因果系统特性，下图显示实际播放信号。滑块释放时按 1 dB 取整，重新处理并停止旧音频。硬削波可能很响，请先调低设备音量。

## 语言与音频

默认[中文界面](results/equaliser-demo-ui/zh-default.png)的窗口标题为「三频段音频均衡器  |  EE301FZ」。点右上方开关切换到 EN，英文标题为「Three-Band Audio Equaliser  |  EE301FZ」。英文模式使用 ZH 标示中文，点击开关即可切回。切换语言只刷新文案和图形，已加载的音频、参数、播放区间、处理样本和上一次的计时保持不变。

- **导入音频 / Import Audio** 支持 WAV、MP3、M4A 和 FLAC。通过 `audioread` 解码后对所有声道取均值，按需重采样至 48 kHz。外部音源显示格式，如「外部音频 (MP3)」或「Imported (MP3)」。如读取失败，请检查文件完整性与系统解码器。
- **MP3/M4A 仅用于自定义试听演示**。原文件若采用有损编码，16 kHz 以上可能已被截断。重采样和导出 WAV 无法恢复这些频率。正式论文与评测指标严格使用[仓库无损 48 kHz WAV](../assets/audio/README.md)。
- **导出 WAV / Export WAV** 默认文件名为 `equalised-output.wav`，以 48 kHz、24 位单声道 PCM WAV 无损封装保护后的全段音频。请使用新文件名。试听区间只影响播放，分析帧优先取 2–3 秒，短音频取开头最多一秒。局部图取该帧中央最多 30 ms。
- 脚本调用使用 `fig = run_equaliser_demo('off'); api = fig.UserData;`。用 `api.loadAudio(path)` 导入，旧入口 `api.loadWav(path)` 调用同一函数。`api.samples()` 返回当前试听区间的原音与处理音两列，`api.saveWav(path)` 写入全段处理音。界面显示本地化错误提示，直接调用 API 时错误抛给调用者。

## 建议录屏顺序

| 场景 | 操作 | 可核对的现象 |
| --- | --- | --- |
| 分界相消 | 音乐 → Parallel IIR → 原型 4 阶 → P1 → 勾选叠加 → 下图频段功率变化 | [250 Hz 凹陷](results/equaliser-demo-ui/en-topologies.png)处并联增益 −10.57 dB。切换架构只改变处理路径，滑块保持。 |
| 同推检验 | 三种架构叠加 → 全频 +6 dB → Welch 功率谱 | [FIR 平直，串联有小幅起伏，并联有两个深谷](results/equaliser-demo-ui/en-flatness.png)。图中输入和输出同倍率缩放。 |
| 语音与相位 | 语音 → Cascaded IIR → Q 0.35 → P4 → 取消叠加 → 整机群延迟 → STFT | [两张语谱图共用色标范围](results/equaliser-demo-ui/en-speech-stft.png)。切 P0 检查延迟归零，再切 P4 查看相频、冲激或单位圆零极点。 |
| FIR 实现 | 音乐 → FIR → P4，依次选择时域直接、三路 FFT、合成 FFT、分块 OLA | 对同一分析帧试听，观察耗时。时域直接计算时出现忙碌光标。切换阶数 256、512、1024 和四种窗，对照[原型响应](results/evaluation/extended/windows.png)。 |
| 削波 | FIR 512 阶 Hamming → 削波压力单音 → 低频 +12 dB → 波形局部 30 ms → 先保留峰值余量，再选硬削波 | [±1 平顶](results/equaliser-demo-ui/en-clip-wave.png)。切单边幅度谱，观察 [300、500、700 Hz 奇次谐波](results/equaliser-demo-ui/en-clip-harmonics.png)。上图只描述线性滤波器。 |

## 音频、视图与读数

- FIR 在 GUI 输入末尾补 D 个零，滤波后跳过前 D 点，保持输出与原音等长。默认保护模式给两版同时乘以同一系数，峰值不超过 0.99。硬削波模式将播放样点限至 ±1。波形、谱、语谱图与功率图都使用这对信号。
- 单边幅度谱对分析帧用周期 Hann 窗和相干增益校正。Welch 图给出全段功率谱密度，单位为 dB/Hz。功率柱状图比较目标与积分功率变化，信号能量集中在分界附近时二者可能相差明显。极低能量用功率下限保护，静音段的比值没有听感意义。
- 并联阶数控制 Butterworth 原型，串联 Q 仅调节中频峰值节，范围为 0.2–2。幅频、相频和群延迟可叠加。零极点视图隐藏未启用的支路，重合极点可能只显示一个标记。FIR 高阶求根可能稍慢。
- 底栏依次显示单次处理耗时、理论 MAC 等效值、整机群延迟范围、稳定裕度、保护前峰值与超满刻度样点数、播放缩放倍率。切换视图沿用上次处理读数。[计算口径与同机计时](extended-evaluation.md)
- 原三路径实验可用 `setup_project(); run_equaliser_path_comparison(tempname);` 复现。[历史对照表](results/equaliser-paths/audio-path-comparison.csv)保留原参数。`check_equaliser_demo()` 在隐藏窗口中检查双语文案、切换前后的样本、架构、谐波和音频读写，不启动音频设备。若系统无法编码 MP3 或 M4A，测试会标出跳过的格式。默认用 `exportapp` 将截图写入 [新版界面目录](results/equaliser-demo-ui/)，保留原像素并居中补边到 1920×1080。复跑时可用 `check_equaliser_demo(tempname)` 单独输出，避免覆盖已归档的截图。

## 小组需要实际完成的事项

| 谁负责 | 现场任务与保留的证据 |
| --- | --- |
| 成员 1、7 | 熟悉 MATLAB 的组员在**另一台电脑**干净克隆，记下提交号、MATLAB 与 Toolbox 版本。运行 `run_equaliser_demo`，滑动三个增益。用同一段音频依次试听 FIR 时域直接卷积、FIR 频域 FFT 卷积、IIR SOS，记录每条路径的实际出声。再运行音频验收脚本，保存 `machine-checks.txt` 与设备、回放和异常记录。[异机步骤](member-1/acceptance.md) |
| 成员 6 组织，成员 1 协助 | 至少三位组员在同一设备、同一音量听完 P1–P3。用试听页的顺序填完 9 行真实反馈。出现破音或异常音量突跳时，按相同条件重播并写明结果。[试听说明与记录](member-1/acceptance.md#小组试听) |
| 成员 2、3、4、5、7 | 各成员核对自己负责的图、数据和引用。成员 7 合成总报告，写明参数、运行环境、实验条件和局限。卷积计时区分自编直接法与 MATLAB 内置 `conv`。 |
| 成员 6 主录，全组核看 | 用同一冻结提交录制并审核演示视频，覆盖三滑块、三种架构、四条 FIR 路径、前后试听、削波和至少一张性能对比表。检查声音与画面能正常播放。 |
| 全组 | 参加个人答辩演练和组内验收，确认报告、视频和源码对应同一提交。由小组指定负责人在课程平台提交并核对回执。 |

组内计划安排 12 月 17–18 日汇总报告与视频样片、19 日异机复现、21 日集中验收。报告与视频的课程提交日期见执行计划。[执行计划](project-plan-2026-12-07-to-21.md)
