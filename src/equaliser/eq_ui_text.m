function t=eq_ui_text(language)
%EQ_UI_TEXT Display strings only. Control values are independent of language.
if strcmp(language,'en')
    t.window='Three-Band Audio Equaliser  |  EE301FZ';
    t.heading='THREE-BAND AUDIO EQUALISER';
    t.languages={'ZH','EN'};
    t.sources={'Speech','Music','Clipping Test Tone'};
    t.imported='Imported (%s)';
    t.modes={'FIR','Cascaded IIR','Parallel IIR'};
    t.windows={'Hamming','Hann','Rectangular','Blackman'};
    t.methods={'Combined FFT','Overlap-Add','Three-Branch FFT','Direct Convolution'};
    t.presets={'P0   Flat','P1   Bass Boost','P2   Midrange Cut','P3   Treble Boost',...
        'P4   Mixed','All Bands +6 dB','Bass +12 dB','Custom'};
    t.protection={'Peak Headroom','Hard Clipping'};
    t.duration={'Full Recording','Analysis Frame'};
    t.controls={'Source','Architecture','FIR Order','FIR Window','Convolution','IIR Order / Q',...
        'Preset','Output Protection','Playback Range'};
    t.bands={'Low','Mid','High'};
    t.buttons={'Play Original','Play Processed','Stop','Import Audio','Export WAV'};
    t.panels={'01   System Response','02   Signal Comparison'};
    t.system={'Magnitude Response','Phase Response','Group Delay','Impulse Response','Pole-Zero Plot'};
    t.overlay='Overlay All 3 Architectures';
    t.views={'Waveform (Frame)','Waveform (Full)','Waveform (30 ms)','Amplitude Spectrum',...
        'Welch PSD','STFT Spectrogram','Band Power Change'};
    t.mono='MONO';
    t.metrics={'Time  %.2f ms','%.1f MACs/sample','Delay  %.3f to %.3f ms',...
        'Pole margin  %.5f','Peak  %.3f   /   Over  %d','Scale  %.4f'};
    t.files={'Audio Files','WAV Files','MP3 Files','All Files'};
    t.importError='Cannot read this audio file. Check the file and the available codecs.';
    t.exportError='Cannot write the WAV file. Choose a new .wav file in a writable folder.';
    t.playError='Playback failed. Check the audio output device.';
    t.full='Full';
    t.io={'Input','Output'};
    t.power={'Target','Measured'};
    t.time='Time (s)'; t.local='Local time (ms)'; t.amplitude='Amplitude';
    t.frequency='Frequency'; t.peak='Peak (dBFS)'; t.change='Power change (dB)';
    t.sample='Sample'; t.real='Real'; t.imag='Imaginary';
    t.roots={'Unit circle','Zeros','Poles'};
    t.units={'Gain (dB)','Phase (rad)','Group delay (ms)'};
    t.cascade='Cascade'; t.parallel='Parallel';
else
    t.window='三频段音频均衡器  |  EE301FZ';
    t.heading='三频段音频均衡器';
    t.languages={'中文','EN'};
    t.sources={'语音','音乐','削波压力单音'};
    t.imported='外部音频 (%s)';
    t.modes={'FIR','串联 IIR','并联 IIR'};
    t.windows={'Hamming','Hann','矩形窗','Blackman'};
    t.methods={'合成 FFT','分块 OLA','三路 FFT','时域直接'};
    t.presets={'P0   平直','P1   低频提升','P2   中频衰减','P3   高频提升',...
        'P4   混合','全频 +6 dB','低频 +12 dB','自定义'};
    t.protection={'保留峰值余量','硬削波演示'};
    t.duration={'全段','分析帧'};
    t.controls={'音源','架构','FIR 阶数','FIR 窗型','FIR 卷积','并联阶数 / Q',...
        '预设','输出保护','试听区间'};
    t.bands={'低频','中频','高频'};
    t.buttons={'播放原音','播放处理后','停止播放','导入音频','导出 WAV'};
    t.panels={'01   系统特性','02   信号对照'};
    t.system={'幅频响应','相频响应','整机群延迟','冲激响应','零极点'};
    t.overlay='叠加三种架构';
    t.views={'波形 · 分析帧','波形 · 全段','波形 · 局部 30 ms','单边幅度谱',...
        'Welch 功率谱','STFT 语谱图','频段功率变化'};
    t.mono='单声道';
    t.metrics={'处理  %.2f ms','%.1f MACs/点','群延迟  %.3f 至 %.3f ms',...
        '极点裕度  %.5f','峰值  %.3f   /   越界  %d','播放倍率  %.4f'};
    t.files={'音频文件','WAV 文件','MP3 文件','所有文件'};
    t.importError='无法读取音频，请检查文件和系统解码器。';
    t.exportError='无法保存 WAV，请在可写目录中使用新的 .wav 文件名。';
    t.playError='播放失败，请检查音频输出设备。';
    t.full='全段';
    t.io={'输入','输出'};
    t.power={'目标','实测'};
    t.time='时间 (s)'; t.local='局部时间 (ms)'; t.amplitude='幅度';
    t.frequency='频率'; t.peak='峰值 (dBFS)'; t.change='功率变化 (dB)';
    t.sample='样点'; t.real='实部'; t.imag='虚部';
    t.roots={'单位圆','零点','极点'};
    t.units={'增益 (dB)','相位 (rad)','群延迟 (ms)'};
    t.cascade='串联'; t.parallel='并联';
end
end
