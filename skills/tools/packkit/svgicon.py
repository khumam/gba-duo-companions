#!/usr/bin/env python3
"""Turns a one-colour SVG icon (skills/assets/cog.svg, the Settings gear) into a pack PNG, on macOS without extra tools
(the SVG is rasterised by Quick Look, `qlmanage`).

    python3 skills/tools/packkit/svgicon.py SVG OUT.png [--size 72] [--color #FFFFFF] [--shadow #000000] [--offset 2]

The icon is drawn in --color with a drop shadow (--shadow, offset px; --shadow none for no shadow) on a transparent
square of --size px. Show it with `image-rendering: auto` (it is smooth art, not pixel art), at about half its size in
CSS px (72 px -> 30-36 px) so it stays sharp on the Thor.
"""
import argparse, os, re, shutil, subprocess, tempfile
from PIL import Image, ImageChops

ap = argparse.ArgumentParser()
ap.add_argument("svg"); ap.add_argument("out")
ap.add_argument("--size", type=int, default=72)
ap.add_argument("--color", default="#FFFFFF")
ap.add_argument("--shadow", default="#000000")
ap.add_argument("--offset", type=int, default=2)
a = ap.parse_args()

def rgba(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

tmp = tempfile.mkdtemp()
try:
    src = open(a.svg).read()
    src = re.sub(r'fill="[^"]*"', "", src).replace("<path ", '<path fill="#000000" ')
    svg = os.path.join(tmp, "icon.svg")
    open(svg, "w").write(src)
    subprocess.run(["qlmanage", "-t", "-s", str(a.size * 8), "-o", tmp, svg], check=True, capture_output=True)
    im = Image.open(svg + ".png").convert("L")
finally:
    pass
mask = ImageChops.invert(im)
x0, y0, x1, y1 = mask.getbbox(); s = max(x1 - x0, y1 - y0); cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
mask = mask.crop((cx - s // 2, cy - s // 2, cx - s // 2 + s, cy - s // 2 + s))
off = a.offset if a.shadow != "none" else 0
inner = a.size - 2 * off - 2
mask = mask.resize((inner, inner), Image.LANCZOS)
out = Image.new("RGBA", (a.size, a.size), (0, 0, 0, 0))
if a.shadow != "none":
    out.paste(Image.new("RGBA", (inner, inner), rgba(a.shadow)), (1 + off * 2, 1 + off * 2), mask)
out.paste(Image.new("RGBA", (inner, inner), rgba(a.color)), (1, 1), mask)
out.save(a.out)
shutil.rmtree(tmp, ignore_errors=True)
print("wrote", a.out, out.size)
