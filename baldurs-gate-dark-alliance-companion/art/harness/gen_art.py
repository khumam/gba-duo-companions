import json,subprocess
import os
HERE=os.path.dirname(os.path.abspath(__file__))
exec(open(HERE+'/findart.py').read())
want={}                      # name -> [(dx,dy,w,h,flip,tiles,pal)]
def add(name,cap,pick,ox,oy):
    parts=[o for o in objs(cap) if pick(o)]
    if not parts: print('NO PARTS',name); return
    want[name]=[(o['x']-ox,o['y']-oy,o['w'],o['h'],o['hf'],o['tiles'],o['pal']) for o in parts]
at=lambda x,y:(lambda o:o['x']==x and o['y']==y)
# items: the icon of the row under the cursor, 52x28 box as before
counts={1:15,2:10,3:10,4:10,5:9,6:3,7:8,8:8,9:2,10:6}
keep=[r for a,b in ((101,115),(203,210),(303,310),(403,410),(502,509),(601,603),(701,708),(801,808),(901,902),(1002,1003)) for r in range(a,b+1)]
for tag,cats in (('ic_w',[1]),('ic_a',[2,3,4,5,6]),('ic_p',[10]),('ic_j',[7,8]),('ic_r',[9])):
    items=[c*100+s for c in cats for s in range(1,counts[c]+1)]
    for k,base in enumerate(items):
        if base not in keep: continue
        y0=(36,66,96)[min(k,2)]
        add(f'i{base}',f'{tag}/k{k:03d}',lambda o:y0-6<=o['y']<y0+22 and -8<=o['x']<50 and o['bank']!=14 and o['w']>=16,6,y0)
# chrome, from the live screens
m='cap/ch'
L=sorted([o for o in objs(m) if o['w']==16 and o['h']==32 and o['x']<20],key=lambda o:o['y'])
want['brY']=[(0,0,16,32,L[0]['hf'],L[0]['tiles'],L[0]['pal'])]
want['brG']=[(0,0,16,32,L[1]['hf'],L[1]['tiles'],L[1]['pal'])]
def one(name,cap,x,y):
    add(name,cap,at(x,y),x,y)
one('pipOff','capf/feats',104,62); one('pipOn','capf/feats',104,47); one('gem','capf/feats',102,118)
one('feat12','capf/feats',8,42); one('feat13','capf/feats',8,57)
add('key','cap/quest',lambda o:(o['x'],o['y']) in ((17,44),(33,48)),18,43)
for c,cap in ((0,'capa/ch'),(1,'cap/ch'),(2,'capw/ch')):      # the hero on the pillar, one per class
    add(f'hero{c}',cap,lambda o:o['x']>=160 and o['y']>=50,160,27)
json.dump({n:[(a,b,c,d,e,t.hex(),p.hex()) for a,b,c,d,e,t,p in v] for n,v in want.items()},open('want.json','w'))
