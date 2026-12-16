# 成员 3｜IIR 三频段滤波与稳定性

> 并联 IIR 模块记录。串联 IIR 与整机定版数据另见下方链接。 [当前设计与复验](astra-design.md) · [定版计时](results/design/timing.csv)

[整机复跑、选型交接与两分钟答辩](member-3-iir-closeout.md)

## 运行和交接

在仓库根目录打开带 Signal Processing Toolbox 的 MATLAB。

```matlab
cfg = setup_project();
bank = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);
x = load_reference_audio(cfg, 'speech');
yLow = bank.low.gain * sosfilt(bank.low.sos, x);
[HBand, HTotal] = iir_bank_response(bank, cfg.eval.gridHz, cfg.presetsDb);
results = run_iir_sweep(cfg, fullfile(tempdir, 'ee301fz-iir'));
```

- **给成员 6**。按低、中、高读取 `bank.low`、`bank.mid`、`bank.high`。各支路有 `sos`、`gain`、`z`、`p`、`k`、`order`、`maxPoleRadius`。将 `gain*sosfilt(sos,x)` 的因果等长输出代入原有组合式。整机函数可用时，执行 `y = apply_equaliser(x, cfg.presetsDb(5,:), 'iir', bank)`。
- **给成员 7**。`iir_bank_response` 的输出按频率排在行上，`HBand` 的三列为低、中、高，`HTotal` 的每列对应 `cfg.presetsDb` 的一行。MATLAB 扫描导出各候选的 SOS、零极点、验收频点、核心区误差、交界及有限性，`iir-sweep.mat` 额外保留全部复频响、展开相位与群延迟。局部计时用公共 WAV、P4、预热及 `timeit`，供成员 7 在与 FIR 相同的电脑上复跑。
- **报告图表来源**。见 [复核证据目录](results/iir-design/) 和对应表头。MATLAB 默认将复跑结果写入 `docs/results/iir-design/matlab/`，也可以传入临时目录。

原生扫描已在 MATLAB R2026b Update 1（MACA64）和 Signal Processing Toolbox 26.2 运行。SciPy 1.13.1 独立复核使用同一共享配置及仓库内两段原始 WAV，两套运行的代表频点增益最大差为 8.4e-13 dB。MATLAB 与 SciPy 的 SOS 节配对和排序可能不同，比较时以复响应、极点及输出为准。复跑 SciPy 版本需要 NumPy、SciPy 和 Matplotlib。下例在仓库根目录运行，生成包含完整网格数据的独立证据包。

```sh
python3 src/iir-design/verify_iir_scipy.py --repo . --out /tmp/ee301fz-iir-scipy
```

[MATLAB 各节系数及整体增益](results/iir-design/matlab/sos.csv) · [MATLAB 零极点](results/iir-design/matlab/zeros-poles.csv) · [完整复响应、相位和群延迟 MAT 文件](results/iir-design/matlab/iir-sweep.mat) · [独立复核元数据与 WAV 哈希](results/iir-design/scipy/metadata.json)

## 方法

采样率 48 kHz，Nyquist 频率 24 kHz。Butterworth 原型阶数取 2、3、4。低通使用 `250/24000`，带通使用 `[250,2500]/24000`，高通使用 `2500/24000`。先从 `butter` 取数字零点、极点及原始增益，再经 `zp2sos` 转成 SOS 并保存独立整体增益。对离线片段采用零初始状态。原型低通转换到带通时，频率映射使每个原型极点生成两个极点，实际阶数依次为 $n$、$2n$、$n$。[Butterworth 设计](https://www.mathworks.com/help/signal/ref/butter.html) [SOS 和整体增益](https://www.mathworks.com/help/signal/ref/zp2sos.html)

令 $q=e^{-j 2\pi f/F_s}$。每条支路的复频响等于其整体增益乘各 SOS 的传递函数。三个滑块给出低、中、高顺序的 $G_i$（dB），线性幅度倍率 $g_i=10^{G_i/20}$。整机响应为 $H_\mathrm{EQ}=1+\sum_i(g_i-1)H_i$。P0 时全部权重为零，输入经直通项原样返回。实验扫 20 Hz–20 kHz，在 100、1000、6000 Hz 单独计算响应，并用 1 s 单音的后半秒进行稳态投影测量。SciPy 独立核对使用 2 s 单音的后一秒。核心区分别为 60–150、600–1600、5000–10000 Hz，误差按共享对数网格计算；交界局部区间以分界为中心向两侧各取三分之一倍频程。群延迟取展开相位对数字角频率的负导数，换算毫秒后屏蔽响应低于 −60 dB 的位置。

## 稳定性与反馈

| 原型阶数 | 低／中／高实际阶数 | 低／中／高 SOS 行数 | 低通最大极点模 | 带通最大极点模 | 高通最大极点模 |
| ---: | :---: | :---: | ---: | ---: | ---: |
| 2 | 2／4／2 | 1／2／1 | 0.977126 | 0.978181 | 0.793476 |
| 3 | 3／6／3 | 2／3／2 | 0.983772 | 0.985760 | 0.850335 |
| 4 | 4／8／4 | 2／4／2 | 0.987556 | 0.989398 | 0.883702 |

因果支路的数字极点全部严格位于单位圆内，满足 BIBO 稳定条件。有限性检查使用单位冲激、仓库固定的 10 s 语音和 10 s 音乐，覆盖三个原型阶数和五个预设。0 dB 全平误差为 0。[有限性、长度和全平数据](results/iir-design/scipy/finite_checks.csv)

![二阶基线的三支路零极点图](results/iir-design/scipy/poles_baseline.png)

基线低通只有一节，其外部增益 $g_0=0.0002616526951$，把增益并入该节输出后，零状态差分方程为

$$y[m]=g_0\bigl(x[m]+2x[m-1]+x[m-2]\bigr)
       +1.95372795 y[m-1]-0.95477456 y[m-2].$$

过去的输出参与计算，因而单位冲激结束后仍会产生衰减的响应。图中的单位圆给出极点稳定判断的边界。重合零点在同一坐标处显示。[SOS 滤波公式](https://www.mathworks.com/help/signal/ref/sosfilt.html)

## 阶数取舍

![三个阶数的低通、带通和高通幅相响应与群延迟](results/iir-design/scipy/branch_response.png)

![P1–P4 的整机幅频响应及两处分界](results/iir-design/scipy/combined_response.png)


| 原型阶数 | P0–P4 代表频点最大误差（dB） | P1 在 250 Hz（dB） | P3 在 2500 Hz（dB） |
| ---: | ---: | ---: | ---: |
| 2 | 1.2932 | +1.7472 | +1.7472 |
| 3 | 0.8368 | −3.0102 | −3.0102 |
| 4 | 1.3353 | −10.5670 | −10.5670 |

三个阶数的 45 个代表频点检验均满足 1.5 dB 上限。P1、P2、P3 分别在 100、1000、6000 Hz 保持要求的变化方向。二阶在 P4 的 1 kHz 误差最大。三阶虽然在代表频点最准，二、三、四阶在 P2 中频核心区的最大误差分别为 3.55、5.15、6.56 dB，需随完整扫频一同报告。分界附近，各支路的复响应与直通项的夹角变大，P1 或 P3 对应的正权重可以与直通相消。阶数升到 4 时，切点的凹陷超过 10 dB。建议保留二阶作为联调配置。它在该组合方式下的分界起伏较小，三个分支合计 4 个 SOS。已用成员 6 分支的 `apply_equaliser` 逐个检查 3 个阶数 × 5 个预设 × 2 段 WAV，共 30 个 IIR 接口用例。最终选型与成员 6、7 在同机整机评测后确认。[稳态单音](results/iir-design/scipy/anchor_gains.csv) · [核心区误差](results/iir-design/scipy/core_metrics.csv) · [交界局部极值](results/iir-design/scipy/transition_extrema.csv)

群延迟随频率与预设变化。基线二阶在 P4 下，低、中、高核心区的群延迟中位数分别为 0.513、−0.120、0.004 ms。负值描述局部相位斜率，时域实现仍是因果的。汇总时应读取 `iir-sweep.mat` 的相位和群延迟，并结合幅度解释深陷处的尖峰。P0 的复响应恒为 1，群延迟为 0。FIR 与 IIR 的同机耗时由相同的输入和预设测出，和滤波器群延迟分别列出。

### 本机计时

下表用同一次原生运行的 `timeit` 计时，P4 每次处理 480000 个样点。计时涵盖三路 SOS 滤波和组合，输入已读入内存。成员 7 汇总 FIR／IIR 时应在同一台电脑复跑两套模块。 [原始计时数据](results/iir-design/matlab/local-timing.csv)

| 原型阶数 | 语音（ms） | 音乐（ms） |
| ---: | ---: | ---: |
| 2 | 8.64 | 11.46 |
| 3 | 8.33 | 8.64 |
| 4 | 9.14 | 8.92 |

## 相关工作

Rämö 等人 [1] 将多路二阶 IIR 滤波器与直通项并联。其方法预先固定各节极点，从滑块设置构造最小相位目标响应，再用最小二乘联合求解各节分子及直通增益。联合求解考虑了相邻频段的相互作用，论文所示三个算例的全频最大幅度误差为 0.00–0.75 dB。精度受固定极点的数量和分布限制，滑块设置改变时需要重新求解系数。本项目用固定的 Butterworth 支路降低参数更新开销。可比较的后续改进是，在现有频率网格上联合拟合直通与支路权重，以降低交界偏差，并检查能否保留全平精确还原和交互速度。[作者的论文配套页面](https://research.spa.aalto.fi/publications/papers/ieee-taslp-pge/)

[1] J. Rämö, V. Välimäki, and B. Bank, “High-precision parallel graphic equalizer,” *IEEE/ACM Trans. Audio Speech Lang. Process.*, vol. 22, no. 12, pp. 1894–1904, Dec. 2014, doi: 10.1109/TASLP.2014.2354241. [论文 DOI](https://doi.org/10.1109/TASLP.2014.2354241)

## 个人答辩

1. **为什么有反馈？** SOS 分母对应先前输出，乘上反馈系数后参与本时刻计算。指向基线低通的两项 $y[m-1]$、$y[m-2]$，解释冲激后响应为何会延续。
2. **怎样判断稳定？** 指着零极点图的单位圆，读出基线带通的最大极点模 0.978181。严格小于 1 表示因果系统各自然响应衰减。再用公共语音、音乐和冲激有限性结果说明实际核验。
3. **为什么带通实际阶数翻倍？** 低通原型每个极点经过带通频率映射产生两个极点，原型二阶对应带通四阶，使用两个 SOS。
4. **三个滑块为何会在交界互相影响？** 每个输出带着各自相位，与直通项作复数加法。用 P1 的 250 Hz 举例，阶数从 2 到 4 时整机从 +1.75 dB 变到 −10.57 dB。全平时三项权重均为零，因此这种干涉消失。
5. **跨模块问题。** FIR 基线的三个对称支路共享 256 样点的延迟，直通也需延迟 256 点；IIR 按本项目选择直接以输入为参考，非平坦预设的群延迟由相位曲线测量。
