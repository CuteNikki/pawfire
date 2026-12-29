# Plays notes with recorded instruments: strike(track, when, note, how hard, how long), then mix().
from notes import load, start, RATE
import numpy as np, json, glob, os, re
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.ndimage import map_coordinates
N=json.load(open('notes.json')); PC={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
N['guitar']=[]
for p in glob.glob('fetched/guitar/**/*.wav',recursive=True):
    m=re.match(r'([A-G])(#?)(\d)',os.path.basename(p)); N['guitar'].append(dict(path=p,midi=12*(int(m[3])+1)+PC[m[1]]+bool(m[2]),cents=6.0))
N['harp']=[x for x in N['harp'] if '_v2_' in x['path']]; N['vibes']=[x for x in N['vibes'] if '_v1_' in x['path']]
for d in N: 
    for x in N[d]:
        if abs(x['cents'])>30: x['cents']=0.0
# How loud each plays, how soft its tone is (Hz), and whether it's struck or goes on for as long as it's played
KIND=dict(guitar=(1.0,5200,1),piano=(1.0,3000,1),harp=(1.0,5000,1),vibes=(.8,4200,1),chimes=(.6,4500,1),flute=(.5,4200,0),ocarina=(.45,3800,0),cello=(.55,1900,0),viola=(.5,2300,0))
cache={}
def note(inst,midi):
    k=(inst,midi)
    if k in cache: return cache[k]
    x=min(N[inst],key=lambda x:(abs(x['midi']-midi),x['path'])); a=load(x['path']); a=a[start(a):]
    r=2**((midi-x['midi']-x['cents']/100)/12); n=int(len(a)/r)-4
    if abs(r-1)>1e-4: a=np.stack([map_coordinates(a[:,c],[np.arange(n)*r],order=3,mode='nearest') for c in (0,1)],1)
    a=a-a.mean(0); struck=KIND[inst][2]
    # As loud as every other note of it: by the loudest third of a second
    w=int(min(.35*RATE,len(a)-1)); c=np.cumsum((a**2).mean(1)); e=np.sqrt(((c[w:]-c[:-w])/w).max()); a=a/e*.1
    sos=butter(1,KIND[inst][1],fs=RATE,output='sos'); a=sosfilt(sos,a,axis=0); a=sosfilt(butter(1,45,'high',fs=RATE,output='sos'),a,axis=0)
    a=a*KIND[inst][0]; cache[k]=a; return a
class Song:
    def __init__(s,seconds): s.dry=np.zeros((int(seconds*RATE),2)); s.wet=np.zeros_like(s.dry); s.r=np.random.default_rng(11); s.log=[]
    def strike(s,inst,at,midi,hard,long,pan=0.,room=.3,rel=None):
        a=note(inst,midi); struck=KIND[inst][2]; at=max(0,at+(s.r.normal(0,.006) if struck else 0)); s.log.append((at,midi,long,inst))
        rel=rel or (.35 if struck else 1.1); hold=long+rel; n=min(len(a),int(hold*RATE)); a=a[:n].copy(); t=np.arange(n)/RATE
        env=np.clip((hold-t)/rel,0,1)**1.5*np.clip((n/RATE-t)/.05,0,1)
        if not struck: env*=np.clip(t/.55,0,1)**1.2 if inst in('cello','viola') else np.clip(t/.07,0,1)
        g=hard*(1+s.r.normal(0,.05)); a*=env[:,None]*g; a*=np.array([np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4)])*1.414
        i=int(at*RATE); n=min(n,len(s.dry)-i)
        if n>0: s.dry[i:i+n]+=a[:n]; s.wet[i:i+n]+=a[:n]*room
    def mix(s,long=2.6):
        r=np.random.default_rng(3); t=np.arange(int(long*RATE))/RATE; ir=r.normal(size=(len(t),2))*np.exp(-6.9*t/long)[:,None]*np.clip(t/.02,0,1)[:,None]
        ir=sosfilt(butter(1,2600,fs=RATE,output='sos'),ir,axis=0); ir=sosfilt(butter(1,180,'high',fs=RATE,output='sos'),ir,axis=0); ir/=np.sqrt((ir**2).sum(0)); 
        wet=np.stack([fftconvolve(s.wet[:,c],ir[:,c])[:len(s.dry)] for c in (0,1)],1); wet=np.roll(wet,int(.022*RATE),0); wet[:int(.022*RATE)]=0
        return s.dry+wet
