#!/usr/bin/env python3
"""Renders the gfx.decode calls recorded by run.lua ("gfxmock:decode?..." keys) from the ROM into PNGs and rewrites
the preview JSON to point at them, so preview-pack.sh shows the game's real portraits / icons.

    python3 -I skills/tools/packkit/gfxmock.py ROM PACK_DIR/preview-data.json [--ram DUMP.bin --vram PREFIX]

--ram / --vram (play.py dump:NAME / vram:NAME) let it draw pictures read from EWRAM, VRAM and palette RAM (a layered
gfx.tilemap of a Battle Network area).

PNGs go to PACK_DIR/assets/_preview/ (`asset:` paths resolve under assets/); keep it out of the release zip. Only `decode` is drawn (4bpp tiles
row by row, colour 0 transparent, optional LZ77) and `sprite` (parts in 1D OBJ order: each part's tiles run left to
right, top to bottom from part.tile; bank picks palette + 32*bank; flips) and `tilemap` (u16 map entries: tile, flips,
bank; `opaque`; raw only, no lz77); other gfx calls are left as they are.
`tiles` / `palette` given to gfx.* as byte strings (app 1.0.5+) arrive as "hex:..." and are drawn from those bytes.
"""
import hashlib
import json
import os
import struct
import sys

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "harness"))
from lz77 import lz77  # noqa: E402

rom = open(sys.argv[1], "rb").read()
path = sys.argv[2]
_opt = {sys.argv[i]: sys.argv[i + 1] for i in range(3, len(sys.argv) - 1, 2)}
ram = open(_opt["--ram"], "rb").read() if "--ram" in _opt else b""
vram = open(_opt["--vram"] + ".vram", "rb").read() if "--vram" in _opt else b""
pram = open(_opt["--vram"] + ".pal", "rb").read() if "--vram" in _opt else b""


def bus(addr, n):
    """n bytes from the GBA bus as the mock knows it: ROM, EWRAM / IWRAM (a play.py dump), VRAM, palette RAM."""
    for lo, src, off in ((0x08000000, rom, 0), (0x02000000, ram, 0x8000), (0x03000000, ram, 0), (0x06000000, vram, 0),
                         (0x05000000, pram, 0)):
        if lo <= addr < lo + 0x2000000:
            o = addr - lo + off
            return src[o:o + n].ljust(n, b"\0")
    return b"\0" * n
pack = os.path.dirname(os.path.abspath(path))
outdir = os.path.join(pack, "assets", "_preview")
os.makedirs(outdir, exist_ok=True)
R = lambda a: a - 0x08000000  # noqa: E731
done = {}


def blob(v):
    """A "hex:..." argument (bytes the pack passed as a string), or None for an address."""
    return bytes.fromhex(v[4:]) if v.startswith("hex:") else None


def decode(args):
    w, h = int(args["width"]), int(args["height"])
    tb, pb = blob(args["tiles"]), blob(args["palette"])
    if tb is not None:
        data = tb
    else:
        tiles = int(args["tiles"])
        data = lz77(rom, R(tiles), 0x100000) if args.get("lz77") == "1" else rom[R(tiles):R(tiles) + w * h // 2]
    src, at = (pb, 0) if pb is not None else (rom, R(int(args["palette"])))
    cols = []
    for i in range(16):
        c = struct.unpack_from("<H", src, at + 2 * i)[0]
        cols.append(((c & 31) * 255 // 31, ((c >> 5) & 31) * 255 // 31, ((c >> 10) & 31) * 255 // 31, 255))
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    tw = w // 8
    for t in range(min(len(data or b"") // 32, tw * (h // 8))):
        for y in range(8):
            for x in range(8):
                v = (data[t * 32 + y * 4 + x // 2] >> ((x & 1) * 4)) & 15
                if v:
                    px[(t % tw) * 8 + x, (t // tw) * 8 + y] = cols[v]
    return im


def palette(addr, src=None):
    cols = []
    for i in range(16):
        c = struct.unpack_from("<H", src if src is not None else rom, (addr if src is not None else R(addr)) + 2 * i)[0]
        cols.append(((c & 31) * 255 // 31, ((c >> 5) & 31) * 255 // 31, ((c >> 10) & 31) * 255 // 31, 255))
    return cols


def sprite(args):
    tb, pb = blob(args["tiles"]), blob(args["palette"])
    tiles = 0 if tb is not None else int(args["tiles"])
    pal = 0 if pb is not None else int(args["palette"])
    im = Image.new("RGBA", (int(args["width"]), int(args["height"])), (0, 0, 0, 0))
    px = im.load()
    for part in filter(None, args.get("parts", "").split(";")):
        x0, y0, w, h, t0, bank, hf, vf = (int(n) for n in part.split(","))
        cols = palette(pal + 32 * bank, pb)
        tw = w // 8
        for t in range(tw * (h // 8)):
            src = tb if tb is not None else rom
            base = (0 if tb is not None else R(tiles)) + (t0 + t) * 32
            for y in range(8):
                for x in range(8):
                    i = base + y * 4 + x // 2
                    v = (src[i] >> ((x & 1) * 4)) & 15 if i < len(src) else 0
                    if not v:
                        continue
                    sx, sy = (t % tw) * 8 + x, (t // tw) * 8 + y
                    if hf:
                        sx = w - 1 - sx
                    if vf:
                        sy = h - 1 - sy
                    if 0 <= x0 + sx < im.width and 0 <= y0 + sy < im.height and not px[x0 + sx, y0 + sy][3]:
                        px[x0 + sx, y0 + sy] = cols[v]   # as in the app: an earlier part is drawn over a later one
    return im


def tilemap(args):
    """gfx.tilemap: [map] u16 entries (stride per row) placing 4bpp [tiles] with their palette bank, from (x, y)."""
    w, h = int(args["width"]), int(args["height"])
    stride, x0, y0 = int(args.get("stride", 32)), int(args.get("x", 0)), int(args.get("y", 0))
    opaque = args.get("opaque") == "1"
    tb, pb, mb = blob(args["tiles"]), blob(args["palette"]), blob(args["map"])
    tsrc, tat = (tb, 0) if tb is not None else (rom, R(int(args["tiles"])))
    msrc, mat = (mb, 0) if mb is not None else (rom, R(int(args["map"])))
    pals = [palette((0 if pb is not None else int(args["palette"])) + 32 * b, pb) if pb is None or len(pb) >= 32 * (b + 1)
            else [(0, 0, 0, 255)] * 16 for b in range(16)]
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for ty in range(h // 8):
        for tx in range(w // 8):
            o = mat + ((y0 + ty) * stride + x0 + tx) * 2
            e = struct.unpack_from("<H", msrc, o)[0] if o + 2 <= len(msrc) else 0
            tile, hf, vf, cols = e & 0x3FF, e >> 10 & 1, e >> 11 & 1, pals[e >> 12]
            for y in range(8):
                for x in range(8):
                    sx, sy = (7 - x if hf else x), (7 - y if vf else y)
                    i = tat + tile * 32 + sy * 4 + sx // 2
                    v = (tsrc[i] >> ((sx & 1) * 4)) & 15 if i < len(tsrc) else 0
                    if v or opaque:
                        px[tx * 8 + x, ty * 8 + y] = cols[v]
    return im

def tilemap_layers(args):
    """gfx.tilemap{layers=..., scale}: each layer drawn full size (tiles pasted with flips), stacked bottom first,
    then shrunk with a box filter like the app (clear where under half the block is drawn)."""
    from PIL import Image as I
    w, h, sc = int(args["width"]), int(args["height"]), int(args.get("scale", 1))
    x0, y0 = int(args.get("x", 0)), int(args.get("y", 0))
    canvas = I.new("RGBA", (w, h), (0, 0, 0, 0))
    for spec in args["layers"].split(";"):
        fields = spec.split(",")
        t, m, p, stride, lx, ly, opq = fields[:7]
        bpp = int(fields[7]) if len(fields) > 7 else 4   # 8: 256-colour tiles (app 1.0.7+), palette bank bits ignored
        stride, lx, ly, opq = int(stride), int(lx), int(ly), opq == "1"

        def src(v, n):   # an address on the mock bus, or "hex:" bytes the pack passed as a string
            if v.startswith("hex:"):
                return bytes.fromhex(v[4:]).ljust(n, b"\0")
            return bus(int(v), n)
        tiles = src(t, 1024 * (64 if bpp == 8 else 32))
        palraw = src(p, 512)
        pals = [[struct.unpack_from("<H", palraw, b * 32 + i * 2)[0] for i in range(16)] for b in range(16)]
        rows = y0 + ly + h // 8
        mp = src(m, rows * stride * 2)
        cache = {}
        layer = I.new("RGBA", (w, h), (0, 0, 0, 0))
        for cy in range(h // 8):
            for cx in range(w // 8):
                mx, my = x0 + lx + cx, y0 + ly + cy
                if mx < 0 or my < 0 or mx >= stride:
                    continue
                e = struct.unpack_from("<H", mp, (my * stride + mx) * 2)[0]
                key = (e, opq)
                if key not in cache:
                    tile = I.new("RGBA", (8, 8), (0, 0, 0, 0))
                    tp = tile.load()
                    pal = pals[e >> 12]
                    for yy in range(8):
                        for xx in range(8):
                            if bpp == 8:
                                v = tiles[(e & 0x3FF) * 64 + yy * 8 + xx]
                                c = pals[v >> 4][v & 15]
                            else:
                                v = (tiles[(e & 0x3FF) * 32 + yy * 4 + xx // 2] >> ((xx & 1) * 4)) & 15
                                c = pal[v]
                            if v or opq:
                                tp[xx, yy] = ((c & 31) << 3, ((c >> 5) & 31) << 3, ((c >> 10) & 31) << 3, 255)
                    if e >> 10 & 1:
                        tile = tile.transpose(I.FLIP_LEFT_RIGHT)
                    if e >> 11 & 1:
                        tile = tile.transpose(I.FLIP_TOP_BOTTOM)
                    cache[key] = tile
                layer.paste(cache[key], (cx * 8, cy * 8))
        canvas = I.alpha_composite(canvas, layer)
    if sc > 1:
        canvas = canvas.resize(((w + sc - 1) // sc, (h + sc - 1) // sc), I.BOX)
        px = canvas.load()
        for yy in range(canvas.height):
            for xx in range(canvas.width):
                r, g, b, a = px[xx, yy]
                px[xx, yy] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return canvas

def fix(v):
    if isinstance(v, dict):
        return {k: fix(x) for k, x in v.items()}
    if isinstance(v, list):
        return [fix(x) for x in v]
    if isinstance(v, str) and v.startswith(("gfxmock:decode?", "gfxmock:sprite?", "gfxmock:tilemap?")):
        if v not in done:
            args = dict(kv.split("=", 1) for kv in v.split("?", 1)[1].split("&") if kv)
            name = hashlib.md5(v.encode()).hexdigest()[:12] + ".png"
            try:
                fn = sprite if v.startswith("gfxmock:sprite?") else decode
                if v.startswith("gfxmock:tilemap?"):
                    fn = tilemap_layers if "layers" in args else tilemap
                fn(args).save(os.path.join(outdir, name))
                done[v] = "asset:_preview/" + name
            except Exception as e:  # noqa: BLE001
                print("skip", v, e)
                done[v] = v
        return done[v]
    return v


data = json.load(open(path))
json.dump(fix(data), open(path, "w"), indent=1)
print(f"{len(done)} images -> {outdir}")
