#!/usr/bin/env python3
"""Original small pixel symbols, not ripped sprites. Rebuild with python3 -I art/ui.py."""
from pathlib import Path
from PIL import Image, ImageDraw
import math
OUT=Path(__file__).resolve().parents[1]/'assets/ui'
OUT.mkdir(parents=True,exist_ok=True)
INK='#171019'
def save(name,draw):
    im=Image.new('RGBA',(24,24));d=ImageDraw.Draw(im);draw(d);im.save(OUT/(name+'.png'))
def star(d):
    pts=[]
    for i in range(10):
        a=-math.pi/2+i*math.pi/5;r=11 if i%2==0 else 5
        pts.append((round(12+r*math.cos(a)),round(12+r*math.sin(a))))
    d.polygon(pts,fill='#ffe838',outline=INK,width=1)
def flower(d):
    for x,y in [(12,5),(19,10),(16,18),(8,18),(5,10)]:
        d.ellipse((x-4,y-4,x+4,y+4),fill='#fffaf0',outline=INK)
    d.ellipse((8,8,16,16),fill='#ffe838',outline=INK)
    d.point((11,11),fill=INK);d.point((14,11),fill=INK)
def coin(d):
    d.ellipse((6,2,18,22),fill='#e94538',outline=INK,width=1)
    d.line((12,4,12,20),fill='#ffd543',width=2)
def egg(d):
    d.ellipse((6,1,18,23),fill='#fffaf0',outline=INK)
    d.ellipse((10,11,14,16),fill='#00a84b')
def empty(d):
    d.rectangle((5,5,19,19),outline='#8b6c7f');d.line((7,7,17,17),fill='#8b6c7f')
for name,draw in [('stars',star),('flowers',flower),('coins',coin),('egg',egg),('empty',empty)]:save(name,draw)
for i in range(1,10):
    def item(d,i=i):
        if i<=2:
            star(d)
            if i==2:d.line((17,14,17,22),fill=INK,width=2);d.line((13,18,21,18),fill=INK,width=2)
        elif i==3:
            d.rectangle((2,5,22,19),fill='#74d7fa',outline=INK,width=2)
            for x in (6,12,18):d.line((x,9,x,15),fill=INK,width=2)
        elif i==4:egg(d)
        elif i==5:
            d.ellipse((3,2,17,16),outline=INK,width=3);d.line((16,16,22,22),fill=INK,width=3)
        elif i==6:
            for x,y in [(6,12),(12,8),(18,12)]:d.ellipse((x-5,y-5,x+5,y+5),fill='#fffaf0',outline=INK)
            d.line((5,17,19,17),fill=INK)
        else:
            d.ellipse((2,5,22,19),fill={7:'#38c75a',8:'#6adcf7',9:'#ff693a'}[i],outline=INK,width=1)
            for x in (9,15):d.line((x,8,x,16),fill=INK,width=1)
    save('item-'+str(i),item)

# Game-owned pixels, cut only from this player's ROM running in the harness.
# Source images in art/ref/, so generated assets stay reproducible.
ref=Path(__file__).resolve().parent/'ref'
world=Image.open(ref/'world.png').convert('RGBA').resize((240,160),Image.Resampling.NEAREST)
world.crop((0,101,240,160)).save(OUT/'map-ground.png')
# Cursor from the actual menu; retain only its white/grey/black connected pixels.
glove=world.crop((33,46,52,60))
for y in range(glove.height):
    for x in range(glove.width):
        r,g,b,a=glove.getpixel((x,y))
        if r!=g or g!=b: glove.putpixel((x,y),(0,0,0,0))
glove.save(OUT/'glove.png')
# Pixel-stepped sheet outline, same geometry as the screenshot, extended vertically.
# Drawn at exactly the book's CSS size (234 x 180 ap: 248 wide less padding, 216 tall less nav), 1 px = 1 ap.
W,H=234,180
for name,color in [('lime','#e7ffa5'),('pink','#ffcee7')]:
    im=Image.new('RGBA',(W,H));d=ImageDraw.Draw(im)
    d.polygon([(4,12),(W-5,12),(W-5,13),(W-3,13),(W-3,15),(W-1,15),
               (W-1,H-6),(W-3,H-6),(W-3,H-4),(W-5,H-4),(W-5,H-2),
               (4,H-2),(4,H-3),(2,H-3),(2,H-5),(0,H-5),(0,16),
               (1,16),(1,14),(3,14),(3,12)],fill=color,outline='#000000')
    im.save(OUT/f'frame-{name}.png')
for name,color in [('lime','#e7ffa5'),('cyan','#a5eff7'),('pink','#ffcee7')]:
    im=Image.new('RGBA',(25,10));d=ImageDraw.Draw(im)
    d.polygon([(0,9),(1,9),(1,6),(2,6),(2,3),(3,3),(3,1),(4,1),
               (4,0),(20,0),(20,1),(21,1),(21,3),(22,3),(22,6),(23,6),(23,9),(24,9)],fill=color)
    d.line([(0,9),(1,9),(1,6),(2,6),(2,3),(3,3),(3,1),(4,1),(4,0),
            (20,0),(20,1),(21,1),(21,3),(22,3),(22,6),(23,6),(23,9),(24,9)],fill='#000000')
    im.save(OUT/f'tab-{name}.png')
