#!/usr/bin/env python3
# df.py dir a b [maxv] [lo]  : bytes that differ, both values <= maxv, in EWRAM+IWRAM
import sys
d,a,b=sys.argv[1:4]; mv=int(sys.argv[4]) if len(sys.argv)>4 else 255
A=open(f'/tmp/mk/{d}/{a}.bin','rb').read(); B=open(f'/tmp/mk/{d}/{b}.bin','rb').read()
def addr(i): return 0x03000000+i if i<0x8000 else 0x02000000+i-0x8000
n=0
for i in range(len(A)):
    if A[i]!=B[i] and A[i]<=mv and B[i]<=mv:
        print('%08X %d->%d'%(addr(i),A[i],B[i])); n+=1
        if n>60: break
