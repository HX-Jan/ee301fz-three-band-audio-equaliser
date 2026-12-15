function y=eq_aligned(x,g,bank,path)
%EQ_ALIGNED Offline N-sample output, before common playback protection.
if any(strcmp(path,{'iir','iir-cascade'}))
    y=apply_equaliser(x,g,path,bank);
else
    % Extend the input so that trimming latency retains the end even if N<D.
    y=apply_equaliser([x;zeros(bank.delay,1)],g,'fir',bank,path);
    y=y(bank.delay+1:end);
end
end
