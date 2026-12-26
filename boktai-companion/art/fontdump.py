"""Dumps the ROM's 8x16 menu glyph sheet to a PNG (debug).  python3 art/fontdump.py ROM out.png [start] [rows]"""
import sys
from PIL import Image
rom = open(sys.argv[1], "rb").read()
start = int(sys.argv[3], 16) if len(sys.argv) > 3 else 0xd5896c
rows = int(sys.argv[4]) if len(sys.argv) > 4 else 8
def tile(off):
    px = []
    for y in range(8):
        row = []
        for x in range(4):
            b = rom[off + y * 4 + x]
            row += [b & 15, b >> 4]
        px.append(row)
    return px
W = 16 * 9
im = Image.new("L", (W, rows * 17), 128)
cols = [0, 85, 170, 255] + [255] * 12
for r in range(rows):
    for k in range(16):
        top = start + r * 0x400 + k * 32
        for half, off in enumerate((top, top + 0x200)):
            t = tile(off)
            for y in range(8):
                for x in range(8):
                    im.putpixel((k * 9 + x, r * 17 + half * 8 + y), min(255, t[y][x] * 17))
im = im.resize((W * 5, rows * 17 * 5), Image.NEAREST)
im.save(sys.argv[2])
