import struct, sys
from PIL import Image, ImageDraw
r=open('us.gba','rb').read(); v=open(sys.argv[1]+'.vram','rb').read(); p=open(sys.argv[1]+'.pal','rb').read()
T=0xbfbc4; CB=0x8000
def col(i): x=struct.unpack_from('<H',p,2*i)[0]; return ((x&31)<<3,((x>>5)&31)<<3,((x>>10)&31)<<3,255)
def meta(m):
  im=Image.new('RGBA',(16,16))
  for k in range(4):
    e=struct.unpack_from('<H',r,T+8*m+2*k)[0]
    t=e&0x3ff; hf=e>>10&1; vf=e>>11&1; pb=e>>12
    for y in range(8):
      for x in range(8):
        b=v[CB+t*32+y*4+x//2]; c=(b>>((x&1)*4))&15
        xx=7-x if hf else x; yy=7-y if vf else y
        im.putpixel(((k%2)*8+xx,(k//2)*8+yy), col(pb*16+c))
  return im
if __name__=='__main__':
  N=int(sys.argv[2]) if len(sys.argv)>2 else 0x200
  S=Image.new('RGB',(32*20,(N//32+1)*24),(40,40,40)); d=ImageDraw.Draw(S)
  for m in range(N):
    S.paste(meta(m),((m%32)*20,(m//32)*24+8)); d.text(((m%32)*20,(m//32)*24),'%x'%m,fill=(255,255,0))
  S=S.resize((S.width*2,S.height*2),Image.NEAREST); S.save('metasheet.png')
