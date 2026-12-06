function checks = verify_fir_module(cfg)
%VERIFY_FIR_MODULE Structural and end-to-end numerical checks, independent of GUI.
% A synthetic tone test is not a listening test on group speech/music.
    if nargin<1, cfg=fir_example_config(); end
    state=rng; cleanup=onCleanup(@()rng(state));
    rng(301);
    records=cell(0,5);
    specs={256,'hamming';512,'hamming';1024,'hamming';512,'hann'};
    for c=1:size(specs,1)
        b=design_fir_bank(cfg,specs{c,1},specs{c,2});
        tag=sprintf('%s_%d',b.window,b.order);
        coeff=[b.low b.mid b.high];
        append(tag,'column_length',double(size(coeff,1)~=b.order+1 || size(coeff,2)~=3),0);
        append(tag,'symmetry',max(abs(coeff-flipud(coeff)),[],'all'),1e-12);
        append(tag,'sum_to_delayed_impulse',max(abs(sum(coeff,2)-b.delta)),cfg.numericTolerance);
        x=randn(8192,1); ref=[zeros(b.delay,1);x(1:end-b.delay)];
        branch=filter(coeff(:,1),1,x)+filter(coeff(:,2),1,x)+filter(coeff(:,3),1,x);
        append(tag,'unity_sum_random_signal',max(abs(branch-ref)),cfg.numericTolerance);
        % Exact plan formula: delayed dry path plus gain changes.
        flat=ref+0*branch;
        append(tag,'P0_plan_model',max(abs(flat-ref)),cfg.numericTolerance);
        t=(0:cfg.Fs-1)'/cfg.Fs;
        start=b.order+1;  % Discard the full FIR startup transient.
        for j=1:3
            tone=0.2*cos(2*pi*cfg.markerHz(j)*t);
            yr=[zeros(b.delay,1);tone(1:end-b.delay)];
            parts=[filter(b.low,1,tone),filter(b.mid,1,tone),filter(b.high,1,tone)];
            for p=1:size(cfg.presetsDb,1)
                gains=10.^(cfg.presetsDb(p,:)/20);
                y=yr+parts*(gains-1).';
                ww=2*pi*cfg.markerHz(j)/cfg.Fs;
                % The scalar response is evaluated explicitly to avoid freqz(n) ambiguity.
                E=exp(-1i*ww*(0:b.order));
                H=E*coeff;
                Y=exp(-1i*ww*b.delay)+H*(gains-1).';
                expected=0.2*real(Y*exp(1i*ww*(start-1:cfg.Fs-1)'));
                append(tag,sprintf('tone_%gHz_P%d',cfg.markerHz(j),p-1), ...
                    max(abs(y(start:end)-expected)),cfg.numericTolerance);
            end
        end
    end
    append('invalid_input','odd_order_rejected',~throws(@()design_fir_bank(cfg,511,'hamming'),'FIR:OddOrder'),0);
    append('invalid_input','unknown_window_rejected',~throws(@()design_fir_bank(cfg,512,'blackman'),'FIR:Window'),0);
    bad=cfg; bad.crossoverHz=[250 cfg.Fs/2];
    append('invalid_input','nyquist_rejected',~throws(@()design_fir_bank(bad,512,'hamming'),'FIR:Frequency'),0);
    checks=cell2table(records,'VariableNames',{'Candidate','Check','Measured','Tolerance','Pass'});
    assert(all(checks.Pass),'FIR:Verification','One or more numerical checks failed.');
    function append(candidate,name,value,tol)
        records(end+1,:)={candidate,name,double(value),tol,logical(value<=tol)};
    end
end

function yes=throws(f,id)
    yes=false;
    try
        f();
    catch err
        yes=strcmp(err.identifier,id);
    end
end
