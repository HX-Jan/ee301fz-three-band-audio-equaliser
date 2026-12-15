"""Report figures. Run after verify_extended_scipy.py from the same checkout."""
import csv
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy import io, signal
from verify_extended_scipy import OUT, FS, F, WINDOWS, PRESETS, audio, filtered, welch, read

BLUE, GREEN, RED, GOLD = '#2355a4', '#00836f', '#c44220', '#885399'
plt.rcParams.update({'font.size': 9, 'axes.titlesize': 10, 'axes.titleweight': 'bold',
                     'axes.spines.top': False, 'axes.spines.right': False,
                     'axes.axisbelow': True, 'axes.grid': True, 'grid.alpha': .23,
                     'legend.frameon': False, 'axes.titlepad': 8, 'lines.linewidth': 1.45})


def save(fig, name, handles=None):
    if handles:
        fig.legend(handles=handles, loc='outside upper center', ncol=len(handles))
    fig.savefig(OUT / (name+'.png'), dpi=300, facecolor='white', pad_inches=.06)
    plt.close(fig)


def windows(data):
    fig, (a, b) = plt.subplots(1, 2, figsize=(7.8, 3.25), layout='constrained')
    rows, lines = [], []
    f = np.fft.rfftfreq(4*FS, 1/FS)
    for k, name in enumerate(WINDOWS):
        h = data['taps'][4+k][:, :2].sum(axis=1)
        H = abs(np.fft.rfft(h, n=4*FS))
        db = 20*np.log10(np.maximum(H, 1e-10))
        # First post-transition local minimum bounds the sidelobe region.
        start = signal.find_peaks(-H)[0]
        start = start[f[start] > 2500][0]
        widths = [np.interp(v, H[:start][::-1], f[:start][::-1]) for v in (.1, .9)]
        rows.append([name, widths[0]-widths[1], max(db[start:]), max(db[f<2500])])
        style = dict(color=[RED, BLUE, GREEN, GOLD][k], ls=['-', '--', '-.', ':'][k])
        lines.append(a.plot(f, H, label=name.title(), **style)[0])
        b.plot(f, db, **style)
    a.set(xlim=(2150, 2850), ylim=(-.04, 1.14), xlabel='Frequency (Hz)', ylabel='Linear magnitude')
    b.set(xlim=(2500, 3200), ylim=(-95, 1), xlabel='Frequency (Hz)', ylabel='Gain (dB)')
    a.set_title('(a)  Passband overshoot', loc='left')
    b.set_title('(b)  Stopband sidelobes', loc='left')
    for ax in a, b:
        ax.set_xticks(np.arange(2200, 2801, 150) if ax == a else np.arange(2500, 3201, 150))
    save(fig, 'windows', lines)
    with (OUT / 'windows.csv').open('w', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(['Window', 'Width90to10Hz', 'StopPeakDb', 'OvershootDb'])
        writer.writerows(rows)


def systems(data):
    fig, axes = plt.subplots(2, 2, figsize=(7.8, 5.3), layout='constrained')
    lines = []
    for j, (ax, title) in enumerate(zip(axes.flat, ['(a)  Bass boost, P1', '(b)  All bands at +6 dB',
                                                  '(c)  Whole-system delay, P1', '(d)  Whole-system delay, P4'])):
        for i, name, color, ls in [(5, 'FIR 512 / Hamming', BLUE, '--'), (15, 'Cascade / Q = 0.35', GREEN, '-'),
                                    (14, 'Parallel / order 4', RED, '-')]:
            col = i*6 + [1, 5, 1, 4][j]
            values = 20*np.log10(abs(data['H'][:, col])) if j<2 else data['delayMs'][:, col]
            line, = ax.semilogx(F, values, color=color, ls=ls, label=name)
            if j == 0:
                lines.append(line)
        ax.set_title(title, loc='left')
        for fc in [250, 2500]:
            ax.axvline(fc, color='#607389', lw=.85, ls=':', zorder=0)
        ax.set(xlim=(20, 20000), ylabel='Gain (dB)' if j<2 else 'Delay (ms)')
        ax.set_xticks([20, 100, 250, 1000, 2500, 10000, 20000], ['20','100','250','1k','2.5k','10k','20k'])
        if j >= 2:
            ax.set_xlabel('Frequency (Hz)')
    save(fig, 'systems', lines)


def recordings(name):
    pair = filtered(audio(name), 'iir-cascade')
    f, db, delta = welch(pair)
    fig, axes = plt.subplots(2, 2, figsize=(8, 5.35), layout='constrained')
    a, b = axes[0]
    lines = []
    for k, color in enumerate([BLUE, RED]):
        label = ['Input', 'Cascade P4'][k]
        lines.append(a.semilogx(f[2:], db[k, 2:], lw=1, color=color, label=label)[0])
        ax = axes[1, k]
        freq, t, psd = signal.spectrogram(pair[k], FS, window='hann', nperseg=1024,
                                          noverlap=768, detrend=False)
        keep = freq <= 10000
        ax.grid(False)
        im = ax.imshow(10*np.log10(psd[keep]+1e-16), extent=(t[0], t[-1], 0, freq[keep][-1]/1000),
                       aspect='auto', origin='lower', cmap='magma', vmin=-115, vmax=-35)
        ax.set(title=f'({"cd"[k]})  {label} STFT', xlabel='Time (s)', ylabel='Frequency (kHz)')
        ax.set_xticks([2, 4, 6, 8])
    a.set(title=f'(a)  {name.title()} · Welch spectrum', ylabel='PSD (dB/Hz)', xlabel='Frequency (Hz)',
          xlim=(20, 20000))
    a.legend(loc='lower left', fontsize=8)
    b.set(title='(b)  Integrated band power', ylabel='Change (dB)', ylim=(-4, 7))
    for i, (value, label, color) in enumerate(zip([PRESETS['P4'], delta], ['Target','Measured'], [BLUE, RED])):
        bars = b.bar(np.arange(3)+.36*(i-.5), value, .36, color=color, label=label)
        b.bar_label(bars, fmt='%.1f', fontsize=8, padding=1)
    b.set_xticks([0, 1, 2], ['Low', 'Mid', 'High'])
    b.legend(loc='upper right', fontsize=8)
    fig.colorbar(im, ax=axes[1, :], location='bottom', shrink=.68, aspect=45, label='PSD (dB/Hz)')
    save(fig, name)


def timing():
    rows = [r for r in read('timing.csv') if int(r['Order']) in (512, 4, 6)]
    fig, axes = plt.subplots(1, 2, figsize=(7.8, 3.15), layout='constrained')
    for ax, key, title in zip(axes, ['MACeq','TimeMs'], ['(a)  MAC equivalents / sample', '(b)  Processing time (ms)']):
        for i, source in enumerate(['speech','music']):
            if i and key == 'MACeq':
                break
            values = [float(r[key]) for r in rows if r['Source']==source]
            y = np.arange(6) + (0 if key=='MACeq' else .38*(i-.5))
            bars = ax.barh(y, values, .56 if key=='MACeq' else .35, color='#506780' if key=='MACeq' else [BLUE, GREEN][i],
                           label=source.title())
            ax.bar_label(bars, fmt='%.1f', padding=2, fontsize=8)
        ax.set(xscale='log', xlim=(1, 10000))
        ax.set_yticks(range(6), ['FFT × 3','Combined','OLA','Direct','Parallel','Cascade'])
        ax.invert_yaxis()
        ax.set_title(title, loc='left')
    save(fig, 'timing', axes[1].containers)


if __name__ == '__main__':
    mat = io.loadmat(OUT / 'responses.mat', squeeze_me=True)
    windows(mat)
    systems(mat)
    timing()
    for source in ('speech', 'music'):
        recordings(source)
