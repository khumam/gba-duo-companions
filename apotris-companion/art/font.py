"""Builds assets/fonts/Apotris.ttf (the menus' 8 x 8 font) and ApotrisSmall.ttf (the 3 x 5 font of the pause stats)
from the player's own Apotris v3.4.5 ROM. No third-party tools.

    python3 art/font.py [ROM]        (from the pack folder)

Both fonts have 10 font pixels to the em, so `font-size: 10ap` draws one font pixel as one game pixel on a 1 ap grid and
`font-size: 8ap` as four device pixels on the Thor. Shadow pixels are left out: the pack draws them with text-shadow.
The glyphs are Apotris's (akouzoukos, GPL-3.0), see assets/fonts/LICENSE-fonts.txt."""
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "fonts"
ROM = Path(sys.argv[1]) if len(sys.argv) > 1 else \
    HERE.parent.parent / "ROMs" / "Apotris (World) (v3.4.5) (Aftermarket) (Unl).gba"
BIG = 0x7DE9C      # 97 tiles, 8 x 8 4bpp, from ' '; pixel 2 = glyph, 3 = shadow
SMALL = 0x7DDDC    # u16[96] from ' ': bit 15 - (row * 3 + column), bit 0 = one pixel lower
UNIT = 100         # font units per pixel

rom = ROM.read_bytes()


def big_glyph(code):
    """Rows of the 8 x 8 tile; cap height 7, so row 6 sits on the baseline."""
    tile = rom[BIG + (code - 32) * 32: BIG + (code - 31) * 32]
    grid = [[((tile[y * 4 + x // 2] >> (4 * (x & 1))) & 15) == 2 for x in range(8)] for y in range(8)]
    return 8, grid, 7          # advance, rows, rows above the baseline


def small_glyph(code):
    bits = struct.unpack_from("<H", rom, SMALL + (code - 32) * 2)[0]
    rows = [[bool(bits >> (15 - (j * 3 + k)) & 1) for k in range(3)] for j in range(5)]
    if bits & 1:
        rows.insert(0, [False, False, False])     # a descender: the same shape one pixel lower
    return 4, rows, 5


def outline(grid, top):
    """Rectangles (x0, y0, x1, y1) in pixels, y up from the baseline, merging equal runs of neighbouring rows."""
    rects, live = [], {}
    w = len(grid[0])
    for r in range(len(grid) + 1):
        runs = set()
        if r < len(grid):
            c = 0
            while c < w:
                if grid[r][c]:
                    end = c
                    while end < w and grid[r][end]:
                        end += 1
                    runs.add((c, end))
                    c = end
                else:
                    c += 1
        for run in list(live):
            if run not in runs:
                start = live.pop(run)
                rects.append((run[0], top - r, run[1], top - start))
        for run in runs:
            live.setdefault(run, r)
    return rects


def glyph_data(rects):
    if not rects:
        return b"", (0, 0, 0, 0)
    points, ends = [], []
    for x0, y0, x1, y1 in rects:  # clockwise: TrueType's filled direction
        points += [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]
        ends.append(len(points) - 1)
    pts = [(x * UNIT, y * UNIT) for x, y in points]
    box = (min(x for x, _ in pts), min(y for _, y in pts), max(x for x, _ in pts), max(y for _, y in pts))
    out = struct.pack(">hhhhh", len(rects), *box)
    out += b"".join(struct.pack(">H", e) for e in ends) + struct.pack(">H", 0)
    out += bytes([1]) * len(pts)  # every point on the curve, 16-bit deltas
    for axis in (0, 1):
        last = 0
        for p in pts:
            out += struct.pack(">h", p[axis] - last)
            last = p[axis]
    out += b"\0" * (-len(out) % 4)
    return out, box


def cmap(codes):
    segments = []
    for code, gid in codes:
        if segments and code == segments[-1][1] + 1 and gid - code == segments[-1][2]:
            segments[-1][1] = code
        else:
            segments.append([code, code, gid - code])
    segments.append([0xFFFF, 0xFFFF, 1])
    n = len(segments)
    search = 2 * (1 << (n.bit_length() - 1))
    body = struct.pack(">HHHH", n * 2, search, n.bit_length() - 1, n * 2 - search)
    body += b"".join(struct.pack(">H", s[1]) for s in segments) + b"\0\0"
    body += b"".join(struct.pack(">H", s[0]) for s in segments)
    body += b"".join(struct.pack(">H", s[2] & 0xFFFF) for s in segments)
    body += b"\0\0" * n
    sub = struct.pack(">HHH", 4, len(body) + 6, 0) + body
    return struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sub


def names(family):
    records = [(1, family), (2, "Regular"), (3, family), (4, family), (6, family)]
    strings, table = b"", b""
    for nid, value in records:
        raw = value.encode("utf-16-be")
        table += struct.pack(">HHHHHH", 3, 1, 0x409, nid, len(raw), len(strings))
        strings += raw
    return struct.pack(">HHH", 0, len(records), 6 + len(table)) + table + strings


def checksum(data):
    data += b"\0" * (-len(data) % 4)
    return sum(struct.unpack(">%dI" % (len(data) // 4), data)) & 0xFFFFFFFF


def build(family, glyph, ascent):
    chars = [chr(c) for c in range(32, 127)]
    shapes = [(6, [(0, 0, 5, 1), (0, 6, 5, 7), (0, 1, 1, 6), (4, 1, 5, 6)])]  # .notdef
    for c in chars:
        advance, grid, top = glyph(ord(c))
        shapes.append((advance, outline(grid, top)))
    glyf, loca, metrics = b"", [0], b""
    max_points, max_contours = 0, 0
    for advance, rects in shapes:
        data, box = glyph_data(rects)
        glyf += data
        loca.append(len(glyf))
        metrics += struct.pack(">Hh", advance * UNIT, box[0])
        max_points = max(max_points, len(rects) * 4)
        max_contours = max(max_contours, len(rects))
    count = len(shapes)
    widest = max(a for a, _ in shapes) * UNIT
    up, down = ascent * UNIT, -200
    head = struct.pack(">IIIIHHqqhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 0x000B, 1000, 0, 0,
                       0, down, widest, up, 0, 8, 2, 1, 0)
    hhea = struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, up, down, 0, widest, 0, 0, widest, 1, 0, 0, 0, 0, 0, 0, 0, count)
    maxp = struct.pack(">IHHHHHHHHHHHHHH", 0x10000, count, max_points, max_contours, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
    os2 = struct.pack(">HhHHHhhhhhhhhhhh10sIIII4sHHHhhhHHIIhhHHH", 4, 800, 400, 5, 0,
                      650, 600, 0, 75, 650, 600, 0, 350, 50, 250, 0, bytes(10), 1, 0, 0, 0, b"GBAD",
                      0x40, 32, 126, up, down, 0, up, 200,
                      1, 0, ascent * 100 - 200, ascent * 100 - 100, 0, 32, 1)
    tables = {
        "OS/2": os2, "cmap": cmap([(ord(c), i + 1) for i, c in enumerate(chars)]), "glyf": glyf, "head": head,
        "hhea": hhea, "hmtx": metrics, "loca": b"".join(struct.pack(">I", v) for v in loca), "maxp": maxp,
        "name": names(family), "post": struct.pack(">IIhhIIIII", 0x30000, 0, -100, 50, 0, 0, 0, 0, 0),
    }
    n = len(tables)
    search = 16 * (1 << (n.bit_length() - 1))
    directory = struct.pack(">IHHHH", 0x10000, n, search, n.bit_length() - 1, n * 16 - search)
    offset = 12 + 16 * n
    records, blob, head_at = b"", b"", 0
    for tag in sorted(tables):
        data = tables[tag]
        if tag == "head":
            head_at = offset
        records += struct.pack(">4sIII", tag.encode(), checksum(data), offset, len(data))
        data += b"\0" * (-len(data) % 4)
        blob += data
        offset += len(data)
    font = bytearray(directory + records + blob)
    struct.pack_into(">I", font, head_at + 8, (0xB1B0AFBA - checksum(bytes(font))) & 0xFFFFFFFF)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{family}.ttf").write_bytes(bytes(font))
    print(OUT / f"{family}.ttf", len(font), "bytes")


build("Apotris", big_glyph, 8)
build("ApotrisSmall", small_glyph, 6)
(OUT / "LICENSE-fonts.txt").write_text(
    "Apotris.ttf and ApotrisSmall.ttf are the two pixel fonts of the game Apotris by akouzoukos,\n"
    "converted to TrueType from the game's ROM (v3.4.5) by ../../art/font.py.\n"
    "Apotris is free software under the GNU General Public License, version 3 (GPL-3.0).\n"
    "Source code: https://gitea.com/akouzoukos/apotris (source/text.cpp holds both fonts).\n"
    "License text: https://www.gnu.org/licenses/gpl-3.0.html\n"
    "These two files stay under the GPL-3.0.\n")
