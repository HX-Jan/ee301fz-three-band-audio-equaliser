function note=eq_signal_plot(ax,other,kind,pair,frame,g,cfg,tone,language)
%EQ_SIGNAL_PLOT Analyse exactly the samples used by playback and export.
if nargin<9, language='zh'; end
ui=eq_ui_text(language);
fs=cfg.fsHz;
for a=[ax other]
    legend(a,'off'); colorbar(a,'off'); cla(a,'reset');
    a.FontSize=13;
end
ax.Tag='signal-axes'; other.Tag='processed-axes';
other.Visible='off'; ax.Layout.Column=[1 2];
colors=[.24 .40 .75;.85 .30 .10];
data=pair(frame,:);
note=sprintf('%.3f – %.3f s',(frame(1)-1)/fs,frame(end)/fs);
switch kind
    case {'wave','zoom','full'}
        idx=frame;
        if strcmp(kind,'full'), idx=1:size(pair,1); end
        if strcmp(kind,'zoom')
            start=idx(1)+floor((numel(idx)-min(numel(idx),round(.03*fs)))/2);
            idx=start:min(idx(end),start+round(.03*fs)-1);
        end
        note=sprintf('%.3f – %.3f s',(idx(1)-1)/fs,idx(end)/fs);
        t=(idx-1)/fs; unit=ui.time;
        if strcmp(kind,'zoom'), t=(t-t(1))*1000; unit=ui.local; end
        h=plot(ax,t,pair(idx,:),'LineWidth',1.4);
        ylim(ax,[-1.15 1.15]);
        if numel(t)>1, xlim(ax,[t(1) t(end)]); end
        xlabel(ax,unit); ylabel(ax,ui.amplitude);
    case 'spectrum'
        L=max(size(data,1),2);
        data(end+1:L,:)=0;
        for k=1:2
            [f,A(:,k)]=audio_amplitude_spectrum(data(:,k),fs,hann(L,'periodic'),L);
        end
        h=plot(ax,f,20*log10(max(A,1e-7)),'LineWidth',1.4);
        if tone
            xlim(ax,[0 1200]); ax.XTick=0:100:1200;
        else
            ax.XScale='log'; xlim(ax,[20 20000]);
        end
        ylim(ax,[-110 6]); xlabel(ax,[ui.frequency ' (Hz)']); ylabel(ax,ui.peak);
    case {'welch','power'}
        [db,f,delta]=eq_welch(pair,cfg);
        note=[ui.full ' / Welch'];
        if strcmp(kind,'welch')
            h=semilogx(ax,f(2:end),db(2:end,:),'LineWidth',1.4);
            xlim(ax,[20 20000]); xlabel(ax,[ui.frequency ' (Hz)']); ylabel(ax,'PSD (dB/Hz)');
        else
            h=bar(ax,[g;delta]','EdgeColor','none');
            ax.XTickLabel=ui.bands;
            ylabel(ax,ui.change);
            for j=1:2, h(j).FaceColor=colors(j,:); end
            legend(ax,ui.power,'Location','northoutside','Orientation','horizontal','Box','off');
            pad=max(1,.16*range([0 g delta]));
            ylim(ax,[min([0 g delta])-pad max([0 g delta])+pad]);
            for j=1:2
                v=h(j).YData;
                text(ax,h(j).XEndPoints,v+pad*.35.*(1-2*(v<0)),compose('%.2f',v),...
                    'HorizontalAlignment','center','FontSize',13,'Color',colors(j,:));
            end
            ax.Tag='signal-axes'; ax.FontSize=13; ax.Box='off';
            grid(ax,'on'); return
        end
    case 'stft'
        note=[ui.full ' / PSD (dB/Hz)'];
        ax.Layout.Column=1; other.Visible='on';
        labels=ui.io;
        for k=1:2
            a=[ax other]; a=a(k);
            x=pair(:,k);
            x(end+1:2048)=0;
            [~,f,t,P]=spectrogram(x,hann(1024,'periodic'),768,1024,fs);
            idx=f<=10000;
            imagesc(a,t,f(idx)/1000,10*log10(max(P(idx,:),1e-14)),[-115 -35]);
            a.YDir='normal'; colormap(a,parula); colorbar(a);
            xlabel(a,ui.time); ylabel(a,[ui.frequency ' (kHz)']); title(a,labels{k});
            a.FontSize=12;
        end
        ax.Tag='signal-axes'; other.Tag='processed-axes';
        return
end
ax.Tag='signal-axes';
h(1).Color=colors(1,:); h(2).Color=colors(2,:); h(2).Tag='output';
legend(ax,h,ui.io,'Location','northoutside','Orientation','horizontal','Box','off');
grid(ax,'on'); ax.FontSize=13; ax.Box='off';
end
