function bank = design_iir_bank(cfg, protoOrder)
%DESIGN_IIR_BANK Build low-, band- and high-pass Butterworth SOS branches.
%   yBand = branch.gain * sosfilt(branch.sos, x) uses zero initial state
%   and applies the overall gain once. branch.k is the original ZPK gain.

if nargin < 2
    protoOrder = cfg.iir.baselinePrototypeOrder;
end
validateattributes(protoOrder, {'numeric'}, ...
    {'scalar', 'real', 'finite', 'integer', 'positive'}, mfilename, 'protoOrder');
validateattributes(cfg.fsHz, {'numeric'}, ...
    {'scalar', 'real', 'finite', 'positive'}, mfilename, 'cfg.fsHz');
validateattributes(cfg.crossoverHz, {'numeric'}, ...
    {'vector', 'numel', 2, 'real', 'finite', 'positive', '<', cfg.fsHz / 2}, ...
    mfilename, 'cfg.crossoverHz');
edge = reshape(double(cfg.crossoverHz), 1, []) / (double(cfg.fsHz) / 2);
if edge(1) >= edge(2)
    error('EE301FZ:IirCrossovers', 'Expected strictly increasing crossover frequencies.');
end

bank.fsHz = cfg.fsHz;
bank.crossoverHz = cfg.crossoverHz(:).';
bank.prototypeOrder = protoOrder;
bank.low = designBranch(protoOrder, edge(1), 'low');
bank.mid = designBranch(protoOrder, edge, 'bandpass');
bank.high = designBranch(protoOrder, edge(2), 'high');
end

function branch = designBranch(n, edge, filterType)
[z, p, k] = butter(n, edge, filterType);
[sos, gain] = zp2sos(z, p, k);
branch = struct('sos', sos, 'gain', gain, 'z', z(:), 'p', p(:), 'k', k, ...
    'order', numel(p), 'maxPoleRadius', max(abs(p)));
if ~all(isfinite([sos(:); gain; z(:); p(:); k])) || branch.maxPoleRadius >= 1
    error('EE301FZ:IirUnstable', 'Invalid or unstable %s branch for prototype order %d.', filterType, n);
end
end
