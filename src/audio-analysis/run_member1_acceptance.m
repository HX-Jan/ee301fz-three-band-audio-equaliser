function run_member1_acceptance(outputDir)
%RUN_MEMBER1_ACCEPTANCE Reproduce member 1 evidence and prepare P1–P3 audio.
% From the repository root, call run_member1_acceptance(tempname).
arguments
    outputDir (1,1) string
end
assert(~ismissing(outputDir) && strlength(outputDir) > 0, 'Provide an output directory.');
assert(~isfolder(outputDir) && ~isfile(outputDir), 'Choose a new output directory.');
cfg = setup_project();
check_project_setup();

recorded = fullfile(cfg.root, 'docs', 'results', 'audio-analysis');
spectrumDir = fullfile(outputDir, 'spectrum');
run_spectrum_demo(spectrumDir);
for name = ["audio-metrics.csv", "tone-alignment.csv", "window-comparison.csv"]
    check_recorded_table(fullfile(spectrumDir,name), fullfile(recorded,name));
end

firBank = design_fir_bank(cfg, cfg.fir.baselineOrder, cfg.fir.baselineWindow);
iirBank = design_iir_bank(cfg, cfg.iir.baselinePrototypeOrder);
run_audio_comparisons(firBank, iirBank, outputDir, true);
check_recorded_table(fullfile(outputDir,'comparison-metrics.csv'), ...
    fullfile(recorded,'equaliser-comparison','comparison-metrics.csv'));

listeningDir = fullfile(outputDir, 'listening');
infoPath = fullfile(listeningDir, 'clip-info.csv');
clips = readtable(infoPath, 'TextType', 'string');
names = ["speech"; "music"; "music"];
presets = ["P2"; "P1"; "P3"];
pcmStep = 2^(1 - cfg.audio.bitsPerSample);
maxPcmError = 0;
for k = 1:numel(names)
    x = load_reference_audio(cfg, char(names(k)));
    gainDb = cfg.presetsDb(strcmp(cfg.presetNames,presets(k)),:);
    [yFir, firInfo] = apply_equaliser(x, gainDb, 'fir', firBank);
    [yIir, iirInfo] = apply_equaliser(x, gainDb, 'iir', iirBank);
    assert(startsWith(firInfo.convMethod,'conv_fft') && startsWith(iirInfo.convMethod,'sosfilt'), ...
        'The real FFT and SOS implementations must be on the path.');
    idx = analysis_frame_indices(numel(x) - firBank.delay, cfg.fsHz);
    frames = [x(idx), yFir(idx + firBank.delay), yIir(idx)];
    stem = names(k) + "-" + lower(presets(k));
    if presets(k) == "P3"
        [~, changeDb] = compare_reference_audio(char(names(k)), char(presets(k)), ...
            yFir, yIir, firBank.delay, outputDir);
        assert(all(changeDb(:,3) > 0), 'P3 should raise high-band power on the music excerpt.');
        [peak, scale] = export_listening_case(cfg, listeningDir, stem, frames);
        clips(end+1,:) = {names(k), presets(k), peak, scale};
    end
    peak = max(abs(frames), [], 'all');
    scale = min(1, cfg.audio.playbackPeakLimit / max(peak,realmin));
    assert(clips.Audio(k)==names(k) && clips.Preset(k)==presets(k) && ...
        abs(clips.PeakBeforeScaling(k)-peak) < 1e-9 && abs(clips.ScaleApplied(k)-scale) < 1e-9, ...
        'Incorrect listening metadata for %s.', stem);
    modes = ["original", "fir", "iir"];
    for j = 1:numel(modes)
        file = fullfile(listeningDir, stem + "-" + modes(j) + ".wav");
        info = audioinfo(file);
        pcm = audioread(file);
        assert(info.SampleRate==cfg.fsHz && info.NumChannels==1 && ...
            info.TotalSamples==cfg.fsHz && info.BitsPerSample==cfg.audio.bitsPerSample, ...
            'Incorrect WAV format or duration for %s.', file);
        errorPcm = max(abs(pcm - frames(:,j)*scale));
        assert(errorPcm <= pcmStep, 'Misaligned or incorrectly scaled clip: %s.', file);
        maxPcmError = max(maxPcmError,errorPcm);
    end
end
writetable(clips, infoPath);

direct = check_time_convolution();
fftChecks = check_fft_convolution();
assert(numel(direct)==5 && all([direct.passed]) && numel(fftChecks)==5 && all([fftChecks.passed]), ...
    'Expected five passing checks for each convolution implementation.');
evaluationDir = fullfile(outputDir, 'evaluation');
evaluation = run_evaluation(evaluationDir);
assert(height(evaluation.candidates)==7 && all(evaluation.candidates.MeetsAcceptance) && ...
    height(evaluation.anchorGains)==105 && all(evaluation.anchorGains.Passed), ...
    'Expected seven passing designs and 105 passing anchor checks.');
check_recorded_table(fullfile(evaluationDir,'anchor-gains.csv'), ...
    fullfile(cfg.root,'docs','results','evaluation','matlab','anchor-gains.csv'));

templateDir = fullfile(cfg.root, 'docs', 'member-1');
for name = ["listening-player.html", "listening-record.csv"]
    [copied, message] = copyfile(fullfile(templateDir,name), fullfile(outputDir,name));
    assert(copied, 'Cannot copy %s: %s', name, message);
end
reportPath = fullfile(outputDir, 'machine-checks.txt');
fid = fopen(reportPath, 'wt');
assert(fid >= 0, 'Cannot write the verification report: %s.', reportPath);
closeReport = onCleanup(@() fclose(fid));
fprintf(fid, 'MEMBER 1 MACHINE CHECKS PASSED\nMATLAB %s on %s\n', version, computer);
fprintf(fid, 'Spectrum CSVs: 3 matched\nReal-audio comparison rows: 4 matched\n');
fprintf(fid, 'WAVs: 9 aligned and read back; maximum PCM error %.3g\n', maxPcmError);
fprintf(fid, 'Direct convolution: 5/5\nFFT convolution: 5/5\n');
fprintf(fid, 'Evaluation: 7 accepted designs, 105 matching anchor rows\n');
clear closeReport;
fprintf('MEMBER 1 MACHINE CHECKS PASSED\nOutputs: %s\n', outputDir);
end

function check_recorded_table(actualPath, expectedPath)
actual = readtable(actualPath, 'TextType', 'string');
expected = readtable(expectedPath, 'TextType', 'string');
assert(height(actual)==height(expected) && ...
    isequal(actual.Properties.VariableNames,expected.Properties.VariableNames), ...
    'Table layout changed: %s.', actualPath);
for k = 1:width(expected)
    if isnumeric(expected{:,k}) && isnumeric(actual{:,k})
        matches = all(abs(actual{:,k}-expected{:,k}) < 1e-6);
    else
        matches = isequaln(actual{:,k},expected{:,k});
    end
    assert(matches, 'Column %s does not match the recorded results in %s.', ...
        expected.Properties.VariableNames{k}, actualPath);
end
end
