"""Draws the pack's art from the layers captured from the game (art/src) on the 248 x 216 grid,
one image pixel per game pixel, and builds the pixel font from the game's own glyphs.
    /usr/bin/python3 art/ui.py"""
import pickle
import struct
from pathlib import Path

from PIL import Image, ImageDraw

PACK = Path(__file__).resolve().parents[1]
SRC, UI = PACK / "art/src", PACK / "assets/ui"


def load(n):
    return Image.open(SRC / f"{n}.png").convert("RGBA")


menu, stats, pl, kongs = load("menu_obj"), load("stats_obj"), load("pl_obj"), load("kongs_obj")


def save(im, name):
    im.save(UI / f"{name}.png", optimize=True)


# ------------------------------------------------------------------ backgrounds
def banner_art():
    b = menu.crop((14, 0, 226, 21))
    plain = b.crop((32, 0, 52, 21))
    for x in range(52, 162, 20):
        b.paste(plain, (x, 0))
    return b


def frame(img):
    """The START menu window: leaf canopy, side vines, bottom leaves."""
    shade = Image.new("RGBA", img.size)
    ImageDraw.Draw(shade).rectangle((0, 154, 247, 215), fill=(20, 30, 8, 175))
    img.alpha_composite(shade)
    top = menu.crop((0, 73, 240, 96))
    img.alpha_composite(top, (4, 142))
    img.alpha_composite(top.crop((0, 0, 8, 23)), (0, 142))
    img.alpha_composite(top.crop((232, 0, 240, 23)), (240, 142))
    img.alpha_composite(menu.crop((0, 96, 16, 150)), (0, 163))
    img.alpha_composite(menu.crop((224, 96, 240, 150)), (232, 163))
    img.alpha_composite(menu.crop((0, 152, 240, 160)), (4, 208))


def panel(img, box, alpha=165):
    o = Image.new("RGBA", img.size)
    ImageDraw.Draw(o).rounded_rectangle(box, 7, fill=(28, 18, 6, alpha))
    img.alpha_composite(o)


def bg_map():
    img = Image.new("RGBA", (240, 160))
    img.alpha_composite(load("map_bg2"))
    img.alpha_composite(load("map_bg0"))
    img = img.resize((360, 240), Image.NEAREST).crop((56, 0, 304, 216))
    img.alpha_composite(Image.new("RGBA", img.size, (10, 20, 10, 60)))
    return img


def bg_island():
    return load("stats_bg1").resize((360, 240), Image.NEAREST).crop((40, 0, 288, 216))


def bg_bananas():
    src = load("scrap_bg1")
    img = Image.new("RGBA", (248, 216))
    for y in (0, 160):
        img.alpha_composite(src, (0, y))
        img.alpha_composite(src.crop((0, 0, 8, 160)), (240, y))
    return img


def page(name, base, panels, banner=True):
    img = base()
    for box, *alpha in panels:
        panel(img, box, *alpha)
    if banner:
        img.alpha_composite(banner_art(), (18, 2))
    frame(img)
    save(img.convert("RGB"), name)


page("bg-status", bg_map, [((6, 26, 92, 140),), ((96, 26, 241, 62),), ((96, 66, 241, 108),), ((96, 112, 241, 140),)])
page("bg-levels", bg_island, [((5, 24, 242, 141), 150)])
page("bg-island", bg_island, [((5, 24, 242, 141), 150)])
page("bg-scrap", bg_bananas, [])
page("bg-set", bg_bananas, [((16, 30, 232, 62), 190), ((16, 70, 232, 102), 190)])

wait = bg_bananas()
panel(wait, (20, 70, 227, 144), 215)
save(wait.convert("RGB"), "bg-wait")

pop = Image.new("RGBA", (248, 216))
panel(pop, (20, 40, 227, 150), 250)
ImageDraw.Draw(pop).rounded_rectangle((20, 40, 227, 150), 7, outline=(255, 208, 40, 255), width=2)
save(pop, "pop")


# ------------------------------------------------------------------ icons
def tile(sel):
    t = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(t)
    d.rectangle((0, 0, 31, 31), fill=(248, 248, 248) if sel else (200, 8, 8))
    d.rectangle((2, 2, 29, 29), fill=(120, 120, 120) if sel else (120, 0, 0))
    d.rectangle((3, 3, 28, 28), fill=(0, 0, 224))
    return t


def icon(name, sel):
    t = tile(sel)
    if name == "levels":
        t.alpha_composite(menu.crop((188, 110, 220, 142)).crop((3, 3, 29, 29)), (3, 3))
    elif name == "scrap":
        t.alpha_composite(menu.crop((132, 110, 164, 142)).crop((3, 3, 29, 29)), (3, 3))
    elif name == "status":
        h = pl.crop((94, 52, 123, 94))
        h = h.crop(h.getbbox())
        h.thumbnail((25, 25), Image.NEAREST)
        t.alpha_composite(h, ((32 - h.width) // 2, (32 - h.height) // 2))
    elif name == "island":
        isl = Image.new("RGBA", (240, 160), (168, 200, 248, 255))
        isl.alpha_composite(load("map_bg0"))
        t.alpha_composite(isl.crop((40, 0, 200, 160)).resize((26, 26), Image.BOX), (3, 3))
    else:
        d = ImageDraw.Draw(t)
        c = (232, 224, 200)
        for box in ((14, 6, 17, 25), (6, 14, 25, 17)):
            d.rectangle(box, fill=c)
        d.polygon([(8, 10), (10, 8), (23, 21), (21, 23)], fill=c)
        d.polygon([(21, 8), (23, 10), (10, 23), (8, 21)], fill=c)
        d.ellipse((9, 9, 22, 22), fill=c)
        d.ellipse((13, 13, 18, 18), fill=(0, 0, 224))
    return t


for n in ("status", "levels", "island", "scrap", "set"):
    save(icon(n, False), f"nav-{n}")
    save(icon(n, True), f"nav-{n}-on")


def cut(im, box, name):
    c = im.crop(box)
    c = c.crop(c.getbbox())
    save(c, name)
    return c.size


cut(kongs, (80, 96, 132, 150), "donkey")
cut(kongs, (140, 92, 190, 140), "diddy")
banana = pl.crop((84, 112, 108, 156))
banana.putdata([(0, 0, 0, 0) if g > r + 20 else (r, g, b, a) for r, g, b, a in banana.getdata()])
cut(banana, (0, 0, 24, 44), "banana")
save(stats.crop((158, 28, 180, 60)), "barrel")
save(stats.crop((158, 28, 180, 60)).resize((11, 16), Image.NEAREST), "barrel-s")
for i, box in enumerate(((182, 33, 196, 53), (196, 33, 211, 53), (211, 33, 225, 53), (225, 33, 240, 53))):
    c = stats.crop(box)
    save(c, f"kong{i}")
    r, g, b, a = c.split()
    grey = c.convert("L").point(lambda v: v // 3)
    save(Image.merge("RGBA", (grey, grey, grey, a.point(lambda v: v * 3 // 4))), f"kong{i}-off")
    save(c.resize((11, 13), Image.NEAREST), f"kong{i}-s")


# ------------------------------------------------------------------ font: the game's glyphs as a TrueType file
def font():
    glyphs = {k: Image.frombytes("RGBA", size, data) for k, (data, size) in pickle.load(open(SRC / "glyphs.pkl", "rb")).items()}
    cell = 100  # font units per game pixel, 8 pixels per em
    order, outlines, widths = [None, " "], [b"", b""], [500, 500]
    for ch in sorted(glyphs):
        g = glyphs[ch]
        px = g.load()
        if ch == "0":  # the game's slashed zero reads as an 8 without its grey shading
            for y, row in enumerate(("...XXXX.", "..XX..XX", "..X...X.", ".XX..XX.", ".X...X..", "XX..XX..", "XXXXX...", "")):
                for x in range(g.width):
                    px[x, y] = (246, 246, 246, 255) if row[x:x + 1] == "X" else (0, 0, 0, 0)
        rects = []
        for y in range(g.height):
            x = 0
            while x < g.width:
                if px[x, y][3] and sum(px[x, y][:3]) > 380:
                    x0 = x
                    while x < g.width and px[x, y][3] and sum(px[x, y][:3]) > 380:
                        x += 1
                    rects.append((x0 * cell, (7 - y) * cell, x * cell, (8 - y) * cell))
                else:
                    x += 1
        ends, pts = [], []
        for x0, y0, x1, y1 in rects:
            pts += [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]  # clockwise
            ends.append(len(pts) - 1)
        data = b""
        if rects:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            data = struct.pack(">hhhhh", len(ends), min(xs), min(ys), max(xs), max(ys))
            data += struct.pack(f">{len(ends)}H", *ends) + struct.pack(">H", 0) + bytes([1] * len(pts))
            for axis in (0, 1):
                last = 0
                for p in pts:
                    data += struct.pack(">h", p[axis] - last)
                    last = p[axis]
            data += b"\0" * (-len(data) % 4)
        order.append(ch)
        outlines.append(data)
        widths.append(max(1, g.width - 1) * cell)
    n = len(order)
    loca, glyf = [0], b""
    for d in outlines:
        glyf += d
        loca.append(len(glyf))
    codes = sorted((ord(c), i) for i, c in enumerate(order) if c)
    segs = [(c, c, (i - c) & 0xFFFF) for c, i in codes] + [(0xFFFF, 0xFFFF, 1)]
    k = len(segs)
    power = 1 << (k.bit_length() - 1)
    sub = struct.pack(">HHHHHHH", 4, 16 + 8 * k, 0, 2 * k, 2 * power, power.bit_length() - 1, 2 * k - 2 * power)
    sub += b"".join(struct.pack(">H", s[1]) for s in segs) + b"\0\0"
    sub += b"".join(struct.pack(">H", s[0]) for s in segs)
    sub += b"".join(struct.pack(">H", s[2]) for s in segs) + b"\0\0" * k
    names = {1: "DKC Menu", 2: "Regular", 3: "DKC Menu", 4: "DKC Menu", 6: "DKCMenu"}
    recs, strings = b"", b""
    for nid, s in names.items():
        b = s.encode("utf-16-be")
        recs += struct.pack(">HHHHHH", 3, 1, 0x409, nid, len(b), len(strings))
        strings += b
    tables = {
        "OS/2": struct.pack(">HhHHHhhhhhhhhhhh10s4I4sHHHhhhHH", 0, 600, 400, 5, 0, *([0] * 11), b"\0" * 10, 1, 0, 0, 0,
                            b"    ", 64, 32, min(0xFFFF, codes[-1][0]), 800, 0, 0, 800, 0),
        "cmap": struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sub,
        "glyf": glyf,
        "head": struct.pack(">IIIIHHqqhhhhHHhhh", 0x00010000, 0x00010000, 0, 0x5F0F3CF5, 3, 800, 0, 0,
                            0, 0, 1000, 800, 0, 8, 2, 1, 0),
        "hhea": struct.pack(">IhhhHhhhhhhhhhhhH", 0x00010000, 800, 0, 0, max(widths), 0, 0, 1000, 1, 0, 0, 0, 0, 0, 0, 0, n),
        "hmtx": b"".join(struct.pack(">Hh", w, 0) for w in widths),
        "loca": struct.pack(f">{n + 1}I", *loca),
        "maxp": struct.pack(">IH13H", 0x00010000, n, 1000, 250, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
        "name": struct.pack(">HHH", 0, len(names), 6 + 12 * len(names)) + recs + strings,
        "post": struct.pack(">IIhhIIIII", 0x00030000, 0, -100, 50, 1, 0, 0, 0, 0),
    }
    num = len(tables)
    power = 1 << (num.bit_length() - 1)
    head = struct.pack(">IHHHH", 0x00010000, num, power * 16, power.bit_length() - 1, num * 16 - power * 16)
    offset, dirs, body = 12 + 16 * num, b"", b""
    for tag in sorted(tables):
        d = tables[tag]
        pad = d + b"\0" * (-len(d) % 4)
        chk = sum(struct.unpack(f">{len(pad) // 4}I", pad)) & 0xFFFFFFFF
        dirs += struct.pack(">4sIII", tag.encode(), chk, offset, len(d))
        body += pad
        offset += len(pad)
    (PACK / "assets/fonts/dkc.ttf").write_bytes(head + dirs + body)


font()
print("ok")
