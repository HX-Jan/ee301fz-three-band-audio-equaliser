function [HBand, HTotal] = iir_bank_response(bank, fHz, gainsDb)
%IIR_BANK_RESPONSE Evaluate the SOS bank on arbitrary frequencies in Hz.
%   HBand has columns low, mid, high. HTotal has one column per row of
%   gainsDb. Both outputs are complex, with one row per input frequency.

validateattributes(fHz, {'numeric'}, ...
    {'vector', 'nonempty', 'real', 'finite', 'nonnegative', '<=', bank.fsHz / 2}, ...
    mfilename, 'fHz');
q = exp(-1i * (2*pi/bank.fsHz) * fHz(:));
qPowers = [ones(size(q)), q, q.^2];
branches = {bank.low, bank.mid, bank.high};
HBand = complex(zeros(numel(q), numel(branches)));
for b = 1:numel(branches)
    branch = branches{b};
    HBand(:, b) = branch.gain * prod( ...
        (qPowers * branch.sos(:, 1:3).') ./ (qPowers * branch.sos(:, 4:6).'), 2);
end

HTotal = [];
if nargin >= 3
    validateattributes(gainsDb, {'numeric'}, {'2d', 'ncols', 3, 'real', 'finite'}, ...
        mfilename, 'gainsDb');
    HTotal = 1 + HBand * (10.^(gainsDb/20) - 1).';
end
end
