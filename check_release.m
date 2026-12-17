function out=check_release()
%CHECK_RELEASE Verify a complete R5 download without playing sound or writing into it.
project=fileparts(mfilename('fullpath'));
base=fileparts(project);
previous=pwd;
oldPath=path;
cleanup=onCleanup(@()restore(previous,oldPath));
cd(project);
manifest=fullfile(base,'SHA256SUMS.txt');
assert(isfile(manifest),'Extract the complete EE301FZ-Equaliser-R5.zip including Evidence.');
lines=readlines(manifest,'EmptyLineRule','skip');
assert(numel(lines)>1 && numel(unique(extractAfter(lines,66)))==numel(lines),'Invalid checksum list');
for i=1:numel(lines)
    line=char(lines(i));
    assert(~isempty(regexp(line,'^[a-f0-9]{64}  (START-HERE.txt|release.json|Project/.+|Evidence/.+)$','once')) ...
        && ~contains(line,'..'), 'Invalid release path');
    file=fullfile(base,line(67:end));
    assert(strcmp(digest(file),line(1:64)),'R5 mismatch: %s',file);
end
release=jsondecode(fileread(fullfile(base,'release.json')));
rev=release.commit;
assert(strcmp(release.tag,'astra-eq-2026.12.17-r5') && release.files==numel(lines) && ...
    ~isempty(regexp(rev,'^[0-9a-f]{40}$','once')) && ...
    contains(fileread(fullfile(base,'START-HERE.txt')),rev),'Wrong release');
assert(strcmpi(which('setup_project'),fullfile(project,'setup_project.m')));
cfg=setup_project();
for name={'run_equaliser_demo','check_equaliser_demo','eq_ui_text','apply_equaliser','conv_direct','conv_ola','conv_fft','check_conv_ola','eq_signal_plot'}
    assert(startsWith(which(name{1}),[project filesep]),'Unexpected MATLAB path for %s',name{1});
end
out=tempname;
mkdir(out);
fprintf('R5 verified, %d files. Output: %s\n',numel(lines),out);
sig=ver('signal');
status=struct('commit',rev,'platform',computer,'matlab',version,'signal',sig.Version,...
    'manifestFiles',numel(lines),'speakerTested',false,'outputDevices',NaN);
try
    status.outputDevices=audiodevinfo(0);
catch
    fprintf('Output devices not enumerated.\n');
end
check_project_setup();
run_member1_acceptance(fullfile(out,'baseline'));
check_extended_dsp();
ola=check_conv_ola();
assert(numel(ola)==11 && all([ola.passed]));
writetable(struct2table(ola),fullfile(out,'ola.csv'));
log=evalc('check_equaliser_demo(fullfile(out,''gui''));');
writelines(string(log),fullfile(out,'gui.log'));
assert(contains(log,'GUI PASS') && all(containsEach(log,{'MP3 PASS','FLAC PASS','M4A PASS'})),...
    'A codec was skipped or failed. See gui.log.');
fig=run_equaliser_demo('off');
closeUI=onCleanup(@()delete(fig));
api=fig.UserData;
assert(strcmp(control('language').Value,'zh') && strcmp(control('preset').Value,'P4'));
methods={'fft-combined','ola','fft','time','iir-cascade','iir'};
assert(isequal(control('fir-convolution').ItemsData,methods(1:4)));
labels={'speech','music'};
g=[6 -3 3];
weights=10.^(g/20)-1;
b=design_fir_bank(cfg,512,'hamming');
cascade=design_iir_cascade(cfg,g,0.35);
parallel=design_iir_bank(cfg,4);
assert(control('order').Value==512 && strcmp(control('window').Value,'hamming') && ...
    control('prototype').Value==4 && control('Q').Value==.35);
rows={};
for k=1:2
    change('source',k);
    x=load_reference_audio(cfg,labels{k});
    assert(isequal(size(x),[480000 1]));
    for j=1:6
        key=methods{j};
        if j<=4
            change('mode','fir'); change('fir-convolution',key);
            h=weights(1)*b.low(:)+weights(2)*b.mid(:)+weights(3)*b.high(:);
            h(257)=h(257)+1;
            y=conv(x,h);
            y=reshape(y(257:480256),[],1);
        elseif j==5
            change('mode',key);
            y=sections(x,cascade.sos);
        else
            change('mode',key);
            y=x;
            names={'low','mid','high'};
            for q=1:3
                branch=parallel.(names{q});
                y=y+weights(q)*branch.gain*sections(x,branch.sos);
            end
        end
        ref=[x y];
        ref=ref*min(1,0.99/max(abs(ref(:))));
        a=api.samples();
        err=max(abs(a(:)-ref(:)));
        assert(isequal(size(a),[480000 2]) && err<1e-10);
        change('language','en');
        assert(strcmp(control('heading').Text,'THREE-BAND AUDIO EQUALISER') && isequal(a,api.samples()));
        change('language','zh');
        assert(isequal(a,api.samples()) && control('source').Value==k);
        f=fullfile(out,[labels{k} '-' key '.wav']);
        api.saveWav(f);
        info=audioinfo(f);
        assert(info.BitsPerSample==24 && info.SampleRate==48000 && info.NumChannels==1 && info.TotalSamples==480000);
        delta=max(abs(audioread(f)-a(:,2)));
        assert(delta<2^-22);
        rows(end+1,:)={labels{k},key,err,delta,max(abs(a(:,2))),true}; %#ok<AGROW>
        fprintf('%s / %s PASS %.3g %.3g\n',labels{k},key,err,delta);
    end
end
writetable(cell2table(rows,'VariableNames',{'Source','Path','ReferenceMaxAbs','WavMaxAbs','Peak','LanguageRoundTrip'}),fullfile(out,'paths.csv'));
status.cases=size(rows,1);
status.formats={'WAV','FLAC','MP3','M4A'};
writelines(jsonencode(status,PrettyPrint=true),fullfile(out,'machine.json'));
fprintf('R5 TECHNICAL PASS 12/12. Physical playback needs a separate check.\n');
    function handle=control(tag)
        handle=findall(fig,'Tag',tag);
        assert(isscalar(handle));
    end
    function change(tag,v)
        c=control(tag);
        if ~isequal(c.Value,v)
            c.Value=v;
            c.ValueChangedFcn(c,[]);
        end
    end
end
function y=sections(y,sos)
for k=1:size(sos,1)
    y=filter(sos(k,1:3),sos(k,4:6),y);
end
end
function flags=containsEach(s,patterns)
flags=cellfun(@(key)contains(s,key),patterns);
end
function hex=digest(file)
fid=fopen(file,'rb');
assert(fid>=0,'File missing: %s',file);
guard=onCleanup(@()fclose(fid));
md=java.security.MessageDigest.getInstance('SHA-256');
bytes=fread(fid,Inf,'*int8');
if ~isempty(bytes), md.update(bytes,0,numel(bytes)); end
hex=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
function restore(folder,oldPath)
cd(folder);
path(oldPath);
end
