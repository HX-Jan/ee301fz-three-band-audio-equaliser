function local = fir_public_config(cfg)
%FIR_PUBLIC_CONFIG Explicit adapter from the committed member-7 schema.
    local=cfg;
    local.allowedWindows = {'hann','hamming'}; % Preserve the legacy sweep contract
    local.Fs=cfg.fsHz;
    local.orders=cfg.fir.orders;
    local.baselineOrder=cfg.fir.baselineOrder;
    local.baselineWindow=cfg.fir.baselineWindow;
    local.markerHz=cfg.eval.anchorHz;
    local.coreBandsHz=cfg.eval.coreBandsHz;
    local.frequencyHz=cfg.eval.gridHz;
    local.pointToleranceDb=cfg.eval.anchorErrorLimitDb;
    local.numericTolerance=cfg.eval.flatErrorLimit;
    local.phaseMaskDb=cfg.eval.delayMaskDb;
end
