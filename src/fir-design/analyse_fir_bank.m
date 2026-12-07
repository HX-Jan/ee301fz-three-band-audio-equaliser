function a = analyse_fir_bank(bank,cfg)
%ANALYSE_FIR_BANK Complex-response evaluation using the execution-plan model.
% All dB comparisons use unnormalized physical responses. No audio required.
    f = cfg.frequencyHz(:);
    if any(diff(f)<=0) || f(1)<0 || f(end)>cfg.Fs/2
        error('FIR:Grid','frequencyHz must increase within [0,Fs/2].');
    end
    w = 2*pi*f/cfg.Fs;
    coeff = [bank.low bank.mid bank.high];
    H = zeros(numel(f),3); gd = nan(numel(f),3);
    k = (0:bank.order).';
    for j=1:3
        H(:,j) = freqz(coeff(:,j),1,w);
        % -d arg(H)/dw = real(sum(k*h[k]*exp(-jwk))/H).
        moment = freqz(k.*coeff(:,j),1,w);
        valid = abs(H(:,j)) >= 10^(cfg.phaseMaskDb/20);
        gd(valid,j) = real(moment(valid)./H(valid,j));
    end
    reference = exp(-1i*w*bank.delay);
    G = 10.^(cfg.presetsDb/20);
    eq = reference + H*(G-1).';
    responseDb = 20*log10(max(abs(eq),1e-15));
    Hm = zeros(3,3);
    for j=1:3
        Hm(:,j) = freqz(coeff(:,j),1,2*pi*cfg.markerHz(:)/cfg.Fs);
    end
    ym = exp(-1i*2*pi*cfg.markerHz(:)*bank.delay/cfg.Fs) + Hm*(G-1).';
    measuredDb = 20*log10(max(abs(ym),1e-15)).';
    pointError = measuredDb-cfg.presetsDb;
    coreMean = zeros(size(G,1),3); coreMax = coreMean;
    for p=1:size(G,1)
        for j=1:3
            mask = f>=cfg.coreBandsHz(j,1) & f<=cfg.coreBandsHz(j,2);
            e = abs(responseDb(mask,p)-cfg.presetsDb(p,j));
            coreMean(p,j) = mean(e);
            coreMax(p,j) = max(e);
        end
    end
    % Diagnostic 90%-to-10% transition: NOT a newly imposed pass/stop spec.
    transitions = zeros(2,3);
    for j=1:2
        if j==1, h = bank.prototypeLow; else, h = bank.prototypeHigh; end
        [hp,fd] = freqz(h,1,131072,cfg.Fs);
        amp = abs(hp);
        f90 = descending_crossing(fd,amp,0.9);
        f10 = descending_crossing(fd,amp,0.1);
        transitions(j,:) = [f90 f10 f10-f90];
    end
    phase = unwrap(angle(H),[],1);
    phase(abs(H)<10^(cfg.phaseMaskDb/20)) = NaN;
    a.frequencyHz = f;
    a.branchResponse = H;
    a.phaseRad = phase;
    a.groupDelaySamples = gd;
    a.eqResponse = eq;
    a.eqDb = responseDb;
    a.markerResponse = ym;
    a.markerMeasuredDb = measuredDb;
    a.pointErrorDb = pointError;
    a.coreMeanAbsErrorDb = coreMean;
    a.coreMaxAbsErrorDb = coreMax;
    a.transitionHz = transitions;
    a.symmetryError = max(abs(coeff-flipud(coeff)),[],'all');
    a.coefficientSumError = max(abs(sum(coeff,2)-bank.delta));
    a.frequencyReconstructionError = max(abs(sum(H,2)-reference));
    a.groupDelayErrorSamples = max(abs(gd-bank.delay),[],'all','omitnan');
    a.maxPointErrorDb = max(abs(pointError),[],'all');
    a.pointPass = a.maxPointErrorDb<=cfg.pointToleranceDb;
end

function x = descending_crossing(f,y,level)
    i = find(y(1:end-1)>=level & y(2:end)<level,1,'first');
    if isempty(i), x=NaN; return; end
    x = f(i)+(level-y(i))*(f(i+1)-f(i))/(y(i+1)-y(i));
end
