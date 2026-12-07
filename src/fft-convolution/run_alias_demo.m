function metrics = run_alias_demo(outputDir)
%RUN_ALIAS_DEMO Zero-padding experiment: circular aliasing versus linear convolution.
%
%   RUN_ALIAS_DEMO() draws the before/after comparison of the short test pair
%   and exports the figures and the raw numbers used in the report.
%   RUN_ALIAS_DEMO(OUTPUTDIR) writes to another folder.
%
%   The experiment answers one question: why must the FFT length be at least
%   N+M-1?  Two views are produced.
%
%   Short pair, x = [1;2;3] and h = [1;-1].
%       Linear      : [1; 1; 1; -3]        (4 samples)
%       3-point FFT : [-2; 1; 1]           (linear index 3 folds onto index 0)
%   The same shape appears on longer inputs, where it is easy to believe the
%   result is right because most of it is: only the first (N+M-1-K) samples
%   are wrong, and the rest matches the linear convolution exactly.
%
%   Outputs (default docs/results/fft-convolution/)
%       zero-padding.png          four panels: linear, aliased, overlay, error
%       zero-padding-short.csv    numbers for the hand-worked pair
%       zero-padding-long.csv     numbers for the longer illustrative pair
%
%   See also CONV_FFT, CONV_FFT_NFFT, CHECK_FFT_CONVOLUTION.

cfg = local_config();

if nargin < 1 || isempty(outputDir)
    outputDir = fullfile(cfg.root, 'docs', 'results', 'fft-convolution');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

signals = reference_signals(cfg);
xShort = signals.conv.x;
hShort = signals.conv.h;
linearShortLength = numel(xShort) + numel(hShort) - 1;

yLinearShort = conv_fft(xShort, hShort);
yCircularShort = conv_fft_nfft(xShort, hShort, linearShortLength - 1);

% The percentages below are only meaningful if the arithmetic still matches
% the values recorded in the shared fixtures.
assert(max(abs(yLinearShort - signals.conv.expectedLinear)) <= ...
    cfg.conv.normalizedErrorLimit, 'The linear short example changed.');
assert(max(abs(yCircularShort - signals.conv.expectedCircular3)) <= ...
    cfg.conv.normalizedErrorLimit, 'The aliased short example changed.');

% -------------------------------------------- longer, more illustrative pair
xLong = [3; -1; 2; 0.5; -1; 0.3; 1; -0.5; 0.2; 0; 1; -1];
hLong = [1; 0.5; -0.2; 0; 0.1; -0.3; 0.2; 0; -0.1];
linearLongLength = numel(xLong) + numel(hLong) - 1;      % 20 samples
longFftLength = 16;                                       % deliberately short
wrappedSamples = linearLongLength - longFftLength;        % 4 samples

yLinearLong = conv_fft(xLong, hLong);
yAliasedLong = conv_fft_nfft(xLong, hLong, longFftLength);
errorLong = yAliasedLong - yLinearLong(1:longFftLength);

% ------------------------------------------------ figure: the four panels
blue = [0.08 0.31 0.59];
orange = [0.69 0.29 0.13];
green = [0.20 0.55 0.30];

fig = figure('Visible', 'off', 'Color', 'white', 'Position', [100 100 1020 720]);

% A. what the answer should be
ax = subplot(2, 2, 1);
stem(ax, 0:linearShortLength - 1, yLinearShort, 'filled', ...
    'Color', blue, 'LineWidth', 1.2);
grid(ax, 'on');
xlim(ax, [-0.6 linearShortLength - 0.4]);
ylim(ax, [min(yLinearShort) - 1, max(yLinearShort) + 1]);
xticks(ax, 0:linearShortLength - 1);
xlabel(ax, 'Output index n');
ylabel(ax, 'Amplitude');
title(ax, sprintf('A. Linear convolution | N+M-1 = %d samples', ...
    linearShortLength));

% B. what a 3-point FFT returns
ax = subplot(2, 2, 2);
stem(ax, 0:numel(yCircularShort) - 1, yCircularShort, 'filled', ...
    'Color', orange, 'LineWidth', 1.2);
hold(ax, 'on');
plot(ax, 0, -3, 'o', 'MarkerSize', 9, 'MarkerEdgeColor', orange, ...
    'MarkerFaceColor', 'none', 'LineWidth', 1.2);
grid(ax, 'on');
xlim(ax, [-0.6 linearShortLength - 0.4]);
ylim(ax, [min(yCircularShort) - 1, max(yLinearShort) + 1]);
xticks(ax, 0:linearShortLength - 1);
xlabel(ax, 'Output index n');
ylabel(ax, 'Amplitude');
title(ax, sprintf('B. 3-point FFT | K = %d < N+M-1', ...
    linearShortLength - 1));
text(ax, 0.5, -1.5, {'y[3] = -3 folds onto index 0', 'y[0] = 1 + (-3) = -2'}, ...
    'Color', orange, 'FontSize', 9, 'VerticalAlignment', 'bottom');

% C. the same failure on a longer pair
ax = subplot(2, 2, 3);
hStem = stem(ax, 0:longFftLength - 1, yAliasedLong, 'filled', ...
    'Color', orange, 'LineWidth', 1.1);
hold(ax, 'on');
hLine = plot(ax, 0:linearLongLength - 1, yLinearLong, '-o', ...
    'Color', blue, 'MarkerSize', 4, 'LineWidth', 1.3);
xline(ax, wrappedSamples - 0.5, ':', ...
    sprintf('%d wrapped samples', wrappedSamples), ...
    'Color', green, 'LineWidth', 1.4, 'LabelOrientation', 'horizontal');
grid(ax, 'on');
xlim(ax, [-0.6 linearLongLength - 0.4]);
xlabel(ax, 'Output index n');
ylabel(ax, 'Amplitude');
title(ax, sprintf('C. K = %d with N+M-1 = %d | head corrupt, tail exact', ...
    longFftLength, linearLongLength));
legend(ax, [hStem hLine], {'K-point FFT result', 'True linear convolution'}, ...
    'Location', 'southeast');

% D. where the error actually lives
ax = subplot(2, 2, 4);
bar(ax, 0:longFftLength - 1, errorLong, ...
    'FaceColor', green, 'EdgeColor', 'none');
grid(ax, 'on');
xlim(ax, [-0.6 linearLongLength - 0.4]);
xlabel(ax, 'Output index n');
ylabel(ax, 'Error (aliased - linear)');
title(ax, sprintf('D. Error is confined to the wrapped tail | %d samples', ...
    wrappedSamples));
text(ax, wrappedSamples + 0.4, max(abs(errorLong)) * 0.6, ...
    'zero from here on', 'FontSize', 9, 'Color', green);

save_plot_png(fig, fullfile(outputDir, 'zero-padding.png'));
close(fig);

% ------------------------------------------------------------- raw numbers
shortMetrics = table((0:linearShortLength - 1).', yLinearShort, ...
    [yCircularShort; nan], ...
    'VariableNames', {'OutputIndex', 'Linear', 'CircularFft3'});
writetable(shortMetrics, fullfile(outputDir, 'zero-padding-short.csv'));

longMetrics = table((0:longFftLength - 1).', yLinearLong(1:longFftLength), ...
    yAliasedLong, errorLong, ...
    'VariableNames', {'OutputIndex', 'Linear', 'Fft16', 'Error'});
writetable(longMetrics, fullfile(outputDir, 'zero-padding-long.csv'));

metrics = struct();
metrics.outputDir = outputDir;
metrics.shortLinear = yLinearShort;
metrics.shortCircular = yCircularShort;
metrics.longFftLength = longFftLength;
metrics.longLinearLength = linearLongLength;
metrics.maxErrorLong = max(abs(errorLong));

fprintf('\nZero-padding experiment\n');
fprintf('  linear [1;2;3]*[1;-1]   : %s\n', ...
    mat2str(yLinearShort.'));
fprintf('  3-point FFT (K < N+M-1) : %s\n', mat2str(yCircularShort.'));
fprintf('  longer pair, K=%d, N+M-1=%d: %d samples wrapped, max error %g\n', ...
    longFftLength, linearLongLength, wrappedSamples, metrics.maxErrorLong);
fprintf('  figures and CSV written to %s\n\n', outputDir);

end

% -------------------------------------------------------------------------
function cfg = local_config()
if exist('project_config', 'file') ~= 2
    moduleDir = fileparts(mfilename('fullpath'));
    addpath(genpath(fullfile(moduleDir, '..', '..', 'src')));
end
cfg = project_config();
end
