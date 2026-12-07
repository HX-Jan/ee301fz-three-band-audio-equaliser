function result = run_member2()
%RUN_MEMBER2 Member 2: public config, FIR sweep, real audio and integration.
    root=fileparts(mfilename('fullpath'));
    addpath(root);cfg=setup_project();
    check_project_setup();
    out=fullfile(root,'docs','results','fir-design');
    result.sweep=run_fir_sweep(cfg,fullfile(out,'matlab'));
    plot_fir_results(result.sweep,fullfile(out,'matlab'));
    result.audio=run_fir_audio_validation(root);
    result.integration=check_fir_integration();
end
