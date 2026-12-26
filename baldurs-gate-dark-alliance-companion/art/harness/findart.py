# Reads a VRAM dump's sprites (objs). Imported by gen_art.py; the stream search itself is rlefind.c.
import struct,re
R=open('/private/tmp/claude-501/s/955598612632/scratchpad/bg/bg.gba','rb').read()
S={0:[(8,8),(16,16),(32,32),(64,64)],1:[(16,8),(32,8),(32,16),(64,32)],2:[(8,16),(8,32),(16,32),(32,64)]}
def objs(n):
    o=open(n+'.oam','rb').read(); v=open(n+'.vram','rb').read(); p=open(n+'.pal','rb').read()
    for i in range(128):
        a0,a1,a2=struct.unpack_from('<HHH',o,i*8)
        if a0&0x300==0x200 or (a0&0xFF)>=160: continue
        w,h=S[a0>>14][a1>>14]; t=a2&0x3FF; bank=a2>>12; x=a1&0x1FF; y=a0&0xFF
        if x>=256: x-=512
        yield dict(i=i,x=x,y=y,w=w,h=h,bank=bank,hf=bool(a1&0x1000),vf=bool(a1&0x2000),
                   tiles=v[0x10000+t*32:0x10000+t*32+w*h//2], pal=p[0x200+32*bank:0x200+32*bank+32])
