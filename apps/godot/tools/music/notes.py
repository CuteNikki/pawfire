# Finds out which note each recording really is, as the libraries name octaves differently and old instruments are out of tune.
import subprocess, sys, os, re, json, glob
import numpy as np
from concurrent.futures import ThreadPoolExecutor
RATE=48000
PC={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def load(path):
    raw=subprocess.run(['ffmpeg','-v','error','-i',path,'-f','f32le','-ac','2','-ar',str(RATE),'-'],capture_output=True).stdout
    return np.frombuffer(raw,np.float32).reshape(-1,2)
def start(a):
    e=np.abs(a).max(1); return max(0,int(np.argmax(e>e.max()*0.02))-int(0.004*RATE))
def pitch(a,pc):
    s=start(a)+int(0.12*RATE); x=a[s:s+int(1.0*RATE)].mean(1)
    n=1<<18; f=np.abs(np.fft.rfft(x*np.hanning(len(x)),n)); hz=np.fft.rfftfreq(n,1/RATE)
    best=None
    for o in range(1,9):
        m=12*(o+1)+pc; c=440*2**((m-69)/12)
        def near(h): 
            w=(hz>h*2**(-60/1200))&(hz<h*2**(60/1200)); return (f[w].max(),hz[w][f[w].argmax()]) if w.any() else (0,h)
        p1,h1=near(c); score=np.log(p1+1e-9)+0.5*np.log(near(2*c)[0]+1e-9)-0.9*np.log(near(c/2)[0]+1e-9)*0.5
        if best is None or score>best[0]: best=(score,m,1200*np.log2(h1/c),p1/f.max())
    return best
def one(p):
    m=re.search(r'(?:^|_)([A-G]#?)(-?\d)(?=[_.])',os.path.basename(p))
    if not m: return None
    a=load(p); pc=(PC[m[1][0]]+('#' in m[1]))%12
    s,midi,cents,share=pitch(a,pc)
    return dict(path=p,named=12*(int(m[2])+1)+pc,midi=midi,cents=round(float(cents),1),share=round(float(share),2),long=round(len(a)/RATE,1),peak=round(float(np.abs(a).max()),3))
if __name__=='__main__':
    out={}
    for d in sorted(os.listdir('fetched')):
        if not os.path.isdir('fetched/'+d) or d=='guitar': continue
        with ThreadPoolExecutor(6) as e: r=[x for x in e.map(one,sorted(glob.glob(f'fetched/{d}/*.wav'))) if x]
        off=[x['midi']-x['named'] for x in r]; usual=max(set(off),key=off.count)
        print(d,len(r),'octave',usual,'others',[(os.path.basename(x['path']),x['midi']-x['named']) for x in r if x['midi']-x['named']!=usual][:8],'cents',min(x['cents'] for x in r),max(x['cents'] for x in r),'s',min(x['long'] for x in r),max(x['long'] for x in r))
        out[d]=[dict(x,midi=x['named']+usual) for x in r]
    json.dump(out,open('notes.json','w'))
