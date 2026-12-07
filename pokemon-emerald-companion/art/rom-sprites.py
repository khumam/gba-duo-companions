#!/usr/bin/env python3
"""Cuts every UI sprite of the Emerald pack out of the player's ROM (all icons must be game sprites).
    python3 -I art/rom-sprites.py "<emerald.gba>"      (from the pack folder; writes assets/items, assets/ui)
Item icons: gItemIconTable at 0x614410, 8-byte entries {LZ77 24x24 4bpp tiles, LZ77 palette}, index = item id.
"""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "skill", "tools", "harness"))
from lz77 import lz77
from PIL import Image

rom = open(sys.argv[1], "rb").read()
N = len(rom)
here = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(here, "..", "assets")

def lz(p, limit=0x4000):
    if not (0x08000000 <= p < 0x08000000 + N): return None
    return lz77(rom, p - 0x08000000, limit)

def pal16(raw, n=16):
    return [((v & 31) * 255 // 31, ((v >> 5) & 31) * 255 // 31, ((v >> 10) & 31) * 255 // 31) for v in struct.unpack("<%dH" % n, raw[:n * 2])]

def tiles(t, pl, w, h, order=None):
    """4bpp tiles in raster order of 8x8 cells -> RGBA image (colour 0 transparent)."""
    im = Image.new("RGBA", (w, h))
    cw = w // 8
    for ci in range((w // 8) * (h // 8)):
        tile = t[ci * 32:(ci + 1) * 32]
        if len(tile) < 32: break
        tx, ty = ci % cw, ci // cw
        for y in range(8):
            for x in range(8):
                b = tile[y * 4 + x // 2]
                c = (b >> 4) if x & 1 else b & 15
                if c: im.putpixel((tx * 8 + x, ty * 8 + y), pl[c] + (255,))
    return im

def items():
    out = os.path.join(A, "items"); os.makedirs(out, exist_ok=True)
    n = 0
    a0, _ = struct.unpack_from("<II", rom, 0x614410)
    q = lz(a0)                       # item 0's picture is the "?" the game shows for unused ids: never shipped
    for f in os.listdir(out):
        if f.endswith(".png"): os.remove(os.path.join(out, f))
    for i in range(1, 377):
        a, b = struct.unpack_from("<II", rom, 0x614410 + i * 8)
        t, p = lz(a), lz(b, 0x100)
        if not t or not p or len(t) < 288 or t == q: continue
        tiles(t, pal16(p), 24, 24).save(os.path.join(out, "%d.png" % i)); n += 1
    print("items", n)

def badges():
    """The eight gym badges: gTrainerCardBadges tiles (LZ77 at 0x56F5CC, 128x16, grey indices 1-4, outline 15) with the
    palette the game keeps beside them at 0x56F4EC (indices 5-14 hold the colour pairs the badges take on)."""
    t = lz(0x08000000 + 0x56F5CC)
    pl = pal16(rom[0x56F4EC:0x56F4EC + 32])
    # colour pair (light, dark) for each badge, from that palette: grey, orange, gold, red, grey, sky, purple, blue
    pairs = [None, (pl[5], pl[6]), (pl[9], pl[10]), (pl[6], pl[5]), None, (pl[7], pl[8]), (pl[11], pl[12]), (pl[13], pl[8])]
    mix = lambda a, b, k: tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3))
    out = os.path.join(A, "ui"); os.makedirs(out, exist_ok=True)
    for b in range(8):
        ramp = {1: pl[1], 2: pl[2], 3: pl[3], 4: pl[4]}
        if pairs[b]:
            lo, hi = pairs[b]
            ramp = {1: mix(lo, (255, 255, 255), .45), 2: lo, 3: mix(lo, hi, .6), 4: hi}
        ramp[15] = pl[15]
        im = Image.new("RGBA", (16, 16))
        for ty in range(2):
            for tx in range(2):
                ci = ty * 16 + b * 2 + tx
                tile = t[ci * 32:(ci + 1) * 32]
                for y in range(8):
                    for x in range(8):
                        v = tile[y * 4 + x // 2]
                        c = (v >> 4) if x & 1 else v & 15
                        if c in ramp: im.putpixel((tx * 8 + x, ty * 8 + y), ramp[c] + (255,))
        im.save(os.path.join(out, "badge%d.png" % (b + 1)))
    print("badges 8")


if __name__ == "__main__":
    items()
    badges()
