function check_equaliser_demo(out,saveScreens)
%CHECK_EQUALISER_DEMO Exercise callbacks without opening audio hardware.
cfg=setup_project();
if nargin<2, saveScreens=true; end
if nargin<1, out=fullfile(cfg.root,'docs','results','equaliser-demo'); end
if ~isfolder(out), mkdir(out); end
fig=run_equaliser_demo('off');
cleanup=onCleanup(@()delete(fig));
fig.Position=[1 1 1920 1080];
api=fig.UserData;
assert(strcmp(fig.Visible,'off'));
assert(getTag('order').Value==cfg.fir.baselineOrder && strcmp(getTag('window').Value,cfg.fir.baselineWindow));
assert(getTag('prototype').Value==cfg.demo.parallelOrder && getTag('Q').Value==cfg.demo.peakQ);
assert(strcmp(getTag('fir-convolution').Value,cfg.demo.firMethod) && strcmp(getTag('preset').Value,cfg.demo.preset));
change('source',3);
change('preset','stress');
change('view','zoom');
assert(max(abs(api.samples()),[],'all')<=.99+eps);
change('playback','clip');
h=getTag('output');
assert(nnz(h.YData==1)>250 && nnz(h.YData==-1)>250);
pair=api.samples();
assert(isequal(h.YData(:),pair(23281:24720,2)));
shot('clip-wave');
change('view','spectrum');
h=getTag('output');
for freq=[300 500 700]
    assert(h.YData(h.XData==freq)>-30 && h.YData(h.XData==freq+100)<-80);
end
shot('clip-harmonics');
change('playback','limit');
h=getTag('output');
assert(h.YData(h.XData==300)<-80);
for method={'time','fft','ola','fft-combined'}
    change('fir-convolution',method{1});
    data=api.samples();
    if strcmp(method{1},'time'), ref=data; end
    assert(max(abs(ref-data),[],'all')<1e-12 && strcmp(fig.Pointer,'arrow'));
end
for n=[256 1024 512], change('order',n); end
for w={'rectangular','hann','blackman','hamming'}, change('window',w{1}); end
for p={'P0','P2','P3','All6','P1'}, change('preset',p{1}); end
change('system','impulse');
change('system','roots');
change('system','magnitude');
change('source',2);
change('mode','iir');
assert(strcmp(getTag('fir-convolution').Enable,'off'));
for n=[2 3 4], change('prototype',n); end
change('overlay',true);
change('view','power');
shot('topologies');
change('preset','All6');
change('view','welch');
shot('flatness');
change('overlay',false);
change('system','roots');
change('system','phase');
change('view','full');
change('mode','iir-cascade');
change('Q',1); change('Q',.35);
change('preset','P4');
change('source',1);
change('system','delay');
change('view','stft');
assert(strcmp(getTag('processed-axes').Visible,'on'));
assert(numel(findall(fig,'Type','image'))==2);
shot('speech-stft');
change('view','wave');
change('listen','frame');
assert(size(api.samples(),1)==cfg.fsHz);
change('listen','full');
assert(size(api.samples(),1)==10*cfg.fsHz);
for band=cfg.bandNames, change(band{1},2.3); assert(getTag(band{1}).Value==2); end
assert(strcmp(getTag('preset').Value,'custom'));
change('preset','P0');
in=[tempname '.wav']; dest=[tempname '.wav'];
audiowrite(in,[.5*sin((1:22050)'*.1) zeros(22050,1)],44100);
files=onCleanup(@()removeFiles(in,dest));
api.loadWav(in);
data=api.samples();
assert(size(data,1)==24000 && isequal(data(:,1),data(:,2)) && abs(max(data(:,1))-.25)<.01);
change('preset','P4');
data=api.samples();
assert(max(abs(data(:,2)-data(:,1)))>.01);
api.saveWav(dest);
[x,fs]=audioread(dest);
assert(fs==48000 && max(abs(x-data(:,2)))<2^-22);
fprintf('GUI PASS: all paths, clipping, harmonics, views and WAV round trip.\n');
    function h=getTag(tag)
        h=findall(fig,'Tag',tag);
        assert(isscalar(h),'Missing or duplicate tag %s',tag);
    end
    function change(tag,value)
        h=getTag(tag); h.Value=value; h.ValueChangedFcn(h,[]);
    end
    function shot(name)
        drawnow;
        if ~saveScreens, return; end
        path=fullfile(out,[name '.png']);
        exportapp(fig,path);
        a=imfinfo(path);
        % Windows can reserve the title bar even on an invisible uifigure.
        % Centre the native export on a video frame without resampling.
        assert(a.Width==1920 && a.Height>=1000 && a.Height<=1080);
        if a.Height<1080
            canvas=repmat(reshape(uint8(255*fig.Color),1,1,3),1080,1920);
            canvas(floor((1080-a.Height)/2)+(1:a.Height),:,:)=imread(path);
            imwrite(canvas,path);
        end
        fprintf('%s 1920 x 1080 (native height %d)\n',name,a.Height);
    end
end

function removeFiles(varargin)
for k=1:nargin
    if isfile(varargin{k}), delete(varargin{k}); end
end
end
