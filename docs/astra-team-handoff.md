# 三频段音频均衡器 · 双语版 R5 小组分工与验收表

**执行期为 2026 年 12 月 16–27 日。** 时间均为北京时间。16–21 日沿用[原计划](project-plan-2026-12-07-to-21.md)的节点，具体时刻及 22–26 日安排为组内交接时间。手册第 4 页列出 **12 月 27 日提交一份小组报告和一个演示视频**，个人面试暂定 12 月 31 日。成员 7 负责核对课程平台的具体时间、时区和提交要求。

## 全员先核对版本

1. 下载 [EE301FZ-Equaliser-R5.zip](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/download/astra-eq-2026.12.17-r5/EE301FZ-Equaliser-R5.zip)，完整解压到新目录。旧压缩包和 GitHub 自动生成的 Source code 都不要用于本轮验收。保留个人草稿和已填写的听评表，避免覆盖原件。
2. 在 MATLAB 进入 `EE301FZ-Equaliser-R5/Project`，运行 `which run_equaliser_demo -all` 和 `which setup_project -all`，两者首行都应指向本次解压的 Project。若出现旧目录，关闭旧窗口，在 MATLAB 的 Set Path 移除旧工程路径，重新进入新目录并重启 MATLAB。
3. 运行 `run_equaliser_demo()`。应显示[中文首页](results/equaliser-demo-ui/zh-default.png)。调整低频后点右上角 EN，确认出现 `THREE-BAND AUDIO EQUALISER`，音源与增益保持不变。切回中文用 ZH。若没有开关，先检查解压位置和路径，暂停录屏。
4. 将包内 `START-HERE.txt` 的提交号和标签 `astra-eq-2026.12.17-r5` 交给成员 7 核对。按[23 项任务表](astra-tasks.csv)的负责人筛选，接收人核验后更新组内副本。仅在提交代码时从最新 `origin/main` 新建分支。

组内报告和视频统一使用 [R5 英文画面](equaliser-demo.md)和 `Evidence/gui/en-*.png`。仓库 `docs/results/equaliser-demo/` 的图片仅作历史存档。正式数据取自仓库 48 kHz 无损 WAV，MP3、M4A 仅供自定义试听，有损源在 16 kHz 以上可能已截频。

## 盲听交接进度

[PR #33](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/pull/33) 已合并。R5 保留原 R4 试听素材，收录成员 2 整理的[中英文结果](results/blind-listening-r4/README.md)及[分场景计数](results/blind-listening-r4/preference-counts.csv)。三位听众各评价三个场景，共九条反馈。P1 三票 A，P2 两票原音、一票无偏好，P3 原音、A、B 各一票。无人报告破音或意外音量突跳。渐进响度变化单独保留。

| 任务 | 当前进度与下一步 |
| --- | --- |
| 12 · 试听准备 | 素材已使用。6 与 1 留存播放设备、音量和顺序记录。包内空表仅为模板。 |
| 13 · 独立听评 | 匿名汇总已合并。2、4、5 在组内保留各自原表，配合核对差异，无需重复填表。 |
| 14 · 主持人复核 | 18 日 20:00 前，1 核对三份原表，6 复核顺序、异常备注和映射。确认后将匿名结论交 7。如有差异，先核实再修订。 |

成员 7 在报告中注明三人重复评价，九条反馈不能作为九名独立听众。结论仅覆盖 512 阶 Hamming FIR 与二阶原型并联 IIR，不外推至串联或四阶并联，也不以主观反馈替代削波测量。

## 本次更新后各组员先核对什么

[技术验收记录](results/technical-acceptance-20261217/README.md) · [修正计时表](results/technical-acceptance-20261217/FIR路径与计时.csv) · [核对依据](results/technical-acceptance-20261217/技术复核.md)

| 成员 | 本轮交接 |
| --- | --- |
| 1 | 用 R5 完整包在第二台电脑运行下方验收命令，实际确认出声并交 7 记录。 |
| 2 | 核对 512 阶 Hamming、513 抽头和 256 点延迟。区分 5.33 ms 群延迟与执行耗时。 |
| 3 | 复核串联 Q=0.35 和四阶并联。技术演示的四阶并联与原试听的二阶并联分开说明。 |
| 4 | 修正交叉验证口径。8192 点 FFT 对照为 3.886×10⁻¹⁶，48000 点交接数据为 6.106×10⁻¹⁶。 |
| 5 | 按修正表复核四条路径和八个复测值。提交其他材料前从最新 main 迁移，不沿用 PR #30 的旧对照表。 |
| 6 | 用 R5 的英文界面，按 Combined FFT、Overlap-Add、Three-Branch FFT、Direct Convolution 排列，检查图注和镜头。 |
| 7 | 登记七人提交号，核查引用批次和异机记录。保留组员 2、4、5 的贡献署名。 |

## 七人分工

| 成员 | 先交什么 | 后续责任 | 任务编号 |
| --- | --- | --- | --- |
| 1 | 音频、频谱与泄漏小节交 7，播放器交 6 | 管理九行记录，操作异机复验，复核提交回执 | 04、12、14、17、21 |
| 2 | FIR 选型及四窗图注交 7 | 保留 L01 原表并协助复核，复核视频 FIR 参数 | 05、13 |
| 3 | IIR 双拓扑、Q 和相消推导交 7 | 核对样片 250 Hz 读数与整机延迟 | 06、18 |
| 4 | 卷积参考及小节交 5、7 | 与 7 复核 PR #24 剩余材料，留存 L02 原表 | 02、07、08、13 |
| 5 | FFT、OLA 误差和计时表交 6、7 | 与 4 复核同输入误差，留存 L03 原表 | 08、13 |
| 6 | 整机框图、流程图和英文截图交 7，完成 R5 初录 | 复核听评并揭盲、录制有声视频、协助异机排错 | 09、11、12、14、15、17、18、20 |
| 7 | 核对 Moodle 与七人 R5 提交号，汇总图表、文献和报告 | 验收、统稿、提交并保留回执 | 01–03、10、14、16–21 |

全员给 6 提供演示要点，复核合稿和视频，参加集中验收。第 22、23 项由每人独立完成，匿名互评截止时间按 Moodle 通知，个人面试必须出席。如需复听，使用 `Evidence/baseline/listening-player.html`，保留同级 `listening` 文件夹。带架构名称的 `Evidence/clips` 仅作技术对照。

## 每人交什么

**12 月 16 日的参数核对如有遗漏，请在 17 日交接前补齐。** 成员 2、3、6 复核[定版参数](astra-design.md)，向 7 标出疑问。成员 7 核对 R5 发布版提交号和平台要求。**17 日 18:00 前**，成员 1–6 把各自英文小节、带英文图注的图表、原始数据路径、运行入口和提交号交给 7。成员 6 同时收取各模块的演示要点。已写过的小节直接校订，保留原作者署名。

| 负责人 | 具体任务及交接 | 验收时看什么 |
| --- | --- | --- |
| **1 · 音频与频谱** | 更新[音频小节](member-1/report-section-en.md)，核对素材授权、时间段、泄漏和频谱标度。18 日与 6 核对原表和 R4 试听素材，19 日主操作异机复现。 | 交[语音](results/evaluation/extended/speech.png)和[音乐](results/evaluation/extended/music.png)图注，对照[功率表](results/evaluation/extended/power.csv)解释 P4 音乐中频为何只变化约 −0.24 dB。核对 Harris 文献。 |
| **2 · FIR** | 在[原小节](member-2/report-section-en.md)补 256、512、1024 阶和四窗对照。用公共配置核验 sinc 与 fir1、对称性及互补冲激，向 6、7 说明主展示参数。 | 交[四窗图](results/evaluation/extended/windows.png)及[数据](results/evaluation/extended/windows.csv)。能解释 512 阶对应 513 抽头、256 点延迟，以及矩形窗和 Blackman 的过渡带取舍。核对 Parks–McClellan 文献。 |
| **3 · IIR** | 在[原 IIR 分析](member-3-iir-closeout.md)上补充串联架构英文小节。对比 2、3、4 阶并联与三节串联，核对极点、预畸变、P0 直通与正负增益互逆。 | 交[整机对照图](results/evaluation/extended/systems.png)，从复响应推导 P1 在 250 Hz 的 −10.57 和 +3.00 dB。解释 All6 残余纹波及 Q 的取舍。核对 Rämö 等人的方法与本组基线的区别。 |
| **4 · 时域卷积** | [PR #24](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/pull/24) 的两份源码已按 `f22fdfb` 纳入。技术数据已核对，和 7 从当前 main 新开分支，只移植校订后的说明。实验附件另存独立目录，保留历史原件。把[时域小节](results/time-convolution/report_section.md)和[同输入误差表](results/design/convolution.csv)交给 5、7。 | 展开短例得到 `[1;1;1;-3]`，说明完整输出长度与整机截断位置。保留 5/5 回归结果，注明自编直接法与内置 conv 的角色。和 5 共签一张同输入、同系数的误差表。 |
| **5 · 频域卷积** | 扩充[FFT 小节](member-5-fft-convolution.md)，复核补零不足的混叠、三路 FFT、合成 FFT 和 OLA。给 6 一张演示用对比表，给 7 交误差、计时和 Stockham 文献核对结果。 | FFT 原检查 5/5。用 4 的参考结果核对 OLA 完整尾部和非整帧输入，相对误差 ≤ 1e−12。能区分 2048 点帧的采集时间、滤波群延迟和 [timeit 实测](results/design/timing.csv)。 |
| **6 · 整机与视频** | 写整机交互与削波小节，画清输入、三种架构、保护、播放及导出的信号流程。组织盲听，负责录音录屏、剪辑和修复现场问题。17 日 22:00 前交初录，18 日交有声样片。 | 录屏前切换 EN，按[场景表](equaliser-demo.md)演示三滑块、三架构、四条 FIR 路径、原音与处理后试听、250 Hz 凹陷、±1 平顶和奇次谐波。演示 Import Audio 和 Export WAV，检查 48 kHz / 24 位单声道输出，提交有声视频与各场景时间码。 |
| **7 · 评测与总报告** | 汇总 2、3、6 的参数决定，复核[评测小节](member-7/report-section-en.md)及 Välimäki 与 Reiss 的文章编号 129。结合[五篇英文评述](literature-review-5-articles.md)整合 IEEE 报告，管理版本表、问答记录与提交回执。 | 核对 96 条整机响应、288 行分频段结果、32 组计时和[独立复核](results/design/verified.json)。检查封面、150–250 词单段摘要、框图与流程图、两节五篇综述、实验分析、局限、结论和 IEEE 引用。 |

## 统一参数和证据

1. **本版参数**。FIR 以 512 阶 Hamming 展示线性相位，串联以 Q=0.35 展示低计算量，二阶并联保留为历史试听基线，四阶并联展示分界相消。成员 2、3、6、7 复核[候选表](results/design/candidates.csv)并记录组内确认。比较一项指标时保持音频、增益、机器和计时范围一致。
2. **听评复核**。成员 1 按[模板字段](member-1/listening-record.csv)检查 L01–L03 各有 P1、P2、P3 一行，核对变化描述、偏好、破音、意外音量突跳和备注。成员 6 按[试听流程](member-1/acceptance.md)核对每行 A/B 次序和播放器映射，必要时按原音量复听并记录。个人表不上传 GitHub。
3. **版本和数据**。历史七候选、105 个代表点与扩展十六候选分开引用。整机群延迟用[扩展系统表](results/evaluation/extended/systems.csv)，不能用单支路延迟替代。引用计时时标注 MATLAB 版本、P4、10 秒和具体路径。GUI 单次耗时只作演示。报告使用仓库 `docs/results/design/timing.csv` 的同轮数据，仓库 `docs/results/evaluation/extended/timing.csv` 属于扩展实验。R5 包内 `Evidence/extended/timing.csv` 原样保留 R3 独立复测。三批结果分开标注。保留公共 WAV 和历史 CSV 原件。

## 复现与收尾

| 组内截止时间 | 责任人和通过条件 |
| --- | --- |
| 12 月 18 日 22:00 | 7 发报告合稿，6 发有声样片。1 核授权和音频，2–5 标出技术错误的页码或视频时间码。每人回复通过或列明待修项。 |
| 12 月 19 日 20:00 | 1 在另一台电脑独立解压 R5 完整包，7 见证并记录版本，6 处理故障。运行下方命令，核对中英文切换、四种格式导入和 WAV 回读，实际试听语音和音乐，分别检查四条 FIR 路径和两种 IIR。记录设备、音量、路径、结果及复现步骤。 |
| 12 月 20 日 20:00 | 7 比对 R5 标签与主分支差异，冻结交付提交号和报告候选，6 冻结同版本视频。更新代码后，相关成员重跑受影响的实验，替换对应表格、图和镜头。 |
| 12 月 21 日集中验收 | 全组检查代码、异机记录、九行试听表、报告和视频。每人拿一张图讲两分钟，再回答一个跨模块问题。7 记录未通过项、责任人、复验时间。 |
| 12 月 22–26 日 | 责任人修复并复验。26 日前 7 和 6 分别复查最终 PDF 与视频，另一名组员完整打开并播放。7 负责统一提交，1 复核回执，确保在课程平台截止前完成，避免重复提交。 |

## 第二台电脑验收

用 R5 完整包，先对照发布页的 ZIP SHA-256。打开 MATLAB，将当前目录设为解压后的 Project。需要 Signal Processing Toolbox。复测生成的文件写入独立临时目录。

```matlab
which check_release -all
out = check_release();
disp(out)
```

看到 `R5 TECHNICAL PASS 12/12` 后保存输出目录。若提示缺少清单，请重新完整解压。若提示跳过编解码器，请检查输出目录下的 gui.log。调整到安全音量后可执行 `check_playback(out)`，该命令会播放 12 个短片段。再运行 `run_equaliser_demo()`，实听语音与音乐的各路径，记录设备、音量和实际结果。

保留 machine.json、paths.csv、gui.log、playback.csv、baseline/machine-checks.txt 和[异机记录](member-1/acceptance.md)。脚本通过、实际出声、听众反馈分别登记。成员 7 如需完整重测 32 组计时，按[设计复验](astra-design.md)运行 `verify_astra.ps1`，新结果单独保存。

Git 用户可用 `git rev-parse astra-eq-2026.12.17-r5^{commit}` 对照包内 START-HERE.txt。开发另从当前 origin/main 建分支。Git 克隆和 GitHub 自动生成的 Source code 缺少外层清单，请用完整包做上述核验。

**每人交接格式**。在组内共享目录按成员编号交付，附上“成员编号｜提交号｜文件或链接｜实测结果｜待修项及负责人｜复核人”。代码修复从最新主分支单独开 PR。含姓名学号的报告、原始试听表、录屏和平台回执留在组内。每人还须自行完成 Moodle 匿名互评并参加个人面试。
