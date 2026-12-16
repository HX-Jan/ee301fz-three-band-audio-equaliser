# 成员2：FIR三频段设计、窗口实验与交接

> 早期 FIR 模块实验。保留原表与当时环境，单模块重绘仅在独立副本中执行。 [当前设计与复验](astra-design.md) · [定版计时](results/design/timing.csv)

## 复现

在仓库根目录、MATLAB R2025b + Signal Processing Toolbox运行：

```matlab
cfg = setup_project();
check_project_setup();
bank = design_fir_bank(cfg, 512, 'hamming');
result = run_member2;
```

`run_member2` 依次生成候选实验、公共音频验证和真实 `apply_equaliser` 接口检查。也可分别运行 `run_fir_sweep(cfg)`、`run_fir_audio_validation`、`check_fir_integration`。

图表重绘：

```powershell
python -m pip install -r scripts/fir-design/requirements.txt
python scripts/fir-design/render_figures.py
python scripts/fir-design/render_real_audio.py
```

已提交CSV、系数与图表位于 [results/fir-design](results/fir-design/)。复跑产生的完整MAT、因果原始输出和试听WAV位于其 `matlab/`、`audio/` 子目录；这些较大文件可从代码和已提交公共音频确定性重建。

## 设计与接口

使用公共配置 `cfg.fsHz=48000`、`cfg.crossoverHz=[250 2500]`。两个同阶对称窗低通产生三个互补分支：`low=h1`，`mid=h2-h1`，`high=deltaDelayed-h2`。三个系数列向量的和等于共同延迟冲激，不对中高频另行归一化。

512阶基线为513个系数、256样点延迟（5.333 ms）。窗口为Hamming；比较256／512／1024阶，以及512阶Hann。`bank.low/mid/high` 可直接交给成员4、5、6，`bank.delay` 为整数样点。保留旧示例的 `cfg.Fs` 兼容，但与 `cfg.fsHz` 冲突时明确报错。

完整分析按公共对数频率网格计算；在100／1000／6000 Hz精确求响应，不用最近FFT频点替代。深阻带相位与群延迟读数屏蔽。代表点误差的1.5 dB阈值与核心区间误差分别记录。

## 主要结果

| 候选 | 延迟/ms | P0–P4代表点最大误差/dB | P1–P4核心区间最大误差/dB |
|---|---:|---:|---:|
| Hamming 256 | 2.667 | 0.511806 | 1.153045 |
| Hamming 512 | 5.333 | 0.035487 | 0.374219 |
| Hamming 1024 | 10.667 | 0.012921 | 0.020614 |
| Hann 512 | 5.333 | 0.013610 | 0.429762 |

四组均通过代表点要求。512阶Hamming保留为计划指定的联调基线；1024阶更准确但延迟更长。最终候选需结合成员7同机计时及小组试听选择，不宣称基线在全部指标上最优。

![三个FIR分支](results/fir-design/figures/01_branch_magnitude.png)

![阶数与延迟取舍](results/fir-design/figures/07_candidate_tradeoffs.png)

![公共音频的频谱变化](results/fir-design/figures/09_real_audio_spectra.png)

## 验证与完成度核验

| 成员2任务 | 核验结果 |
|---|---|
| 三分支、基线、候选及公共接口 | 完成；MATLAB实跑 |
| 对称、互补、随机信号、单音、非法输入 | 83/83数值检查通过 |
| 固定窗口的阶数实验、固定阶数的窗口实验 | 完成；全部候选及10组图可复现 |
| 成员1公共语音、音乐验证 | 40个有限且等长处理案例；8/8音频重建检查通过 |
| 历史提交 f51f684 的整机接口 | 100/100检查通过，最大归一化误差1.6653e−15 |
| 英文报告、选型理由、图注、原始结果表 | 完成，见下列文档 |
| 文献评述 | 完成；补Parks–McClellan评述，避免与成员1重复计数 |
| 面试材料与交接 | 已准备；本人仍需练习，最终小组验收按计划执行 |

整机检查覆盖四候选 × 单位冲激、短输入N<D、随机输入、公共语音、公共音乐 × 五预设。比较当前真实 `apply_equaliser` 与独立的内置 `filter` 参考。本页原表记录的是当时的内置 conv 回退。正式版已接入自编 FFT，默认接口为三路 FFT，演示使用合成 FFT。

实际录音取成员1相同2–3秒分析帧并补偿延迟。512阶基线：语音P2中频核心区间功率增益约−5.995 dB，音乐P1低频约+5.971 dB。试听与原音使用共同裁剪、共同缩放，原始因果输出保留；该结果不等于主观音质评分。

本次在主分支 `f51f6840b7a4c0c90ecb3621f4bde9aa392f5f52` 上核验。MATLAB R2025b Update 5，Signal Processing Toolbox 25.2，Windows 64位。来源/哈希见 [provenance.json](results/fir-design/provenance.json)。

## 报告与面试材料

- [英文FIR报告章节](member-2/report-section-en.md)
- [实录音频方法与英文结果补充](member-2/real-audio-validation.md)
- [个人文献评述](member-2/literature-review.md)
- [两分钟讲解与问答](member-2/interview-cn.md)

未修改其他成员源码、公共配置或参考WAV。个人FIR交付已完成；FFT、整机计时与 GUI 已完成，报告与视频仍需组内验收。
