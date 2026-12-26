"""Build the menu type and the dithered grid. Requires Pillow and fontTools."""
from PIL import Image
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from pathlib import Path
assets=Path(__file__).resolve().parents[1]/'assets'
# Five columns, with two-pixel vertical stems on the outside.
patterns = {
'0':'0e11111111110e','1':'040c040404040e','2':'0e11010204081f','3':'1e01010e01011e',
'4':'02060a121f0202','5':'1f10101e01011e','6':'0e10101e11110e','7':'1f010204080808',
'8':'0e11110e11110e','9':'0e11110f01010e','A':'0e11111f111111','B':'1e11111e11111e',
'C':'0f10101010100f','D':'1e11111111111e','E':'1f10101e10101f','F':'1f10101e101010',
'G':'0f10101711110f','H':'1111111f111111','I':'0e04040404040e','J':'0702020212120c',
'K':'11121418141211','L':'1010101010101f','M':'111b1515111111','N':'11191515131111',
'O':'0e11111111110e','P':'1e11111e101010','Q':'0e11111115120d','R':'1e11111e141211',
'S':'0f10100e01011e','T':'1f040404040404','U':'1111111111110e','V':'111111110a0a04',
'W':'1111111515150a','X':'11110a040a1111','Y':'11110a04040404','Z':'1f01020408101f',
'/':'01010204081010','<':'02040810080402','>':'08040201020408','-':'0000001f000000',
'%':'19190204081313',' ':'00000000000000', '.':'00000000000004',':':'00040000000400'}
font=FontBuilder(1000,isTTF=True)
glyphs={'.notdef':TTGlyphPen(None).glyph()}
mapping={}
for c,rows in patterns.items():
    pen=TTGlyphPen(None)
    for y,row in enumerate(bytes.fromhex(rows)):
        for x in range(5):
            if not row & (16>>x): continue
            left,right=[0,2,3,4,5,7][x:x+2]
            a,b=left*100,right*100
            h=700-y*100
            pen.moveTo((a,h));pen.lineTo((b,h));pen.lineTo((b,h-100));pen.lineTo((a,h-100));pen.closePath()
    key='uni%04X'%ord(c)
    glyphs[key]=pen.glyph()
    mapping[ord(c)]=key
from kanji import strokes,bitmap
for c in strokes:
    im=bitmap(c)
    pen=TTGlyphPen(None)
    for y in range(11):
        for x in range(11):
            if not im.getpixel((x,y)): continue
            a,h=x*80,800-y*80
            pen.moveTo((a,h));pen.lineTo((a+80,h));pen.lineTo((a+80,h-80));pen.lineTo((a,h-80));pen.closePath()
    key='jp%04X'%ord(c)
    glyphs[key]=pen.glyph()
    mapping[ord(c)]=key
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap(mapping)
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({k:(960 if k.startswith("jp") else 800,getattr(g,'xMin',0)) for k,g in glyphs.items()})
font.setupHorizontalHeader(ascent=850,descent=-150)
font.setupNameTable(dict(familyName='DDS Panel',styleName='Regular'))
font.setupOS2(sTypoAscender=850,sTypoDescender=-150,usWinAscent=850,usWinDescent=150)
font.setupPost()
font.save(assets/'Panel.ttf')
im=Image.new('RGB',(248,216))
for y in range(216):
    for x in range(248):
        s=max(0,1-abs(y-101)/78)
        b=int(9*s)+int((x+y)%2==0 and s>.35)*3
        g=12 if x%8==0 or y%8==0 else 0
        im.putpixel((x,y),(73+b+g,43+b+g, min(255,231+b*2+g)))
im.save(assets/'grid.png')
