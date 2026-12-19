# 12 月 21 日集中验收：成员 5 两分钟讲图与问答准备

时间控制在 2:00 内。拿的图是 `docs/results/fft-convolution/zero-padding.png`（补零反例），必要时翻到 `crossover.png` 或 `docs/member-5/fir-demo-table.md`。

## 两分钟讲图（约 430 字，语速正常）

**0:00–0:25｜我是谁、做了什么。**
我是成员 5，负责频域卷积和循环混叠（OLA）。核心是 `conv_fft`：用 K 点 FFT 实现线性卷积，并回答一个问题——FFT 点数为什么不能太小。

**0:25–1:15｜指着 zero-padding 四联图讲。**
图上 A 是短例 `[1;2;3] * [1;-1]` 的正确线性结果：四个点，`[1,1,1,-3]`。B 是只用 3 点 FFT 的结果：第四个样点按模 3 折回第一个位置，变成 `1+(-3)=-2`，得到 `[-2,1,1]`。这就是循环混叠。C、D 用更长的 12 点乘 9 点序列说明它为什么隐蔽：`N+M-1=20`，用 16 点 FFT 时只有前 4 个点被污染，后面 12 个点完全正确——所以只抽查尾部是发现不了的。规则就是：`K ≥ N+M-1`，代码里取 `K=2^nextpow2(N+M-1)`；10 秒 48 kHz、513 抽头的文件 `N+M-1=480,512`，取 `K=524,288`。

**1:15–1:50｜结果与四条路径。**
36 组同输入对照全部低于 1e−12；四条 FIR 路径的最坏 N 点相对误差是：Direct、Three-Branch、Combined、OLA 分别为 1.257e−15、1.109e−15、1.203e−15、1.162e−15。菜单顺序是 Combined FFT、Overlap-Add、Three-Branch FFT、Direct Convolution。OLA 用 2048 点分帧、4096 点变换，10+1 个边界用例全部通过（最大 8.375e−16）。计时分三批、不混用：512 阶 P4、语音时 Combined 的 原测/扩展/R3 包 是 13.47/13.76/15.63 ms，OLA 是 15.34/14.25/16.59 ms。

**1:50–2:00｜三个时间量不要混。**
2048 点采集时间 42.67 ms、512 阶 FIR 群延迟 5.33 ms（256 点）、`timeit` 运行时间，是三个不同量；硬削波和 OLA 都按这个口径写。

## 跨模块可能被问的问题

1. **为什么 FIR 有 256 点延迟，IIR 没有？** FIR 线性相位需要对称系数和固定群延迟；`bank.delay = order/2`。整机用参考支路延迟同样 D 个样点对齐，并取前 N 点。
2. **为什么是 513 抽头？** 512 阶 FIR 有 阶数+1 个抽头；群延迟是 512/2=256 点，48 kHz 下 5.33 ms。
3. **为什么三路 FFT 和合成 FFT 输出一样？** 线性性：把三支路增益折叠成 `h_comb = delta + (g_low−1)h_low + (g_mid−1)h_mid + (g_high−1)h_high`，再做一次卷积，等价于三支路分别卷积后相加。36 组误差在 1e−15 量级。
4. **OLA 的 42.67 ms 是什么？** 48 kHz 下收满一帧 2048 点的采集时间，不是滤波器延迟，也不是 `timeit`；若必须等整帧才输出，要与 5.33 ms 群延迟相加。
5. **为什么 FFT 比成员 4 的直接卷积快，却比 MATLAB 内建 conv 慢？** 前者是解释循环按抽头遍历；内建 `conv` 是编译内核。报告引用时要说明基线；本项目的 32 组计时用 `timeit`，GUI 底栏单次读数只作演示。
6. **如果 K 只取 2048 会怎样？** 超出 K 的尾部折回前部，例 `[-2;1;1]` 或前 4 点污染；这就是 OLA 尾部和补零必须检查的原因。
7. **OLA 和 three-branch 的关系？** OLA 与 Combined FFT 都用合并后的单滤波器；差别是 Combined 整段一次变换，OLA 分帧、复用一个 4096 点 H、并保留 512 点尾部，可增量输出。
8. **R5 与 R3 数据为何不同？** 三批计时：原测 `design/timing.csv`、扩展实验 `evaluation/extended/timing.csv`、R3 发布包 `Evidence/extended/timing.csv`，是不同测量批次（机器负载、预热不同），按要求分开列；36 组误差与 5/5、10+1 测试是数值结果，稳定。

## 需要记住的文件

- 图：`docs/results/fft-convolution/zero-padding.png`（主图）、`timing.png`、`crossover.png`
- 表：`docs/results/technical-acceptance-20261217/FIR路径与计时.csv`、`docs/results/design/convolution.csv`、`docs/results/design/timing.csv`
- 代码：`src/fft-convolution/conv_fft.m`、`conv_fft_nfft.m`、`check_conv_ola.m`、`ola_frame.m`
- 交接：`docs/member-5/` 下的英文小节、演示表、Stockham 核对
