# 联调用参考音频

本目录的两段 WAV 可从克隆后的仓库直接读取。每段为 10 秒、48 kHz、单声道、16-bit PCM，共 480000 样点，峰值归一到 0.5。英文朗读和器乐用于真实音频的联调及试听，定量频段增益用 `reference_signals` 的三个正弦验收。

| 文件 | 来源和使用条件 | 原素材区间 |
| --- | --- | --- |
| `speech.wav` | Abraham Lincoln 的 **Gettysburg Address**，Michael Scherer 为 LibriVox 朗读。原录音由权利人捐献为公有领域素材，LibriVox 标注其在美国属于公有领域。[LibriVox 原节目](https://librivox.org/us-historical-documents/) · [原始文件与权利声明](https://commons.wikimedia.org/wiki/File:LibriVox_-_Everrett_Copy_of_the_Gettysburg_Address_-_Michael_Scherer.ogg) | 14.000–24.000 s，源采样率 44.1 kHz |
| `music.wav` | Kevin MacLeod 的 **Funk Game Loop**（ISRC USUAN1100839），由 Incompetech 发布，采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。本项目对原曲做了下混、重采样、裁剪和峰值缩放，并转存为 WAV。[原曲与署名信息](https://www.incompetech.com/music/royalty-free/index.html?isrc=USUAN1100839) · [原始 MP3](https://incompetech.com/music/royalty-free/mp3-royaltyfree/Funk%20Game%20Loop.mp3) | 40.000–50.000 s，源采样率 44.1 kHz |

## IELTS 语音选样记录

候选片段是 **IELTS Listening Part 1 – Form Completion，Packham’s Shipping Agency**，时间为 **00:14–00:24**。IELTS Partners 的版权声明要求剪辑和重新发布取得书面许可。项目自检使用上表的公开语音 `speech.wav`。[官方音频](https://cdn.ielts.org/Sample-tests/Listening/ielts-listening-sample-task-1-form-completion.mp3) · [版权声明](https://ielts.org/legal/ielts-copyright-and-trade-mark-statement)

## 复现片段

下载上表中 LibriVox 的原始 OGG 和 Incompetech 的原始 MP3，分别存为仓库外的 `speech.ogg`、`Funk Game Loop.mp3`。在 MATLAB 从仓库根目录运行以下命令，将示例路径换成实际位置。命令将重写仓库中的两个参考 WAV。准备其他音频时，请使用新的输出路径。

```matlab
cfg = setup_project();
speech = prepare_reference_audio('C:/audio-source/speech.ogg', 14, cfg);
music = prepare_reference_audio('C:/audio-source/Funk Game Loop.mp3', 40, cfg);
audiowrite(cfg.audio.files.speech, speech, cfg.fsHz, 'BitsPerSample', cfg.audio.bitsPerSample);
audiowrite(cfg.audio.files.music, music, cfg.fsHz, 'BitsPerSample', cfg.audio.bitsPerSample);
check_project_setup();
```

处理顺序为按声道取均值、抗混叠重采样、在新采样网格上取固定 10 秒、按峰值缩放、保存 PCM。为使各组员的评测可直接比较，默认使用仓库中随提交固定的 WAV。

| 文件 | 已提交 WAV 的 SHA-256 |
| --- | --- |
| `speech.wav` | `fd63f9e646f46b731cec786fb7ab9c266da79f1734cdeca7b3d2329bdaf333eb` |
| `music.wav` | `b86ee784e68325285da65fcd8bf29644dc74b6d90a03c61212f725240a577200` |
