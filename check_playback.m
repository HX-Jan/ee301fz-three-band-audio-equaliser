function check_playback(out)
% Optional. Sends short quiet excerpts to the default device. Never records.
data=readtable(fullfile(out,'paths.csv'),'TextType','string');
assert(height(data)==12 && ~isfile(fullfile(out,'playback.csv')));
rows={};
for k=1:height(data)
    f=fullfile(out,data.Source(k)+"-"+data.Path(k)+".wav");
    [v,fs]=audioread(f,[96001 120000]);
    assert(fs==48000 && numel(v)==24000 && max(abs(v))>0);
    v=v*(0.015/max(abs(v)));
    ramp=linspace(0,1,960)';
    v(1:960)=v(1:960).*ramp;
    v(end-959:end)=v(end-959:end).*flipud(ramp);
    player=audioplayer(v,fs,16);
    started=tic;
    playblocking(player);
    seconds=toc(started);
    assert(~isplaying(player) && player.TotalSamples==24000 && seconds>=0.40);
    rows(end+1,:)={char(data.Source(k)),char(data.Path(k)),fs,player.TotalSamples,max(abs(v)),seconds,player.DeviceID}; %#ok<AGROW>
end
writetable(cell2table(rows,'VariableNames',{'Source','Path','Rate','Samples','DigitalPeak','ElapsedSeconds','DeviceID'}),fullfile(out,'playback.csv'));
fprintf('Playback API returned on 12/12 files. No acoustic measurement.\n');
end
