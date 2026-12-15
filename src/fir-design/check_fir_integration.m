function checks=check_fir_integration(out)
%CHECK_FIR_INTEGRATION Compare the current real equaliser with a FILTER oracle.
% Short inputs explicitly exercise D >= N; group WAVs verify actual interfaces.
    cfg=project_config();
    saved=rng; cleanup=onCleanup(@()rng(saved));
    rng(301);
    inputs={ [1;zeros(2047,1)], randn(31,1)*.1,randn(4096,1)*.1, ...
        load_reference_audio(cfg,'speech'),load_reference_audio(cfg,'music')};
    names={'impulse','short_N_lt_D','random','speech','music'};
    specs={256,'hamming';512,'hamming';1024,'hamming';512,'hann'};
    rows=cell(0,8);
    for c=1:4
        bank=design_fir_bank(cfg,specs{c,1},specs{c,2});
        for s=1:numel(inputs)
            x=inputs{s};N=numel(x);ref=zeros(N,1);
            if N>bank.delay,ref(bank.delay+1:end)=x(1:N-bank.delay);end
            parts=[filter(bank.low,1,x),filter(bank.mid,1,x),filter(bank.high,1,x)];
            for p=1:5
                gainDb=cfg.presetsDb(p,:);
                expected=ref+parts*(10.^(gainDb/20)-1).';
                [y,info]=apply_equaliser(x,gainDb,'fir',bank);
                good=isreal(y)&&all(isfinite(y))&&isequal(size(y),size(x));
                e=max(abs(y-expected))/max(1,max(abs(expected)));
                assert(good&&e<=cfg.conv.normalizedErrorLimit,'FIR:Integration','Integration mismatch.');
                rows(end+1,:)={sprintf('%s_%d',bank.window,bank.order),names{s}, ...
                    cfg.presetNames{p},N,info.convMethod,e, ...
                    cfg.conv.normalizedErrorLimit,good&&e<=cfg.conv.normalizedErrorLimit}; %#ok<AGROW>
            end
        end
    end
    checks=cell2table(rows,'VariableNames',{'Candidate','Input','Preset','Samples', ...
        'ConvolutionMethod','NormalizedError','Limit','Pass'});
    if nargin<1, out=fullfile(cfg.root,'docs','results','fir-design'); end
    if ~exist(out,'dir'),mkdir(out);end
    writetable(checks,fullfile(out,'integration_checks.csv'));
    fprintf('FIR integration: %d/%d passed; max error %.3g.\n', ...
        sum(checks.Pass),height(checks),max(checks.NormalizedError));
end
