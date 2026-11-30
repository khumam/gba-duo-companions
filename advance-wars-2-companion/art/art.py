#!/usr/bin/env python3
"""Builds the Advance Wars 2 companion's images from the game's own screens (art/ref/, captured with the harness from the
player's US ROM) and the ROM's own palettes:

  * unit icons: cut from the Build list (ground units; art/ref/build-*.png). Air and sea units are not on the Versus base
    list, so their orange icons come from the Advance Wars 1 pack (same sprites) snapped to AW2's Orange Star palette.
    Every icon is then recoloured per army with the five unit palettes the ROM holds (Orange Star, Blue Moon, Green
    Earth, Yellow Comet, Black Hole: US 0x0810E6E0, 32 bytes apart), index for index.
  * terrain tiles: drawn from the ROM metatile table (US 0x080BFBC4) over a VRAM capture of the field (art/ref/field.*);
    city / HQ / base cut from the field screenshot (they live on another layer); airport, port and reef are AW1 stand-ins.
  * the yellow arrow cursor, the map-menu icons (CO, Intel) and the Intel sub-menu icons (Status, Unit, Rules).

    python3 art/art.py        (needs ../../ROM: pass the US ROM with --rom, default ~/Downloads/rom/...)"""
import argparse
import os
import struct
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
REF = os.path.join(here, "ref")
OUT = os.path.join(here, "..", "assets")
ap = argparse.ArgumentParser()
ap.add_argument("--rom", default=os.path.expanduser("~/Downloads/rom/Advance Wars 2 - Black Hole Rising (USA).gba"))
args = ap.parse_args()
rom = open(args.rom, "rb").read()


def save(im, *p):
    path = os.path.join(OUT, *p)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)


def shot(name):    # a 3x harness screenshot back at 1x
    return Image.open(os.path.join(REF, name)).convert("RGB").resize((240, 160), Image.NEAREST)


def c555(v):
    return ((v & 31) << 3, ((v >> 5) & 31) << 3, ((v >> 10) & 31) << 3)


# ---- army palettes from the ROM ---------------------------------------------------------------------------------------------------
PAL_AT = 0x10E6E0
ARMIES = ["orange", "blue", "green", "yellow", "black"]
PALS = [[c555(struct.unpack_from("<H", rom, PAL_AT + 32 * a + 2 * i)[0]) for i in range(16)] for a in range(5)]
OS = PALS[0]


def nearest(c, pal, skip=(0, 14)):
    best, bi = None, 0
    for i, p in enumerate(pal):
        if i in skip:
            continue
        d = sum((x - y) ** 2 for x, y in zip(c, p))
        if best is None or d < best:
            best, bi = d, i
    return bi


def to_index(im, bg):
    """an RGBA icon -> palette indices (None = transparent)"""
    w, h = im.size
    px = im.load()
    out = []
    for y in range(h):
        row = []
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0 or (r, g, b) in bg:
                row.append(None)
            else:
                row.append(nearest((r, g, b), OS))
        out.append(row)
    return out


def paint(idx, pal, size=18):
    h, w = len(idx), len(idx[0])
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ox, oy = (size - w) // 2, size - h - 1 if h < size else 0
    for y in range(h):
        for x in range(w):
            i = idx[y][x]
            if i is not None:
                im.putpixel((ox + x, oy + y), pal[i] + (255,))
    return im


def trim(idx):
    rows = [y for y, r in enumerate(idx) if any(v is not None for v in r)]
    cols = [x for x in range(len(idx[0])) if any(r[x] is not None for r in idx)]
    return [r[cols[0]:cols[-1] + 1] for r in idx[rows[0]:rows[-1] + 1]]


# ---- unit icons ----------------------------------------------------------------------------------------------------------------
PAPER = {(0xff, 0xef, 0xef), (0xf7, 0xef, 0xe7), (0xff, 0xe7, 0xd6), (0xff, 0xff, 0xff)}
ROWS = {  # file, row (0 = first list row at y 40), name
    "infantry": ("build-1.png", 0), "mech": ("build-1.png", 1), "recon": ("build-1.png", 2), "tank": ("build-1.png", 3),
    "md-tank": ("build-1.png", 4), "neotank": ("build-1.png", 5), "apc": ("build-1.png", 6),
    "artillery": ("build-2.png", 5), "rockets": ("build-2.png", 6), "anti-air": ("build-3.png", 5), "missiles": ("build-3.png", 6),
}
icons = {}
for name, (f, row) in ROWS.items():
    cut = shot(f).crop((16, 40 + 16 * row, 32, 56 + 16 * row)).convert("RGBA")
    # white is part of the sprites (eyes, shine) but also the row's paper: keep white only inside the black outline
    idx = to_index(cut, PAPER - {(0xff, 0xff, 0xff)})
    icons[name] = trim(idx)
for name in ["fighter", "bomber", "b-copter", "t-copter", "battleship", "cruiser", "lander", "sub"]:
    im = Image.open(os.path.join(REF, "aw1", name + "-orange.png")).convert("RGBA")
    icons[name] = trim(to_index(im, set()))

for name, idx in icons.items():
    for a, slug in enumerate(ARMIES):
        save(paint(idx, PALS[a]), "units", "%s-%s.png" % (name, slug))

# ---- terrain from the ROM metatiles + a VRAM capture ------------------------------------------------------------------------------
META = 0xBFBC4
vram = open(os.path.join(REF, "field.vram"), "rb").read()
pal = open(os.path.join(REF, "field.pal"), "rb").read()


def metatile(m):
    im = Image.new("RGBA", (16, 16))
    for k in range(4):
        e = struct.unpack_from("<H", rom, META + 8 * m + 2 * k)[0]
        t, hf, vf, pb = e & 0x3FF, (e >> 10) & 1, (e >> 11) & 1, e >> 12
        for y in range(8):
            for x in range(8):
                b = vram[0x8000 + t * 32 + y * 4 + x // 2]
                c = (b >> ((x & 1) * 4)) & 15
                col = c555(struct.unpack_from("<H", pal, 2 * (pb * 16 + c))[0])
                im.putpixel(((k % 2) * 8 + (7 - x if hf else x), (k // 2) * 8 + (7 - y if vf else y)), col + (255,))
    return im


for name, m in {"plain": 0x01, "mountain": 0x02, "wood": 0x24, "road": 0x40, "river": 0x0C, "bridge": 0x13, "shoal": 0x10,
                "sea": 0x2A, "pipe": 0x142, "reef": 0x168}.items():
    save(metatile(m), "terrain", name + ".png")

# buildings live on another background: cut them from the field screenshot (Bean Island, day 1), 16 x 16 cells
field = shot("field-crater.png")       # Crater Isle, day 1, no scroll
LIME = {(0xc6, 0xe7, 0x31), (0xde, 0xef, 0x21), (0x31, 0x63, 0x94), (0xff, 0xff, 0x6b), (0x9c, 0xb5, 0x7b)}   # + the map cursor's brackets


SEA = {p[:3] for p in metatile(0x2A).getdata()} | {p[:3] for p in metatile(0x01).getdata()}


def building(x, y, h=1):
    """cell (x, y) of the visible field plus h-1 cells above it (roofs reach up); lime = transparent"""
    im = field.crop((x * 16, (y - h + 1) * 16, x * 16 + 16, y * 16 + 16)).convert("RGBA")
    px = im.load()
    for j in range(im.height):
        for i in range(im.width):
            if px[i, j][:3] in LIME or px[i, j][:3] in SEA:
                px[i, j] = (0, 0, 0, 0)
    out = Image.new("RGBA", (16, 16 * h), (0, 0, 0, 0))
    out.alpha_composite(im)
    return out


for name, (x, y) in {"city": (2, 4), "hq": (5, 2), "base": (3, 4)}.items():
    save(building(x, y, 2).resize((16, 32)), "terrain", name + "-tall.png")
    save(building(x, y, 2).crop((0, 8, 16, 32)).resize((16, 24)), "terrain", name + ".png")
for name in ("airport", "port"):
    Image.open(os.path.join(REF, "aw1", name + ".png")).save(os.path.join(OUT, "terrain", name + ".png"))

# ---- cursor and menu icons -----------------------------------------------------------------------------------------------------
menu = shot("map-menu.png")
KEEP = {(0xff, 0xff, 0xff), (0x9c, 0xb5, 0x7b), (0x31, 0x63, 0x94), (0xff, 0xff, 0x6b), (0xc6, 0xce, 0xc6)}
arrow = menu.crop((152, 16, 168, 32)).convert("RGBA")
px = arrow.load()
for j in range(16):
    for i in range(16):
        if px[i, j][:3] not in KEEP or i >= 10 and px[i, j][:3] == (0xff, 0xff, 0xff) and i > 13:
            px[i, j] = (0, 0, 0, 0)
arrow = arrow.crop((1, 1, 16, 15))
save(arrow, "ui", "arrow.png")


def icon(im, x, y):
    c = im.crop((x, y, x + 16, y + 15)).convert("RGBA")
    p = c.load()
    for j in range(c.height):
        for i in range(c.width):
            if p[i, j][:3] in PAPER - {(0xff, 0xff, 0xff)}:
                p[i, j] = (0, 0, 0, 0)
    return c


save(icon(menu, 168, 16), "ui", "menu-co.png")
save(icon(menu, 168, 32), "ui", "menu-intel.png")
intel = shot("intel-menu.png")
save(icon(intel, 168, 32), "ui", "menu-unit.png")
save(icon(intel, 168, 48), "ui", "menu-rules.png")
print("ok", len(icons), "units")

# ---- army crates, coin, unit-count and map glyphs: the AW1 pack's cuts of the same game art; Black Hole = the orange crate in
# the Black Hole unit palette's purples ------------------------------------------------------------------------------------------
import shutil
for f in ("crate-orange", "crate-blue", "crate-green", "crate-yellow", "units", "coin", "tab-map"):
    shutil.copy(os.path.join(REF, "aw1", "ui", f + ".png"), os.path.join(OUT, "ui", f + ".png"))
crate = Image.open(os.path.join(REF, "aw1", "ui", "crate-orange.png")).convert("RGBA")
p = crate.load()
for j in range(crate.height):
    for i in range(crate.width):
        r, g, b, a = p[i, j]
        if a and not (r == g == b) and r > g + 30:          # the orange / red parts -> Black Hole purples by brightness
            v = (r + g + b) // 3
            p[i, j] = (min(255, v // 2 + 40), min(255, v // 3 + 20), min(255, v // 2 + 70), a)
crate.save(os.path.join(OUT, "ui", "crate-black.png"))

# DEF / meter stars in the game's HUD colours (white star, dark outline; small = CO Power, big = Super)
def star(w, fill):
    rows = {7: ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."],
            9: ["....#....", "...###...", "...###...", "#########", ".#######.", "..#####..", "..##.##..", ".##...##.", ".#.....#."]}[w]
    im = Image.new("RGBA", (w + 2, len(rows) + 2), (0, 0, 0, 0)); q = im.load()
    on = {(i, j) for j, r in enumerate(rows) for i, ch in enumerate(r) if ch == "#"}
    for (i, j) in on:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if (i + dx, j + dy) not in on: q[i + dx + 1, j + dy + 1] = (0x10, 0x18, 0x40, 255)
    for (i, j) in on: q[i + 1, j + 1] = fill + (255,)
    return im
for w, tag in ((7, "s"), (9, "b")):
    save(star(w, (255, 255, 255)), "ui", "star-%s-on.png" % tag)
    save(star(w, (0xff, 0xd8, 0x30)), "ui", "star-%s-gold.png" % tag)
    save(star(w, (0xc6, 0xce, 0xd6)), "ui", "star-%s-off.png" % tag)
print("ui ok")
