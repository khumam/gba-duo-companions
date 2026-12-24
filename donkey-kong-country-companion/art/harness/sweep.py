import json, subprocess, shutil, os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
S='/private/tmp/claude-501/s/383622956762/scratchpad/dkc'; R='/Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions'
import sys; sys.path.insert(0, R+'/donkey-kong-country-companion/art')
from pages_def import RECTS, page_is
REFS=Image.open(R+"/donkey-kong-country-companion/art/harness/pagenums.png").convert("RGB")
intro=open(S+'/intro.steps').read()
def run(job):
    mode,b=job
    bs=[(1 if i==b else 0) if mode=='one' else (0 if i==b else 1) for i in range(128)]
    w=' '.join('wr:%08X=%02X'%(0x03001174+i//8,sum(bs[i+j]<<j for j in range(8))) for i in range(0,128,8))
    d=f'{S}/sw/{mode}{b}'
    os.makedirs(d,exist_ok=True)
    open(d+'/s.steps','w').write(intro+f'\nw200 st w150 x1r {w} a w200 '+' '.join(f'shot:p{p:02d} r w180' for p in range(19))+'\n')
    subprocess.run(['python3','-I','skills/tools/harness/play.py','--harness','/tmp/h/gba-harness','--rom','ROMs/Donkey Kong Country (USA).gba','--out',d,f'@{d}/s.steps'],stdout=subprocess.DEVNULL,check=True)
    lit=[]
    for p,rects in enumerate(RECTS):
        im=Image.open(f'{d}/p{p:02d}.png').convert('RGB').resize((240,160),Image.NEAREST)
        assert page_is(im,p,REFS), f'{mode}{b}: shot {p} is not page {p+1}'
        for r in rects:
            x=im.crop(r); lit.append(sum(1 for q in x.getdata() if sum(q)>60)>x.width*x.height*0.2)
    shutil.rmtree(d)
    return mode,b,[i for i,v in enumerate(lit) if v]
res={'one':{},'all':{}}
with ThreadPoolExecutor(6) as ex:
    for n,(mode,b,lit) in enumerate(ex.map(run,[(m,b) for m in ('one','all') for b in range(96)])):
        res[mode][b]=lit
        if n%16==15:
            json.dump(res,open(S+'/sweep.json','w')); print(n+1,flush=True)
json.dump(res,open(S+'/sweep.json','w')); json.dump(res,open(R+'/donkey-kong-country-companion/art/sweep.json','w')); print('done')
