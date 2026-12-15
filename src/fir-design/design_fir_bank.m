function bank = design_fir_bank(cfg, order, windowName)
%DESIGN_FIR_BANK Complementary, causal, three-band Type-I FIR bank.
% bank = design_fir_bank(cfg, order, windowName)
% Public fields: cfg.fsHz, cfg.crossoverHz = [250 2500].
% Legacy cfg.Fs is also supported; conflicting sample-rate fields are rejected.
% order is an EVEN polynomial order; the coefficient count is order+1.
% Windows are symmetric, not periodic. No filtfilt or delay compensation.
% Outputs low/mid/high are DOUBLE COLUMN vectors, ready for members 4-6.

    narginchk(3,3);
    if isstruct(cfg) && isscalar(cfg) && isfield(cfg,'fsHz')
        if isfield(cfg,'Fs') && ~isequal(cfg.Fs,cfg.fsHz)
            error('FIR:Config','Fs and fsHz disagree.');
        end
        cfg.Fs=cfg.fsHz;
    end
    if ~isstruct(cfg) || ~isscalar(cfg) || ...
            ~isfield(cfg,'Fs') || ~isfield(cfg,'crossoverHz')
        error('FIR:Config','cfg must contain Fs and crossoverHz.');
    end
    validateattributes(cfg.Fs, {'numeric'}, ...
        {'scalar','real','finite','positive'}, mfilename, 'cfg.Fs');
    validateattributes(cfg.crossoverHz, {'numeric'}, ...
        {'vector','numel',2,'real','finite','positive'}, mfilename, 'cfg.crossoverHz');
    fc = double(cfg.crossoverHz(:).');
    if fc(1) >= fc(2) || fc(2) >= cfg.Fs/2
        error('FIR:Frequency','Require 0 < fLow < fHigh < Fs/2.');
    end
    validateattributes(order, {'numeric'}, ...
        {'scalar','real','finite','integer','positive'}, mfilename, 'order');
    if mod(order,2) ~= 0
        error('FIR:OddOrder','An even order is required for a common integer delay.');
    end
    if ~(ischar(windowName) || (isstring(windowName) && isscalar(windowName)))
        error('FIR:Window','Expected a window name.');
    end
    windowName = lower(strtrim(char(windowName)));
    if isfield(cfg,'allowedWindows') && ~ismember(windowName,cfg.allowedWindows)
        error('FIR:Window','Window outside this experiment. Use project_config for all four windows.');
    end
    switch windowName
        case 'rectangular'
            win = ones(order+1,1);
        case 'blackman'
            win = blackman(order+1,'symmetric');
        case 'hamming'
            win = hamming(order+1,'symmetric');
        case 'hann'
            win = hann(order+1,'symmetric');
        otherwise
            error('FIR:Window','Supported windows: hamming, hann, rectangular, blackman.');
    end
    h1 = fir1(order, fc(1)/(cfg.Fs/2), 'low', win, 'scale');
    h2 = fir1(order, fc(2)/(cfg.Fs/2), 'low', win, 'scale');
    h1 = double(h1(:)); h2 = double(h2(:));
    delta = zeros(order+1,1);
    delta(order/2+1) = 1;
    bank.low = h1;
    bank.mid = h2-h1;
    bank.high = delta-h2;
    bank.delay = double(order/2);
    bank.order = double(order);
    bank.window = windowName;
    bank.Fs = double(cfg.Fs);
    bank.crossoverHz = fc;
    bank.prototypeLow = h1;
    bank.prototypeHigh = h2;
    bank.delta = delta;
    % Do NOT normalize mid/high separately: that breaks complementarity.
end
