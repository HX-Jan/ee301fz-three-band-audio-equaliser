# R4 三频段均衡器盲听结果 · Blind listening results

三位听众各评价了三个场景，共九条反馈。**P1 低频提升中，三人都选了 A。P2 语音中频衰减中，两人选了原音，一人无偏好。P3 高频提升中，A、B 和原音各得一票。**

[下载分场景统计表](preference-counts.csv) · [R4 发布版](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/releases/tag/astra-eq-2026.12.17-r4) · [试听流程](../../member-1/acceptance.md) · [记录字段](../../member-1/listening-record.csv)

## 听众偏好

每行统计三位听众在同一场景中的选择。A、B 表示播放器中的固定版本代号，播放先后顺序随听众和场景变化。

| 场景 | 素材 | 低 / 中 / 高频增益 (dB) | A | B | 原音 | 无偏好 |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| P1 低频提升 | 音乐 | +6 / 0 / 0 | 3 | 0 | 0 | 0 |
| P2 中频衰减 | 语音 | 0 / −6 / 0 | 0 | 0 | 2 | 1 |
| P3 高频提升 | 音乐 | 0 / 0 / +6 | 1 | 1 | 1 | 0 |

**九条反馈中，报告破音的有 0 条，报告意外音量突跳的有 0 条。** 部分听众描述了渐进的响度变化，统计时保留了这种区别。

## 听感与分歧

- **P1 低频提升**　两位听众觉得 B 的低频过重。有人听到更清楚的鼓点，同时觉得高频细节被掩盖。另一位听众虽然觉得 A 更自然，但没听出鼓点或低音的明显变化。三人偏好一致，对声音变化的描述仍有差异。
- **P2 中频衰减**　两位听众感到人声变轻，其中一位觉得部分词语更难听清。另一位觉得两版语音都自然、容易听懂，记录为无偏好。
- **P3 高频提升**　三位听众都提到了清晰度或细节的提升。有人更容易分辨不同音区的乐器，也有人注意到背景噪声更明显，或听起来不够舒适。清晰度提高没有带来一致的偏好。

## 范围与记录方式

材料取自 R4 的 `Evidence/baseline`。每个场景包含原音和两个处理版本，每段 1 秒、48 kHz、单声道。P1 与 P3 共用同一段原始音乐，P2 使用语音。按播放器方案先听原音，再按预设次序听 A 和 B。三种场景均允许选择原音或无偏好。

本页按[小组任务 13](../../astra-tasks.csv)的九条反馈汇总。核对了三份个人记录与汇总表的内容、场景和登记顺序。组内保留原表，公开数据仅列分场景计数。A/B 对应关系由主持人在收表复核后按任务 14 汇总，本页不揭示映射。

这组素材仅覆盖 512 阶 Hamming FIR 和二阶原型并联 IIR。三位听众重复评价了不同场景，九条反馈来自同一小组。样本与素材有限，不能据此判定某种架构普遍更优，也不能评价串联 IIR。听众未报告异常只说明本次听感，客观削波情况另需查看信号测量。

## English summary for the group report

Three listeners rated the original and two anonymously labelled processed versions of a one-second excerpt in each of three conditions. The two music conditions used the same source excerpt. All three listeners preferred A for the 6 dB bass boost, although one heard little change in the bass or drums. For speech with a 6 dB midrange cut, two preferred the original and one reported no preference. For the 6 dB treble boost, A, B and the original each received one vote. Listeners described clearer musical detail, but some also noticed more background noise or reduced comfort.

None of the nine responses reported audible distortion or a sudden level jump. Some listeners noticed gradual changes in loudness. These descriptive results cover the 512th-order Hamming FIR and the parallel IIR with a second-order prototype. The same three listeners rated all three conditions, so the counts do not establish a general preference for either architecture.

---

R4 · `astra-eq-2026.12.17-r4` · [基准提交 d8494e7](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/commit/d8494e76efbab127ae86ebec61a6bf9fe476561b)
