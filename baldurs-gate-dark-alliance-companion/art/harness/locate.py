import json,subprocess,os,struct
R=open('bg.gba','rb').read()
# cc -O2 HERE/rlefind.c -o rlefind first
want=json.load(open('want.json'))
blobs={}
for n,v in want.items():
    for p in v:
        blobs.setdefault(p[5],f'b{len(blobs)}.bin')
for h,f in blobs.items(): open(f,'wb').write(bytes.fromhex(h))
out=subprocess.run(['./rlefind','bg.gba',*blobs.values()],capture_output=True,text=True).stdout
loc={l.split()[0]:(int(l.split()[1]),int(l.split()[2])) for l in out.splitlines()}
art={}; miss=[]; nopal=set()
for n,v in want.items():
    parts=[]
    for dx,dy,w,h,flip,t,p in v:
        off,skip=loc[blobs[t]]
        if off<0: off,skip=R.find(bytes.fromhex(t)),-1          # stored uncompressed
        if off<0: miss.append(n)
        pb=bytes.fromhex(p); i=R.find(pb[2:])
        if i<2:                                                  # a palette the game puts together from 3-colour pieces
            pieces=[R.find(pb[2*k:2*k+6]) for k in range(1,16,3)]
            if min(pieces)<0: nopal.add((n,p))
        parts.append((off,skip,i-2 if i>=2 else pieces,w,h,dx,dy,int(flip)))
    art[n]=parts
json.dump(art,open('art.json','w'))
print(len(art),'assets; missing',miss,'; no palette',sorted({n for n,p in nopal}))
