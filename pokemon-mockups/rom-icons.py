#!/usr/bin/env python3
"""Cuts item icons out of Gen-3 ROMs into the packs (assets/items/<id>.png, 24x24, game sprites only).
    python3 -I pokemon-mockups/rom-icons.py            (from gbaduo-companions)
Table per ROM was found with pokemon-mockups/find-item-table.py: 8-byte entries {LZ77 24x24 4bpp tiles, LZ77 palette}, index = item id.
Entries equal to item 0's "?" picture, or that do not decode, are skipped. Writes pokemon-mockups/icon-ids-<pack>.json."""
import json, os, struct, sys
sys.path.insert(0, "skill/tools/harness")
from lz77 import lz77
from PIL import Image

PACKS = {  # pack: (rom, table offset, entries)
    "pokemon-firered-companion":    ("Pokemon - FireRed Version (USA, Europe) (Rev 1).gba", 0x3D4304, 376),
    "pokemon-leafgreen-companion":  ("Pokemon - LeafGreen Version (USA, Europe) (Rev 1).gba", 0x3D4140, 376),
    "pokemon-unbound-companion":    ("Pokemon - Unbound (Subset - Professor Oak Challenge).gba", 0x25A554, 728),
    "pokemon-monomyth-companion":   ("Pokemon Monomyth.gba", 0xAAFA00, 448),
}

def pal16(raw):
    return [((v & 31) * 255 // 31, ((v >> 5) & 31) * 255 // 31, ((v >> 10) & 31) * 255 // 31) for v in struct.unpack("<16H", raw[:32])]

def tiles(t, pl, w=24, h=24):
    im = Image.new("RGBA", (w, h))
    cw = w // 8
    for ci in range(cw * (h // 8)):
        tile = t[ci * 32:(ci + 1) * 32]
        tx, ty = ci % cw, ci // cw
        for y in range(8):
            for x in range(8):
                b = tile[y * 4 + x // 2]
                c = (b >> 4) if x & 1 else b & 15
                if c: im.putpixel((tx * 8 + x, ty * 8 + y), pl[c] + (255,))
    return im

for pack, (rn, base, count) in PACKS.items():
    rom = open("ROMs/" + rn, "rb").read(); N = len(rom)
    def lz(p, lim):
        return lz77(rom, p - 0x08000000, lim) if 0x08000000 <= p < 0x08000000 + N else None
    out = os.path.join(pack, "assets", "items"); os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith(".png"): os.remove(os.path.join(out, f))
    q = lz(struct.unpack_from("<I", rom, base)[0], 0x200)
    ids = []
    for i in range(1, count):
        a, b = struct.unpack_from("<II", rom, base + i * 8)
        t, p = lz(a, 0x200), lz(b, 0x100)
        if not t or not p or len(t) < 288 or t == q: continue
        tiles(t, pal16(p)).save(os.path.join(out, "%d.png" % i)); ids.append(i)
    json.dump(ids, open("pokemon-mockups/icon-ids-%s.json" % pack, "w"))
    print(pack, len(ids), "of", count - 1)

# ---- Kanto badges (FireRed, LeafGreen): trainer-card tiles, 128x16, grey indices 1-4, outline 15; colours tinted by hand ------
BADGE_TILES = {"pokemon-firered-companion": ("Pokemon - FireRed Version (USA, Europe) (Rev 1).gba", 0x3CD658),
               "pokemon-leafgreen-companion": ("Pokemon - LeafGreen Version (USA, Europe) (Rev 1).gba", 0x3CD494)}
H = lambda s: tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))
PAIRS = [("#c0b090", "#7a6a50"), ("#58b0f8", "#2060c0"), ("#f8e040", "#c09010"), ("#68d8c0", "#28907f"),
         ("#f890c0", "#b04078"), ("#f8b048", "#c06818"), ("#f86048", "#b02818"), ("#90d058", "#488028")]
mix = lambda a, b, k: tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3))
for pack, (rn, off) in BADGE_TILES.items():
    rom = open("ROMs/" + rn, "rb").read()
    t = lz77(rom, off, 0x500)
    out = os.path.join(pack, "assets", "ui")
    for b in range(8):
        lo, hi = H(PAIRS[b][0]), H(PAIRS[b][1])
        ramp = {1: mix(lo, (255, 255, 255), .45), 2: lo, 3: mix(lo, hi, .6), 4: hi, 15: (30, 26, 38)}
        im = Image.new("RGBA", (16, 16))
        for ty in range(2):
            for tx in range(2):
                tile = t[(ty * 16 + b * 2 + tx) * 32:][:32]
                for y in range(8):
                    for x in range(8):
                        v = tile[y * 4 + x // 2]; c = (v >> 4) if x & 1 else v & 15
                        if c in ramp: im.putpixel((tx * 8 + x, ty * 8 + y), ramp[c] + (255,))
        im.save(os.path.join(out, "badge%d.png" % (b + 1)))
    print(pack, "badges 8")

# ---- Ruby, Sapphire, Light Platinum badges: raw (uncompressed) 128x16 4bpp tiles in the trainer-card data, found by tracing
# the trainer card's VRAM in the mGBA harness (gfxfind). Palette bank beside them: grey indices 1-4, colour pairs 5-14, outline 15.
RS_BADGES = {"pokemon-ruby-companion": ("Pokemon - Ruby Version (USA, Europe).gba", 0x3B5AB8, 0x3B5F2C),
             "pokemon-sapphire-companion": ("Pokemon - Sapphire Version (USA, Europe).gba", 0x3B5B10, 0x3B5F84),
             "pokemon-light-platinum-companion": ("Pokemon - Light Platinum (U).gba", 0x3B5AB8, 0x3B5F2C)}
for pack, (rn, toff, poff) in RS_BADGES.items():
    rom = open("ROMs/" + rn, "rb").read()
    t = rom[toff:toff + 0x400]
    pl = pal16(rom[poff:poff + 32])
    pairs = [None, (pl[5], pl[6]), (pl[9], pl[10]), (pl[6], pl[5]), None, (pl[7], pl[8]), (pl[11], pl[12]), (pl[13], pl[8])]
    out = os.path.join(pack, "assets", "ui")
    for b in range(8):
        ramp = {1: pl[1], 2: pl[2], 3: pl[3], 4: pl[4]}
        if pairs[b]:
            lo, hi = pairs[b]
            ramp = {1: mix(lo, (255, 255, 255), .45), 2: lo, 3: mix(lo, hi, .6), 4: hi}
        ramp[15] = (30, 26, 38)
        im = Image.new("RGBA", (16, 16))
        for ty in range(2):
            for tx in range(2):
                tile = t[(ty * 16 + b * 2 + tx) * 32:][:32]
                for y in range(8):
                    for x in range(8):
                        v = tile[y * 4 + x // 2]; c = (v >> 4) if x & 1 else v & 15
                        if c in ramp: im.putpixel((tx * 8 + x, ty * 8 + y), ramp[c] + (255,))
        im.save(os.path.join(out, "badge%d.png" % (b + 1)))
    print(pack, "badges 8")
