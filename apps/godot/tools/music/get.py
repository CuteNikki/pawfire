# Gets the recorded notes: about 500 MB into build/music/fetched. All of them are CC0, see README.md.
import json,os,subprocess,urllib.request,urllib.parse
from concurrent.futures import ThreadPoolExecutor
want=[('VCSL','Upright Piano, Knight/Sustains/Player_vl1','piano'),('VCSL','Folk Harp/EWHarp_Normal','harp'),('VCSL','Vibraphone/Soft Mallets','vibes'),('VCSL','Hand Chimes/','chimes'),('VCSL','Ocarina, Typical/Sustains/SusVib','ocarina'),
('VSCO-2-CE','Cello Section/susvib/','cello'),('VSCO-2-CE','Viola Section/susvib/','viola'),('VSCO-2-CE','Woodwinds/Flute/susvib','flute')]
jobs=[]
os.makedirs('fetched/guitar',exist_ok=True)
for repo in ('VCSL','VSCO-2-CE'): urllib.request.urlretrieve(f'https://api.github.com/repos/sgossner/{repo}/git/trees/master?recursive=1',f'fetched/{repo}.json')
GUITAR='SpanishClassicalGuitar-SFZ-20190618.7z'
urllib.request.urlretrieve(f'https://freepats.zenvoid.org/Guitar/SpanishClassicalGuitar/{GUITAR}',f'fetched/{GUITAR}')
subprocess.run(['bsdtar','xf',f'../{GUITAR}'],cwd='fetched/guitar',check=True)
for repo,key,to in want:
    d=json.load(open(f'fetched/{repo}.json')); os.makedirs(f'fetched/{to}',exist_ok=True)
    for t in d['tree']:
        p=t['path']
        if t['type']!='blob' or key not in p or not p.endswith('.wav'): continue
        if to in('cello','viola') and '_v1_1' not in p: continue
        jobs.append((f'https://raw.githubusercontent.com/sgossner/{repo}/master/'+urllib.parse.quote(p),f'fetched/{to}/'+p.split('/')[-1],t['size']))
def get(j):
    u,o,z=j
    if os.path.exists(o) and os.path.getsize(o)==z: return 0
    b=urllib.request.urlopen(u,timeout=60).read(); open(o,'wb').write(b); return 0 if len(b)==z else 1
with ThreadPoolExecutor(4) as e: r=list(e.map(get,jobs))
print(len(jobs),'files',sum(j[2] for j in jobs)//1000000,'MB, odd:',sum(r))
