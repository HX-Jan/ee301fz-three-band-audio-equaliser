function plot_iir_sweep(results, baselineIndex, outputDir)
%PLOT_IIR_SWEEP Export diagnostics from the same response arrays as the tables.

cfg = results.config;
banks = results.banks;
curves = results.curves;
fHz = results.fHz;
style = {'-', '--', ':'};
palette = lines(numel(banks));
orderLabels = compose('n = %d', [banks.prototypeOrder]);

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [50 50 1100 400]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
theta = linspace(0, 2*pi, 360);
for b = 1:numel(cfg.bandNames)
    name = cfg.bandNames{b};
    branch = banks(baselineIndex).(name);
    ax = nexttile(layout);
    hold(ax, 'on');
    plot(ax, cos(theta), sin(theta), ':', 'Color', [0.5 0.5 0.5]);
    plot(ax, real(branch.z), imag(branch.z), 'o', 'MarkerSize', 8);
    plot(ax, real(branch.p), imag(branch.p), 'x', 'MarkerSize', 8, 'LineWidth', 1.5);
    axis(ax, 'equal');
    axis(ax, [-1.1 1.1 -1.1 1.1]);
    grid(ax, 'on');
    xlabel(ax, 'Real');
    ylabel(ax, 'Imaginary');
    title(ax, sprintf('%s, max |p| = %.6f', name, branch.maxPoleRadius));
    if b == 1
        legend(ax, {'Unit circle', 'Zeros', 'Poles'}, 'Location', 'south');
    end
end
title(layout, sprintf('Butterworth pole-zero maps | baseline n = %d', banks(baselineIndex).prototypeOrder));
exportgraphics(fig, fullfile(outputDir, 'pole-zero-baseline.png'), 'Resolution', 180);
clear cleanup

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [50 50 1200 870]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 3, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
for m = 1:3
    for b = 1:numel(cfg.bandNames)
        ax = nexttile(layout);
        hold(ax, 'on');
        set(ax, 'XScale', 'log');
        handles = gobjects(numel(banks), 1);
        for k = 1:numel(banks)
            switch m
                case 1
                    y = curves(k).branchMagnitudeDb(:, b);
                    unit = 'Magnitude (dB)';
                case 2
                    y = curves(k).branchPhaseRad(:, b) * 180/pi;
                    unit = 'Phase (degrees)';
                case 3
                    y = curves(k).branchDelaySamples(:, b) * 1000/cfg.fsHz;
                    unit = 'Group delay (ms)';
            end
            handles(k) = plot(ax, fHz, y, style{1+mod(k-1, numel(style))}, ...
                'Color', palette(k, :), 'LineWidth', 1.3);
        end
        finishAxis(ax, fHz, cfg.crossoverHz);
        ylabel(ax, unit);
        if m == 1
            title(ax, cfg.bandNames{b});
            ylim(ax, [-100 5]);
        end
        if m == 1 && b == 1
            legend(ax, handles, orderLabels, 'Location', 'southwest');
        end
    end
end
title(layout, sprintf('Branch responses | delay masked below %g dB', cfg.eval.delayMaskDb));
exportgraphics(fig, fullfile(outputDir, 'branch-responses.png'), 'Resolution', 180);
clear cleanup

active = find(any(cfg.presetsDb ~= 0, 2));
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [50 50 1100 730]);
cleanup = onCleanup(@() close(fig));
layout = tiledlayout(fig, 'flow', 'TileSpacing', 'compact', 'Padding', 'compact');
for preset = active(:).'
    ax = nexttile(layout);
    hold(ax, 'on');
    set(ax, 'XScale', 'log');
    handles = gobjects(numel(banks), 1);
    for k = 1:numel(banks)
        handles(k) = plot(ax, fHz, curves(k).totalMagnitudeDb(:, preset), ...
            style{1+mod(k-1, numel(style))}, 'Color', palette(k, :), 'LineWidth', 1.4);
    end
    yline(ax, 0, ':', 'Color', [0.5, 0.5, 0.5]);
    finishAxis(ax, fHz, cfg.crossoverHz);
    ylabel(ax, 'Equaliser gain (dB)');
    title(ax, sprintf('%s [%g %g %g] dB', cfg.presetNames{preset}, cfg.presetsDb(preset, :)));
    legend(ax, handles, orderLabels, 'Location', 'best');
end
title(layout, 'Whole equaliser responses | dashed markers show crossovers');
exportgraphics(fig, fullfile(outputDir, 'equaliser-responses.png'), 'Resolution', 180);
end

function finishAxis(ax, fHz, crossovers)
for edge = crossovers(:).'
    xline(ax, edge, '--', 'Color', [0.45 0.45 0.45]);
end
xlim(ax, [min(fHz), max(fHz)]);
xlabel(ax, 'Frequency (Hz)');
grid(ax, 'on');
end
