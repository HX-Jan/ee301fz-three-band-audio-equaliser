# 联调用参考音频

本目录的两段 WAV 可从克隆后的仓库直接读取。每段为 10 秒、48 kHz、单声道、16-bit PCM，共 480000 样点，峰值归一到 0.5。语音和钢琴用于真实音频的联调及试听，定量频段增益用 `reference_signals` 的三个正弦验收。

| 文件 | 来源和使用条件 | 原素材区间 |
| --- | --- | --- |
| `speech.wav` | Abraham Lincoln 的 **Gettysburg Address**，Michael Scherer 为 LibriVox 朗读。原录音由权利人捐献为公有领域素材，LibriVox 标注其在美国属于公有领域。[LibriVox 原节目](https://librivox.org/us-historical-documents/) · [原始文件与权利声明](https://commons.wikimedia.org/wiki/File:LibriVox_-_Everrett_Copy_of_the_Gettysburg_Address_-_Michael_Scherer.ogg) | 14.000–24.000 s，源采样率 44.1 kHz |
| `music.wav` | J. S. Bach 的 **Goldberg Variations, BWV 988 – Aria**，Kimiko Ishizaka 演奏，录音以 CC0 1.0 发布。[演奏者的发布记录](https://freemusicarchive.org/music/Kimiko_Ishizaka/The_Open_Goldberg_Variations/KIMIKO_ISHIZAKA_-_Goldberg_Variations_BWV_988_-_01_-_Aria__44k-24b/) · [原始文件](https://commons.wikimedia.org/wiki/File:Kimiko_Ishizaka_-_01_-_Aria.ogg) | 2.000–12.000 s，源采样率 44.1 kHz |

## 复现片段

从上述原始文件页面下载 Original file，分别存为仓库外的 `speech.ogg`、`music.ogg`。在 MATLAB 从仓库根目录运行以下命令，将示例路径换成实际位置。命令将重写仓库中的两个参考 WAV。准备其他音频时，请使用新的输出路径。

```matlab
cfg = setup_project();
speech = prepare_reference_audio('C:/audio-source/speech.ogg', 14, cfg);
music = prepare_reference_audio('C:/audio-source/music.ogg', 2, cfg);
audiowrite(cfg.audio.files.speech, speech, cfg.fsHz, 'BitsPerSample', cfg.audio.bitsPerSample);
audiowrite(cfg.audio.files.music, music, cfg.fsHz, 'BitsPerSample', cfg.audio.bitsPerSample);
check_project_setup();
```

处理顺序为按声道取均值、抗混叠重采样、在新采样网格上取固定 10 秒、按峰值缩放、保存 PCM。为使各组员的评测可直接比较，默认使用仓库中随提交固定的 WAV。

| 文件 | 已提交 WAV 的 SHA-256 |
| --- | --- |
| `speech.wav` | `fd63f9e646f46b731cec786fb7ab9c266da79f1734cdeca7b3d2329bdaf333eb` |
| `music.wav` | `59f6fe747f4164b3dcaacef56ddc7c12e3dcc6a6fed1b1e8c6676b8f92bd3de4` |
