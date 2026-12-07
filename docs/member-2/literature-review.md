# 成员2：FIR设计文献评述

为避免与成员1的Harris窗综述重复，本成员主评述采用线性相位FIR设计论文。

**IEEE参考文献：** T. W. Parks and J. H. McClellan, “Chebyshev approximation for nonrecursive digital filters with linear phase,” *IEEE Transactions on Circuit Theory*, vol. 19, no. 2, pp. 189–194, Mar. 1972, doi: [10.1109/TCT.1972.1083419](https://doi.org/10.1109/TCT.1972.1083419).

**方法与评价：** 论文采用Chebyshev逼近设计有限长线性相位滤波器，能够指定通带、阻带边界，并讨论长度、过渡带和误差之间的关系。优点是设计目标明确；应用时仍需先定义合理的频带和误差要求。

**与本项目的关系：** 本项目实际采用Hamming/Hann窗函数法，没有实现或测试该论文的优化算法。该文提供一种后续改进方向：小组明确完整通带、阻带和权重后，可在相同指标下比较窗函数法与等波纹设计所需的阶数。不能在未实验时声称已取得性能提升。Harris论文仍作为窗函数背景参考，组内统计独立文献篇数时不重复计数。

**English review:** Parks and McClellan present a Chebyshev-approximation approach to finite-length linear-phase filter design with specified band edges. Its advantage is an explicit approximation objective. For this project, it motivates a future comparison against the implemented window method once complete band edges and weights are agreed; no equiripple improvement is claimed without an experiment.

来源：[IEEE论文摘要、出版信息](https://ieeexplore.ieee.org/abstract/document/1083419)。本评述仅依据已核实的公开摘要与出版信息，不声称完成全文复现。
