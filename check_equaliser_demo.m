function check_equaliser_demo(out,saveScreens)
%CHECK_EQUALISER_DEMO Exercise callbacks without opening audio hardware.
cfg=setup_project();
if nargin<2, saveScreens=true; end
if nargin<1, out=fullfile(cfg.root,'docs','results','equaliser-demo-ui'); end
if ~isfolder(out), mkdir(out); end
fig=run_equaliser_demo('off');
cleanup=onCleanup(@()delete(fig));
fig.Position=[1 1 1920 1080];
% An invisible figure can defer its resize callback until the first interaction.
drawnow;
fig.SizeChangedFcn(fig,[]);
api=fig.UserData;
assert(strcmp(fig.Visible,'off'));
assert(getTag('order').Value==cfg.fir.baselineOrder && strcmp(getTag('window').Value,cfg.fir.baselineWindow));
assert(getTag('prototype').Value==cfg.demo.parallelOrder && getTag('Q').Value==cfg.demo.peakQ);
assert(strcmp(getTag('fir-convolution').Value,cfg.demo.firMethod) && strcmp(getTag('preset').Value,cfg.demo.preset));
assert(isequal(getTag('language').ItemsData,{'zh','en'}));
checkLabels('zh');
shot('zh-default');
toggle('en'); toggle('zh');
change('source',3);
toggle('en');
change('preset','stress');
change('view','zoom');
assert(max(abs(api.samples()),[],'all')<=.99+eps);
change('playback','clip');
h=getTag('output');
assert(nnz(h.YData==1)>250 && nnz(h.YData==-1)>250);
pair=api.samples();
assert(isequal(h.YData(:),pair(23281:24720,2)));
shot('en-clip-wave');
change('view','spectrum');
h=getTag('output');
for freq=[300 500 700]
    assert(h.YData(h.XData==freq)>-30 && h.YData(h.XData==freq+100)<-80);
end
shot('en-clip-harmonics');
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
assert(strcmp(getTag('signal-note').Text,'Full / Welch'));
toggle('zh');
assert(strcmp(getTag('signal-note').Text,'全段 / Welch'));
toggle('en');
shot('en-topologies');
change('preset','All6');
change('view','welch');
shot('en-flatness');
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
assert(strcmp(getTag('signal-note').Text,'Full / PSD (dB/Hz)'));
toggle('zh');
assert(strcmp(getTag('signal-note').Text,'全段 / PSD (dB/Hz)'));
toggle('en');
shot('en-speech-stft');
change('view','wave');
change('listen','frame');
assert(size(api.samples(),1)==cfg.fsHz);
change('listen','full');
assert(size(api.samples(),1)==10*cfg.fsHz);
for band=cfg.bandNames, change(band{1},2.3); assert(getTag(band{1}).Value==2); end
assert(strcmp(getTag('preset').Value,'custom'));
toggle('zh'); toggle('en');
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
assert(audioinfo(dest).BitsPerSample==24);
assert(strcmp(getTag('source').Items{4},'Imported (WAV)'));
for extension={'flac','mp3','m4a'}
    checkImport(extension{1});
end
before=api.samples();
failed=false;
try
    api.loadAudio([tempname '.wav']);
catch
    failed=true;
end
assert(failed && isequal(before,api.samples()));
fprintf('GUI PASS: all paths, clipping, harmonics, views, bilingual controls and audio round trips.\n');

    function checkImport(ext)
        path=[tempname '.' ext]; target=[tempname '.wav'];
        remove=onCleanup(@()removeFiles(path,target));
        t=(0:22049)'/44100;
        stereo=[.40*sin(2*pi*100*t) .12*sin(2*pi*1000*t)];
        try
            audiowrite(path,stereo,44100);
        catch ex
            if strcmp(ext,'flac'), rethrow(ex); end
            fprintf('SKIP %s fixture encoder unavailable (%s)\n',ext,ex.identifier);
            return
        end
        [decoded,rate]=audioread(path);
        expected=resample(mean(decoded,2),cfg.fsHz,rate);
        change('preset','P0');
        api.loadAudio(path);
        raw=api.samples();
        assert(isequal(size(raw),[numel(expected) 2]) && max(abs(raw(:,1)-expected))<1e-10);
        assert(isequal(raw(:,1),raw(:,2)) && getTag('source').Value==4);
        assert(strcmp(getTag('source').Items{4},sprintf('Imported (%s)',upper(ext))));
        change('preset','P4');
        processed=api.samples();
        assert(max(abs(processed(:,2)-processed(:,1)))>.01);
        toggle('zh');
        assert(strcmp(getTag('source').Items{4},sprintf('外部音频 (%s)',upper(ext))));
        toggle('en');
        api.saveWav(target);
        meta=audioinfo(target);
        assert(meta.SampleRate==48000 && meta.NumChannels==1 && meta.BitsPerSample==24);
        err=max(abs(audioread(target)-processed(:,2)));
        assert(err<2^-22);
        fprintf('%s PASS: %d Hz stereo to %d mono samples, WAV 24-bit error %.3g\n',...
            upper(ext),rate,numel(expected),err);
    end
    function values=state()
        tags={'source','mode','order','window','fir-convolution','prototype','Q',...
            'preset','low','mid','high','playback','listen','system','view','overlay'};
        values=cellfun(@(tag)getTag(tag).Value,tags,'UniformOutput',false);
    end
    function toggle(lang)
        audioBefore=api.samples();
        controlsBefore=state();
        change('language',lang);
        assert(isequal(controlsBefore,state()) && isequal(audioBefore,api.samples()));
        checkLabels(lang);
    end
    function checkLabels(lang)
        assert(strcmp(getTag('language').Value,lang));
        t=eq_ui_text(lang);
        assert(strcmp(fig.Name,t.window) && strcmp(getTag('heading').Text,t.heading));
        assert(contains(getTag('status').Text,t.mono) && strcmp(getTag('overlay').Text,t.overlay));
        tags={'play-original','play-processed','stop','import','export'};
        for j=1:5, assert(strcmp(getTag(tags{j}).Text,t.buttons{j})); end
        labels={'metrics','meter-2','meter-3','meter-4','meter-5','meter-6'};
        for j=1:6
            pattern=regexprep(t.metrics{j},'%[.0-9]*[fd]','.*');
            assert(~isempty(regexp(getTag(labels{j}).Text,['^' pattern '$'],'once')));
        end
        fields={'Text','Items','String','Tooltip'};
        stringsToCheck=string(fig.Name);
        for j=1:numel(fields)
            key=fields{j};
            objects=findall(fig,'-property',key);
            for n=1:numel(objects)
                v=objects(n).(key);
                if ischar(v) || isstring(v) || iscellstr(v)
                    v=string(v);
                    stringsToCheck=[stringsToCheck;v(:)]; %#ok<AGROW>
                end
            end
        end
        allText=char(join(stringsToCheck,newline));
        assert(~contains(lower(allText),'astra'));
        if strcmp(lang,'en')
            assert(isempty(regexp(allText,'[一-鿿]','once')),'Chinese text in English mode.');
            assert(strcmp(fig.Name,'Three-Band Audio Equaliser  |  EE301FZ'));
            assert(strcmp(getTag('import').Text,'Import Audio'));
        else
            assert(strcmp(fig.Name,'三频段音频均衡器  |  EE301FZ'));
            assert(strcmp(getTag('import').Text,'导入音频'));
        end
    end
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
