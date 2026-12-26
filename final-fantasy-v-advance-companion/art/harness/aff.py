import sys, struct
from PIL import Image
v=open(sys.argv[1]+'.vram','rb').read(); p=open(sys.argv[1]+'.pal','rb').read()
mapoff=int(sys.argv[2],0); size=int(sys.argv[3]); chr_=int(sys.argv[4],0); out=sys.argv[5]
pal=[]
for i in range(256):
    c=struct.unpack_from('<H',p,i*2)[0]
    pal.append(((c&31)*255//31,((c>>5)&31)*255//31,((c>>10)&31)*255//31))
im=Image.new('RGB',(size*8,size*8)); px=im.load()
for ty in range(size):
    for tx in range(size):
        t=v[mapoff+ty*size+tx]
        base=chr_+t*64
        for y in range(8):
            for x in range(8):
                px[tx*8+x,ty*8+y]=pal[v[base+y*8+x]]
im.save(out); print(im.size)
