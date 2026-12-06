"""Real member-1 WAVs, MATLAB-produced outputs; use the shared figure style."""
from pathlib import Path
import os,base64,json,html
ROOT=Path(__file__).resolve().parents[2]
os.environ.setdefault('MPLCONFIGDIR',str(ROOT/'.mplconfig'))
import numpy as np
import pandas as pd
from scipy.io import loadmat
import matplotlib.pyplot as plt
from plot_style import FIG_TALL,COLOR_MAIN,COLOR_BASELINE,FS_ANNOT,style_axes,save_fig,add_panel_label

OUT=ROOT/'docs/results/fir-design/figures'
DATA=ROOT/'docs/results/fir-design/audio'
a=loadmat(DATA/'audio_plot_data.mat',simplify_cells=True)['plotData']
metrics=pd.read_csv(DATA/'real_audio_metrics.csv')
selected=[('speech','P2',2),('music','P1',1)]

def save(fig,name):
    save_fig(fig,str(OUT/(name+'.png')),close=False)
    for ext in ('pdf','svg'):fig.savefig(OUT/(name+'.'+ext),bbox_inches='tight')
    plt.close(fig)

fig,axs=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
for i,(kind,preset,p) in enumerate(selected):
    d=a[i];t=d['frameSeconds'];width=4800
    # Select the highest input-energy 100 ms window inside the agreed 2-3 s
    # frame. Selection is independent of the processed output, not hand-picked.
    starts=np.arange(0,len(t)-width+1,480)
    start=max(starts,key=lambda k:np.sum(d['frameInput'][k:k+width]**2))
    mask=np.arange(start,start+width)
    ax=axs[i];ax.plot(t[mask],d['frameInput'][mask],color=COLOR_BASELINE,lw=.9,label='Original')
    ax.plot(t[mask],d['frameOutputs'][mask,p],color=COLOR_MAIN,lw=.95,label=f'FIR {preset}')
    lim=1.15*max(np.max(np.abs(d['frameInput'][mask])),np.max(np.abs(d['frameOutputs'][mask,p])))
    ax.set_xlim(t[mask[0]],t[mask[-1]]);ax.set_ylim(-lim,lim);ax.set_xlabel('Original timeline (s)');ax.set_ylabel('Amplitude')
    ax.set_title(f'{kind.capitalize()} | {preset} | delay compensated')
    style_axes(ax,grid='y');add_panel_label(ax,chr(97+i));ax.legend(loc='upper right',ncol=2,fontsize=FS_ANNOT)
save(fig,'08_real_audio_waveforms')

fig,axs=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
for i,(kind,preset,p) in enumerate(selected):
    d=a[i];f=d['frequencyHz'];ax=axs[i]
    mask=(f>=20)&(f<=20000)
    ax.plot(f[mask],20*np.log10(np.maximum(d['inputSpectrum'][mask],1e-8)),color=COLOR_BASELINE,lw=.65,label='Original')
    ax.plot(f[mask],20*np.log10(np.maximum(d['outputSpectra'][mask,p],1e-8)),color=COLOR_MAIN,lw=.65,label=f'FIR {preset}')
    ax.set_xscale('log');ax.set_xlim(20,20000);ax.set_ylim(-110,-20)
    ax.set_xticks([20,100,250,1000,2500,10000,20000]);ax.set_xticklabels(['20','100','250','1k','2.5k','10k','20k'])
    for fc in [250,2500]:ax.axvline(fc,color=COLOR_BASELINE,ls=':',lw=.7)
    ax.set_ylabel('Amplitude (dBFS)');ax.set_xlabel('Frequency (Hz)')
    ax.set_title(f'{kind.capitalize()} | {preset} | same 2-3 s frame')
    style_axes(ax,grid='y');add_panel_label(ax,chr(97+i));ax.legend(loc='upper right',fontsize=FS_ANNOT)
save(fig,'09_real_audio_spectra')

fig,axs=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
for i,(kind,preset,p) in enumerate(selected):
    r=metrics[(metrics.Audio==kind)&(metrics.Candidate=='Hamming 512')&(metrics.Preset==preset)].iloc[0]
    measured=r[['LowCorePowerGainDb','MidCorePowerGainDb','HighCorePowerGainDb']].to_numpy(dtype=float)
    target=[0,-6,0] if kind=='speech' else [6,0,0]
    x=np.arange(3);ax=axs[i]
    ax.plot(x,target,'s',color=COLOR_BASELINE,ms=5,mfc='none',label='Nominal target')
    ax.plot(x,measured,'o',color=COLOR_MAIN,ms=4,label='Measured band-power ratio')
    for j,y in enumerate(measured):ax.annotate(f'{y:+.3f} dB',(j,y),xytext=(0,11),textcoords='offset points',ha='center',fontsize=FS_ANNOT)
    ax.set_xticks(x,['Low\n60-150 Hz','Mid\n600-1600 Hz','High\n5-10 kHz'])
    ax.set_ylim(-8,8);ax.set_xlim(-.5,2.5);ax.set_ylabel('Core-band power gain (dB)')
    ax.set_title(f'{kind.capitalize()} | {preset} | 2-3 s frame')
    style_axes(ax,grid='y');add_panel_label(ax,chr(97+i))
axs[0].legend(loc='lower left',fontsize=FS_ANNOT)
save(fig,'10_real_audio_band_gains')

