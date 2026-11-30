import sys, struct, json
sys.argv=['x','r30/v']
exec(open('meta.py').read().split("if __name__")[0])
def at(a): return a-0x03000000 if a>=0x03000000 else a-0x02000000+0x8000
def fix(datafile, dump, pngname):
  b=open(dump,'rb').read()
  w,h=struct.unpack_from('<HH',b,at(0x0201E450))
  M=Image.new('RGBA',(w*16,h*16))
  for y in range(h):
    for x in range(w):
      M.paste(meta(struct.unpack_from('<H',b,at(0x0201EE72)+2*(y*w+x))[0]),(x*16,y*16))
  P='/Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/advance-wars-2-companion/'
  M.save(P+'assets/_preview/'+pngname)
  d=json.load(open(datafile))
  s=min(336/(w*16),290/(h*16)); cell=16*s; px=lambda v:'%.1fpx'%v
  OC={0:"#d6d6d6",1:"#f75239",2:"#5a6bf7",3:"#39a54a",4:"#e8c800",5:"#6b4a8c"}
  props=[]
  for y in range(h):
    for x in range(w):
      c=b[at(0x0201F882)+y*w+x]; k,o=c&31,c>>5
      if k in (6,8,10,11,14) and o in OC:
        sz=cell*(0.62 if k==8 else 0.46)
        props.append(dict(left=px(x*cell+cell-sz-1),top=px(y*cell+cell-sz-1),size=px(sz),color=OC[o],hq=k==8))
  U={1:'infantry',2:'mech',3:'md-tank',5:'tank',6:'recon',7:'apc',8:'neotank',10:'artillery',11:'rockets',14:'anti-air',15:'missiles'}
  units=[]
  for n,slug in ((0,'orange'),(1,'blue')):
    for sl in range(64):
      a=at(0x02022690+0x300*n+12*sl); r=b[a:a+12]
      if r[0] in U and 0<(r[4]&0x7f)<=100:
        units.append(dict(left=px(r[2]*cell),top=px(r[3]*cell),size=px(cell),icon='asset:units/%s-%s.png'%(U[r[0]],slug)))
  d.update(mapImg='asset:_preview/'+pngname,noMap=False,hasMap=True,mapW=px(w*cell),mapH=px(h*cell),mapProps=props,mapUnits=units,hasView=w>15 or h>10,
    view=dict(left=px(0),top=px(2*cell),width=px(15*cell),height=px(10*cell)))
  json.dump(d,open(datafile,'w'),indent=1)
if __name__=='__main__':
  import sys as s2
  fix(s2.argv[1], s2.argv[2], s2.argv[3])
