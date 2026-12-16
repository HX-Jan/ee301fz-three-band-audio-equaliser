function eq_system_plot(ax,kind,current,modes,banks,g,r,compare,fs,language)
%EQ_SYSTEM_PLOT Properties before output protection, including causal delay.
if nargin<10, language='en'; end
ui=eq_ui_text(language);
legend(ax,'off'); cla(ax,'reset');
colors=[.16 .32 .73;0 .50 .40;.83 .26 .10];
b=banks{current};
switch kind
    case 'impulse'
        if current==1
            h=combined_fir(b,g);
        else
            h=apply_equaliser([1;zeros(1023,1)],g,modes{current},b);
        end
        plot(ax,0:numel(h)-1,h,'Color',colors(current,:),'LineWidth',1.5);
        xlabel(ax,ui.sample); ylabel(ax,ui.amplitude);
    case 'roots'
        [z,p]=eq_roots(modes{current},b,g);
        a=linspace(0,2*pi,361);
        plot(ax,cos(a),sin(a),'--','Color',[.45 .51 .6]);
        hold(ax,'on');
        plot(ax,real(z),imag(z),'o','Color',colors(1,:),'LineWidth',1.4);
        plot(ax,real(p),imag(p),'x','Color',colors(3,:),'LineWidth',1.8,'MarkerSize',9);
        hold(ax,'off'); axis(ax,'equal');
        xlim(ax,[-1.25 1.25]); ylim(ax,[-1.25 1.25]);
        xlabel(ax,ui.real); ylabel(ax,ui.imag);
        legend(ax,ui.roots,'Location','eastoutside','Box','off');
    otherwise
        ids=current;
        if compare, ids=1:3; end
        windows={'hamming','hann','rectangular','blackman'};
        names={sprintf('FIR %d / %s',banks{1}.order,ui.windows{strcmp(windows,banks{1}.window)}),...
            sprintf('%s / Q %.2f',ui.cascade,banks{2}.Q),sprintf('%s / N %d',ui.parallel,banks{3}.prototypeOrder)};
        lines=gobjects(1,numel(ids));
        hold(ax,'on');
        for j=1:numel(ids)
            i=ids(j);
            if i==current, v=r; else, v=eq_response(modes{i},banks{i},g,fs); end
            switch kind
                case 'magnitude', data=v.db; unit=ui.units{1};
                case 'phase', data=v.phase; unit=ui.units{2};
                case 'delay', data=v.ms; unit=ui.units{3};
            end
            lines(j)=plot(ax,v.f,data,'LineWidth',1.8+.6*(i==current),'Color',colors(i,:));
        end
        ax.XScale='log'; xlim(ax,[20 20000]);
        ax.XTick=[20 50 100 250 500 1000 2500 5000 10000 20000];
        ax.XTickLabel={'20','50','100','250','500','1k','2.5k','5k','10k','20k'};
        xline(ax,[250 2500],'--','Color',[.35 .4 .5],'HandleVisibility','off');
        if ~compare && range(data)<1e-7, ylim(ax,mean(data)+[-1 1]); end
        if strcmp(kind,'magnitude')
            limits=ylim(ax); ylim(ax,[min(limits(1)-.6,-1) max(limits(2)+.6,1)]);
        end
        xlabel(ax,[ui.frequency ' (Hz)']); ylabel(ax,unit);
        legend(ax,lines,names(ids),'Orientation','horizontal','Location','northoutside','Box','off');
        hold(ax,'off');
end
ax.Tag='system-axes';
ax.FontSize=13; grid(ax,'on'); ax.Box='off';
end
