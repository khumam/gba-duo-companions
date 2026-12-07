#!/usr/bin/env python3
# seq.py dir v1,v2,v3 [--wN] name1 name2 name3 : addresses whose value equals given values in each dump
import sys
d=sys.argv[1]; vals=[int(x) for x in sys.argv[2].split(',')]; names=sys.argv[3:]
w=1
if names and names[0].startswith('--w'): w=int(names[0][3:]); names=names[1:]
ds=[open(f'/tmp/mk/{d}/{n}.bin','rb').read() for n in names]
def addr(i): return 0x03000000+i if i<0x8000 else 0x02000000+i-0x8000
out=[]
for i in range(0,len(ds[0])-w+1,w):
    ok=True
    for dd,v in zip(ds,vals):
        if int.from_bytes(dd[i:i+w],'little')!=v: ok=False;break
    if ok: out.append(addr(i))
print(len(out)); print(' '.join('%08X'%a for a in out[:80]))
