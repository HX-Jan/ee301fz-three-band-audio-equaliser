function plot_fir_results(result, outputDir)
%PLOT_FIR_RESULTS Native MATLAB quick-look plots; final styled figures are
% regenerated from the same measured data by scripts/render_figures.py.
    if ~exist(outputDir,'dir'), mkdir(outputDir); end
    colors=[0.102 0.435 0.769;0.886 0.557 0.173;0.482 0.373 0.839];
    f=result.cfg.frequencyHz;
    base=result.analyses{2};
    fig=figure('Visible','off','Color','w','Position',[100 100 1000 650]);
    cleanup=onCleanup(@()close(fig));
    tl=tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
    nexttile;
    hold on;
    for j=1:3
        semilogx(f,20*log10(max(abs(base.branchResponse(:,j)),1e-6)), ...
            'Color',colors(j,:),'LineWidth',1.2);
    end
    set(gca,'XScale','log'); ylim([-80 3]); xlim([20 20000]);
    xline(250,':');xline(2500,':');ylabel('Magnitude (dB)');
    legend('Low','Mid','High','Location','southwest');
    title('512th-order Hamming FIR: three complementary branches');
    box off;grid on;
    nexttile;hold on;
    for c=1:3
        plot(f,result.analyses{c}.eqDb(:,5),'Color',colors(c,:),'LineWidth',1.2);
    end
    set(gca,'XScale','log'); xlim([20 20000]);xlabel('Frequency (Hz)');ylabel('P4 gain (dB)');
    legend(result.labels(1:3),'Location','best');box off;grid on;
    set(findall(fig,'Type','axes'),'FontName','Arial','FontSize',10,'TickDir','out');
    title(tl,'FIR module: native MATLAB verification');
    exportgraphics(fig,fullfile(outputDir,'matlab_quicklook.png'),'Resolution',300);
    exportgraphics(fig,fullfile(outputDir,'matlab_quicklook.pdf'),'ContentType','vector');
end
