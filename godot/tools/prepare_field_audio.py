#!/usr/bin/env python3
"""Convert licensed, downloaded field WAVs (see assets/audio/field/SOURCES.md).
Usage: python tools/prepare_field_audio.py /path/to/source_wavs
Requires numpy and scipy. No network calls. Output is audio, not music.
"""
from pathlib import Path
import sys, math
import numpy as np
from scipy.io import wavfile
from scipy import signal

OUT=Path(__file__).resolve().parents[1]/'assets/audio/field'
SRC=Path(sys.argv[1]); RATE=44100; rng=np.random.default_rng(568)

def read(name, stereo=False, max_seconds=None):
    rate,x=wavfile.read(SRC/(name+'.wav')); x=x[:int(max_seconds*rate)] if max_seconds else x
    x=x.astype(np.float32)/np.iinfo(x.dtype).max
    if x.ndim==2 and not stereo: x=x.mean(axis=1)
    g=math.gcd(rate,RATE); x=signal.resample_poly(x,RATE//g,rate//g,axis=0)
    return signal.sosfilt(signal.butter(2,32,fs=RATE,btype='highpass',output='sos'),x,axis=0)

def write(name,x,peak=.77,fade=.045):
    x=np.array(x); n=min(round(fade*RATE),len(x)//2); f=np.linspace(0,1,n)
    if x.ndim==2: f=f[:,None]
    x[:n]*=f; x[-n:]*=f[::-1]
    x*=peak/max(1e-8,np.max(np.abs(x)))
    wavfile.write(OUT/(name+'.wav'),RATE,np.round(x*32767).astype(np.int16))

def grains(x,seconds=5,grain=.31):
    # Randomized overlapping snippets remove recognizable footstep cadence;
    # recordings preserve the actual friction, crunch and vegetation texture.
    n=int(grain*RATE); hop=n//3; out=np.zeros(int(seconds*RATE)+n)
    w=signal.windows.hann(n); scores=np.array([np.sqrt(np.mean(x[i:i+n]**2)) for i in range(0,len(x)-n,hop)])
    eligible=np.flatnonzero(scores>np.quantile(scores,.4))*hop
    for pos in range(0,len(out)-n,hop):
        start=int(rng.choice(eligible)); segment=x[start:start+n]
        out[pos:pos+n]+=segment*w
    return out[:int(seconds*RATE)]

def roll(name,raw,cutoff,low=.19,grain=.28):
    data=grains(read(raw),grain=grain); data=signal.sosfilt(signal.butter(2,cutoff,fs=RATE,btype='lowpass',output='sos'),data)
    data/=max(1e-8,np.max(np.abs(data))); n=len(data); t=np.arange(n)/RATE
    noise=signal.sosfilt(signal.butter(2,145,fs=RATE,output='sos'),rng.normal(size=n)); noise/=max(abs(noise))
    write(name,data+low*(noise+.14*np.sin(2*np.pi*54*t)),peak=.69,fade=.028)

def transient(name,raw,length,offset=.13):
    x=read(raw); hop=int(.02*RATE); energy=np.array([np.mean(x[i:i+hop]**2) for i in range(0,len(x)-hop,hop)])
    at=int(np.argmax(energy)*hop); start=max(0,at-int(offset*RATE)); end=min(len(x),start+int(length*RATE));
    write(name,x[start:end],peak=.83,fade=.009)

def ambience(name,raw,seconds=20,offset=2):
    x=read(raw,stereo=True,max_seconds=seconds+offset+3)
    x=x[int(offset*RATE):int((offset+seconds)*RATE)]
    write(name,x,peak=.66,fade=.20)

roll('roll_grass','grass',5700,grain=.24)
roll('roll_dirt','gravel_roll',4500,grain=.40)
roll('roll_basalt','stone',7600,low=.29,grain=.20)
roll('roll_powder','snow',3300,low=.13,grain=.30)
roll('roll_water','stream',9200,low=.07,grain=.52)
transient('impact_wood','wood',1.0,.07)
transient('impact_metal','metal',1.6,.15)
transient('impact_stone','stone',.9,.09)
transient('landing','landing',1.1,.10)
transient('splash_large','water_large',3.3,.14)
transient('splash_small','water_small',2.2,.10)
ambience('meadow','meadow',25,8)
ambience('alpine','alpine',25,10)
ambience('wind','wind',12,1)
ambience('gale','gale',12,0)
