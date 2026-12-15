function T=check_convolution_paths(cfg,out)
%CHECK_CONVOLUTION_PATHS Test full tails and the causal N-sample API separately.
s=reference_signals(cfg);
c=s.conv;
assert(isequal(conv_direct(c.x,c.h),c.expectedLinear));
assert(max(abs(conv_fft_nfft(c.x,c.h,3)-c.expectedCircular3))<1e-12);
G=[cfg.presetsDb;6 6 6];
names=[cfg.presetNames {'All6'}];
rows={};
for source={'speech','music'}
    signal=load_reference_audio(cfg,source{1});
    x=signal(analysis_frame_indices(numel(signal),cfg.fsHz));
    N=numel(x);
    for n=cfg.fir.orders
        bank=design_fir_bank(cfg,n,cfg.fir.baselineWindow);
        for j=1:size(G,1)
            g=G(j,:);
            h=combined_fir(bank,g);
            ref=conv_direct(x,h);
            assert(numel(ref)==N+n);
            stream=irregularFrames(x,h);
            whole=[conv(x,h),conv_fft(x,h),conv_ola(x,h),stream];
            fullErr=vecnorm(whole-ref)/norm(ref);
            tailErr=max(abs(whole(N+1:end,:)-ref(N+1:end)),[],'all');
            methods={'time','fft','fft-combined','ola'};
            causalErr=zeros(1,numel(methods));
            for k=1:numel(methods)
                y=apply_equaliser(x,g,'fir',bank,methods{k});
                causalErr(k)=norm(y-ref(1:N))/norm(ref(1:N));
            end
            assert(all([fullErr tailErr causalErr]<=1e-12));
            rows(end+1,:)=[{source{1},names{j},n,N,N+n} num2cell([fullErr tailErr causalErr])];
        end
    end
end
T=cell2table(rows,'VariableNames',{'Source','Preset','Order','N','FullLength',...
    'BuiltinFull','FFTFull','OLAFull','StreamFull','TailMaxAbs',...
    'TimeN','ThreeFFTN','CombinedFFTN','OLAN'});
writetable(T,fullfile(out,'convolution.csv'));
fprintf('Direct reference matched for %d convolution cases.\n',height(T));
end

function y=irregularFrames(x,h)
lengths=[1 17 2048 127 511 43];
state=ola_init(h,max(lengths));
y=zeros(numel(x)+numel(h)-1,1);
first=1; i=1;
while first<=numel(x)
    idx=first:min(first+lengths(i)-1,numel(x));
    [y(idx),state]=ola_frame(x(idx),state);
    first=idx(end)+1;
    i=mod(i,numel(lengths))+1;
end
y(first:end)=state.tail;
end
