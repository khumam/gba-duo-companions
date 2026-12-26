"""Static art of every page on the 248 x 216 grid, from the game's own pieces (art/src).
    /usr/bin/python3 art/ui.py"""
from pathlib import Path
from PIL import Image, ImageDraw

PACK = Path(__file__).resolve().parents[1]
SRC, OUT = PACK / "art" / "src", PACK / "assets" / "ui"
art = lambda n: Image.open(SRC / f"{n}.png").convert("RGBA")
STONE, WIN, PLAQUE, GEM = art("stone"), art("window"), art("plaque"), art("gem")
_c = sorted(WIN.crop((180, 90, 220, 120)).getcolors(999), reverse=True)[:2]
FILL = Image.new("RGBA", (8, 8), _c[0][1])
for y in range(8):
    for x in range(8):
        if (x // 2 + y // 2) % 2:
            FILL.putpixel((x, y), _c[1][1])
_in = PLAQUE.crop((6, 5, 42, 18)).convert("RGB").getcolors(999)
PAPER = max((c for c in _in if sum(c[1]) > 560), key=lambda c: c[0])[1]
ImageDraw.Draw(PLAQUE).rectangle((3, 5, 44, 18), fill=PAPER)


def tile(dst, src, box):
    x0, y0, x1, y1 = box
    layer = Image.new("RGBA", (x1 - x0, y1 - y0))
    for y in range(0, y1 - y0, src.height):
        for x in range(0, x1 - x0, src.width):
            layer.paste(src, (x, y))
    dst.alpha_composite(layer, (x0, y0))


def win(dst, x0, y0, w, h, c=8):
    x1, y1, sw, sh = x0 + w, y0 + h, WIN.width, WIN.height
    tile(dst, FILL, (x0 + 3, y0 + 3, x1 - 3, y1 - 3))
    mid = lambda b, s: WIN.crop(b).resize(s, Image.NEAREST)
    for piece, pos in (
        (WIN.crop((0, 0, c, c)), (x0, y0)), (WIN.crop((sw - c, 0, sw, c)), (x1 - c, y0)),
        (WIN.crop((0, sh - c, c, sh)), (x0, y1 - c)), (WIN.crop((sw - c, sh - c, sw, sh)), (x1 - c, y1 - c)),
        (mid((c, 0, sw - c, 4), (w - 2 * c, 4)), (x0 + c, y0)),
        (mid((c, sh - 4, sw - c, sh), (w - 2 * c, 4)), (x0 + c, y1 - 4)),
        (mid((0, c, 4, sh - c), (4, h - 2 * c)), (x0, y0 + c)),
        (mid((sw - 4, c, sw, sh - c), (4, h - 2 * c)), (x1 - 4, y0 + c)),
    ):
        dst.alpha_composite(piece, pos)


def bar(dst, x, y, w, h=15):
    d = ImageDraw.Draw(dst)
    d.rectangle((x + 1, y + 1, x + w, y + h), fill="#101030")
    d.rectangle((x, y, x + w - 1, y + h - 1), fill="#0070e8", outline="#2890ff")


def gear(dst, cx, cy):
    d = ImageDraw.Draw(dst)
    for dx, dy in ((0, -6), (0, 6), (-6, 0), (6, 0), (-4, -4), (4, 4), (-4, 4), (4, -4)):
        d.rectangle((cx + dx - 1, cy + dy - 1, cx + dx + 1, cy + dy + 1), fill="#ffffff")
    d.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill="#ffffff")
    d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill="#0070e8")


def page(name, wins, bars=(), plaque=True):
    im = Image.new("RGBA", (248, 216))
    tile(im, STONE, (0, 0, 248, 216))
    if plaque:
        im.alpha_composite(PLAQUE, (4, 1))
    for w in wins:
        win(im, *w)
    for b in bars:
        bar(im, *b)
    win(im, 3, 190, 217, 23)
    win(im, 222, 190, 23, 23)
    gear(im, 233, 201)
    im.save(OUT / f"bg-{name}.png")


OUT.mkdir(parents=True, exist_ok=True)
page("party", [(3, 26, 242, 130), (3, 159, 84, 28), (90, 159, 155, 28)])
page("items", [(3, 26, 242, 113), (3, 142, 242, 45)], [(132, 3, 112)])
page("skills", [(3, 26, 242, 113), (3, 142, 242, 45)], [(130, 3, 114)])
page("status", [(3, 25, 242, 54), (3, 82, 74, 78), (80, 82, 165, 78), (3, 163, 92, 25), (98, 163, 147, 25)])
page("book", [(3, 26, 42, 161), (48, 26, 197, 161)], [(130, 3, 114)])
page("set", [(3, 26, 242, 161)])

im = Image.new("RGBA", (248, 216))
tile(im, STONE, (0, 0, 248, 216))
win(im, 20, 72, 208, 72)
im.save(OUT / "bg-wait.png")

pop = Image.new("RGBA", (208, 154))
win(pop, 0, 0, 208, 154)
bar(pop, 8, 7, 192)
bar(pop, 8, 133, 46, 13)
bar(pop, 154, 133, 46, 13)
pop.save(OUT / "pop.png")

GEM.save(OUT / "gem.png")
for i, name in enumerate(["jacob", "torma", "rami", "bau"]):
    f = art(f"face{i}")
    slot = Image.new("RGBA", (40, 40))
    slot.alpha_composite(f, ((40 - f.width) // 2, 40 - f.height))
    slot.save(OUT / f"face-{name}.png")
    art(f"chibi{i}").crop((0, 4, 16, 28)).save(OUT / f"chibi-{name}.png")
Image.new("RGBA", (40, 40)).save(OUT / "face-none.png")
Image.new("RGBA", (16, 24)).save(OUT / "chibi-none.png")
for i in range(6):
    art(f"book{i}").save(OUT / f"book{i}.png")
print("ok")
