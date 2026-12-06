function bandPowers = audio_band_powers(frames, fsHz, window, fftLength, crossoverHz)
%AUDIO_BAND_POWERS Return low, mid and high power per signal column.
[density, fHz] = periodogram(frames, window, fftLength, fsHz);
low = fHz < crossoverHz(1);
high = fHz >= crossoverHz(2);
binWidthHz = fHz(2) - fHz(1);
bandPowers = binWidthHz * [sum(density(low,:),1); ...
    sum(density(~low & ~high,:),1); sum(density(high,:),1)].';
end
