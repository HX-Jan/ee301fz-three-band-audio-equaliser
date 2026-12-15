"""Rebuild all 96 cases from specifications. Run after run_extended_evaluation."""
import csv
import json
from pathlib import Path

import numpy as np
import scipy
from scipy import io, signal

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs/results/evaluation/extended'
FS = 48000
F = np.arange(20, 20001, 5)
PRESETS = dict(P0=[0, 0, 0], P1=[6, 0, 0], P2=[0, -6, 0], P3=[0, 0, 6],
               P4=[6, -3, 3], All6=[6, 6, 6])
WINDOWS = ('rectangular', 'hann', 'hamming', 'blackman')


def read(name):
    with (OUT / name).open(encoding='utf-8-sig') as file:
        return list(csv.DictReader(file))


def audio(name):
    fs, x = io.wavfile.read(ROOT / f'assets/audio/{name}.wav')
    assert fs == FS and x.dtype == np.int16 and x.shape == (480000,)
    return x.astype(float) / 32768


def fir(n, window):
    low, upper = [signal.firwin(n+1, fc, fs=FS, window='boxcar' if window == 'rectangular'
                               else window) for fc in (250, 2500)]
    return np.array([low, upper-low, signal.unit_impulse(n+1, n//2)-upper])


def parallel(n, form="sos"):
    return [signal.butter(n, fc, kind, fs=FS, output=form) for fc, kind in
            [(250, 'lowpass'), ([250, 2500], 'bandpass'), (2500, 'highpass')]]


def cascade(gains, q=.35):
    # Independent sine/cosine cookbook form with signed gains.
    sections = []
    for i, (fc, db) in enumerate(zip([250, np.sqrt(250*2500), 2500], gains)):
        w = 2*np.pi*fc/FS
        c, s, a = np.cos(w), np.sin(w), 10**(db/40)
        if i == 1:
            alpha = s/(2*q)
            b = [1+alpha*a, -2*c, 1-alpha*a]
            d = [1+alpha/a, -2*c, 1-alpha/a]
        else:
            sign = 1 if i == 0 else -1
            u, v, t = a+1, sign*(a-1), np.sqrt(2*a)*s
            b = a*np.array([u-v*c+t, 2*(v-u*c), u-v*c-t])
            d = [u+v*c+t, -2*(v+u*c), u+v*c-t]
        sections.append(np.r_[b, d]/d[0])
    return np.array(sections)


def welch(pair):
    f, p = signal.welch(pair, FS, window='hann', nperseg=4096, detrend=False)
    powers = np.array([p[:, mask].sum(axis=1) for mask in
                       [f < 250, (f >= 250) & (f < 2500), f >= 2500]])
    return f, 10*np.log10(np.maximum(p, 1e-16)), 10*np.log10(powers[:, 1]/powers[:, 0])


def filtered(x, mode):
    g = PRESETS['P4']
    if mode == 'fir':
        h = np.power(10., np.array(g)/20) @ fir(512, 'hamming')
        return np.stack([x[:-256], signal.oaconvolve(x, h)[256:len(x)]])
    if mode == 'iir':
        y = x + sum((10**(db/20)-1)*signal.sosfilt(sos, x)
                    for db, sos in zip(g, parallel(4)))
    else:
        y = signal.sosfilt(cascade(g), x)
    return np.stack([x, y])


def main():
    (OUT / 'agreement.json').unlink(missing_ok=True)
    data = io.loadmat(OUT / 'responses.mat', squeeze_me=True)
    errors = {}

    def compare(name, actual, expected):
        assert actual.shape == expected.shape
        maximum = float(np.max(np.abs(actual-expected)))
        assert np.isfinite(maximum)
        errors[name] = max(errors.get(name, 0), maximum)

    np.testing.assert_array_equal(F, data['f'])
    np.testing.assert_array_equal(list(PRESETS.values()), data['G'])
    cases = [('fir', n, w) for n in (256, 512, 1024) for w in WINDOWS]
    cases += [('iir', n, 'butter') for n in (2, 3, 4)] + [('iir-cascade', 6, 'shelf-peak')]
    rows = read('systems.csv')
    assert len(rows) == data['H'].shape[1] == 96
    for i, (mode, n, window) in enumerate(cases):
        if mode == 'fir':
            taps = fir(n, window)
            compare('taps', taps.T, data['taps'][i])
            h = 10**(np.array(PRESETS['P4'])/20) @ taps
            compare('OLA', signal.oaconvolve(audio('speech')[:8977], h), data['ola'][i])
        for j, (name, g) in enumerate(PRESETS.items()):
            col = 6*i+j
            row = rows[col]
            assert (mode, n, window, name) == (row['Mode'], int(row['Order']), row['Design'], row['Preset'])
            linear = 10**(np.array(g)/20)
            if mode == 'fir':
                H = signal.freqz(linear @ taps, worN=F, fs=FS)[1]
            elif mode == 'iir':
                H = 1 + sum((a-1)*signal.freqz_zpk(*zpk, worN=F, fs=FS)[1]
                            for a, zpk in zip(linear, parallel(n, 'zpk')))
            else:
                H = signal.sosfreqz(cascade(g), F, fs=FS)[1]
            delay = -np.gradient(np.unwrap(np.angle(H)), 2*np.pi*5/FS)*1000/FS
            compare('complex', H, data['H'][:, col])
            compare('delay_ms', delay, data['delayMs'][:, col])
    power = read('power.csv')
    assert len(power) == 6
    for row in power:
        pair = filtered(audio(row['Audio']), row['Mode'])
        compare('band_dB', welch(pair)[2], np.array([float(row[k+'Db']) for k in ['Low', 'Mid', 'High']]))
    print(errors)
    if max(errors.values()) > 1e-10:
        raise ValueError('MATLAB and SciPy disagree')
    result = {'scipy': scipy.__version__, 'cases': len(rows), 'points': len(F),
              'max_absolute_errors': errors, 'tolerance': 1e-10}
    (OUT / 'agreement.json').write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')


if __name__ == '__main__':
    main()
