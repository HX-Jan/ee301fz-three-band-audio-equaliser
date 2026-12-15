function fig = run_equaliser_demo(visibility)
%RUN_EQUALISER_DEMO Open the MATLAB three-band equaliser.
%   RUN_EQUALISER_DEMO('off') creates a hidden window for verification.
if nargin < 1
    visibility = 'on';
end
visibility = validatestring(visibility, {'on','off'});
cfg = setup_project();
fsHz = cfg.fsHz;
signals = reference_signals(cfg);
sources = {load_reference_audio(cfg,'speech'), load_reference_audio(cfg,'music'), signals.stressTone};
banks.fir = design_fir_bank(cfg,cfg.fir.baselineOrder,cfg.fir.baselineWindow);
banks.iir = design_iir_bank(cfg,cfg.iir.baselinePrototypeOrder);
player = [];
xAligned = [];
yAligned = [];
xPlayback = [];
yPlayback = [];
x = [];

fig = uifigure('Visible','off','Name','EE301FZ 三频段音频均衡器', ...
    'Position',[100 80 1050 680],'CloseRequestFcn',@closeDemo);
layout = uigridlayout(fig,[1 2],'ColumnWidth',{300,'1x'},'Padding',[16 16 16 16]);
controls = uigridlayout(layout,[14 2],'ColumnWidth',{'1x','1x'}, ...
    'RowHeight',{30,30,30,30,24,38,24,38,24,38,30,36,34,'1x'},'Padding',[2 2 12 2]);

sourceControl = addChoice(1,'音频',{'语音','音乐','削波压力单音'}, ...
    {1,2,3},'source',@changeSource);
modeControl = addChoice(2,'滤波器',{'FIR','IIR'},{'fir','iir'},'mode',@updateSignal);
convolutionControl = addChoice(3,'FIR 卷积',{'频域 FFT','时域直接'},{'fft','time'}, ...
    'fir-convolution',@updateSignal);
presetControl = addChoice(4,'预设',[cfg.presetNames,{'自定义'}], ...
    [cfg.presetNames,{'custom'}],'preset',@applyPreset);

names = {'低频','中频','高频'};
gainControl = gobjects(1,3);
gainLabel = gobjects(1,3);
for k = 1:3
    gainLabel(k) = uilabel(controls,'Text',names{k});
    gainLabel(k).Layout.Row = 3+2*k;
    gainLabel(k).Layout.Column = [1 2];
    gainControl(k) = uislider(controls,'Limits',cfg.gainLimitsDb, ...
        'MajorTicks',[-12 -6 0 6 12],'MinorTicks',[], ...
        'ValueChangedFcn',@changeGain,'Tag',cfg.bandNames{k});
    gainControl(k).Layout.Row = 4+2*k;
    gainControl(k).Layout.Column = [1 2];
end

playbackControl = addChoice(11,'播放方式',{'保留峰值余量','硬削波演示'}, ...
    {'limit','clip'},'playback',@updateSignal);
addButton(12,1,'播放原音','play-original',@(~,~) playSignal(xPlayback));
addButton(12,2,'播放处理后','play-processed',@(~,~) playSignal(yPlayback));
addButton(13,[1 2],'停止播放','stop',@(~,~) stopPlayback());
status = uilabel(controls,'WordWrap','on','VerticalAlignment','top','Tag','status');
status.Layout.Row = 14;
status.Layout.Column = [1 2];

display = uigridlayout(layout,[3 1],'RowHeight',{32,'1x',48},'Padding',[4 2 4 2]);
viewControl = uidropdown(display,'Items',{'波形（同一时段）','频谱（同一时段）'}, ...
    'ItemsData',{'wave','spectrum'},'ValueChangedFcn',@updatePlot,'Tag','view');
ax = uiaxes(display,'Tag','signal-axes');
metrics = uilabel(display,'WordWrap','on','Tag','metrics');

changeSource();
fig.Visible = visibility;

    function control = addChoice(row,label,items,values,tag,callback)
        name = uilabel(controls,'Text',label);
        name.Layout.Row = row;
        name.Layout.Column = 1;
        control = uidropdown(controls,'Items',items,'ItemsData',values, ...
            'ValueChangedFcn',callback,'Tag',tag);
        control.Layout.Row = row;
        control.Layout.Column = 2;
    end

    function addButton(row,column,label,tag,callback)
        button = uibutton(controls,'Text',label,'Tag',tag,'ButtonPushedFcn',callback);
        button.Layout.Row = row;
        button.Layout.Column = column;
    end

    function changeSource(~,~)
        x = sources{sourceControl.Value};
        updateSignal();
    end

    function applyPreset(~,~)
        row = find(strcmp(cfg.presetNames,presetControl.Value),1);
        if isempty(row)
            return
        end
        for band = 1:3
            gainControl(band).Value = cfg.presetsDb(row,band);
        end
        updateSignal();
    end

    function changeGain(~,~)
        presetControl.Value = 'custom';
        updateSignal();
    end

    function updateSignal(~,~)
        stopPlayback();
        gains = [gainControl.Value];
        gains = cfg.gainStepDb*round(gains/cfg.gainStepDb);
        for band = 1:3
            gainControl(band).Value = gains(band);
            gainLabel(band).Text = sprintf('%s  %+.0f dB',names{band},gains(band));
        end
        mode = modeControl.Value;
        if strcmp(mode,'fir')
            convolutionControl.Enable = 'on';
            [y,info] = apply_equaliser(x,gains,'fir',banks.fir,convolutionControl.Value);
        else
            convolutionControl.Enable = 'off';
            [y,info] = apply_equaliser(x,gains,'iir',banks.iir);
        end
        delay = info.delayApplied;
        xAligned = x(1:end-delay);
        yAligned = y(1+delay:end);
        xPlayback = xAligned;
        if strcmp(playbackControl.Value,'clip')
            yPlayback = max(-1,min(1,yAligned));
            playbackNote = '硬削波演示';
        else
            peak = max(abs([xAligned; yAligned]));
            scale = min(1,cfg.audio.playbackPeakLimit/max(peak,realmin));
            xPlayback = xAligned*scale;
            yPlayback = yAligned*scale;
            playbackNote = sprintf('两版播放倍率 %.3f',scale);
        end
        metrics.Text = sprintf('原始峰值 %.3f　超满刻度 %d / %d 点　%s', ...
            info.peakAbs,info.numOverFullScale,numel(y),playbackNote);
        status.Text = sprintf('%s　%g Hz　相同有效时段对比\n%s', ...
            upper(mode),fsHz,info.convMethod);
        updatePlot();
    end

    function updatePlot(~,~)
        idx = 1:min(numel(xAligned),fsHz);
        if numel(xAligned) >= 3*fsHz
            idx = analysis_frame_indices(numel(xAligned),fsHz);
        end
        if strcmp(viewControl.Value,'wave')
            plot(ax,(idx-1)/fsHz,[xAligned(idx),yAligned(idx)]);
            ax.XScale = 'linear';
            xlabel(ax,'时间（秒）');
            ylabel(ax,'幅度');
        else
            win = hann(numel(idx),'periodic');
            fftLength = 2^nextpow2(numel(idx));
            [fHz,before] = audio_amplitude_spectrum(xAligned(idx),fsHz,win,fftLength);
            [~,after] = audio_amplitude_spectrum(yAligned(idx),fsHz,win,fftLength);
            positive = fHz >= 20;
            semilogx(ax,fHz(positive),20*log10(max([before(positive),after(positive)],1e-6)));
            xlabel(ax,'频率（Hz）');
            ylabel(ax,'峰值幅度（dBFS）');
        end
        grid(ax,'on');
        legend(ax,{'原音','处理后'},'Location','best');
    end

    function playSignal(samples)
        stopPlayback();
        try
            player = audioplayer(samples,fsHz);
            play(player);
        catch exception
            status.Text = sprintf('播放失败，请检查 MATLAB 音频设备。\n%s',exception.message);
        end
    end

    function stopPlayback()
        if ~isempty(player)
            stop(player);
            player = [];
        end
    end

    function closeDemo(~,~)
        stopPlayback();
        delete(fig);
    end
end
