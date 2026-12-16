# 成员 3｜联调验收与答辩

> 并联 IIR 阶段记录。二阶用于原盲听，四阶用于分界相消演示，串联使用 Q=0.35。 [当前设计与复验](astra-design.md) · [定版计时](results/design/timing.csv)

[设计报告、系数与扫频实验](member-3-iir-design.md)

## 交付和复跑

| 执行方案 | 已交付证据 |
| --- | --- |
| 三路基线 SOS 和整体增益 | `design_iir_bank`，低、中、高实际阶数 2／4／2。[MATLAB 系数](results/iir-design/matlab/sos.csv) |
| 稳定性、冲激和公共音频 | 三个候选全部稳定，最接近单位圆的极点模为 0.989398。整机测试覆盖冲激、语音、音乐，所有 45 组输出均有限且等长。9 组 P0 的全平误差均为 0。[零极点](results/iir-design/matlab/zeros-poles.csv) · [整机输入检验](results/iir-design/integration/interface-inputs.csv) |
| 扫描原型阶数 2、3、4 | `run_iir_sweep` 保存分支与整机复频响、相位、群延迟及核心区误差，`check_iir_integration` 通过组员 6 的实际入口复测三个代表点和两处分界。[频响 MAT 文件](results/iir-design/matlab/iir-sweep.mat) · [整机稳态幅相逐例数据](results/iir-design/integration/interface-tones.csv) |
| 选型、报告、文献与面试 | 成员 3 推荐原型二阶；报告含反馈方程、稳定性讨论、IEEE 文献评述及改进思路。下文附流程图、两分钟讲稿及待组内确认事项。[报告小节](member-3-iir-design.md) |

在仓库根目录用 MATLAB R2026b Update 1 和 Signal Processing Toolbox 26.2 运行。

```matlab
cfg = setup_project();
check_project_setup();
out = fullfile(tempdir, 'ee301fz-member3');
sweep = run_iir_sweep(cfg, fullfile(out, 'sweep'));
[tones, inputs, timing] = check_iir_integration(cfg, fullfile(out, 'interface'));
addpath(fullfile(cfg.root, 'docs', 'results', 'iir-design', 'integration'));
sameMachine = run_iir_handoff_comparison(fullfile(out, 'comparison'));
```

整机使用主分支快照 `f51f684` 的 `apply_equaliser`，与成员 6 分支 `e7acba1` 中的对应文件逐字节一致。测量用 1 s 正弦的后 0.5 s，拟合正弦和余弦得到稳态复增益。比较 2／3／4 阶、P0–P4 及五个频点，共 75 组，全部通过。复增益最大绝对残差为 1.09e-13，相位最大绝对残差为 2.11e-11°。100、1000、6000 Hz 共 45 行按 1.5 dB 门槛验收。250、2500 Hz 两处分界共 30 行记录幅度、相位及与解析响应的复数误差，`TargetDb` 留空。检查通过后可从 [P4 整机计时表](results/iir-design/integration/interface-timing.csv) 取数据。

## 处理结构和选型

```mermaid
flowchart LR
    X["输入 x[n]"] -->|"直通"| S((Σ))
    X --> L["低通 SOS × 整体增益"]
    X --> M["带通 SOS × 整体增益"]
    X --> H["高通 SOS × 整体增益"]
    L -->|"× (gLow − 1)"| S
    M -->|"× (gMid − 1)"| S
    H -->|"× (gHigh − 1)"| S
    S --> Y["因果等长输出 y[n]"]
```

| 原型阶数 | SOS 总数 | 代表点最大误差（dB） | 核心区最大误差（dB） | 分界窗口最大峰谷差（dB） |
| ---: | ---: | ---: | ---: | ---: |
| 2 | 4 | 1.293 | 3.552 | 3.840 |
| 3 | 7 | 0.837 | 5.146 | 6.586 |
| 4 | 8 | 1.335 | 6.556 | 9.252 |

核心区最大误差取 P1–P4 的全部核心区网格点。峰谷差取每个预设在每个分界的 ±⅓ 倍频程窗口内的最大与最小增益之差，再取两处分界及所有预设的最大值。原型二阶同时降低核心区最大误差、分界窗口峰谷差和实现节数。三阶的三个代表点最接近目标，整条曲线的分界凹陷更深。四阶在 P1 的 250 Hz、P3 的 2500 Hz 均为 −10.57 dB。 [原生核心区数据](results/iir-design/matlab/core-errors.csv) · [原生分界数据](results/iir-design/matlab/crossovers.csv)

同机对照用同一代码入口、两段 480000 点音频和 P4，预热后使用 `timeit`。本次早期快照使用 512 阶 Hamming 参考 FIR、内置 `conv` 回退及成员 3 的正式 IIR。音频对照同时复跑语音 P2 和音乐 P1，与组员 1 的比较方式一致。之后已用正式 FIR 和 FFT 完成整机复测。 [同机预览计时](results/iir-design/integration/comparison-timing.csv) · [语音与音乐对照](results/iir-design/integration/comparison-metrics.csv)

## 两分钟个人答辩

展示 [P1–P4 的整机幅频响应图](results/iir-design/scipy/combined_response.png)，指向虚线标出的分界。

**0–25 秒｜设计。** 我负责 IIR 滤波。在 48 kHz 下设置 250 Hz 和 2500 Hz 两个分界，设计 Butterworth 低通、带通和高通。二阶原型得到二阶低通、四阶带通、二阶高通，全部用 SOS 实现。带通映射把每个低通原型极点变成两个极点，所以实际阶数翻倍。

**25–50 秒｜稳定性。** SOS 差分方程用到过去的输出，因此存在反馈。二阶基线最大的极点模是 0.978181，小于 1。用单位冲激、语音和音乐验证，全部输出有限。三个增益设为 0 dB 时，三路改变量变成零，只剩直通输入。

**50–95 秒｜结果。** 二、三、四阶都通过三个代表频点的 1.5 dB 门槛。请看图中 P1 的 250 Hz，三个候选分别是 +1.75、−3.01、−10.57 dB。阶数改变了支路相位，支路和直通项在分界处可能相消。二阶的核心区最大误差和分界峰谷差都更小，只需四个二阶节，因此我建议用二阶联调。

**95–120 秒｜跨模块问题。** FIR 基线的三个对称支路都有 256 样点延迟，所以直通也要延迟 256 点，约 5.33 ms。IIR 直接用输入作参考，非平坦预设的群延迟由展开相位的斜率随频率计算。解释延迟时把这个量与程序计时分开。

## 小组验收时复核

- 已完成正式 FIR 与 FFT 同机对照。复核时注明二阶并联是原盲听基线。
- 收到报告合稿和视频样片后，核对 48 kHz、两处分界、二阶对应 2／4／2、外部增益只乘一次及全平直通。图表应与报告中标明的提交及数据相符，保留交界处的负增益与核心区最大误差。
- 由组员使用另一台电脑从干净克隆运行上述接口。集中验收可直接查看 `interface-tones.csv` 的 250 Hz、2500 Hz 行，个人面试以实际问答为准。
