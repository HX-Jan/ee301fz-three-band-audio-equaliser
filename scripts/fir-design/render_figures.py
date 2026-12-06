"""Render measured MATLAB results; no synthetic data are used in these figures.
Run: python scripts/render_figures.py
Dependencies: numpy scipy pandas matplotlib seaborn
"""
from pathlib import Path
import os
ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault('MPLCONFIGDIR', str(ROOT / '.mplconfig'))
import numpy as np
import pandas as pd
from scipy.io import loadmat
from scipy import signal
import matplotlib.pyplot as plt
from matplotlib.ticker import ScalarFormatter
from plot_style import (FIG_FULL, FIG_TALL, FS_ANNOT, FS_LABEL, COLOR_MAIN,
    COLOR_BASELINE, NEUTRAL_LIGHT, COLOR_INK, identity_color, style_axes,
    save_fig, add_panel_label, FILL_ALPHA)

DATA=ROOT/'docs'/'results'/'fir-design'/'matlab'
OUT=ROOT/'docs'/'results'/'fir-design'/'figures'
OUT.mkdir(parents=True,exist_ok=True)
m=loadmat(DATA/'figure_data.mat')
f=m['frequencyHz'].ravel()
H=m['branchResponse']
gd=m['groupDelaySamples']
eq=m['eqDb']
summary=pd.read_csv(DATA/'candidate_summary.csv')
trans=pd.read_csv(DATA/'transition_metrics.csv')
coeff=pd.read_csv(DATA/'coefficients_hamming_512.csv')
branch_names=['Low','Mid','High']
branch_colors=[identity_color(j) for j in range(3)]
candidate_colors=[identity_color(1),identity_color(0),identity_color(2),identity_color(3)]
styles=['--','-','-.',':']

def db(x):
    return 20*np.log10(np.maximum(np.abs(x),1e-6))

def finish(fig,name):
    save_fig(fig,str(OUT/(name+'.png')),close=False)
    fig.savefig(OUT/(name+'.pdf'),bbox_inches='tight')
    fig.savefig(OUT/(name+'.svg'),bbox_inches='tight')
    plt.close(fig)

def freq_axis(ax,log=True):
    style_axes(ax,grid='y')
    if log:
        ax.set_xscale('log')
        ax.set_xticks([20,100,250,1000,2500,10000,20000])
        ax.set_xticklabels(['20','100','250','1k','2.5k','10k','20k'])
    ax.set_xlim(20,20000)
    ax.set_xlabel('Frequency (Hz)')

def crossovers(ax):
    for fc in (250,2500):
        ax.axvline(fc,color=COLOR_BASELINE,lw=.7,ls=':',zorder=1)

def shade_transition(ax):
    rows=trans[trans.Candidate=='Hamming 512']
    for _,r in rows.iterrows():
        ax.axvspan(r.Amplitude90Hz,r.Amplitude10Hz,color=COLOR_BASELINE,
                   alpha=FILL_ALPHA,lw=0,zorder=0)

def make_bank():
    fig,ax=plt.subplots(figsize=FIG_FULL,layout='constrained')
    for j in range(3):
        ax.plot(f,db(H[:,j,1]),color=branch_colors[j],lw=1.25,ls=styles[j],label=branch_names[j])
    ax.axhline(0,color=COLOR_BASELINE,lw=.7,ls=':')
    freq_axis(ax);crossovers(ax)
    ax.set_ylim(-80,3);ax.set_yticks([-80,-60,-40,-20,0]);ax.set_ylabel('Magnitude (dB)')
    ax.legend(loc='lower left',ncol=3)
    ax.set_title('Three complementary bands | Hamming, order 512')
    finish(fig,'01_branch_magnitude')

def make_impulse():
    fig,axes=plt.subplots(3,1,figsize=FIG_TALL,sharex=True,layout='constrained')
    n=coeff.Sample.to_numpy()
    for j,ax in enumerate(axes):
        y=coeff[branch_names[j]].to_numpy()
        ax.plot(n,y,color=branch_colors[j],lw=1.05)
        ax.axvline(256,color=COLOR_BASELINE,lw=.7,ls=':')
        ax.axhline(0,color=COLOR_BASELINE,lw=.5)
        ax.text(.02,.86,branch_names[j],color=branch_colors[j],transform=ax.transAxes,fontsize=FS_LABEL)
        ax.set_ylabel('Coefficient');style_axes(ax,grid='y');add_panel_label(ax,chr(97+j))
    axes[0].set_title('Symmetric coefficients | common centre at sample 256')
    axes[-1].set_xlabel('Sample index');axes[-1].set_xlim(0,512)
    finish(fig,'02_impulse_responses')

def make_order():
    fig,axes=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
    for j,ax in enumerate(axes):
        for c in range(3):
            # First lowpass or second lowpass = low + mid.
            z=H[:,0,c] if j==0 else H[:,0,c]+H[:,1,c]
            ax.plot(f,np.abs(z),color=candidate_colors[c],ls=styles[c],lw=1.25,
                    label=f"{int(summary.Order.iloc[c])} ({summary.DelayMs.iloc[c]:.2f} ms)")
        ax.axvline([250,2500][j],color=COLOR_BASELINE,lw=.7,ls=':')
        ax.set_xlim([(20,650),(2100,2900)][j]);ax.set_ylim(0,1.12)
        ax.set_ylabel('Amplitude');ax.set_xlabel('Frequency (Hz)');style_axes(ax,grid='y')
        add_panel_label(ax,chr(97+j))
        ax.set_title(['250 Hz lowpass prototype','2.5 kHz lowpass prototype'][j])
    axes[0].legend(loc='upper right',title='Order (delay)',fontsize=FS_ANNOT,title_fontsize=FS_ANNOT)
    finish(fig,'03_order_transition')

def make_window():
    fig,axes=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
    for c in (1,3):
        name=summary.Candidate.iloc[c]
        axes[0].plot(f,np.abs(H[:,0,c]),color=candidate_colors[c],ls=styles[c],lw=1.25,label=name)
        axes[1].plot(f,db(H[:,0,c]),color=candidate_colors[c],ls=styles[c],lw=1.05,label=name)
    axes[0].set_xlim(20,650);axes[0].set_ylim(0,1.08)
    axes[0].set_ylabel('Amplitude');axes[0].set_title('Window comparison | order fixed at 512')
    axes[0].axvline(250,color=COLOR_BASELINE,lw=.7,ls=':');axes[0].legend(loc='upper right')
    axes[1].set_xlim(500,8000);axes[1].set_xscale('log');axes[1].set_ylim(-110,-30)
    axes[1].set_xticks([500,1000,2000,4000,8000]);axes[1].xaxis.set_major_formatter(ScalarFormatter())
    axes[1].set_ylabel('Magnitude (dB)');axes[1].set_title('Low branch beyond the crossover')
    for j,ax in enumerate(axes):
        ax.set_xlabel('Frequency (Hz)');style_axes(ax,grid='y');add_panel_label(ax,chr(97+j))
    finish(fig,'04_window_comparison')

def make_phase():
    fig,axes=plt.subplots(2,3,figsize=FIG_TALL,layout='constrained')
    cores=[(60,150),(600,1600),(5000,10000)]
    w=2*np.pi*f/48000
    for j in range(3):
        mask=(f>=cores[j][0])&(f<=cores[j][1])
        # Choose the passband phase branch relative to the known causal delay.
        phi=-w*256+np.angle(H[:,j,1]*np.exp(1j*w*256))
        axes[0,j].plot(f[mask],phi[mask]/np.pi,color=branch_colors[j],lw=1.5)
        axes[0,j].set_title(branch_names[j],color=branch_colors[j])
        axes[0,j].set_ylabel('Phase / pi (rad)')
        axes[1,j].plot(f[mask],gd[mask,j,1]/48000*1000,color=branch_colors[j],lw=1.5)
        axes[1,j].set_ylim(0,6)
        axes[1,j].set_ylabel('Delay (ms)')
        axes[1,j].text(.5,.74,'5.333 ms',ha='center',transform=axes[1,j].transAxes,fontsize=FS_ANNOT)
        for row in range(2):
            ax=axes[row,j];ax.set_xlim(*cores[j]);ax.set_xlabel('Frequency (Hz)')
            style_axes(ax,grid='y');add_panel_label(ax,chr(97+row*3+j),x=-.20)
    finish(fig,'05_phase_group_delay')

def make_presets():
    fig,axes=plt.subplots(2,2,figsize=FIG_TALL,sharex=True,sharey=True,layout='constrained')
    target=np.array([[6,0,0],[0,-6,0],[0,0,6],[6,-3,3]])
    for p,ax in enumerate(axes.ravel(),1):
        ideal=np.where(f<250,target[p-1,0],np.where(f<2500,target[p-1,1],target[p-1,2]))
        shade_transition(ax)
        ax.plot(f,ideal,color=COLOR_BASELINE,ls='--',lw=.9,label='Nominal target')
        ax.plot(f,eq[:,p,1],color=COLOR_MAIN,lw=1.3,label='Measured FIR')
        freq_axis(ax);ax.set_xticks([100,1000,10000]);ax.set_xticklabels(['100','1k','10k'])
        ax.set_ylim(-7,7);ax.set_yticks([-6,-3,0,3,6]);ax.set_ylabel('Gain (dB)')
        ax.set_title(f'P{p}  {target[p-1].tolist()} dB');add_panel_label(ax,chr(96+p))
    axes[0,0].legend(loc='lower left',fontsize=FS_ANNOT)
    finish(fig,'06_equaliser_presets')

def make_tradeoffs():
    fig,axes=plt.subplots(2,1,figsize=FIG_TALL,layout='constrained')
    x=np.arange(4)
    for i in x:
        axes[0].plot(i,summary.MaxPointErrorDb.iloc[i],'o',color=candidate_colors[i],ms=5)
        axes[0].annotate(f'{summary.MaxPointErrorDb.iloc[i]:.3f}',(i,summary.MaxPointErrorDb.iloc[i]),
                         xytext=(0,7),textcoords='offset points',ha='center',fontsize=FS_ANNOT)
    axes[0].axhline(1.5,color=COLOR_BASELINE,ls='--',lw=.9)
    axes[0].text(3.1,1.5,'1.5 dB limit',ha='right',va='bottom',fontsize=FS_ANNOT,color=COLOR_BASELINE)
    axes[0].set_xticks(x,['Hamming\n256','Hamming\n512','Hamming\n1024','Hann\n512'])
    axes[0].set_ylim(0,1.7);axes[0].set_xlim(-.4,3.4);axes[0].set_ylabel('Max. point error (dB)')
    axes[0].set_title('All candidates pass the representative-point requirement')
    # Same candidate colours across all comparison figures.
    for i in x:
        xx=summary.DelayMs.iloc[i]; yy=summary.LowTransitionWidthHz.iloc[i]
        axes[1].plot(xx,yy,'o',color=candidate_colors[i],ms=5)
        offsets=[(7,0),(-7,-15),(0,8),(7,7)]
        axes[1].annotate(summary.Candidate.iloc[i],(xx,yy),xytext=offsets[i],
            textcoords='offset points',ha='right' if i==1 else 'center' if i==2 else 'left',fontsize=FS_ANNOT)
    axes[1].set_xlim(0,12);axes[1].set_ylim(0,360)
    axes[1].set_xlabel('Group delay (ms)');axes[1].set_ylabel('90%-to-10% width (Hz)')
    axes[1].set_title('Sharper transitions require more delay')
    for j,ax in enumerate(axes):style_axes(ax,grid='y');add_panel_label(ax,chr(97+j))
    finish(fig,'07_candidate_tradeoffs')

def independently_verify():
    # Different implementation/library cross-check; MATLAB remains the source.
    records=[]
    for i,r in summary.iterrows():
        n=int(r.Order);window='hann' if r.Window=='hann' else 'hamming'
        a=signal.firwin(n+1,250,fs=48000,window=window)
        b=signal.firwin(n+1,2500,fs=48000,window=window)
        delta=np.zeros(n+1);delta[n//2]=1
        reference=np.column_stack([a,b-a,delta-b])
        measured=pd.read_csv(DATA/f'coefficients_{r.Window}_{n}.csv')[branch_names].to_numpy()
        err=float(np.abs(reference-measured).max())
        assert err<1e-12,(r.Candidate,err)
        records.append({'candidate':r.Candidate,'max_coefficient_error':err,'tolerance':1e-12,'pass':True})
    import json
    (DATA/'independent_check.json').write_text(json.dumps(records,indent=2),encoding='utf-8')

if __name__=='__main__':
    independently_verify()
    for fn in (make_bank,make_impulse,make_order,make_window,make_phase,make_presets,make_tradeoffs):
        fn();print(fn.__name__+' done')
