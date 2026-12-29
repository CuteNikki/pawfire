# The tune of Pawfire and three short pieces made of it, for three sets of instruments.
from band import *
import subprocess, sys
SETS={
 'guitar':dict(lead='guitar',low='guitar',second='flute',pad='cello',shift=0,leadgain=1.15,lowgain=.62,padgain=.30),
 'piano':dict(lead='piano',low='piano',second='piano',pad='viola',shift=0,leadgain=1.1,lowgain=.5,padgain=.34),
 'harp':dict(lead='vibes',low='harp',second='chimes',pad='viola',shift=0,leadgain=1.0,lowgain=.6,padgain=.30)}
def m(name):
    k=re.match(r'([A-G])(#?)(\d)',name); return 12*(int(k[3])+1)+PC[k[1]]+bool(k[2])
def tune(text): # 'B4:1 D5:1.5 -:1'
    out=[]
    for w in text.split(): n,l=w.split(':'); out.append((None if n=='-' else m(n),float(l)))
    return out
# Chords as bass and three notes above it, picked one after another
CH=dict(G=('G2','D3 G3 B3'),G2=('G2','D3 A3 B3'),C=('C3','G3 B3 E4'),Em=('E2','B2 G3 D4'),D=('D3','A3 D4 F#4'),Dsus=('D3','A3 D4 G4'),GB=('B2','G3 B3 D4'),Am=('A2','E3 G3 C4'),D7=('D3','A3 C4 F#4'),C2=('C3','G3 D4 E4'))
A1='B4:1 D5:1.5 E5:.5 D5:1 E5:1.5 D5:.5 B4:2 G4:1 A4:.5 B4:1.5 D5:1 A4:3 -:1'
A2='B4:1 D5:1.5 E5:.5 G5:1 E5:1.5 D5:.5 C5:1 B4:1 A4:1 B4:.5 A4:.5 G4:1 F#4:1 G4:3 -:1'
B1='G5:1.5 F#5:.5 E5:1 B4:1 E5:2 D5:1 C5:1 B4:1 D5:2 B4:1 A4:3 -:1'
B2='G5:1.5 F#5:.5 E5:1 G5:1 E5:1 D5:.5 E5:1.5 G4:1 A4:1 C5:1 E5:1 D5:1 D5:2 A4:2'
AC1,AC2,BC1,BC2=['G','C','Em','D'],['G','C','D7','G2'],['Em','C','GB','Dsus'],['Em','C','Am','D7']
class Piece:
    def __init__(s,kit,bpm,seconds): s.k=SETS[kit]; s.b=60/bpm; s.song=Song(seconds); s.kit=kit
    def pick(s,at,chord,beats=4,gain=1.,pattern='01323132',up=0,every=.5):
        low,high=CH[chord]; notes=[m(low)]+[m(x) for x in high.split()]
        for i in range(int(beats/every)):
            c=pattern[i%len(pattern)]
            if c=='-': continue
            n=notes[int(c)]+(12 if up else 0); first=i%8==0
            s.song.strike(s.k['low'],(at+i*every)*s.b,n,s.k['lowgain']*gain*(1.12 if first else .8 if i%2 else .92),(3.6 if first else 1.6)*s.b,pan=-.25+.12*int(c),room=.32)
    def lead(s,at,text,gain=1.,inst=None,up=0,pan=.12,room=.45):
        inst=inst or s.k['lead']; g=s.k['leadgain']*(1.0 if inst!=s.k['second'] or inst==s.k['lead'] else .9)
        for n,l in tune(text):
            if n: s.song.strike(inst,at*s.b,n+up,g*gain*(1.06 if at%4==0 else .95),l*s.b*(1.15 if KIND[inst][2] else .97),pan=pan,room=room,rel=.5 if KIND[inst][2] else .22)
            at+=l
        return at
    def pad(s,at,chord,beats=4,gain=1.):
        low,high=CH[chord]; hs=[m(x) for x in high.split()]
        for n in ([m(low)+(0 if s.k['pad']=='cello' else 12)]+hs[:2]):
            while n<48 and s.k['pad']=='viola': n+=12
            s.song.strike(s.k['pad'],max(0,at*s.b-.15),n,s.k['padgain']*gain,beats*s.b+.25,pan=(n%5-2)*.22,room=.6)
def theme(kit):
    p=Piece(kit,72,60/72*(4*36)+7); at=0
    for c in ['G','C2','G','C2']: p.pick(at,c,gain=.9); at+=4
    def part(text,chords,pad=0,gain=1.,inst=None,up=0,lg=1.):
        nonlocal at
        p.lead(at,text,gain,inst,up)
        for c in chords:
            p.pick(at,c,gain=lg)
            if pad: p.pad(at,c,gain=pad)
            at+=4
    part(A1,AC1); part(A2,AC2,.5)
    part(B1,BC1,.9); part(B2,BC2,1.)
    second=p.k['second']; up=12 if kit=='piano' else 0
    part(A1,AC1,1.,.8 if kit!='guitar' else 1.,second,up,.9); part(A2,AC2,.8,.8 if kit!='guitar' else 1.,second,up,.9)
    for c in ['C2','G','C2','D7']: p.pick(at,c,gain=.85); p.pad(at,c,gain=.5); at+=4
    return p,at*p.b
def sunrise(kit):
    p=Piece(kit,66,44); at=0
    p.pad(0,'G',8,.8); p.pick(0,'G',4,.6,'0-1-2-3-'); p.pick(4,'G2',4,.75,'01231-2-')
    p.lead(6,'D4:1 G4:1'); at=8
    p.lead(at,'B4:1 D5:1.5 E5:.5 D5:1 E5:1.5 D5:.5 G5:2 B5:1.5 A5:.5 G5:1 D5:1 E5:3 -:1 D5:1 E5:1 G5:1 A5:1 B5:4',.95)
    for i,c in enumerate(['G','C','Em','C2','Am','G']): p.pick(at,c,gain=.8+.06*min(i,3)-(.25 if i==5 else 0)); p.pad(at,c,gain=.7+.08*i-(.4 if i==5 else 0)); at+=4
    p.song.strike(p.k['low'],at*p.b,m('G2'),.5,5); p.song.strike(p.k['low'],at*p.b+.12,m('D3'),.4,5); p.song.strike(p.k['low'],at*p.b+.24,m('B3'),.4,5)
    return p,None
def nightfall(kit):
    p=Piece(kit,56,50); at=0
    p.pick(0,'Em',4,.7,'0-1-2-3-'); p.pad(0,'Em',4,.6); at=4
    p.lead(at,'G5:1 E5:1.5 D5:.5 B4:1 D5:1.5 B4:.5 G4:2 A4:1 B4:.5 A4:.5 G4:1 E4:1 D4:3 -:1 E4:1 G4:1.5 A4:.5 G4:1 B4:4',.85)
    for i,c in enumerate(['C','GB','Am','Dsus','C2','G2']): p.pick(at,c,4,.75 if i<5 else .5,'0-1-2-3-' if i in(0,4,5) else '0-123-2-'); p.pad(at,c,4,.85-(.3 if i==5 else 0)); at+=4
    for j,n in enumerate(['G2','D3','B3']): p.song.strike(p.k['low'],at*p.b+j*.16,m(n),.4,6)
    return p,None
def snow(kit):
    p=Piece(kit,60,48); at=0; hi={'guitar':'guitar','piano':'piano','harp':'chimes'}[kit]
    r=np.random.default_rng(4); fall=['B5','G5','E5','D5','B4','D5','G5','A5']
    for i,c in enumerate(['C','G','C','Em','C2','G','Am','G2']):
        p.pad(at,c,4,.75 if i<7 else .4); p.pick(at,c,4,.45,'0---2-3-')
        # Flakes: high notes that come down, some left out
        for j in range(8):
            if r.random()<.28 or i==7 and j>2: continue
            n=m(fall[(j+i*3)%8]); 
            if c=='Am' and n%12==11: n+=1
            p.song.strike(hi,(at+j*.5+(.08 if j%2 else 0))*p.b,n,p.k['leadgain']*.42*(.8+.4*r.random()),1.2,pan=-.6+1.2*r.random(),room=.8)
        at+=4
    p.lead(8,'B4:1 D5:1.5 E5:.5 D5:1 B4:3 -:1 E5:1.5 D5:.5 B4:1 G4:1 A4:3 -:1 C5:1 E5:1.5 D5:.5 C5:1 B4:3',.85)
    for j,n in enumerate(['G2','D3','A3','B3']): p.song.strike(p.k['low'],at*p.b+j*.14,m(n),.38,5)
    return p,None
def write(name,a,loops,lufs=-20.):
    from scipy.io import wavfile
    # A bit more of itself at both ends, so that where it starts over is nowhere near an end: PADDING of tools/bakery/music.gd
    if loops: n=int(.1*RATE); a=np.concatenate([a[-n:],a,a[:n]])
    os.makedirs('out',exist_ok=True); p=f'out/{name}.wav'; wavfile.write(p,RATE,(a/np.abs(a).max()*.7).astype(np.float32))
    says=subprocess.run(['ffmpeg','-nostats','-i',p,'-af','ebur128=peak=true','-f','null','-'],capture_output=True,text=True).stderr.split('Summary')[-1]
    loud,peak=[float(re.search(x+r'\s+(-?[\d.]+)',says)[1]) for x in ('I:','Peak:')]; gain=min(lufs-loud,-1.5-peak)
    subprocess.run(['ffmpeg','-y','-v','error','-i',p,'-af',f'volume={gain}dB','-c:a','libvorbis','-q:a','3',f'out/{name}.ogg'],check=True); os.remove(p)
    print(name,round(len(a)/RATE,2),'s',os.path.getsize(f'out/{name}.ogg')//1000,'kB')
def trim(a):
    e=np.abs(a).max(1); last=np.where(e>e.max()*.002)[0][-1]; a=a[:last]; n=int(1.5*RATE); a[-n:]*=np.linspace(1,0,n)[:,None]; return a
# Who plays what: picked by ear out of all twelve
PICKS=dict(home=(theme,'harp'),sunrise=(sunrise,'harp'),nightfall=(nightfall,'guitar'),snow=(snow,'piano'))
def make(name):
    f,kit=PICKS[name]; p,loop=f(kit); a=p.song.mix()
    if loop:
        # What still rings at the end goes on over the beginning
        n=int(loop*RATE); over=a[n:].copy(); a=a[:n]; a[:len(over)]+=over
    write(name,a if loop else trim(a),bool(loop))
if __name__=='__main__': make(sys.argv[1])
