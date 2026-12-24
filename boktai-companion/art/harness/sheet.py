import sys
from PIL import Image
d=sys.argv[1]; names=sys.argv[2].split(','); out=sys.argv[3]; cols=int(sys.argv[4]) if len(sys.argv)>4 else 3
ims=[Image.open(f'{d}/{c}.png') for c in names]
w,h=ims[0].size
rows=(len(ims)+cols-1)//cols
s=Image.new('RGB',(w*cols,h*rows))
for i,im in enumerate(ims): s.paste(im,((i%cols)*w,(i//cols)*h))
s.resize((s.width*2//3,s.height*2//3),Image.NEAREST).save(out)
