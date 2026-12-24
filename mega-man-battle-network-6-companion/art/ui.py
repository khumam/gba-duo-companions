"""Draws the pack's art: Battle Network 6 Cybeast Gregar's PET screens (dark green title strip, green ground, cyan
windows, lavender chip card, folder tabs), redrawn in code in the colours sampled from the game's menus (art/ref/).
Nothing here is cut from the game.

    python3 art/ui.py        (from the pack folder; needs Pillow)

assets/ui/bg-<page>.png   248 x 216 page backgrounds with their static windows and labels
assets/ui/tab-*.png       the rail's plates with their icons (off / on), gear-*.png
assets/ui/ftab.png, fsel.png, etag.png, cursor.png, mark-*.png, n-*.png, stars-*.png, ncline*.png, nc-tex.png
"""
from pathlib import Path

from PIL import Image, ImageDraw

import glyphs
from geometry import *  # noqa: F401,F403

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


GREEN, DGREEN, MGREEN = hx("#08bd73"), hx("#007b31"), hx("#007b4a")
SIDE, SIDE_D = hx("#a5bdd6"), hx("#638494")
CYAN, CYAN_L, BLUE, LIST = hx("#42c6e7"), hx("#6bdeff"), hx("#108cef"), hx("#10526b")
MSG, PAPER = hx("#4ae773"), hx("#f7f7f7")
CARD_F, CARD_D, CARD_L = hx("#dedeef"), hx("#adb5c6"), hx("#f7f7f7")
WHITE, INK = hx("#f7fff7"), hx("#292931")
GOLD, GOLD_D = hx("#ffde73"), hx("#c69429")
ORANGE, ORANGE_L, ORANGE_D = hx("#ffad10"), hx("#ffe75a"), hx("#c65a00")
YELLOW = hx("#ffd64a")
SHADOW = hx("#10425a")


def pixel_text(d, x, y, s, fill=WHITE, shadow=INK, adv=8):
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


def rect(d, x, y, w, h, fill):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=fill)


def plate(d, x, y, w, h, fill, rim):
    rect(d, x, y + 1, w, h - 2, rim)
    rect(d, x + 1, y, w - 2, h, rim)
    rect(d, x + 2, y + 2, w - 4, h - 4, fill)


# ---------------------------------------------------------------- the PET frame
def frame(title=None):
    im = Image.new("RGBA", (W, H), GREEN)
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, W, 14, DGREEN)
    if title is not None:
        x = max(134, 20 + text_width(title) + 8)
        d.line([(x, 13), (x + 9, 4), (W - 1, 4)], fill=GREEN)
        d.line([(x + 1, 13), (x + 10, 4)], fill=GREEN)
        d.line([(x + 6, 13), (x + 11, 8), (W - 1, 8)], fill=GREEN)
        d.line([(x + 7, 13), (x + 12, 8)], fill=GREEN)
        pixel_text(d, 16, 3, title)
    for x0, edge in ((0, 4), (W - 5, W - 5)):
        rect(d, x0, 0 if x0 == 0 else 14, 5, RAIL_Y, SIDE)
        d.line([(edge, 0 if x0 == 0 else 14), (edge, RAIL_Y)], fill=SIDE_D)
    rect(d, 0, RAIL_Y, W, H - RAIL_Y, DGREEN)
    d.line([(0, RAIL_Y), (W, RAIL_Y)], fill=hx("#00d6b5"))
    return im


def window(d, x, y, w, h):
    """The game's cyan window: lit top and left, blue shade below, cut corners."""
    rect(d, x + 1, y, w - 2, h, CYAN)
    rect(d, x, y + 1, w, h - 2, CYAN)
    d.line([(x + 1, y), (x + w - 2, y)], fill=CYAN_L)
    d.line([(x, y + 1), (x, y + h - 2)], fill=CYAN_L)
    d.line([(x + 1, y + h - 1), (x + w - 2, y + h - 1)], fill=BLUE)
    d.line([(x + w - 1, y + 1), (x + w - 1, y + h - 2)], fill=BLUE)


def well(d, x, y, w, h):
    """The dark teal list inside a window."""
    rect(d, x, y, w, h, LIST)


def chip_card(d, x, y, w, h):
    """The data card: a lavender cartridge with the picture slot above and the gold contacts below."""
    d.polygon([(x + 3, y), (x + w - 4, y), (x + w - 1, y + 3), (x + w - 1, y + h - 1), (x, y + h - 1), (x, y + 3)],
              fill=CARD_F)
    d.line([(x, y + 4), (x, y + h - 2)], fill=CARD_D)
    d.line([(x + w - 1, y + 4), (x + w - 1, y + h - 2)], fill=CARD_D)
    d.line([(x + 1, y + 4), (x + 1, y + h - 2)], fill=CARD_L)
    rect(d, x + 3, y + 9, 3, 3, INK)                      # the eyelet
    rect(d, x + 11, y + 3, 60, 64, INK)                   # picture, code, element and attack
    rect(d, x + 30, y + 54, 14, 13, CARD_D)
    rect(d, x + 31, y + 55, 12, 11, INK)
    rect(d, x + 7, y + h - 10, w - 14, 8, GOLD)
    for i in range(x + 8, x + w - 8, 4):                  # contacts
        rect(d, i, y + h - 10, 2, 8, GOLD_D)
    d.line([(x + 1, y + h - 1), (x + w - 2, y + h - 1)], fill=CARD_D)


def hp_box(d, x, y, w, h):
    rect(d, x, y, w, h, WHITE)
    rect(d, x + 2, y + 2, w - 4, h - 4, LIST)


def message_box(d, x, y, w, h, title):
    """NAVIGATOR / MESSAGE / INFORMATION: green rim, white paper."""
    rect(d, x, y, w, h, MGREEN)
    rect(d, x + 1, y + 1, w - 2, h - 2, MSG)
    pixel_text(d, x + 5, y + 3, title, shadow=MGREEN, adv=7)
    rect(d, x + 4, y + 12, w - 8, h - 16, PAPER)


# ---------------------------------------------------------------- pages
def bg_folder():
    im = frame("CHIP FOLDER")
    d = ImageDraw.Draw(im)
    for fx in FTAB_X:                                      # a folder you don't have yet is an empty slot
        plate(d, fx, FTAB_Y + 2, FTAB_W, FTAB_H - 2, MGREEN, hx("#009c5a"))
    chip_card(d, *FCARD)
    x, y, w, h = FPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 17, w - 6, h - 20)
    return im


def bg_pack():
    im = frame("FOLDER EDIT")
    d = ImageDraw.Draw(im)
    chip_card(d, *PCARD)
    x, y, w, h = PPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 19, w - 6, h - 22)
    return im


def bg_library():
    im = frame("LIBRARY")
    d = ImageDraw.Draw(im)
    chip_card(d, *CARD)
    x, y, w, h = LPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 18, w - 6, h - 21)
    rect(d, x + 94, y + 3, 52, 13, WHITE)
    rect(d, x + 95, y + 4, 50, 11, LIST)
    return im


def bg_megaman():
    im = frame("STATUS")
    d = ImageDraw.Draw(im)
    hp_box(d, *HPBOX_MM)
    x, y, w, h = NAVIBOX
    rect(d, x, y, w, h, WHITE)
    rect(d, x + 2, y + 2, w - 4, h - 4, LIST)
    x, y, w, h, step = BUSTERS
    pixel_text(d, x + 2, y - 10, "BUSTER", shadow=MGREEN, adv=7)
    for i in range(3):
        top = y + step * i
        mid = top + h // 2
        d.polygon([(x, mid), (x + 7, top), (x + w - 8, top), (x + w - 1, mid), (x + w - 8, top + h - 1),
                   (x + 7, top + h - 1)], fill=CYAN, outline=CYAN_L)
    board(d, *NCBOARD)
    x, y, w, h = STATBOX
    window(d, x, y, w, h)
    pixel_text(d, x + 6, y + 3, "FOLDER", shadow=BLUE, adv=7)
    well(d, x + 4, y + 13, w - 8, h - 17)
    return im


def board(d, x, y, w, h):
    """The NaviCust's memory map frame."""
    rect(d, x + 2, y, w - 4, h, hx("#29314a"))
    rect(d, x, y + 2, w, h - 4, hx("#29314a"))
    rect(d, x + 2, y + 2, w - 4, h - 4, hx("#085a94"))
    for i in range(x + 6, x + w - 6, 20):
        rect(d, i, y + 2, 2, h - 4, hx("#29b5de"))
        rect(d, x + 2, i - x + y, w - 4, 2, hx("#29b5de"))
    rect(d, x + 5, y + 5, w - 10, h - 10, hx("#29314a"))


def bg_mail():
    im = frame("E-MAIL")
    d = ImageDraw.Draw(im)
    x, y, w, h = MAILTOP
    window(d, x, y, w, h)
    well(d, x + 3, y + 3, w - 6, h - 6)
    message_box(d, *MAILBOX, "MESSAGE")
    return im


def bg_items():
    im = frame("SUB CHIP")
    d = ImageDraw.Draw(im)
    pixel_text(d, 8, 17, "HP", shadow=MGREEN, adv=7)
    hp_box(d, *HPBOX_IT)
    x, y, w, step = SUBPLATES
    for i in range(6):
        top = y + step * i
        d.polygon([(x, top), (x + w - 8, top), (x + w - 1, top + 7), (x + w - 8, top + step - 2),
                   (x, top + step - 2)], fill=CYAN)
        d.line([(x, top), (x + w - 9, top)], fill=CYAN_L)
        d.line([(x, top + step - 2), (x + w - 9, top + step - 2)], fill=BLUE)
    x, y, w, h = DESCBOX
    rect(d, x, y, w, h, MGREEN)
    x, y, w, h = KEYSTRIP
    plate(d, x, y, w, h + 2, DGREEN, hx("#004018"))
    pixel_text(d, x + (w - text_width("KEYITEM", 7)) // 2, y + 4, "KEYITEM", shadow=hx("#004018"), adv=7)
    x, y, w, h = KEYPANEL
    window(d, x, y, w, h)
    well(d, x + 3, y + 3, w - 6, h - 6)
    return im


def bg_navicust():
    im = frame("NAVICUSTOMIZER")
    d = ImageDraw.Draw(im)
    rect(d, 10, 18, 56, 13, INK)                           # legend: the colours are live
    for i in range(4):
        rect(d, 11 + 13 * i, 19, 12, 11, BLUE)
        rect(d, 12 + 13 * i, 20, 10, 9, INK)
    board(d, *BIGBOARD)
    x, y, w, h = PARTS
    window(d, x, y, w, h)
    well(d, x + 3, y + 3, w - 6, h - 6)
    message_box(d, *INFO, "INFORMATION")
    return im


def bg_records():
    im = frame("DELETE TIME")
    d = ImageDraw.Draw(im)
    for x, label in ((74, "MYRECORD"), (137, "TOTALRECORD"), (219, "AT")):
        pixel_text(d, x, 17, label, shadow=MGREEN, adv=6)
    return im


def bg_settings():
    im = frame("OPTIONS")
    d = ImageDraw.Draw(im)
    window(d, 16, 24, 216, 82)
    well(d, 19, 27, 210, 76)
    message_box(d, 6, 112, 236, 74, "INFORMATION")
    return im


def bg_waiting():
    im = frame(None)
    d = ImageDraw.Draw(im)
    window(d, 16, 48, 216, 96)
    well(d, 20, 52, 208, 88)
    return im


# ---------------------------------------------------------------- the rail's plates, with the PET menu's icons
ICONS = {
    "folder": ["..............", ".####.........", ".#..###.......", ".###########..", ".#.........#..",
               ".#..##########", ".#.#........#.", ".##........#..", ".###########.."],
    "library": ["..............", ".#####..#####.", ".#...####...#.", ".#.#..##..#.#.", ".#...####...#.",
                ".#.#..##..#.#.", ".#...####...#.", ".######.#####.", ".............."],
    "megaman": ["....######....", "..##.####.##..", ".##..####..##.", ".#....##....#.", "###.#....#.###",
                "###.#....#.###", ".#..........#.", "..##.####.##..", "....##..##...."],
    "mail": ["..............", ".############.", ".##........##.", ".#.#......#.#.", ".#..#....#..#.",
             ".#...####...#.", ".#..........#.", ".############.", ".............."],
    "items": ["..............", "..####........", ".##..##.......", ".#....########", ".#....########",
              ".##..##..#.##.", "..####...#.##.", "..............", ".............."],
}
GEAR = ("....##....", ".##.##.##.", ".########.", "..##..##..", "###....###",
        "###....###", "..##..##..", ".########.", ".##.##.##.", "....##....")


def tab(name, on):
    im = Image.new("RGBA", (TAB_W, TAB_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    plate(d, 0, 0, TAB_W, TAB_H, hx("#00c648") if on else hx("#006339"), WHITE if on else hx("#08392a"))
    for j, line in enumerate(ICONS[name]):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((14 + i, 6 + j), fill=hx("#082918"))
                d.point((13 + i, 5 + j), fill=YELLOW)
    return im


def gear(on):
    im = Image.new("RGBA", (GEAR_W, TAB_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    plate(d, 0, 0, GEAR_W, TAB_H, hx("#00c648") if on else hx("#006339"), WHITE if on else hx("#08392a"))
    for j, line in enumerate(GEAR):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((6 + i, 5 + j), fill=WHITE)
    return im


# ---------------------------------------------------------------- folder tabs
def ftab():
    """A folder seen from the front, its name is live text."""
    im = Image.new("RGBA", (FTAB_W, FTAB_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    w, h = FTAB_W, FTAB_H
    d.polygon([(2, 4), (4, 2), (30, 2), (36, 8), (w - 3, 8), (w - 1, 10), (w - 1, h - 2), (w - 3, h - 1),
               (2, h - 1), (0, h - 3), (0, 6)], fill=CYAN, outline=BLUE)
    d.line([(3, 3), (30, 3), (35, 9), (w - 3, 9)], fill=CYAN_L)
    return im


def fsel():
    """The folder cursor: four orange corners."""
    w, h = FTAB_W + 4, FTAB_H + 4
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for x, dx in ((0, 1), (w - 1, -1)):
        for y, dy in ((0, 1), (h - 1, -1)):
            d.line([(x, y), (x + 7 * dx, y)], fill=ORANGE_L)
            d.line([(x, y + dy), (x + 7 * dx, y + dy)], fill=ORANGE)
            d.line([(x, y), (x, y + 7 * dy)], fill=ORANGE_L)
            d.line([(x + dx, y), (x + dx, y + 7 * dy)], fill=ORANGE)
    return im


def etag():
    im = Image.new("RGBA", (38, 11), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    plate(d, 0, 0, 38, 11, DGREEN, ORANGE)
    pixel_text(d, 5, 2, "EQUIP", fill=hx("#bdf75a"), shadow=hx("#004018"), adv=6)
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


def mark(colour, width):
    """The outline the game puts round a Regular or Tag chip's row."""
    im = Image.new("RGBA", (width, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([8, 0, width - 1, 15], outline=colour)
    rect(d, 8, 1, 4, 14, colour)
    return im


def stars(n):
    """Rarity: n small yellow stars, then dots, five slots of 6 px."""
    im = Image.new("RGBA", (30, 6), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(5):
        x = i * 6
        if i < n:
            for j, line in enumerate(("..#..", "#####", ".###.", ".#.#.", "#...#")):
                for k, ink in enumerate(line):
                    if ink == "#":
                        d.point((x + k + 1, j + 1), fill=INK)
                        d.point((x + k, j), fill=YELLOW)
        else:
            rect(d, x + 2, 3, 2, 2, hx("#c6efff"))
    return im


def block_texture():
    """The four pressed squares of a NaviCust plus part."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in (6, 7):
        rect(d, i, 0, 1, 16, (0, 0, 0, 56))
        rect(d, 0, i, 16, 1, (0, 0, 0, 56))
    return im


def ncline(width):
    """The command line's two bars across the NaviCust's third row."""
    im = Image.new("RGBA", (width, 9), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, width, 2, hx("#29314a"))
    rect(d, 0, 7, width, 2, hx("#29314a"))
    return im


def digits():
    """The lists' tiny MB column and the SubChip counts: 5 row figures."""
    rows = {"0": "###|#.#|#.#|#.#|###", "1": ".#.|##.|.#.|.#.|###", "2": "###|..#|###|#..|###", "3": "###|..#|###|..#|###",
            "4": "#.#|#.#|###|..#|..#", "5": "###|#..|###|..#|###", "6": "###|#..|###|#.#|###", "7": "###|..#|..#|.#.|.#.",
            "8": "###|#.#|###|#.#|###", "9": "###|#.#|###|..#|###"}

    def draw(pattern, width, colour):
        im = Image.new("RGBA", (6 if width == 3 else 12, 6), (0, 0, 0, 0))
        px = im.load()
        for dx, dy, fill in ((1, 1, INK), (0, 0, colour)):
            for j, line in enumerate(pattern.split("|")):
                for i, ink in enumerate(line):
                    if ink == "#":
                        px[i + dx + (1 if width == 3 else 0), j + dy] = fill
        return im

    for d, pattern in rows.items():
        draw(pattern, 3, YELLOW).save(OUT / f"n-{d}.png")
    draw("......##..|##.#..#.#.|#.#.#.##..|#.#.#.#.#.|#.#.#.##..", 10, WHITE).save(OUT / "mb.png")
    draw("..#|..#|.#.|#..|#..", 3, YELLOW).save(OUT / "slash.png")


PAGES = {
    "folder": bg_folder, "pack": bg_pack, "library": bg_library, "megaman": bg_megaman, "mail": bg_mail,
    "items": bg_items, "navicust": bg_navicust, "records": bg_records, "settings": bg_settings, "waiting": bg_waiting,
}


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
    ftab().save(OUT / "ftab.png")
    fsel().save(OUT / "fsel.png")
    etag().save(OUT / "etag.png")
    mark(hx("#ff6bb5"), FROWS[2]).save(OUT / "mark-reg.png")
    mark(hx("#4aff5a"), FROWS[2]).save(OUT / "mark-tag.png")
    for n in range(1, 6):
        stars(n).save(OUT / f"stars-{n}.png")
    block_texture().save(OUT / "nc-tex.png")
    ncline(80).save(OUT / "ncline.png")
    ncline(96).save(OUT / "ncline-big.png")
    digits()
    print("wrote", OUT)


if __name__ == "__main__":
    build()
