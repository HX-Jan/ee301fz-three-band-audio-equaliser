function save_plot_png(fig, filename)
%SAVE_PLOT_PNG Save a figure as PNG on both old and new MATLAB releases.
%
%   SAVE_PLOT_PNG(FIG, FILENAME) writes FIG to FILENAME.  EXPORTGRAPHICS is
%   used when available (R2020a and later); otherwise PRINT with a fixed
%   resolution is used, so the same demo script also runs on R2018b, which is
%   the release installed on the integration machine.
%
%   See also RUN_ALIAS_DEMO, RUN_FFT_TIMING.

if exist('exportgraphics', 'file') == 2
    exportgraphics(fig, filename, 'Resolution', 160);
else
    print(fig, filename, '-dpng', '-r160');
end

end
