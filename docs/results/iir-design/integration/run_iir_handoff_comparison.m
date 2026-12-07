function timing = run_iir_handoff_comparison(outputDir)
%RUN_IIR_HANDOFF_COMPARISON Compare the project IIR with FIR on one MATLAB.
%   Run setup_project() first; add this file's directory to the MATLAB path.
%   When the team FIR module is unavailable, use the published preview design.

cfg = project_config();
if nargin < 1
    outputDir = fullfile(tempdir, 'ee301fz-iir-handoff');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end
order = cfg.fir.baselineOrder;
if exist('design_fir_bank', 'file') == 2
    firBank = design_fir_bank(cfg, order, cfg.fir.baselineWindow);
    firSource = "team FIR module";
else
    % Same baseline coefficients as the team's run_audio_integration_preview.
    cutoff = cfg.crossoverHz / (cfg.fsHz/2);
    window = hamming(order+1);
    h1 = fir1(order, cutoff(1), window).';
    h2 = fir1(order, cutoff(2), window).';
    delta = zeros(order+1, 1);
    delta(order/2+1) = 1;
    firBank = struct('low', h1, 'mid', h2-h1, 'high', delta-h2, 'delay', order/2);
    firSource = "reference Hamming FIR";
end
iirBank = design_iir_bank(cfg);
run_audio_comparisons(firBank, iirBank, outputDir);

p4 = find(strcmp(cfg.presetNames, 'P4'), 1);
gains = cfg.presetsDb(p4, :);
audio = ["speech"; "music"];
modes = ["fir"; "iir"];
banks = {firBank, iirBank};
sources = [firSource; "team IIR module"];
rows = cell(numel(audio)*numel(modes), 7);
for k = 1:numel(audio)
    x = load_reference_audio(cfg, char(audio(k)));
    for m = 1:numel(modes)
        process = @() apply_equaliser(x, gains, char(modes(m)), banks{m});
        [y,info] = process();
        assert(isequal(size(y),size(x)) && all(isfinite(y)), ...
            'Comparison requires a finite, equal-length output.');
        rows((k-1)*numel(modes)+m, :) = {audio(k), 'P4', modes(m), sources(m), ...
            string(info.convMethod), numel(x), timeit(process)};
    end
end
timing = cell2table(rows, 'VariableNames', ...
    {'Audio', 'Preset', 'Mode', 'FilterSource', 'Implementation', 'Samples', 'Seconds'});
writetable(timing, fullfile(outputDir, 'comparison-timing.csv'));
end
