# Run from a folder holding bg.gba and the *.steps files. words.txt: lua HERE/words.lua ROM, run from the pack root.
import os
HERE=os.path.dirname(os.path.abspath(__file__))
# every valid item word -> the three numbers the game's own list shows, read off screenshots
import subprocess,sys,json,shutil,os
exec(open(HERE+'/ocr.py').read())
G=HERE+'/../../../skills/tools/harness/play.py'

words=[(int(a),int(b),c) for a,b,c in (l.rstrip('\n').split('\t') for l in open('words.txt'))]
tab=lambda cat: 0 if cat in (1,9) else 1 if cat in (2,3,4,5,6) else 2
keys=[[],['r','w40'],['r','w90','r','w90']]
def run(t,n,chunk):
    w=[]
    for i in range(64):
        k=i-(64-len(chunk)); v=(chunk[k]|(1<<16)) if k>=0 else 0
        w.append('wr:%08X=%08X:4'%(0x030007B0+4*i,v))
    steps=['@key.steps',*w,'wr:03000B63=35:1','st','w100',*keys[t],'shot:k000']
    for k in range(1,len(chunk)): steps+=['d','w10','shot:k%03d'%k]
    out='sx_%d_%d'%(t,n); shutil.rmtree(out,ignore_errors=True)
    subprocess.run(['python3','-I',G,'--harness','/tmp/h/gba-harness','--rom','bg.gba','--out',out,*steps],stdout=subprocess.DEVNULL,check=True,timeout=300)
    res={}
    for j,wd in enumerate(chunk):
        f,i=(('k000',j) if j<3 else ('k%03d'%j,2))
        res[wd]=row(f'{out}/{f}.png',i)
    return res
todo={t:[w for w,c,_ in words if tab(c)==t] for t in (0,1,2)}
done=json.load(open('stats.json')) if os.path.exists('stats.json') else {}
import time; t0=time.time()
for t in (0,1,2):
    L=[w for w in todo[t] if str(w) not in done]
    for n in range(0,len(L),40):
        chunk=L[n:n+40]
        if time.time()-t0>500: break
        if t==2 and len(chunk)<4: chunk=(chunk+todo[2])[:4]
        for w,v in run(t,n//40,chunk).items(): done[str(w)]=v
        json.dump(done,open('stats.json','w'))
print(len(done),'of',len(words))
bad={w:v for w,v in done.items() if '?' in str(v) or not v[1] or len(v[1])!=2}
print('bad',len(bad),list(bad.items())[:15])
