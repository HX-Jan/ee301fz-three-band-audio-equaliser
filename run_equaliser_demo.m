function fig=run_equaliser_demo(visibility)
%RUN_EQUALISER_DEMO Offline three-band EQ with linked theory and audio views.
if nargin<1, visibility='on'; end
visibility=validatestring(visibility,{'off','on'});
cfg=setup_project();
fs=cfg.fsHz;
s=reference_signals(cfg);
sources={load_reference_audio(cfg,'speech'),load_reference_audio(cfg,'music'),s.stressTone};
player=[]; pair=[]; frame=[]; banks={}; g=[]; current=1; response=[];
navy=[.06 .14 .23]; teal=[.01 .43 .42]; pale=[.93 .95 .97]; font='Microsoft YaHei';
fig=uifigure('Name','Astra EQ   /   EE301FZ','Visible','off','Position',[20 40 1480 870],...
    'Color',pale,'CloseRequestFcn',@closeDemo);
root=uigridlayout(fig,[4 2],'ColumnWidth',{326,'1x'},'RowHeight',{52,'1x','1x',54},...
    'Padding',[12 12 12 12],'RowSpacing',9,'ColumnSpacing',10,'BackgroundColor',pale);
header=place(uigridlayout(root,[1 2],'ColumnWidth',{'1x','2x'},...
    'BackgroundColor',navy,'Padding',[18 2 18 2]),1,[1 2]);
label(header,'ASTRA   /   EQ',22,[.39 .93 .84]);
status=label(header,'',15,[1 1 1]);
status.HorizontalAlignment='right'; status.Tag='status';
side=place(uigridlayout(root,[18 2],'ColumnWidth',{115,'1x'},...
    'RowHeight',{32,32,30,30,30,30,32,24,43,24,43,24,43,32,32,35,35,35},...
    'RowSpacing',7,'Padding',[18 12 18 12],'Scrollable','on','BackgroundColor','white'),[2 3],1);
fig.AutoResizeChildren='off';
fig.SizeChangedFcn=@fitPanel;
source=choice(1,'音源',{'语音','音乐','削波压力单音'},{1,2,3},'source',@refresh);
modes={'fir','iir-cascade','iir'};
titles={'FIR','IIR-Cascade','IIR-Parallel'};
mode=choice(2,'架构',titles,modes,'mode',@refresh);
order=choice(3,'FIR 阶数',{'512','256','1024'},{512,256,1024},'order',@refresh);
wins={'hamming','hann','rectangular','blackman'};
win=choice(4,'FIR 窗型',{'Hamming','Hann','Rectangular','Blackman'},wins,'window',@refresh);
method=choice(5,'FIR 卷积',{'合成 FFT','分块 OLA','三路 FFT','时域直接'},...
    {'fft-combined','ola','fft','time'},'fir-convolution',@refresh);
place(label(side,'并联阶数  /  Q',13,navy),6,1);
opts=place(uigridlayout(side,[1 2],'Padding',[0 0 0 0],'BackgroundColor','white'),6,2);
proto=uidropdown(opts,'Items',{'4','3','2'},'ItemsData',[4 3 2],'Tag','prototype','ValueChangedFcn',@refresh);
quality=uieditfield(opts,'numeric','Limits',[.2 2],'Value',.35,'Tag','Q','ValueChangedFcn',@refresh);
presets=[cfg.presetNames {'All6','stress','custom'}];
settings=[cfg.presetsDb;6 6 6;cfg.stress.gainDb];
preset=choice(7,'预设',{'P0   平直','P1   低频提升','P2   中频衰减','P3   高频提升','P4   混合','全频 +6 dB','低频 +12 dB','自定义'},...
    presets,'preset',@setPreset);
names={'低频','中频','高频'};
bands=gobjects(1,3); sliders=gobjects(1,3);
for k=1:3
    bands(k)=place(label(side,'',14,teal),6+2*k,[1 2]);
    sliders(k)=place(uislider(side,'Tag',cfg.bandNames{k},'Limits',[-12 12],...
        'MajorTicks',-12:6:12,'MinorTicks',[],'ValueChangedFcn',@adjust),7+2*k,[1 2]);
end
protect=choice(14,'输出保护',{'保留峰值余量','硬削波演示'},{'limit','clip'},'playback',@refresh);
duration=choice(15,'试听区间',{'全段','分析帧'},{'full','frame'},'listen',@stopAudio);
button(16,1,'播放原音','play-original',@(~,~)listen(1));
button(16,2,'播放处理后','play-processed',@(~,~)listen(2));
button(17,[1 2],'停止播放','stop',@stopAudio);
button(18,1,'导入 WAV','import',@importFile);
button(18,2,'导出 WAV','export',@exportFile);

top=panel(2); bottom=panel(3);
sys=menuBar(top,'01    系统特性',{'幅频响应','相频响应','整机群延迟','冲激响应','零极点'},...
    {'magnitude','phase','delay','impulse','roots'},'system',@plotSystem);
overlay=place(uicheckbox(sys.Parent,'Text','叠加三种架构','Tag','overlay','FontName',font,...
    'FontSize',14,'ValueChangedFcn',@plotSystem),1,3);
view=menuBar(bottom,'02    信号对照',{'波形 · 分析帧','波形 · 全段','波形 · 局部 30 ms','单边幅度谱','Welch 功率谱','STFT 语谱图','频段功率变化'},...
    {'wave','full','zoom','spectrum','welch','stft','power'},'view',@plotSignal);
note=place(label(view.Parent,'',13,teal),1,3);
note.HorizontalAlignment='right';
ax=place(uiaxes(top,'Tag','system-axes'),2,1);
plots=place(uigridlayout(bottom,[1 2],'Padding',[0 0 0 0],'BackgroundColor','white'),2,1);
ay=place(uiaxes(plots,'Tag','signal-axes'),1,[1 2]);
az=place(uiaxes(plots,'Tag','processed-axes','Visible','off'),1,2);
footer=place(uigridlayout(root,[1 6],'ColumnWidth',{'1x','1x','1.5x','1x','1.5x','1x'},...
    'Padding',[12 2 12 2],'BackgroundColor',navy),4,[1 2]);
for k=1:6
    meter(k)=label(footer,'',14,[1 1 1]);
    meter(k).HorizontalAlignment='center';
end
meter(1).Tag='metrics';
fig.UserData=struct('loadWav',@loadWav,'saveWav',@saveWav,'samples',@samples);
preset.Value='P4'; setPreset();
if strcmp(visibility,'on')
    movegui(fig,'center');
    fig.Visible='on';
    fig.WindowState='maximized';
end

    function fitPanel(~,~)
        side.RowSpacing=max(6,min(16,floor((fig.Position(4)-765)/17)));
    end
    function h=label(parent,str,sizePt,color)
        h=uilabel(parent,'Text',str,'FontName',font,'FontSize',sizePt,'FontWeight','bold','FontColor',color);
    end
    function h=place(h,row,col)
        h.Layout.Row=row; h.Layout.Column=col;
    end
    function h=choice(row,str,items,values,tag,callback)
        place(label(side,str,13,navy),row,1);
        h=place(uidropdown(side,'Items',items,'ItemsData',values,'Tag',tag,...
            'FontName',font,'FontSize',14,'ValueChangedFcn',callback),row,2);
    end
    function button(row,col,str,tag,callback)
        place(uibutton(side,'Text',str,'FontName',font,'FontSize',14,'FontColor','white',...
            'BackgroundColor',teal,'Tag',tag,'ButtonPushedFcn',callback),row,col);
    end
    function p=panel(row)
        p=place(uigridlayout(root,[2 1],'RowHeight',{36,'1x'},'Padding',[14 10 14 4],...
            'RowSpacing',2,'BackgroundColor','white'),row,2);
    end
    function h=menuBar(parent,str,items,values,tag,callback)
        line=place(uigridlayout(parent,[1 3],'ColumnWidth',{165,210,'1x'},...
            'BackgroundColor','white','Padding',[4 0 4 0]),1,1);
        place(label(line,str,17,navy),1,1);
        h=place(uidropdown(line,'Items',items,'ItemsData',values,'Tag',tag,...
            'FontName',font,'FontSize',15,'ValueChangedFcn',callback),1,2);
    end
    function setPreset(~,~)
        j=find(strcmp(presets,preset.Value));
        if j<=size(settings,1)
            for u=1:3, sliders(u).Value=settings(j,u); end
            refresh();
        end
    end
    function adjust(~,~)
        preset.Value='custom'; refresh();
    end
    function refresh(~,~)
        stopAudio();
        fitPanel();
        fig.Pointer='watch';
        cleanup=onCleanup(@()set(fig,'Pointer','arrow'));
        drawnow nocallbacks
        x=sources{source.Value};
        current=find(strcmp(mode.Value,modes));
        g=round([sliders.Value]);
        for u=1:3
            sliders(u).Value=g(u);
            bands(u).Text=sprintf('%s       %+.0f dB',names{u},g(u));
        end
        order.Enable=current==1; win.Enable=current==1; method.Enable=current==1;
        proto.Enable=current==3; quality.Enable=current==2;
        banks={design_fir_bank(cfg,order.Value,win.Value),design_iir_cascade(cfg,g,quality.Value),...
            design_iir_bank(cfg,proto.Value)};
        b=banks{current};
        path=mode.Value;
        if current==1
            path=method.Value;
            % Zero-pad to retain the whole aligned file, including short imports.
            t=tic; y=apply_equaliser([x;zeros(b.delay,1)],g,'fir',b,path);
            y=y(b.delay+1:end);
        else
            t=tic; y=apply_equaliser(x,g,path,b);
        end
        elapsed=toc(t)*1000;
        pair=[x y];
        scale=1;
        if strcmp(protect.Value,'clip')
            pair=min(max(pair,-1),1);
        else
            scale=min(1,.99/max(realmin,max(abs(pair),[],'all')));
            pair=scale*pair;
        end
        frame=1:min(fs,numel(x));
        if numel(x)>=3*fs, frame=analysis_frame_indices(numel(x),fs); end
        response=eq_response(mode.Value,b,g,fs);
        ms=response.ms;
        status.Text=sprintf('%s     /     %s     /     %.2f s     /     48 kHz    MONO', ...
            titles{current},source.Items{source.Value},numel(x)/fs);
        N=numel(x)+(current==1)*order.Value/2;
        meter(1).Text=sprintf('处理   %.2f ms',elapsed);
        meter(2).Text=sprintf('%.1f MACs/点',eq_cost(b,path,N));
        meter(3).Text=sprintf('群延迟   %.3f ~ %.3f ms',min(ms),max(ms));
        meter(4).Text=sprintf('极点裕度   %.5f',1-response.radius);
        meter(5).Text=sprintf('峰值   %.3f    /    越界   %d',max(abs(y)),nnz(abs(y)>1));
        meter(6).Text=sprintf('播放倍率   %.4f',scale);
        plotSystem(); plotSignal();
    end
    function plotSystem(~,~)
        overlay.Enable=ismember(sys.Value,{'magnitude','phase','delay'});
        eq_system_plot(ax,sys.Value,current,modes,banks,g,response,overlay.Value,fs);
    end
    function plotSignal(~,~)
        note.Text=eq_signal_plot(ay,az,view.Value,pair,frame,g,cfg,source.Value==3);
    end
    function data=samples()
        data=pair;
        if strcmp(duration.Value,'frame'), data=pair(frame,:); end
    end
    function listen(column)
        stopAudio();
        data=samples();
        try
            player=audioplayer(data(:,column),fs);
            play(player);
        catch ex
            status.Text=ex.message;
        end
    end
    function stopAudio(~,~)
        if ~isempty(player), stop(player); player=[]; end
    end
    function importFile(~,~)
        [file,folder]=uigetfile('*.wav');
        if isequal(file,0), return; end
        try, loadWav(fullfile(folder,file)); catch ex, uialert(fig,ex.message,'WAV'); end
    end
    function loadWav(path)
        [data,rate]=audioread(path);
        data=mean(data,2);
        if rate~=fs, data=resample(data,fs,rate); end
        validateattributes(data,{'double'},{'column','finite','nonempty'});
        sources{4}=data;
        source.ItemsData=[];
        source.Items=[source.Items(1:3) {'外部 WAV'}];
        source.ItemsData={1,2,3,4}; source.Value=4;
        refresh();
    end
    function exportFile(~,~)
        [file,folder]=uiputfile('*.wav','WAV','astra-output.wav');
        if isequal(file,0), return; end
        try, saveWav(fullfile(folder,file)); catch ex, uialert(fig,ex.message,'WAV'); end
    end
    function saveWav(path)
        assert(~isfile(path),'Choose a new file to preserve the original.');
        audiowrite(path,pair(:,2),fs,'BitsPerSample',24);
    end
    function closeDemo(~,~)
        stopAudio(); delete(fig);
    end
end
