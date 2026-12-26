# Reads the numbers on a screenshot of the game's item list, with the digit shapes of the game's own font.
from PIL import Image
def _rle(r,o,n):
    out=bytearray()
    while len(out)<n:
        c=r[o]; o+=1
        k=c&0x7f if c&0x80 else c&0x3f
        if not k: break
        if c&0x80: out+=r[o:o+k]; o+=k
        else:
            v=0
            if not c&0x40: v=r[o]; o+=1
            out+=bytes([v])*k
    return bytes(out)
_F=_rle(open('bg.gba','rb').read(),0x3c0d16,3200)
def _glyph(t):
    return {(x,y) for y in range(8) for x in range(8) if _F[t*32+y*4+x//2]>>(4*(x&1))&15 == 2}
T={str(d):frozenset(_glyph(51+d)) for d in range(10)}
T['.']=frozenset(_glyph(49))
def norm(s,top):
    x0=min(x for x,y in s); return frozenset((x-x0,y-top) for x,y in s)
TN={c:norm(g,min(y for x,y in T['0'])) for c,g in T.items()}
TN['.']=frozenset([(0,5)])
TN['-']=frozenset([(0,3),(1,3),(2,3)]); TN[',']=frozenset([(0,6),(0,7)])
def shot(f): return Image.open(f).convert('RGB').resize((240,160),Image.NEAREST)
def read(im,box):
    x0,y0,x1,y1=box
    m={(x,y) for x in range(x0,x1) for y in range(y0,y1) if min(im.getpixel((x,y)))>215}
    if not m: return []
    lines=[]
    for y in sorted({y for x,y in m}):
        if lines and y<=lines[-1][1]+1: lines[-1][1]=y
        else: lines.append([y,y])
    out=[]
    for a,b in lines:
        pts={p for p in m if a<=p[1]<=b}
        cols=[]
        for x in sorted({x for x,y in pts}):
            if cols and x==cols[-1][-1]+1: cols[-1].append(x)
            else: cols.append([x])
        s=''
        for c in cols:
            g={p for p in pts if p[0] in c}
            best=min(TN,key=lambda k:len(TN[k]^norm(g,a)))
            d=len(TN[best]^norm(g,a))
            s+= best if d<=1 else '?'
        out.append(s)
    return out
def row(f,i):
    im=shot(f); y=(37,67,97)[i]
    return read(im,(68,y+2,101,y+27)), read(im,(124,y+2,153,y+27))
