"""assets/fonts/BnThin.ttf (descriptions, mail, stats: 1 px stems) and BnBold.ttf (chip names and lists: 2 px stems),
both from the hand drawn skeletons in gameglyphs.py, plus BnSmall.ttf
(glyphs.py's 7 row face, for the figures in the HP and counter boxes). 20 font pixels are one em, so `font-size: 20ap` draws one font
pixel as one game pixel.

    python3 art/font.py"""
import struct
from pathlib import Path

import gameglyphs
import glyphs

OUT = Path(__file__).resolve().parents[1] / "assets" / "fonts"
UNIT = 100  # font units per pixel


# gameglyphs draws these four at their final, heavy width: the thin face needs its own
_THIN = {
    "*": ["....."] * 2 + ["..#..", "#.#.#", ".###.", "..#..", ".###.", "#.#.#", "..#.."],
    "M": ["#...#", "##.##", "##.##", "#.#.#", "#.#.#"] + ["#...#"] * 6,
    "W": ["#...#"] * 6 + ["#.#.#", "#.#.#", "##.##", "##.##", "#...#"],
    "m": ["....."] * 3 + ["##.#."] + ["#.#.#"] * 7,
    "w": ["....."] * 3 + ["#...#"] * 3 + ["#.#.#"] * 4 + [".#.#."],
    "y": ["....."] * 3 + ["#...#"] * 5 + [".#.#."] * 2 + ["..#.."] * 2 + [".#...", "#...."],
}


# the any-code mark in the bold face (gameglyphs draws it as a solid block)
_BOLD = {"*": ["......"] * 2 + ["..##..", "#.##.#", "######", ".####.", "######", "#.##.#", "..##.."] + ["......"] * 5}


def thin_rows(char):
    """The 1 px skeleton of a letter on the same 14 rows as the widened one (x-height starts 3 rows down)."""
    g = gameglyphs
    if char in _THIN:
        return _THIN[char] + ["." * 5] * (14 - len(_THIN[char]))
    if char in g._CAPS:
        return g._CAPS[char] + ["." * len(g._CAPS[char][0])] * (14 - len(g._CAPS[char]))
    if char in g._SMALL:
        w = len(g._SMALL[char][0])
        rows = ["." * w] * 3 + g._SMALL[char]
        return rows + ["." * w] * (14 - len(rows))
    if char in g._FULL:
        w = len(g._FULL[char][0])
        return g._FULL[char] + ["." * w] * (14 - len(g._FULL[char]))
    return list(g.rows(char))


def outline(char, bold, small=False):
    """(advance in pixels, rectangles as (x0, y0, x1, y1) in pixels, y up from the baseline)."""
    if small:
        lines, caps, bold = list(glyphs.rows(char)), 7, 0
    else:
        lines, caps, bold = list(_BOLD.get(char) or gameglyphs.rows(char) if bold else thin_rows(char)), 11, 0
    w = len(lines[0]) + bold
    grid = [[False] * w for _ in lines]
    for r, line in enumerate(lines):
        for c, ink in enumerate(line):
            if ink == "#":
                grid[r][c] = True
                if bold:
                    grid[r][c + 1] = True
    rects, live = [], {}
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
                top = live.pop(run)
                rects.append((run[0], caps - r, run[1], caps - top))
        for run in runs:
            live.setdefault(run, r)
    return w + 1, rects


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


def build(family, bold, small=False):
    chars = sorted(glyphs.CHARS if small else gameglyphs.CHARS, key=ord)
    shapes = [(6, [(0, 0, 5, 1), (0, 12, 5, 13), (0, 1, 1, 12), (4, 1, 5, 12)])]  # .notdef
    shapes += [outline(c, bold, small) for c in chars]
    glyf, loca, metrics = b"", [0], b""
    boxes, max_points, max_contours = [], 0, 0
    for advance, rects in shapes:
        data, box = glyph_data(rects)
        glyf += data
        loca.append(len(glyf))
        metrics += struct.pack(">Hh", advance * UNIT, box[0])
        boxes.append(box)
        max_points = max(max_points, len(rects) * 4)
        max_contours = max(max_contours, len(rects))
    count = len(shapes)
    widest = max(a for a, _ in shapes) * UNIT
    head = struct.pack(">IIIIHHqqhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 0x000B, 2000, 0, 0,
                       0, -400, widest, 1400, 0, 8, 2, 1, 0)
    hhea = struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, 1600, -400, 0, widest, 0, 0, widest, 1, 0, 0, 0, 0, 0, 0, 0, count)
    maxp = struct.pack(">IHHHHHHHHHHHHHH", 0x10000, count, max_points, max_contours, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
    os2 = struct.pack(">HhHHHhhhhhhhhhhh10sIIII4sHHHhhhHHIIhhHHH", 4, 500, 700 if bold else 400, 5, 0,
                      1300, 1200, 0, 150, 1300, 1200, 0, 700, 100, 500, 0, bytes(10), 1, 0, 0, 0, b"GBAD",
                      0x20 if bold else 0x40, ord(chars[0]), min(ord(chars[-1]), 0xFFFF), 1600, -400, 0, 1600, 400,
                      1, 0, 1000, 1400, 0, 32, 1)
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


build("BnThin", False)
build("BnBold", True)
build("BnSmall", False, small=True)
