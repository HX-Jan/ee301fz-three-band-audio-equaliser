function fig=run_equaliser_demo(visibility)
%RUN_EQUALISER_DEMO Offline three-band EQ with linked theory and audio views.
if nargin<1, visibility='on'; end
visibility=validatestring(visibility,{'off','on'});
cfg=setup_project();
fs=cfg.fsHz;
s=reference_signals(cfg);
sources={load_reference_audio(cfg,'speech'),load_reference_audio(cfg,'music'),s.stressTone};
player=[]; pair=[]; frame=[]; banks={}; g=[]; current=1; response=[];
ui=eq_ui_text('zh'); importedFormat=''; stats={};
navy=[.06 .14 .23]; teal=[.01 .43 .42]; pale=[.93 .95 .97]; font='Microsoft YaHei';
fig=uifigure('Name',ui.window,'Visible','off','Position',[20 40 1480 870],...
    'Color',pale,'CloseRequestFcn',@closeDemo);
root=uigridlayout(fig,[4 2],'ColumnWidth',{356,'1x'},'RowHeight',{52,'1x','1x',54},...
    'Padding',[12 12 12 12],'RowSpacing',9,'ColumnSpacing',10,'BackgroundColor',pale);
header=place(uigridlayout(root,[1 3],'ColumnWidth',{'1x','1.5x',142},'ColumnSpacing',22,...
    'BackgroundColor',navy,'Padding',[18 2 18 2]),1,[1 2]);
heading=label(header,ui.heading,22,[.39 .93 .84]); heading.Tag='heading';
status=label(header,'',15,[1 1 1]);
status.HorizontalAlignment='right'; status.Tag='status';
language=place(uiswitch(header,'slider','Items',ui.languages,'ItemsData',{'zh','en'},...
    'Value','zh','Tag','language','FontName',font,'FontColor','white','FontWeight','bold',...
    'FontSize',14,'ValueChangedFcn',@translate),1,3);
captions=gobjects(1,9); actions=gobjects(1,5); headings=gobjects(1,2);
side=place(uigridlayout(root,[18 2],'ColumnWidth',{132,'1x'},...
    'RowHeight',{32,32,30,30,30,30,32,24,43,24,43,24,43,32,32,35,35,35},...
    'RowSpacing',7,'Padding',[18 12 18 12],'Scrollable','on','BackgroundColor','white'),[2 3],1);
fig.AutoResizeChildren='off';
source=choice(1,1,ui.sources,{1,2,3},'source',@refresh);
modes={'fir','iir-cascade','iir'};
mode=choice(2,2,ui.modes,modes,'mode',@refresh);
order=choice(3,3,{'512','256','1024'},{512,256,1024},'order',@refresh);
wins={'hamming','hann','rectangular','blackman'};
win=choice(4,4,ui.windows,wins,'window',@refresh);
method=choice(5,5,ui.methods,{'fft-combined','ola','fft','time'},'fir-convolution',@refresh);
captions(6)=place(label(side,ui.controls{6},13,navy),6,1);
opts=place(uigridlayout(side,[1 2],'Padding',[0 0 0 0],'BackgroundColor','white'),6,2);
proto=uidropdown(opts,'Items',{'4','3','2'},'ItemsData',[4 3 2],'Tag','prototype','ValueChangedFcn',@refresh);
quality=uieditfield(opts,'numeric','Limits',[.2 2],'Value',.35,'Tag','Q','ValueChangedFcn',@refresh);
presets=[cfg.presetNames {'All6','stress','custom'}];
settings=[cfg.presetsDb;6 6 6;cfg.stress.gainDb];
preset=choice(7,7,ui.presets,presets,'preset',@setPreset);
bands=gobjects(1,3); sliders=gobjects(1,3);
for k=1:3
    bands(k)=place(label(side,'',14,teal),6+2*k,[1 2]);
    sliders(k)=place(uislider(side,'Tag',cfg.bandNames{k},'Limits',[-12 12],...
        'MajorTicks',-12:6:12,'MinorTicks',[],'ValueChangedFcn',@adjust),7+2*k,[1 2]);
end
protect=choice(14,8,ui.protection,{'limit','clip'},'playback',@refresh);
duration=choice(15,9,ui.duration,{'full','frame'},'listen',@stopAudio);
button(16,1,1,'play-original',@(~,~)listen(1));
button(16,2,2,'play-processed',@(~,~)listen(2));
button(17,[1 2],3,'stop',@stopAudio);
button(18,1,4,'import',@importFile);
button(18,2,5,'export',@exportFile);

top=panel(2); bottom=panel(3);
sys=menuBar(top,1,ui.system,{'magnitude','phase','delay','impulse','roots'},'system',@plotSystem);
overlay=place(uicheckbox(sys.Parent,'Text',ui.overlay,'Tag','overlay','FontName',font,...
    'FontSize',14,'ValueChangedFcn',@plotSystem),1,3);
view=menuBar(bottom,2,ui.views,{'wave','full','zoom','spectrum','welch','stft','power'},'view',@plotSignal);
note=place(label(view.Parent,'',13,teal),1,3);
note.HorizontalAlignment='right'; note.Tag='signal-note';
ax=place(uiaxes(top,'Tag','system-axes'),2,1);
plots=place(uigridlayout(bottom,[1 2],'Padding',[0 0 0 0],'BackgroundColor','white'),2,1);
ay=place(uiaxes(plots,'Tag','signal-axes'),1,[1 2]);
az=place(uiaxes(plots,'Tag','processed-axes','Visible','off'),1,2);
footer=place(uigridlayout(root,[1 6],'ColumnWidth',{'1x','1.15x','1.7x','1.25x','1.75x','1x'},...
    'ColumnSpacing',4,'Padding',[8 2 8 2],'BackgroundColor',navy),4,[1 2]);
for k=1:6
    meter(k)=label(footer,'',14,[1 1 1]);
    meter(k).HorizontalAlignment='center'; meter(k).Tag=sprintf('meter-%d',k);
end
meter(1).Tag='metrics';
fig.SizeChangedFcn=@fitPanel;
fig.UserData=struct('loadAudio',@loadAudio,'loadWav',@loadAudio,'saveWav',@saveWav,'samples',@samples);
order.Value=cfg.fir.baselineOrder;
win.Value=cfg.fir.baselineWindow;
method.Value=cfg.demo.firMethod;
proto.Value=cfg.demo.parallelOrder;
quality.Value=cfg.demo.peakQ;
preset.Value=cfg.demo.preset; setPreset();
if strcmp(visibility,'on')
    movegui(fig,'center');
    fig.Visible='on';
    fig.WindowState='maximized';
end

    function fitPanel(~,~)
        width=fig.Position(3);
        height=fig.Position(4);
        if height<830
            side.RowHeight={25,25,25,25,25,25,25,18,37,18,37,18,37,25,25,28,28,28};
            side.Padding=[16 7 16 7];
            side.RowSpacing=max(3,floor((height-640)/17));
            set(actions,'FontSize',13);
        else
            side.RowHeight={32,32,30,30,30,30,32,24,43,24,43,24,43,32,32,35,35,35};
            side.Padding=[18 12 18 12];
            side.RowSpacing=max(4,min(17,floor((height-765)/17)));
            set(actions,'FontSize',14);
        end
        compact=width<1340;
        heading.FontSize=22-4*compact;
        status.FontSize=15-2*compact;
        for bar=[sys.Parent view.Parent]
            if compact
                bar.ColumnWidth={190,190,'1x'};
            else
                bar.ColumnWidth={226,225,'1x'};
            end
        end
        set(headings,'FontSize',17-2*compact);
        if width<1160
            footer.RowHeight={'1x','1x'};
            footer.ColumnWidth={'1x','1.15x','1.35x'};
            footer.RowSpacing=0;
            for j=1:6
                meter(j).Layout.Row=ceil(j/3);
                meter(j).Layout.Column=mod(j-1,3)+1;
            end
        else
            footer.ColumnWidth={'1x','1.15x','1.7x','1.25x','1.75x','1x'};
            for j=1:6
                meter(j).Layout.Row=1;
                meter(j).Layout.Column=j;
            end
            footer.RowHeight={'1x'};
        end
        set(meter,'FontSize',max(11,min(14,floor(width/105))));
    end
    function h=label(parent,str,sizePt,color)
        h=uilabel(parent,'Text',str,'FontName',font,'FontSize',sizePt,'FontWeight','bold','FontColor',color);
    end
    function h=place(h,row,col)
        h.Layout.Row=row; h.Layout.Column=col;
    end
    function h=choice(row,id,items,values,tag,callback)
        captions(id)=place(label(side,ui.controls{id},13,navy),row,1);
        h=place(uidropdown(side,'Items',items,'ItemsData',values,'Tag',tag,...
            'FontName',font,'FontSize',14,'ValueChangedFcn',callback),row,2);
    end
    function button(row,col,id,tag,callback)
        actions(id)=place(uibutton(side,'Text',ui.buttons{id},'FontName',font,'FontSize',14,'FontColor','white',...
            'BackgroundColor',teal,'Tag',tag,'ButtonPushedFcn',callback),row,col);
    end
    function p=panel(row)
        p=place(uigridlayout(root,[2 1],'RowHeight',{36,'1x'},'Padding',[14 10 14 4],...
            'RowSpacing',2,'BackgroundColor','white'),row,2);
    end
    function h=menuBar(parent,id,items,values,tag,callback)
        line=place(uigridlayout(parent,[1 3],'ColumnWidth',{226,225,'1x'},...
            'BackgroundColor','white','Padding',[4 0 4 0]),1,1);
        headings(id)=place(label(line,ui.panels{id},17,navy),1,1);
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
        end
        order.Enable=current==1; win.Enable=current==1; method.Enable=current==1;
        proto.Enable=current==3; quality.Enable=current==2;
        banks={design_fir_bank(cfg,order.Value,win.Value),design_iir_cascade(cfg,g,quality.Value),...
            design_iir_bank(cfg,proto.Value)};
        b=banks{current};
        path=mode.Value;
        if current==1, path=method.Value; end
        t=tic; y=eq_aligned(x,g,b,path);
        elapsed=toc(t)*1000;
        [pair,scale]=eq_protect([x y],protect.Value,cfg.audio.playbackPeakLimit);
        frame=1:min(fs,numel(x));
        if numel(x)>=3*fs, frame=analysis_frame_indices(numel(x),fs); end
        response=eq_response(mode.Value,b,g,fs);
        ms=response.ms;
        N=numel(x)+(current==1)*order.Value/2;
        stats={elapsed,eq_cost(b,path,N),[min(ms) max(ms)],1-response.radius,...
            [max(abs(y)) nnz(abs(y)>1)],scale};
        render();
    end
    function translate(~,~)
        % Only change presentation. Keep the existing samples, controls and timing.
        fitPanel();
        ui=eq_ui_text(language.Value);
        fig.Name=ui.window; heading.Text=ui.heading;
        language.Items=ui.languages;
        for j=1:numel(captions), captions(j).Text=ui.controls{j}; end
        for j=1:numel(actions), actions(j).Text=ui.buttons{j}; end
        for j=1:2, headings(j).Text=ui.panels{j}; end
        source.Items=sourceLabels();
        mode.Items=ui.modes; win.Items=ui.windows; method.Items=ui.methods;
        preset.Items=ui.presets; protect.Items=ui.protection; duration.Items=ui.duration;
        sys.Items=ui.system; view.Items=ui.views; overlay.Text=ui.overlay;
        render();
    end
    function items=sourceLabels()
        items=ui.sources;
        if ~isempty(importedFormat), items{4}=sprintf(ui.imported,importedFormat); end
    end
    function render()
        for j=1:3
            bands(j).Text=sprintf('%s       %+.0f dB',ui.bands{j},g(j));
        end
        status.Text=sprintf('%s   /   %s   /   %.2f s   /   48 kHz  %s',...
            ui.modes{current},source.Items{source.Value},size(pair,1)/fs,ui.mono);
        for j=1:6, meter(j).Text=sprintf(ui.metrics{j},stats{j}); end
        plotSystem(); plotSignal();
    end
    function plotSystem(~,~)
        overlay.Enable=ismember(sys.Value,{'magnitude','phase','delay'});
        eq_system_plot(ax,sys.Value,current,modes,banks,g,response,overlay.Value,fs,language.Value);
    end
    function plotSignal(~,~)
        note.Text=eq_signal_plot(ay,az,view.Value,pair,frame,g,cfg,source.Value==3,language.Value);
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
        catch
            status.Text=ui.playError;
        end
    end
    function stopAudio(~,~)
        if ~isempty(player), stop(player); player=[]; end
    end
    function importFile(~,~)
        filters={'*.wav;*.mp3;*.m4a;*.flac',ui.files{1};'*.wav',ui.files{2};...
            '*.mp3',ui.files{3};'*.*',ui.files{4}};
        [file,folder]=uigetfile(filters,ui.buttons{4});
        if isequal(file,0), return; end
        try
            loadAudio(fullfile(folder,file));
        catch
            uialert(fig,ui.importError,ui.buttons{4});
        end
    end
    function loadAudio(path)
        [data,rate]=audioread(path);
        validateattributes(data,{'numeric'},{'2d','real','finite','nonempty'});
        data=mean(double(data),2);
        if rate~=fs, data=resample(data,fs,rate); end
        validateattributes(data,{'double'},{'column','finite','nonempty'});
        [~,~,ext]=fileparts(char(path));
        importedFormat=upper(ext(2:end));
        if ~ismember(string(importedFormat),["WAV","MP3","M4A","FLAC"]), importedFormat='Audio'; end
        sources{4}=data;
        source.ItemsData=[];
        source.Items=sourceLabels();
        source.ItemsData={1,2,3,4}; source.Value=4;
        refresh();
    end
    function exportFile(~,~)
        [file,folder]=uiputfile('*.wav',ui.buttons{5},'equalised-output.wav');
        if isequal(file,0), return; end
        try
            saveWav(fullfile(folder,file));
        catch
            uialert(fig,ui.exportError,ui.buttons{5});
        end
    end
    function saveWav(path)
        assert(~isfile(path) && endsWith(path,'.wav','IgnoreCase',true),ui.exportError);
        audiowrite(path,pair(:,2),fs,'BitsPerSample',24);
    end
    function closeDemo(~,~)
        stopAudio(); delete(fig);
    end
end
