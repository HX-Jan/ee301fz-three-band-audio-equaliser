function out=run_design_acceptance(out,doTiming)
%RUN_DESIGN_ACCEPTANCE Rebuild evidence without touching historical results.
% Run at the project root. Optional false skips only the 32 timeit cases.
arguments
    out (1,1) string = string(tempname)
    doTiming (1,1) logical = true
end
assert(~ismissing(out) && strlength(out)>0 && ~isfolder(out) && ~isfile(out),'Choose a new directory.');
cfg=setup_project();
mkdir(out);
fprintf('Output directory: %s\n',out);
extended=fullfile(out,'extended');
run_member1_acceptance(fullfile(out,'baseline'));
verify_fir_module();
check_fir_integration(fullfile(out,'fir'));
check_iir_integration(cfg,fullfile(out,'iir'));
check_apply_equaliser();
systems=run_extended_evaluation(extended,false);
assert(height(systems)==96 && height(readtable(fullfile(extended,'bands.csv')))==288);
choices=check_design_choices(cfg,out);
paths=check_convolution_paths(cfg,out);
audio=check_design_audio(cfg,out);
assert(height(choices)==23 && height(paths)==36 && height(audio)==48);
check_equaliser_demo(fullfile(out,'gui'),false);
if doTiming
    timing=benchmark_extended(extended);
    assert(height(timing)==32 && all(isfinite(timing.TimeMs) & timing.TimeMs>0));
end
status=struct('matlab',version,'platform',computer,'systems',height(systems),...
    'candidates',height(choices),'convolution',height(paths),'audio',height(audio),...
    'timingIncluded',doTiming,'guiCallbacks',true,'audioHardwareTested',false);
writelines(jsonencode(status,PrettyPrint=true),fullfile(out,'matlab.json'));
fprintf('ASTRA MATLAB PASS (32-case timeit included: %d)\n',doTiming);
end
