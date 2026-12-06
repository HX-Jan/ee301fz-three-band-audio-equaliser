function [figurePaths, summary] = run_audio_integration_preview(outputDir)
%RUN_AUDIO_INTEGRATION_PREVIEW Use reference filters to exercise the team core.
% The caller supplies the reviewed apply_equaliser on the MATLAB path.
cfg = project_config();
if nargin < 1
    outputDir = fileparts(mfilename('fullpath'));
end

cutoff = cfg.crossoverHz / (cfg.fsHz/2);
order = cfg.fir.baselineOrder;
window = hamming(order+1);
h1 = fir1(order, cutoff(1), window);
h2 = fir1(order, cutoff(2), window);
h1 = h1(:);
h2 = h2(:);
impulse = zeros(order+1,1);
impulse(order/2+1) = 1;
firBank = struct('low',h1,'mid',h2-h1,'high',impulse-h2,'delay',order/2);

prototype = cfg.iir.baselinePrototypeOrder;
iirBank.low = makeSos(prototype, cutoff(1), 'low');
iirBank.mid = makeSos(prototype, cutoff, 'bandpass');
iirBank.high = makeSos(prototype, cutoff(2), 'high');
[figurePaths, summary] = run_audio_comparisons(firBank, iirBank, outputDir);
end

function branch = makeSos(order, cutoff, filterType)
[z,p,k] = butter(order, cutoff, filterType);
[sos,gain] = zp2sos(z,p,k);
branch = struct('sos',sos,'gain',gain,'z',z,'p',p);
end
