"""Draws the pack's art: Battle Network 5 Team Colonel's PET screens (lime frame, title plate, waffle ground, khaki
panels, chip card), redrawn in code in the colours sampled from the game's menus (art/ref/). Nothing here is cut
from the game.

    python3 art/ui.py        (from the pack folder; needs Pillow)

assets/ui/bg-<page>.png   248 x 216 page backgrounds with their static windows and labels
assets/ui/tab-*.png       the rail's plates with their icons (off / on), gear-*.png
assets/ui/cursor.png, etag.png, el-*.png, ncline.png
"""
from pathlib import Path

from PIL import Image, ImageDraw

import gameglyphs
import glyphs
from geometry import *  # noqa: F401,F403

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


LIME, LIME_L, LIME_D = hx("#8cc618"), hx("#bde77b"), hx("#639442")
DARK, DARK2, GRAY = hx("#424242"), hx("#313131"), hx("#5a5a5a")
KHAKI, KHAKI_L, KHAKI_D = hx("#9c947b"), hx("#bdb59c"), hx("#736b63")
WHITE, INK, SHADE = hx("#f7fff7"), hx("#292931"), hx("#000000")
CARD_F, CARD_L, CARD_D, CARD_E = hx("#dedeee"), hx("#f7f7f7"), hx("#adb5c6"), hx("#4a6b84")
GOLD, GOLD_D = hx("#fff784"), hx("#bd9442")
ORANGE, ORANGE_L, ORANGE_D = hx("#ffad10"), hx("#ffe75a"), hx("#c66300")
BLUE = hx("#5284ff")


def pixel_text(d, x, y, s, fill=WHITE, shadow=LIME_D, adv=8, table=None):
    """Title lettering: the 7 row face with 2 px stems on the game's 8 px advance. y is the top row."""
    for c in s:
        g = glyphs.rows(c)
        for colour, o in ((shadow, 1), (fill, 0)):
            for j, line in enumerate(g):
                for i, ink in enumerate(line):
                    if ink == "#":
                        d.point((x + i + o, y + j + o), fill=colour)
                        d.point((x + i + 1 + o, y + j + o), fill=colour)
        x += max(adv, len(g[0]) + 2) if c != " " else 6
    return x


def text_width(s, adv=8):
    return sum(max(adv, len(glyphs.rows(c)[0]) + 2) if c != " " else 6 for c in s)


def thin_text(d, x, y, s, fill=WHITE, shadow=INK):
    """The menu lettering at 1 px stems, for labels baked into a window. y is the top of the capitals."""
    for c in s:
        g = gameglyphs._CAPS.get(c) or gameglyphs._FULL.get(c)
        if g is None and c in gameglyphs._SMALL:
            g = ["." * 5] * 3 + gameglyphs._SMALL[c]
        g = g or gameglyphs.rows(c)
        for colour, o in ((shadow, 1), (fill, 0)):
            for j, line in enumerate(g):
                for i, ink in enumerate(line):
                    if ink == "#":
                        d.point((x + i + o, y + j + o), fill=colour)
        x += len(g[0]) + 2


def rect(d, x, y, w, h, fill):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=fill)


# ---------------------------------------------------------------- the PET frame
def waffle(d, x0, y0, x1, y1):
    """The ground inside the frame: an 8 px pressed square."""
    rect(d, x0, y0, x1 - x0, y1 - y0, DARK)
    for y in range(y0, y1, 8):
        for x in range(x0, x1, 8):
            if x + 8 > x1 or y + 8 > y1:
                continue
            d.line([(x + 1, y + 1), (x + 6, y + 1)], fill=DARK2)
            d.line([(x + 1, y + 1), (x + 1, y + 6)], fill=DARK2)
            d.line([(x + 6, y + 2), (x + 6, y + 6)], fill=GRAY)
            d.line([(x + 2, y + 6), (x + 6, y + 6)], fill=GRAY)


def frame(title=None):
    im = Image.new("RGBA", (W, H), DARK)
    d = ImageDraw.Draw(im)
    waffle(d, 0, 8, W, RAIL_Y)
    # the top bar: a lime band with the title plate standing up from it on the left
    rect(d, 0, 9, W, 6, LIME)
    d.line([(0, 9), (W, 9)], fill=LIME_L)
    d.line([(7, 14), (W - 8, 14)], fill=LIME_D)
    if title is not None:
        end = max(118, 24 + text_width(title) + 10)
        d.polygon([(0, 14), (0, 3), (2, 1), (end - 12, 1), (end, 13), (end, 14)], fill=LIME)
        d.line([(2, 1), (end - 12, 1)], fill=LIME_L)
        d.line([(end - 12, 1), (end - 1, 12)], fill=LIME_D)
        d.line([(0, 3), (0, 14)], fill=LIME_L)
        rect(d, 8, 3, 2, 2, LIME_D)
        rect(d, 8, 10, 2, 2, LIME_D)
        x = pixel_text(d, 16, 4, title)
        rect(d, x + 2, 3, 2, 2, LIME_D)
        rect(d, x + 2, 10, 2, 2, LIME_D)
    # sides
    for x0, flip in ((0, False), (W - 7, True)):
        rect(d, x0, 14, 7, RAIL_Y - 14, LIME)
        d.line([(x0 + (6 if not flip else 0), 15), (x0 + (6 if not flip else 0), RAIL_Y)], fill=LIME_D)
        d.line([(x0 + (0 if not flip else 6), 14), (x0 + (0 if not flip else 6), RAIL_Y)], fill=LIME_L if not flip else LIME_D)
    # the tab rail
    rect(d, 0, RAIL_Y, W, H - RAIL_Y, LIME)
    d.line([(0, RAIL_Y), (W, RAIL_Y)], fill=LIME_D)
    d.line([(0, RAIL_Y + 1), (W, RAIL_Y + 1)], fill=LIME_L)
    d.line([(0, H - 1), (W, H - 1)], fill=LIME_D)
    return im


def window(d, x, y, w, h):
    """A khaki window with a lit top and left edge."""
    rect(d, x, y, w, h, KHAKI)
    d.line([(x, y), (x + w - 2, y)], fill=KHAKI_L)
    d.line([(x, y), (x, y + h - 2)], fill=KHAKI_L)
    d.line([(x + 1, y + h - 1), (x + w - 1, y + h - 1)], fill=KHAKI_D)
    d.line([(x + w - 1, y + 1), (x + w - 1, y + h - 1)], fill=KHAKI_D)
    for cx, cy in ((x, y), (x + w - 1, y), (x, y + h - 1), (x + w - 1, y + h - 1)):
        d.point((cx, cy), fill=DARK)


def well(d, x, y, w, h):
    """The dark list area inside a window."""
    rect(d, x, y, w, h, DARK)
    for cx, cy in ((x, y), (x + w - 1, y), (x, y + h - 1), (x + w - 1, y + h - 1)):
        d.point((cx, cy), fill=KHAKI)


def chip_card(d, x, y, w, h):
    """The library's data card: a white cartridge with the picture slot above and the gold contacts below."""
    d.polygon([(x + 5, y), (x + w - 1, y), (x + w - 1, y + h - 1), (x, y + h - 1), (x, y + 5)], fill=CARD_F)
    d.line([(x + 5, y), (x + w - 2, y)], fill=CARD_D)
    d.line([(x, y + 5), (x + 5, y)], fill=CARD_L)
    d.line([(x, y + 6), (x, y + h - 2)], fill=CARD_E)
    d.line([(x + w - 1, y + 1), (x + w - 1, y + h - 1)], fill=CARD_D)
    d.line([(x + 1, y + 6), (x + 1, y + h - 2)], fill=CARD_L)
    rect(d, x + 3, y + 9, 3, 3, INK)                      # the eyelet
    rect(d, x + 1, y + 26, 4, 30, CARD_D)
    rect(d, x + 2, y + 27, 2, 28, CARD_L)
    rect(d, x + 8, y + 2, 66, 67, INK)                    # picture, element and attack
    rect(d, x + 30, y + 54, 14, 13, CARD_D)
    rect(d, x + 31, y + 55, 12, 11, INK)
    for i in range(8):                                     # contacts
        cx = x + 9 + 8 * i
        rect(d, cx, y + h - 11, 4, 9, GOLD)
        rect(d, cx + 4, y + h - 11, 4, 9, GOLD_D)
        rect(d, cx, y + h - 5, 4, 3, CARD_L)
    d.line([(x + 8, y + h - 12), (x + w - 8, y + h - 12)], fill=CARD_E)
    for side in (x, x + w - 4):                            # the notches
        rect(d, side, y + h - 16, 4, 8, DARK)


def hp_box(d, x, y, w, h):
    rect(d, x, y, w, h, WHITE)
    rect(d, x + 2, y + 2, w - 4, h - 4, hx("#5a6331"))


def title_strip(d, x, y, w, h, label):
    rect(d, x, y, w, h, LIME)
    d.line([(x, y), (x + w - 1, y)], fill=LIME_L)
    d.line([(x, y + h - 1), (x + w - 1, y + h - 1)], fill=LIME_D)
    pixel_text(d, x + (w - text_width(label)) // 2, y + 3, label)


def white_box(d, x, y, w, h):
    rect(d, x, y, w, h, LIME_D)
    rect(d, x + 1, y + 1, w - 2, h - 2, LIME_L)
    rect(d, x + 2, y + 2, w - 4, h - 4, WHITE)


# ---------------------------------------------------------------- pages
def bg_folder(title="FOLDER EDIT"):
    im = frame(title)
    d = ImageDraw.Draw(im)
    chip_card(d, *CARD)
    x, y, w, h = FPANEL
    window(d, x, y, w, h)
    well(d, x + 6, y + 15, w - 12, h - 18)
    return im


def bg_library():
    im = frame("LIBRARY")
    d = ImageDraw.Draw(im)
    chip_card(d, *CARD)
    x, y, w, h = LPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 16, w - 6, h - 19)
    rect(d, x + 80, y + 2, 52, 12, WHITE)
    rect(d, x + 81, y + 3, 50, 10, CARD_E)
    return im


def bg_megaman():
    im = frame("MEGAMAN")
    d = ImageDraw.Draw(im)
    hp_box(d, *HPBOX_MM)
    x, y, w, h = BUSTER
    window(d, x, y + 5, w, h - 5)
    d.polygon([(x, y + 5), (x + 2, y), (x + 70, y), (x + 78, y + 5)], fill=KHAKI)
    d.line([(x + 2, y), (x + 70, y)], fill=KHAKI_L)
    well(d, x + 4, y + 9, w - 8, h - 13)
    pixel_text(d, x + 7, y + 1, "MEGABUSTER", shadow=KHAKI_D, adv=6)
    x, y, w, h = NCBOARD
    rect(d, x, y, w, h, KHAKI_D)
    x, y, w, h = TIMES
    rect(d, x, y, w, h, LIME_D)
    rect(d, x + 1, y + 1, w - 2, h - 2, DARK)
    title_strip(d, x + 1, y + 1, w - 2, 13, "DELETE TIME")
    return im


def bg_mail():
    im = frame("E-MAIL")
    d = ImageDraw.Draw(im)
    rect(d, *MAILTOP, DARK)
    rect(d, 20, 17, 46, 56, hx("#4a6b84"))
    rect(d, 21, 18, 44, 54, hx("#a5c6ce"))
    rect(d, 25, 22, 36, 46, DARK2)
    d.line([(7, 96), (240, 96)], fill=LIME_D)
    white_box(d, *MAILBOX)
    return im


def bg_items():
    im = frame("SUB CHIP")
    d = ImageDraw.Draw(im)
    x, y, w, h = SUBPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 1, w - 6, h - 2)
    hp_box(d, *HPBOX_IT)
    x, y, w, h = DESCBOX
    window(d, x, y, w, h)
    title_strip(d, *KEYSTRIP, "KEYITEM")
    x, y, w, h = KEYPANEL
    window(d, x, y, w, h)
    return im


def bg_navicust():
    im = frame("NAVI CUSTOMIZER")
    d = ImageDraw.Draw(im)
    x, y, w, h = BIGBOARD
    window(d, x, y, w, h)
    rect(d, x + 2, y + 2, w - 4, h - 4, hx("#8c8c7b"))
    for i in range(4):                                     # legend frames; the colours are live
        rect(d, x + 7 + 13 * i, y + 8, 12, 7, INK)
    rect(d, x + 3, y + 22, 122, 122, DARK2)
    x, y, w, h = PARTS
    window(d, x, y, w, h)
    well(d, x + 3, y + 3, w - 6, h - 6)
    x, y, w, h = INFO
    rect(d, x, y, w, h, WHITE)
    rect(d, x + 2, y + 2, w - 4, h - 4, KHAKI)
    rect(d, x + 2, y + 2, w - 4, 11, DARK)
    pixel_text(d, x + (w - text_width("INFORMATION", 7)) // 2, y + 4, "INFORMATION", shadow=INK, adv=7)
    return im


def bg_records():
    im = frame("DELETE TIME")
    d = ImageDraw.Draw(im)
    rect(d, 7, 15, 234, 175, DARK)
    for x, label in ((78, "MYRECORD"), (146, "TOTALRECORD"), (232, "A")):
        pixel_text(d, x, 18, label, fill=LIME_L, shadow=INK, adv=6)
    return im


def bg_settings():
    im = frame("OPTIONS")
    d = ImageDraw.Draw(im)
    window(d, 16, 24, 216, 80)
    white_box(d, 7, 112, 234, 76)
    return im


def bg_waiting():
    im = frame(None)
    d = ImageDraw.Draw(im)
    white_box(d, 16, 48, 216, 96)
    return im


# ---------------------------------------------------------------- the rail's icons: the PET menu's pointed plates
ICONS = {
    "folder": ["..............", "..#####.......", "..#...##......", "..#...########", "..#..#######.#",
               "..#.#.......#.", "..##.......#..", "..##########..", ".............."],
    "library": ["..............", "...###..###...", "...###..###...", "...###..###...", "...#.#..#.#...",
                "...###..###...", "...###..###...", "...###..###...", ".............."],
    "megaman": [".....###......", ".....###......", "..####.####...", "..#########...", "....#####.....",
                "....#####.....", "...##...##....", "..##.....##...", "..##.....##..."],
    "mail": ["..............", "..##########..", "..##......##..", "..#.#....#.#..", "..#..#..#..#..",
             "..#...##...#..", "..#........#..", "..##########..", ".............."],
    "items": ["..............", "..####........", ".##..##.......", ".#....########", ".#....########",
              ".##..##..#.##.", "..####...#.##.", "..............", ".............."],
}


def tab(name, on):
    im = Image.new("RGBA", (TAB_W, TAB_H), WHITE if on else LIME_D)
    d = ImageDraw.Draw(im)
    rect(d, 1, 1, TAB_W - 2, TAB_H - 2, GRAY)
    if on:
        rect(d, 1, 1, TAB_W - 2, 2, hx("#ffff8c"))
    face, edge, mark = (hx("#f7ffce"), hx("#8cad52"), hx("#4a6b10")) if on else (hx("#5a6321"), hx("#a5bd7b"), hx("#e7de6b"))
    d.polygon([(8, 3), (26, 3), (33, 9), (26, 16), (8, 16)], fill=edge)
    d.polygon([(9, 4), (25, 4), (31, 9), (25, 15), (9, 15)], fill=face)
    for j, line in enumerate(ICONS[name]):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((11 + i, 5 + j), fill=mark)
    return im


GEAR = ("....##....", ".##.##.##.", ".########.", "..##..##..", "###....###",
        "###....###", "..##..##..", ".########.", ".##.##.##.", "....##....")


def gear(on):
    im = Image.new("RGBA", (GEAR_W, TAB_H), WHITE if on else LIME_D)
    d = ImageDraw.Draw(im)
    rect(d, 1, 1, GEAR_W - 2, TAB_H - 2, GRAY)
    if on:
        rect(d, 1, 1, GEAR_W - 2, 2, hx("#ffff8c"))
    for j, line in enumerate(GEAR):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((6 + i, 4 + j), fill=WHITE)
    return im


# ---------------------------------------------------------------- small parts
def cursor():
    im = Image.new("RGBA", (10, 11), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(0, 0), (4, 0), (9, 5), (4, 10), (0, 10)], fill=ORANGE)
    d.line([(0, 0), (4, 0), (7, 3)], fill=ORANGE_L)
    d.line([(1, 10), (4, 10), (9, 5)], fill=ORANGE_D)
    rect(d, 2, 4, 3, 3, ORANGE_D)
    return im


def etag():
    im = Image.new("RGBA", (38, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rect(d, 1, 0, 36, 12, LIME)
    rect(d, 0, 1, 38, 10, LIME)
    d.line([(1, 0), (36, 0)], fill=LIME_L)
    d.line([(1, 11), (36, 11)], fill=LIME_D)
    rect(d, 3, 2, 32, 8, KHAKI_D)
    pixel_text(d, 5, 2, "EQUIP", fill=LIME_L, shadow=KHAKI_D, adv=6)
    return im


def element(kind):
    """The chip's element box: 12 = none, 11 = break, 1 = aqua, 10 = wind, 3 = elec."""
    im = Image.new("RGBA", (14, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, 13, 13], 2, fill=INK, outline=hx("#b5adb5"))
    if kind == 12:
        rect(d, 6, 6, 2, 2, hx("#b5adb5"))
    elif kind == 11:
        d.ellipse([3, 3, 10, 10], fill=hx("#7b7b7b"))
        rect(d, 5, 5, 2, 2, WHITE)
    elif kind == 1:
        for x, y in ((5, 2), (2, 7), (8, 7)):
            rect(d, x + 1, y, 2, 1, BLUE)
            rect(d, x + 1, y + 1, 2, 1, BLUE)
            rect(d, x, y + 2, 4, 2, BLUE)
            d.point((x + 1, y + 2), fill=WHITE)
    elif kind == 10:
        for y in (3, 6, 9):
            d.line([(3, y + 1), (6, y), (10, y)], fill=hx("#8cf7a5"))
    else:
        d.polygon([(8, 1), (3, 8), (6, 8), (5, 12), (11, 5), (8, 5), (10, 1)], fill=hx("#ffef10"))
    return im


def ncline(width):
    """The command line's two black bars across the NaviCust's middle row."""
    im = Image.new("RGBA", (width, 9), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, width, 2, hx("#212110"))
    rect(d, 0, 7, width, 2, hx("#212110"))
    return im


def stars(n):
    """Rarity: n small lime stars, then dots, five slots of 6 px."""
    im = Image.new("RGBA", (30, 6), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(5):
        x = i * 6
        if i < n:
            for j, line in enumerate(("..#..", "#####", ".###.", ".#.#.", "#...#")):
                for k, ink in enumerate(line):
                    if ink == "#":
                        d.point((x + k + 1, j + 1), fill=INK)
                        d.point((x + k, j), fill=LIME_L)
        else:
            rect(d, x + 2, 3, 2, 2, hx("#bdb59c"))
    return im


def block_texture():
    """The four pressed squares of a NaviCust program block, for a 16 px cell."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for x in (3, 9):
        for y in (3, 9):
            rect(d, x, y, 4, 4, (0, 0, 0, 48))
    return im


def cursor_element():
    """Element 8 (MrkCan1): a sight. Drawn by guess, no screen of it was captured."""
    im = Image.new("RGBA", (14, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, 14, 14, hx("#b5adb5"))
    rect(d, 1, 1, 12, 12, hx("#292931"))
    red = hx("#ff5a4a")
    d.rectangle([3, 3, 10, 10], outline=red)
    for x, y, w, h in ((6, 2, 2, 3), (6, 9, 2, 3), (2, 6, 3, 2), (9, 6, 3, 2)):
        rect(d, x, y, w, h, red)
    return im


PAGES = {
    "folder": bg_folder, "pack": lambda: bg_folder("CHIP PACK"), "library": bg_library, "megaman": bg_megaman,
    "mail": bg_mail, "items": bg_items, "navicust": bg_navicust, "records": bg_records, "settings": bg_settings,
    "waiting": bg_waiting,
}


# Team ProtoMan draws the same screens in gold and teal. The pairs come from the two games' own screens, pixel by
# pixel; khaki's shadow and the rail plates are not on them and follow the same shift.
PROTOMAN = {
    "#424242": "#00637b", "#313131": "#00526b", "#5a5a5a": "#187b9c", "#292931": "#004a63",
    "#8cc618": "#ffbd18", "#bde77b": "#f7e784", "#639442": "#e78c18",
    "#9c947b": "#4abdb5", "#bdb59c": "#94e7de", "#736b63": "#29948c", "#8c8c7b": "#5aada5",
    "#f7ffce": "#fff7ce", "#8cad52": "#ad8c52", "#4a6b10": "#6b4a10", "#5a6321": "#635221", "#a5bd7b": "#bda57b",
}


def recolour(im, keep=None):
    """A ProtoMan copy of one picture. `keep` is the chip card, the same in both games (bar the notches)."""
    table = {hx(a): hx(b) for a, b in PROTOMAN.items()}
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if keep and keep[0] <= x < keep[0] + keep[2] and keep[1] <= y < keep[1] + keep[3] and p != DARK:
                continue
            if p in table:
                px[x, y] = table[p]
    return out


def build_protoman():
    (OUT / "pm").mkdir(exist_ok=True)
    for name in PAGES:
        card = CARD if name in ("folder", "pack", "library") else None
        recolour(Image.open(OUT / f"bg-{name}.png").convert("RGBA"), card).save(OUT / "pm" / f"bg-{name}.png")
    for name in [f"tab-{n}-{s}" for n in TABS for s in ("off", "on")] + ["gear-off", "gear-on", "etag"]:
        recolour(Image.open(OUT / f"{name}.png").convert("RGBA")).save(OUT / "pm" / f"{name}.png")


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, fn in PAGES.items():
        fn().save(OUT / f"bg-{name}.png")
    for name in TABS:
        tab(name, False).save(OUT / f"tab-{name}-off.png")
        tab(name, True).save(OUT / f"tab-{name}-on.png")
    gear(False).save(OUT / "gear-off.png")
    gear(True).save(OUT / "gear-on.png")
    cursor().save(OUT / "cursor.png")
    etag().save(OUT / "etag.png")
    for k in (1, 3, 10, 11, 12):
        element(k).save(OUT / f"el-{k}.png")
    for n in range(1, 6):
        stars(n).save(OUT / f"stars-{n}.png")
    block_texture().save(OUT / "nc-tex.png")
    cursor_element().save(OUT / "el-8.png")
    ncline(101).save(OUT / "ncline.png")
    ncline(122).save(OUT / "ncline-big.png")
    build_protoman()
    print("wrote", OUT)


if __name__ == "__main__":
    build()
