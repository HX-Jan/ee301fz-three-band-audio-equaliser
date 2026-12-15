# 整机评测与个人答辩

在仓库根目录按 [README](../README.md) 复现。扩展实验沿用 48 kHz、250/2500 Hz 分界、P0–P4 和两段 10 秒参考 WAV。新增 All6 为三段同推 6 dB。所有数值取自本机双精度运算。

## 从系数到整机

```matlab
cfg = setup_project();
x = load_reference_audio(cfg,'music');
g = [6 -3 3];
b = design_fir_bank(cfg,512,'blackman');
yf = apply_equaliser(x,g,'fir',b,'ola');
c = design_iir_cascade(cfg,g,0.35);
yc = apply_equaliser(x,g,'iir-cascade',c);
p = design_iir_bank(cfg,4);
yp = apply_equaliser(x,g,'iir',p);
r = eq_response('iir-cascade',c,g,cfg.fsHz);
check_extended_dsp();
```

**FIR 为什么有固定延迟？** 阶数 N 为偶数，令 D=N/2。对频率范围 ±fc 的矩形理想响应做逆变换，再将中心移至 D。[白盒实现](../src/fir-design/whitebox_fir.m)按下式采样，采用归一化 sinc，最后除以抽头和，使直流增益等于 1。

$$h_c[n]=w[n] W\,\mathrm{sinc}(W(n-D)),\quad W=2f_c/F_s,\quad 0\le n\le N.$$

设归一化后的低通为 L、U，三支路依次为 L、U−L、δ[n−D]−U，相加正好消去两项低通。每支路关于 D 对称，线性组合也保持对称。预设下展开相位斜率为 −D。若任意极端增益引起实幅度过零，零点上相位无定义。512 阶时 256/48000 秒即 5.333 ms。

[窗型实验](results/evaluation/extended/windows.csv)取 512 阶、2500 Hz 低通原型，0.25 Hz 网格。过渡带量取幅度 0.9 到 0.1 的下降宽度，阻带从截止后首个局部极小值起算至 Nyquist。图中的约 −21 dB 是矩形截断后**低通滤波器**的最大阻带瓣。[窗型图](results/evaluation/extended/windows.png)

**并联为什么产生深谷？** 以线性增益 a 表示滑块，整机为 $1+\sum_k(a_k-1)H_k$。4 阶低通在截止点为 $-1/\sqrt{2}$。P1 在 250 Hz 得到 $20\log_{10}|1-(10^{6/20}-1)/\sqrt{2}|=-10.57$ dB。谷底在该点附近，网格最小值为 −11.22 dB。P0 的三项权重均为零，整机就是直通。

**如何独立得到 Butterworth 极点？** [白盒脚本](../src/iir-design/whitebox_butter.m)从单位圆左半平面的 N 个原型极点出发，$u_k=\exp[j\pi(2k-1+N)/(2N)]$，k 从 1 到 N。预畸变 $\Omega_i=2F_s\tan(\pi f_i/F_s)$ 消除双线性变换在指定分界处的频率偏移。低通极点为 $\Omega_1u_k$，高通为 $\Omega_2/u_k$。带通对每个原型极点求解

$$s^2-(\Omega_2-\Omega_1)u_k s+\Omega_1\Omega_2=0.$$

因此带通阶数翻倍。把每个模拟极点 s 映射至 $z=(2F_s+s)/(2F_s-s)$。左半平面映射到单位圆内部。模拟无穷远与原点分别映射至 −1 与 +1。逐因子带入增益后，与 MATLAB 的 butter 极点、SOS 复响应交叉检查。

**串联为什么没有同类抵消？** [串联实现](../src/iir-design/design_iir_cascade.m)将 250 Hz 低架、790.57 Hz 峰值和 2500 Hz 高架相乘。架式斜率 S=1，中频取 Q=0.35，接近几何中心除以频带宽度。对二次多项式 $us^2+vs+w$ 代入归一化的 $s=(1-z^{-1})/(1+z^{-1})$，清分母得到 $[u+v+w,2(w-u),u-v+w]$。每节以 $K=\tan(\pi f/F_s)$ 预畸变。改变增益符号即交换分子和分母，再按首项归一化。零增益节为恒等，全零直接返回原样本。每次改增益须重新设计。另见 [W3C Audio EQ Cookbook](https://www.w3.org/TR/audio-eq-cookbook/)。串联仍有频带重叠，All6 纹波为 1.28 dB。

## 指标的测量范围

- [整机结果](results/evaluation/extended/systems.csv)和[组合曲线](results/evaluation/extended/systems.png)覆盖 12 个 FIR、3 个并联和 1 个串联候选，每个 6 个预设。At 为分界精确采样值，Min、Max、Span 在分界频率除以和乘以 √2 的范围内统计。RippleDb 是全网格峰谷差，All6 行用于平坦度测试。Radius 为实现中的最大极点模，裕度取 1−Radius。
- [整机响应](../src/equaliser/eq_response.m)在 20–20000 Hz 每 5 Hz 取一点，计算 $-1000\,d\,\mathrm{unwrap}(\arg H)/d\omega/F_s$，其中 ω 的单位为 rad/sample。内部用中心差分，端点用单边差分，低于 −60 dB 的点屏蔽。3 阶并联 All6 在 250 Hz 降至 −46.66 dB，急剧相变处的导数对步长敏感。表中是离散估计，负群延迟不意味着提前获得未来的输入。旧版 group-delay.csv 仍描述孤立支路。
- [代表点和核心区](results/evaluation/extended/bands.csv)含 100、1000、6000 Hz 绝对误差及 60–150、600–1600、5000–10000 Hz 平均和最大绝对误差。All6 下 3 阶并联的纹波高达 52.65 dB，说明只看三个点可能漏掉分界缺陷。
- [实测功率](results/evaluation/extended/power.csv)使用 P4，比较保护前两版。FIR 去掉固定延迟并裁到共同长度。Welch 用 4096 点周期 Hann 窗、50% 重叠，不去均值。按 [0,250)、[250,2500)、[2500,24000] Hz 积分，再算十倍常用对数功率比。P4 的滑块为 +6、−3、+3 dB，串联音乐中频仅变化 −0.24 dB，频带内各频点由输入能量加权。STFT 使用 1024 点周期 Hann 窗、256 点步进，显示至 10 kHz。[语音图](results/evaluation/extended/speech.png) · [音乐图](results/evaluation/extended/music.png)
- [白盒实测](results/evaluation/extended/whitebox.csv)中最后两列是四种 Q 和多组正负增益下的互逆误差、最大极点模。[SciPy 复核](results/evaluation/extended/agreement.json)另用 firwin、Butterworth 零极点、正弦余弦式 biquad、oaconvolve 和 Welch 重算。[MAT 文件](results/evaluation/extended/responses.mat)的列顺序与 systems.csv 一致。

## 算力和延迟要分开

[计时表](results/evaluation/extended/timing.csv)为 R2024b Update 3、PCWIN64、P4、内存中 480000 点单声道整段输入到等长因果输出。预热后用 timeit，排除文件读写、滤波器设计与绘图。每种阶数使用 Hamming 代表相同长度的四窗运算。并联 Order 表示低通原型阶数，串联 6 表示三节总阶数。[对照图](results/evaluation/extended/timing.png)

[成本模型](../src/evaluation/eq_cost.m)按每个实系数乘法占一个 MAC 等效单位。三路时域为 3M+3，M=N+1。并联为每个 SOS 五次，加三项支路总增益和三项混合权重。串联三节共 15 次，P0 旁路时仍显示标称值。FFT 按完整复数基 2 估算，每次变换为 $2K\log_2 K$，逐频点乘法再加 4K。三路各做三次变换，合成后只需三次，合成系数另计 3M 次乘法。OLA 的 F 帧共 1+2F 次变换和 F 次频域相乘。按输入长度均摊，忽略纯加法、缩放、内存和库优化。此数值不是 CPU 指令计数。

[OLA](../src/fft-convolution/conv_ola.m)预计算一次 H，逐帧调用 [ola_frame](../src/fft-convolution/ola_frame.m)。每帧先叠加上次的尾部，再保留新的 M−1 点。末帧不足 2048 点时也要输出剩余尾部，完整长度为输入长度加 M−1。处理连续数据时可传递 state，系数保持固定。2048 点对应 42.67 ms 的采集时间。GUI 对文件离线处理，尚未验证声卡回调或实时调度。
