# 评测自动摘要（run_evaluation 生成）

- 时间：2026-12-07 15:59:13
- MATLAB：24.2.0.3212159 (R2024b) Update 9；Signal Processing Toolbox：24.2
- 输入：assets/audio/speech.wav 与 music.wav（各 480000 样点 @ 48000 Hz），已读入内存
- 计时口径：整机内存输入 → 因果等长输出，预热一次 + timeit 中位数，增益 P4
- 规格：验收频点误差 ≤ 1.5 dB；全平误差 ≤ 1e-10；IIR 极点模 < 1

## 选型结论
- FIR hamming 512 阶（联调基线，通过验收）
- IIR 原型 2 阶（联调基线，通过验收）
- 通过验收的 FIR 候选：hamming 256 阶(最大频点误差 0.51 dB)；hamming 512 阶(最大频点误差 0.04 dB)；hamming 1024 阶(最大频点误差 0.01 dB)；hann 512 阶(最大频点误差 0.01 dB)。
- 通过验收的 IIR 候选：原型 2 阶(最大频点误差 1.29 dB)；原型 3 阶(最大频点误差 0.84 dB)；原型 4 阶(最大频点误差 1.34 dB)。

## 滤波延迟与程序耗时
- FIR 的滤波延迟 = 阶数/2 个样点（512 阶 → 256 样点 ≈ 5.33 ms），恒定且与实现无关；
- IIR 参考支路不引入公共延迟，群延迟随频率变化（见 group-delay.csv，-60 dB 以下已屏蔽）；
- 程序耗时在 timing.csv 单独一列，与滤波延迟分开报告，二者不可混用。

## 一致性抽查
- IIR 基线分支复响应与 iir_bank_response 的最大差 9.788e-14（应接近机器精度）。

## 复跑说明
```matlab
cfg = setup_project();
results = run_evaluation();
```

成员 2 的 design_fir_bank 与成员 5 的 conv_fft 合并后会自动被采用；
FIR 计时当前的卷积方式以 timing.csv 的 ConvMethod 列为准。