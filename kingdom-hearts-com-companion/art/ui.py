"""Draws the pack's window art: the pause menu's windows, plates and pills, copied from art/ref/ at one
pixel per game pixel. Colours are sampled from the game screens.

    python3 art/ui.py

The screen is 248 x 216 game pixels (the Thor at 5x). layout.py places everything on that grid, so the
positions here and there must agree."""
from pathlib import Path

from PIL import Image, ImageDraw

import glyphs

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"
OUT.mkdir(parents=True, exist_ok=True)

NAVY, COBALT, COBALT_LIGHT, BLACK = "#08184a", "#00298c", "#004aef", "#000000"
WHITE, ICE, PERI = "#ffffff", "#b5c6e7", "#6b84ce"
TEAL_EDGE, TEAL, TEAL_DARK, TEAL_DEEP, SILVER = "#4a6b63", "#73a5ad", "#5a8484", "#4a6b6b", "#adb5ad"
W, H = 248, 216

# 5 px capitals and digits for the little labels inside windows (the game's own are this small).
SMALL = {
    "A": ".##.|#..#|####|#..#|#..#", "B": "###.|#..#|###.|#..#|###.", "C": ".###|#...|#...|#...|.###",
    "D": "###.|#..#|#..#|#..#|###.", "E": "####|#...|###.|#...|####", "F": "####|#...|###.|#...|#...",
    "G": ".###|#...|#.##|#..#|.###", "H": "#..#|#..#|####|#..#|#..#", "I": "#|#|#|#|#",
    "J": "...#|...#|...#|#..#|.##.", "K": "#..#|#.#.|##..|#.#.|#..#", "L": "#...|#...|#...|#...|####", "M": "#...#|##.##|#.#.#|#...#|#...#",
    "N": "#..#|##.#|#.##|#..#|#..#", "O": ".##.|#..#|#..#|#..#|.##.", "P": "###.|#..#|###.|#...|#...",
    "Q": ".##.|#..#|#..#|#.#.|.#.#", "R": "###.|#..#|###.|#.#.|#..#", "S": ".###|#...|.##.|...#|###.", "T": "###|.#.|.#.|.#.|.#.",
    "U": "#..#|#..#|#..#|#..#|.##.", "V": "#..#|#..#|#..#|.##.|.##.", "W": "#...#|#...#|#.#.#|##.##|#...#",
    "X": "#..#|#..#|.##.|#..#|#..#", "Y": "#.#|#.#|.#.|.#.|.#.", "/": "..#|..#|.#.|#..|#..", " ": "..|..|..|..|..",
    "0": ".##.|#..#|#..#|#..#|.##.", "1": ".#|##|.#|.#|.#", "2": "###.|...#|.##.|#...|####",
    "3": "###.|...#|.##.|...#|###.", "4": "#..#|#..#|####|...#|...#", "5": "####|#...|###.|...#|###.",
    "6": ".##.|#...|###.|#..#|.##.", "7": "####|...#|..#.|.#..|.#..", "8": ".##.|#..#|.##.|#..#|.##.",
    "9": ".##.|#..#|.###|...#|.##.",
}


def rgba(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def small_width(s):
    return sum(len(SMALL[c].split("|")[0]) + 1 for c in s) - 1


def small(d, x, y, s, fill=WHITE, shadow=None):
    for c in s:
        lines = SMALL[c].split("|")
        for r, line in enumerate(lines):
            for i, ink in enumerate(line):
                if ink == "#":
                    if shadow:
                        d.point((x + i + 1, y + r + 1), fill=shadow)
                    d.point((x + i, y + r), fill=fill)
        x += len(lines[0]) + 1


def canvas(w=W, h=H, colour=None):
    im = Image.new("RGBA", (w, h), colour or (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    im.save(OUT / f"{name}.png")


def bands(d, x0, y0, x1, colours):
    """One row per colour, the game's way of shading."""
    for i, colour in enumerate(colours):
        d.line([(x0, y0 + i), (x1, y0 + i)], fill=colour)


def gradient(d, x0, y0, x1, y1, stops, step=4):
    """Banded vertical gradient between (position 0..1, colour) stops."""
    height = y1 - y0
    for y in range(y0, y1 + 1):
        t = ((y - y0) // step * step) / max(1, height)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                f = (t - a) / (b - a)
                d.line([(x0, y), (x1, y)], fill=tuple(round(p + (q - p) * f) for p, q in zip(rgba(ca), rgba(cb))))
                break


def round_box(d, x0, y0, x1, y1, fill, edge, cut=2):
    """The menu windows: square box with the corners stepped off."""
    points = [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1),
              (x0, y1 - cut), (x0, y0 + cut)]
    d.polygon(points, fill=fill, outline=edge)


def shadowed(d, x0, y0, x1, y1, fill, edge, cut=2):
    round_box(d, x0 + 1, y0 + 2, x1 + 1, y1 + 2, BLACK, BLACK, cut)
    round_box(d, x0, y0, x1, y1, fill, edge, cut)


def header(im, d, title):
    """The arrow plate with the game's slanted title, and the cobalt rail running off the screen."""
    end = glyphs.width(title, bold=True) + 14
    bands(d, end, 6, W, [COBALT_LIGHT, COBALT])
    d.polygon([(0, 1), (end, 1), (end + 7, 7), (end, 13), (0, 13)], fill=COBALT, outline=WHITE)
    letters = [rgba(c) for c in (WHITE, WHITE, WHITE, ICE, WHITE, ICE, PERI, PERI, PERI)]
    glyphs.draw(im, 6, 4, title, letters, shadow=rgba("#001863"), bold=True, slant=True)


def footer(d, y=187):
    """The bottom rail and navy band the tabs sit on."""
    bands(d, 0, y, W, [COBALT_LIGHT, COBALT])
    d.rectangle([0, y + 2, W, H], fill=NAVY)


def label(d, x, y, s):
    """A window label: white small capitals on a darker pill."""
    d.rounded_rectangle([x, y, x + small_width(s) + 7, y + 8], radius=3, fill=TEAL_DARK)
    small(d, x + 4, y + 2, s, shadow=TEAL_DEEP)


def page(colour, title, top=NAVY):
    im, d = canvas(colour=colour)
    d.rectangle([0, 0, W, 13], fill=top)
    return im, d


def finish(im, d, title, name):
    header(im, d, title)
    footer(d)
    save(im, name)


# ---------------------------------------------------------------- Status
def status_bg():
    """The Status screen: the sleight tray, Sora's frame with FRIENDS, the stats and the deck plate."""
    im, d = page("#000008", "STATUS")
    for x0, x1, colour in ((0, 100, "#101042"), (100, 108, "#10104a"), (108, 118, "#101852"), (118, 230, "#181863"),
                           (230, 238, "#101852"), (238, W, "#080829")):
        d.rectangle([x0, 14, x1, 186], fill=colour)
    # sleight tray
    d.rectangle([99, 29, 100, 185], fill=BLACK)
    gradient(d, 2, 27, 98, 185, [(0, "#5a6b94"), (.35, "#4a5273"), (1, "#314252")], step=8)
    d.line([(2, 27), (98, 27)], fill="#94a5bd")
    d.rectangle([91, 41, 93, 171], fill="#314252")
    # Sora's frame
    round_box(d, 102, 17, 245, 110, None, COBALT_LIGHT, cut=4)
    round_box(d, 103, 18, 244, 109, None, "#0029a5", cut=4)
    # FRIENDS window, running off the right edge, with its three empty card slots
    d.polygon([(188, 34), (191, 27), (224, 27), (229, 34)], fill=TEAL, outline=TEAL_EDGE)
    shadowed(d, 183, 33, 252, 78, TEAL, TEAL_EDGE, cut=3)
    d.line([(192, 33), (223, 33)], fill=TEAL)
    small(d, 193, 30, "FRIENDS", WHITE, shadow=TEAL_EDGE)
    for x in (189, 208, 227):
        d.polygon([(x, 44), (x + 3, 47), (x + 7, 42), (x + 11, 47), (x + 15, 44), (x + 15, 72), (x, 72)],
                  fill=TEAL_DARK, outline=TEAL_DEEP)
    # the stats window
    shadowed(d, 102, 96, 252, 167, TEAL, TEAL_EDGE, cut=3)
    for y, text in ((100, "LEVEL"), (110, "HP"), (120, "MAX CP"), (134, "EXP"), (144, "NEXT LV"),
                    (156, "MOOGLE POINTS")):
        label(d, 106, y, text)
    d.line([(107, 131), (244, 131)], fill=TEAL_DARK)
    d.line([(107, 154), (244, 154)], fill=TEAL_DARK)
    finish(im, d, "STATUS", "status")


def status_plate():
    """The equipped deck's name plate at the foot of Status."""
    im, d = canvas(146, 15)
    d.polygon([(0, 3), (3, 0), (145, 0), (145, 14), (3, 14), (0, 11)], fill=TEAL_DARK, outline=TEAL_EDGE)
    save(im, "status-plate")


# ---------------------------------------------------------------- Review Decks
def deck_window(number, state):
    """A deck's window: a numbered tab, the name field, CARDS/MAX and CP. state: on | off."""
    w, h = 146, 40
    im, d = canvas(w + 2, h + 3)
    on = state == "on"
    fill, edge, field = (TEAL, TEAL_EDGE, TEAL_DARK) if on else ("#4a636b", "#294239", "#31524a")
    ink = WHITE if on else "#9c9c9c"
    d.polygon([(8, 6), (11, 0), (46, 0), (51, 6)], fill=fill, outline=edge)
    shadowed(d, 0, 5, w - 1, h - 1, fill, edge, cut=3)
    d.line([(12, 5), (46, 5)], fill=fill)
    small(d, 16, 1, f"DECK {number}", ink, shadow=edge)
    round_box(d, 4, 8, w - 32, 19, field, field, cut=3)
    for x, text in ((8, "CARDS"), (80, "CP")):
        d.rounded_rectangle([x - 3, 21, x + small_width(text) + 3, 28], radius=3, fill=field)
        small(d, x, 22, text, ink)
        d.line([(x - 3, 37), (x + 52, 37)], fill=SILVER if on else edge)
    save(im, f"deck{number}-{state}")


def equip_badge():
    """The yellow crown-shaped EQUIP sticker."""
    im, d = canvas(28, 14)
    d.polygon([(0, 4), (5, 5), (6, 0), (10, 3), (13, 0), (17, 3), (20, 0), (21, 5), (27, 4), (24, 13), (3, 13)],
              fill="#ffef00", outline="#a57300")
    small(d, 4, 6, "EQUIP", "#d61000")
    save(im, "equip")


# ---------------------------------------------------------------- Trays (Review Decks / Map Cards)
def tray(d, top, mid, bottom, highlight, h=184):
    """The card tray: a shaded window with a scroll track (the filter tabs are separate images)."""
    d.rectangle([98, 29, 99, h], fill=BLACK)
    gradient(d, 2, 27, 97, h, [(0, top), (.35, mid), (1, bottom)], step=8)
    d.line([(2, 27), (97, 27)], fill=highlight)
    d.rectangle([89, 41, 91, 152], fill=bottom)


# attack key, magic bolt, item potion, enemy heart
TYPES = (
    (["##.##", "#####", ".###.", "..#..", "..#..", ".###."], "#ff4a4a"),
    (["..##.", ".##..", "####.", "..##.", ".##..", ".#..."], "#3984ff"),
    (["..#..", ".###.", "#...#", "#####", "#####", ".###."], "#4ad65a"),
    (["##.##", "#####", "#.#.#", ".###.", ".#.#.", "#...#"], "#d62a4a"),
)
CROWNS = ("#d61000", "#10b508", "#1852bd", "#ffb508")


def mark(d, x, y, rows, colour):
    for r, line in enumerate(rows):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((x + i + 1, y + r + 1), fill=BLACK)
                d.point((x + i, y + r), fill=colour)


def tray_tabs():
    """ALL plus one tab per card type (Review Decks) or room-card colour (Map Cards), raised when chosen."""
    for tray_name, on, off in (("decks", "#94a5bd", "#314252"), ("cards", "#bdc6b5", "#4a4a42")):
        for index, key in enumerate(("all", "1", "2", "3", "4")):
            for state in ("on", "off"):
                w = 22 if key == "all" else 18
                im, d = canvas(w, 11)
                d.polygon([(0, 10), (0, 2), (2, 0), (w - 3, 0), (w - 1, 2), (w - 1, 10)],
                          fill=on if state == "on" else off)
                if key == "all":
                    small(d, 4, 3, "ALL", WHITE if state == "on" else "#9c9c9c", shadow="#393939")
                elif tray_name == "decks":
                    mark(d, 6, 3, *TYPES[index - 1])
                else:
                    crown(d, 5, 2, CROWNS[index - 1])
                if state == "on":
                    d.line([(2, 0), (w - 3, 0)], fill="#ff8400")
                save(im, f"tab{tray_name}-{key}-{state}")
    im, d = canvas(5, 14)
    d.rectangle([0, 0, 4, 13], fill="#ffffff", outline="#5a5a5a")
    save(im, "thumb")


def icons(d):
    """Card type marks under the deck tray."""
    for (rows, colour), (x, y) in zip(TYPES, ((6, 168), (50, 168), (6, 176), (50, 176))):
        mark(d, x, y, rows, colour)


def crown(d, x, y, colour):
    d.polygon([(x, y), (x + 2, y + 2), (x + 4, y), (x + 6, y + 2), (x + 8, y), (x + 8, y + 6), (x, y + 6)],
              fill=colour)


def arrows():
    """The tray's page arrows, the menu's cursor yellow."""
    for name, points in (("up", [(0, 6), (4, 1), (5, 1), (9, 6)]), ("down", [(0, 1), (9, 1), (5, 6), (4, 6)])):
        im, d = canvas(10, 8)
        d.polygon(points, fill="#ffef00", outline="#000000")
        save(im, f"arrow-{name}")


def decks_bg():
    im, d = page("#00085a", "REVIEW DECKS")
    tray(d, "#5a6b94", "#4a5273", "#314252", "#94a5bd")
    d.line([(4, 165), (95, 165)], fill="#94a5bd")
    icons(d)
    finish(im, d, "REVIEW DECKS", "decks")


def cards_bg():
    im, d = page("#084a4a", "MAP CARDS")
    d.ellipse([106, 14, 244, 108], fill="#085252")
    tray(d, "#8c948c", "#737b73", "#4a4a42", "#bdc6b5")
    d.line([(4, 165), (95, 165)], fill="#8c948c")
    for (x, y), colour in zip(((6, 168), (50, 168), (6, 176), (50, 176)), CROWNS):
        crown(d, x, y, colour)
    finish(im, d, "MAP CARDS", "cards")


def total_tag():
    im, d = canvas(64, 20)
    round_box(d, 1, 2, 66, 19, BLACK, BLACK, cut=3)
    round_box(d, 0, 0, 66, 17, TEAL, TEAL_EDGE, cut=3)
    d.rounded_rectangle([5, 1, 5 + small_width("MAP CARDS") + 6, 8], radius=3, fill=TEAL_DARK)
    small(d, 8, 2, "MAP CARDS")
    save(im, "total-tag")


def card_windows(kind, fill, shade):
    """The game's description window (coloured title bar over black), in the sizes the pages use."""
    for name, w, h, bar in (("desc", 142, 84, 13), ("card", 146, 40, 15)):
        im, d = canvas(w + 1, h + 2)
        d.rectangle([1, 2, w, h + 1], fill=BLACK)
        d.rectangle([0, 0, w - 1, h - 1], fill=fill, outline=shade)
        if name == "desc":
            d.rectangle([3, bar, w - 4, h - 4], fill=BLACK, outline=shade)
        else:
            d.rectangle([3, 3, 36, h - 4], fill=BLACK, outline=shade)
            d.rectangle([39, bar, w - 4, h - 4], fill=BLACK, outline=shade)
        save(im, f"{name}-{kind}")


def stock_row():
    """The value in a red square on its black strip."""
    im, d = canvas(42, 11)
    d.polygon([(8, 1), (40, 1), (41, 3), (41, 10), (8, 10)], fill=BLACK)
    d.rectangle([0, 0, 9, 9], fill="#d61000")
    d.line([(0, 9), (9, 9)], fill="#8c0018")
    save(im, "stock")


# ---------------------------------------------------------------- World Map
def map_bg():
    im, d = page(BLACK, "WORLD MAP")
    bands(d, 0, 14, W, ["#21634a", "#29735a", "#21634a", "#21634a"])
    y = 18
    for gap in (1, 1, 2, 2, 3, 3, 4, 5, 7):
        bands(d, 0, y, W, ["#184a39"])
        y += gap + 1
    for step in (0, 1, 2, 4, 6, 9, 12, 16, 21, 27, 34, 42, 51, 61):
        d.line([(0, 182 - step), (W, 182 - step)], fill="#184a39")
    bands(d, 0, 183, W, ["#21634a", "#29735a", "#21634a", "#184a39"])
    finish(im, d, "WORLD MAP", "map")


def room_tag():
    im, d = canvas(124, 16)
    d.polygon([(0, 8), (8, 0), (123, 0), (123, 15), (8, 15)], fill="#1052ce", outline="#002173")
    d.line([(8, 1), (123, 1)], fill="#216bef")
    d.line([(8, 14), (123, 14)], fill="#0039b5")
    save(im, "room-tag")


def floor_chip():
    im, d = canvas(30, 13)
    d.polygon([(0, 0), (25, 0), (29, 4), (29, 12), (0, 12)], fill="#108cbd", outline="#087ba5")
    d.line([(0, 1), (25, 1)], fill="#109cce")
    save(im, "floor-chip")


def key_button(name, mark):
    im, d = canvas(22, 20)
    round_box(d, 0, 0, 21, 19, "#08009c", BLACK, cut=4)
    round_box(d, 1, 1, 20, 18, "#000042", "#185ade", cut=4)
    d.rectangle([7, 9, 14, 10], fill=WHITE)
    if mark == "+":
        d.rectangle([10, 6, 11, 13], fill=WHITE)
    save(im, name)


# ---------------------------------------------------------------- tabs
def pill(name, text, state):
    """The menu's pointed buttons. on: the selected red one; off: navy; dim: unavailable."""
    w, h = 48, 18
    im, d = canvas(w, h)
    mid = (h - 1) // 2

    def hexagon(draw, inset, colour):
        x0, y0, x1, y1 = inset, inset, w - 1 - inset, h - 1 - inset
        draw.polygon([(x0 + 6, y0), (x1 - 6, y0), (x1, mid), (x1, h - 1 - mid), (x1 - 6, y1), (x0 + 6, y1),
                      (x0, h - 1 - mid), (x0, mid)], fill=colour)

    if state == "on":
        rims = ("#ff4a00", "#ffb500")
        rows = ["#100000", "#390000", "#630000", "#630000", "#8c0000", "#8c0000", "#8c0000", "#b50800",
                "#b50800", "#e72918", "#ff4221", "#ff4221"]
        ink, shadow = WHITE, "#732108"
    else:
        rims = ("#08009c", "#185ade" if state == "off" else "#213963")
        rows = (["#000042", "#000029", "#000029", "#000042", "#00005a", "#00005a", "#080073", "#08008c",
                 "#08009c", "#08009c", "#0010ce", "#0010ce"] if state == "off" else ["#000021"] * 12)
        ink, shadow = ("#5a94c6", "#31526b") if state == "off" else ("#31426b", "#10182f")
    hexagon(d, 0, BLACK)
    hexagon(d, 1, rims[0])
    hexagon(d, 2, rims[1])
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    hexagon(md, 3, 255)
    fill, fd = canvas(w, h)
    for i, colour in enumerate(rows):
        fd.line([(0, 3 + i), (w, 3 + i)], fill=colour)
    im.paste(fill, (0, 0), mask)
    glyphs.draw(im, (w - glyphs.width(text)) // 2, 5, text, rgba(ink), shadow=rgba(shadow))
    save(im, f"tab-{name}-{state}")


# ---------------------------------------------------------------- Battle and waiting
def battle_bg():
    """Sora's HUD window, the card hand's stage, and the two value windows."""
    im, d = page("#181421", "BATTLE")
    for y in range(16, 184, 7):
        offset = 0 if (y // 7) % 2 else 6
        for x in range(offset - 12, W, 12):
            d.rectangle([x + 1, y + 1, x + 10, y + 5], fill="#211c2c")
    shadowed(d, 4, 17, 243, 67, TEAL, TEAL_EDGE, cut=3)
    label(d, 56, 24, "SORA")
    round_box(d, 4, 72, 150, 183, "#08081a", COBALT_LIGHT, cut=4)
    round_box(d, 5, 73, 149, 182, None, "#0029a5", cut=4)
    shadowed(d, 156, 72, 243, 123, TEAL, TEAL_EDGE, cut=3)
    label(d, 162, 76, "CURRENT")
    shadowed(d, 156, 130, 243, 181, "#4a636b", "#294239", cut=3)
    label(d, 162, 134, "NEXT")
    finish(im, d, "BATTLE", "battle")


def hp_track():
    """The battle HUD's gauge: a white rounded frame around a dark channel."""
    im, d = canvas(180, 9)
    d.rounded_rectangle([0, 0, 179, 8], radius=4, fill="#ffffff", outline="#4a4a4a")
    d.rounded_rectangle([2, 2, 177, 6], radius=2, fill="#212121")
    save(im, "hp-track")


def value_circle():
    """The black, white-ringed disc a card's value sits in."""
    im, d = canvas(28, 28)
    d.ellipse([0, 0, 27, 27], fill="#000000")
    d.ellipse([1, 1, 26, 26], fill="#ffffff")
    d.ellipse([3, 3, 24, 24], fill="#000000")
    save(im, "value-circle")


def waiting_bg():
    im, d = canvas(colour=NAVY)
    bands(d, 0, 30, W, [COBALT_LIGHT, COBALT])
    bands(d, 0, 186, W, [COBALT_LIGHT, COBALT])
    save(im, "waiting")



# ---------------------------------------------------------------- Status extras
def pill_button(name, text, fill, edge, ink=WHITE, w=None):
    """A small pointed key in the header, the way the game shows L REM / ADD R."""
    w = w or small_width(text) + 14
    im, d = canvas(w, 12)
    d.polygon([(0, 5), (5, 0), (w - 6, 0), (w - 1, 5), (w - 6, 11), (5, 11)], fill=fill, outline=edge)
    small(d, (w - small_width(text)) // 2, 3, text, ink, shadow=edge)
    save(im, name)


def sleight_tabs():
    """ALL, attack, magic and friend over the sleight tray."""
    head = [".##.##.", "###.###", ".#####.", "#######", "#######", ".#####."]
    for index, key in enumerate(("all", "1", "2", "3")):
        for state in ("on", "off"):
            w = 22 if key == "all" else 18
            im, d = canvas(w, 11)
            d.polygon([(0, 10), (0, 2), (2, 0), (w - 3, 0), (w - 1, 2), (w - 1, 10)],
                      fill="#94a5bd" if state == "on" else "#314252")
            if key == "all":
                small(d, 4, 3, "ALL", WHITE if state == "on" else "#9c9c9c", shadow="#393939")
            elif key == "3":
                mark(d, 5, 3, head, "#e7e7e7")
            else:
                mark(d, 6, 3, *TYPES[index - 1])
            if state == "on":
                d.line([(2, 0), (w - 3, 0)], fill="#ff8400")
            save(im, f"tabsleight-{key}-{state}")


def new_tag():
    im, d = canvas(15, 7)
    d.rectangle([0, 0, 14, 6], fill="#e70000")
    small(d, 1, 1, "NEW")
    save(im, "new")


def sleight_windows():
    """The sleight's description window: a title bar in the type's colour over black."""
    for kind, fill, shade in (("1", "#b52118", "#6b0800"), ("2", "#1052ce", "#002173"), ("3", "#108c29", "#085218")):
        w, h = 156, 56
        im, d = canvas(w + 1, h + 2)
        d.rectangle([1, 2, w, h + 1], fill=BLACK)
        d.rectangle([0, 0, w - 1, h - 1], fill=fill, outline=shade)
        d.rectangle([2, 17, w - 3, h - 3], fill=BLACK, outline=shade)
        save(im, f"sleight-{kind}")
    for state, text in (("off", "R"), ("on", "R")):
        im, d = canvas(13, 11)
        d.rounded_rectangle([0, 0, 12, 10], radius=2, fill=WHITE if state == "off" else "#ffef00", outline=BLACK)
        small(d, 4, 3, text, BLACK)
        save(im, f"key-r-{state}")


def in_use():
    """CARDS IN USE, top right of Review Decks."""
    im, d = canvas(74, 17)
    d.polygon([(0, 3), (3, 0), (73, 0), (73, 16), (3, 16), (0, 13)], fill=TEAL, outline=TEAL_EDGE)
    small(d, 6, 2, "CARDS IN USE", shadow=TEAL_EDGE)
    save(im, "in-use")


# ---------------------------------------------------------------- World Cards
def floors_bg():
    """World Cards: a dim night over the castle's outline, with the floors' tray."""
    im, d = canvas(colour="#101c42")
    d.rectangle([0, 0, W, 13], fill=NAVY)
    gradient(d, 0, 14, W, 186, [(0, "#21396b"), (.45, "#29315a"), (1, "#101021")], step=6)
    spire = "#14203f"
    for x, top, w in ((96, 74, 9), (108, 50, 12), (124, 62, 10), (137, 82, 8), (82, 96, 12), (150, 104, 14)):
        d.polygon([(x, top + 12), (x + w // 2, top), (x + w, top + 12)], fill=spire)
        d.rectangle([x + 1, top + 12, x + w - 1, 186], fill=spire)
    d.polygon([(56, 186), (78, 132), (168, 132), (192, 186)], fill=spire)
    shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shade).rectangle([6, 48, 241, 185], fill=(0, 0, 0, 90))
    im.alpha_composite(shade)
    finish(im, d, "WORLD CARDS", "floors")


def world_bar():
    """The chosen floor's name bar, with its floor tab."""
    im, d = canvas(168, 27)
    d.polygon([(2, 12), (2, 4), (6, 0), (30, 0), (34, 4), (34, 12)], fill="#108cbd", outline="#087ba5")
    d.rectangle([0, 11, 167, 26], fill="#109cce")
    d.line([(0, 26), (167, 26)], fill="#087ba5")
    save(im, "world-bar")
    # the floor Sora is on is red; the cursor adds a yellow rim
    for name, fill, edge in (("on", "#e77b00", "#ffd600"), ("here", "#d6524a", "#a52921"),
                             ("sel", "#108cbd", "#ffd600")):
        im, d = canvas(30, 13)
        d.polygon([(0, 0), (25, 0), (29, 4), (29, 12), (0, 12)], fill=fill, outline=edge)
        save(im, f"floor-chip-{name}")


def floor_links():
    """The green path the game draws between two floors that both have a world."""
    line, rim = "#a5c64a", "#5a7321"
    im, d = canvas(60, 3)
    d.line([(0, 0), (59, 0)], fill=line)
    d.line([(0, 1), (59, 1)], fill=line)
    d.line([(0, 2), (59, 2)], fill=rim)
    save(im, "link-h")
    for side in ("left", "right"):
        # the left one reaches under the icons; the right one only has the chips to meet
        w = 28 if side == "left" else 12
        im, d = canvas(w, 49)
        near, far = (1, w - 1) if side == "left" else (10, 0)
        x0, x1 = sorted((near, far))
        d.rectangle([x0, 0, x1, 1], fill=line)
        d.rectangle([x0, 46, x1, 47], fill=line)
        d.rectangle([near - 1, 0, near, 47], fill=line)
        d.polygon([(near - 4, 25), (near - 1, 21), (near, 21), (near + 3, 25)], fill=line, outline=rim)
        save(im, f"link-{side}")


def world_windows():
    """The big world card's plate and its description box."""
    im, d = canvas(108, 124)
    round_box(d, 0, 0, 107, 123, "#4a7b8c", "#316373", cut=3)
    save(im, "world-plate")
    im, d = canvas(134, 34)
    d.rectangle([0, 0, 133, 33], fill="#109cce", outline="#087ba5")
    d.rectangle([3, 3, 130, 30], fill=BLACK)
    save(im, "world-desc")


# ---------------------------------------------------------------- Journal
GREEN, GREEN_DARK, LIME, COVER, PAPER, RULE = "#9cc65a", "#104a10", "#4ac600", "#4a528c", "#eff1fb", "#a5adbd"


def journal_plate(im, d, title):
    end = glyphs.width(title, bold=True) + 14
    d.polygon([(0, 1), (end, 1), (end + 7, 7), (end, 13), (0, 13)], fill="#31ad00", outline=WHITE)
    glyphs.draw(im, 6, 4, title, rgba(WHITE), shadow=rgba("#105200"), bold=True, slant=True)


def journal_titles():
    """An entry is headed by its section."""
    for title in ("STORY", "CARDS", "CHARACTERS"):
        im, d = canvas(glyphs.width(title, bold=True) + 22, 14)
        journal_plate(im, d, title)
        save(im, f"title-{title.lower()}")


def journal_cards():
    """The three-pointed crown frame the game lays over a card's picture, with its empty value circle."""
    for kind, fill, edge, rim in (("red", "#ff7b73", "#9c0018", "#e71800"), ("blue", "#73a5ff", "#002173", "#1052ce"),
                                  ("green", "#73e773", "#086b10", "#10a521"), ("black", "#6b6b6b", "#080808", "#313131"),
                                  ("yellow", "#ffe773", "#8c6300", "#d69c00")):
        im, d = canvas(29, 40)
        crown_shape = [(0, 2), (1, 2), (7, 8), (9, 8), (13, 0), (14, 0), (18, 8), (20, 8), (26, 2), (27, 2)]
        d.polygon(crown_shape + [(27, 38), (26, 39), (1, 39), (0, 38)], fill=fill, outline=edge)
        d.line([(3, 12), (24, 12)], fill=edge)
        d.rectangle([2, 13, 25, 37], fill=(0, 0, 0, 0))
        d.ellipse([17, 27, 28, 38], fill=BLACK, outline=WHITE)
        save(im, f"jcard-{kind}")


def page_plate():
    """PAGE L 001/017 R, top right of an entry."""
    im, d = canvas(92, 20)
    d.polygon([(0, 6), (4, 2), (91, 2), (91, 19), (4, 19), (0, 15)], fill="#f7c610", outline="#a57300")
    d.rounded_rectangle([7, 0, 33, 8], radius=3, fill="#8c6b00")
    small(d, 13, 2, "PAGE", WHITE)
    save(im, "page-plate")
    for side, text, points in (("l", "L", [(0, 5), (4, 0), (10, 0), (10, 9), (4, 9)]),
                               ("r", "R", [(0, 0), (6, 0), (10, 4), (10, 5), (6, 9), (0, 9)])):
        for state, fill, ink in (("on", WHITE, BLACK), ("off", "#c6a521", "#7b6300")):
            im, d = canvas(11, 10)
            d.polygon(points, fill=fill)
            small(d, 4 if side == "l" else 3, 3, text, ink)
            save(im, f"page-{side}-{state}")


def journal_base():
    im, d = canvas(colour=GREEN)
    d.rectangle([0, 0, W, 13], fill=GREEN_DARK)
    bands(d, 0, 6, W, [LIME, "#108c00"])
    bands(d, 0, 186, W, [LIME, "#108c00"])
    d.rectangle([0, 188, W, H], fill=GREEN_DARK)
    return im, d


def rings(d, x, top, bottom):
    for y in range(top, bottom, 9):
        d.rounded_rectangle([x, y, x + 9, y + 3], radius=1, fill="#181818")
        d.line([(x + 1, y + 1), (x + 8, y + 1)], fill="#636363")


def journal_list_bg():
    """The notebook open at its contents: the blue cover's side holds the categories."""
    im, d = journal_base()
    round_box(d, -4, 15, 86, 185, COVER, "#31396b", cut=3)
    d.rectangle([90, 16, W, 185], fill=PAPER)
    d.line([(90, 16), (90, 185)], fill=RULE)
    for y in range(43, 165, 11):
        d.line([(98, y), (242, y)], fill=RULE)
    rings(d, 84, 20, 182)
    journal_plate(im, d, "JOURNAL")
    save(im, "journal")


def journal_entry_bg():
    """An entry: the written page on the left, its picture on the right."""
    im, d = journal_base()
    d.rectangle([0, 16, 135, 185], fill=PAPER)
    d.line([(135, 16), (135, 185)], fill=RULE)
    for y in range(47, 169, 11):
        d.line([(3, y), (132, y)], fill=RULE)
    d.rectangle([140, 16, W, 185], fill=PAPER)
    for x in (147, 240):
        d.line([(x, 36), (x, 170)], fill=RULE)
    for y in (44, 162):
        d.line([(142, y), (245, y)], fill=RULE)
    rings(d, 133, 20, 182)
    save(im, "journal-entry")


def journal_parts():
    for state, fill, edge in (("on", "#f7c610", "#a57300"), ("off", "#313973", "#212952")):
        im, d = canvas(83, 14)
        d.polygon([(0, 0), (78, 0), (82, 4), (82, 13), (0, 13)], fill=fill, outline=edge)
        save(im, f"cat-{state}")
    im, d = canvas(128, 14)
    d.polygon([(0, 0), (123, 0), (127, 4), (127, 13), (0, 13)], fill="#f7c610", outline="#a57300")
    save(im, "name-plate")
    pill_button("btn-journal", "JOURNAL", "#31ad00", "#105200")
    pill_button("btn-back", "BACK", "#f7c610", "#6b4a00")
    pill_button("btn-floors", "WORLD CARDS", "#1052ce", "#002173")
    pill_button("btn-map", "WORLD MAP", "#1052ce", "#002173")
    for name, points in (("left", [(6, 0), (1, 4), (1, 5), (6, 9)]), ("right", [(1, 0), (6, 4), (6, 5), (1, 9)])):
        im, d = canvas(8, 10)
        d.polygon(points, fill="#ff7300", outline="#6b3100")
        save(im, f"arrow-{name}")


for build in (status_plate, sleight_tabs, new_tag, sleight_windows, in_use, floors_bg, world_bar, world_windows, floor_links,
              journal_list_bg, journal_entry_bg, journal_parts, journal_titles, journal_cards, page_plate, status_bg, decks_bg, cards_bg, map_bg, battle_bg, waiting_bg, equip_badge, total_tag, stock_row,
              room_tag, floor_chip, hp_track, value_circle, arrows, tray_tabs):
    build()
for n in (1, 2, 3):
    deck_window(n, "on")
    deck_window(n, "off")
for kind, fill, shade in (("red", "#d61000", "#8c0018"), ("green", "#10a508", "#086300"),
                          ("blue", "#1052ce", "#002173"), ("yellow", "#d69400", "#7b5200"),
                          ("black", "#4a4a5a", "#212131")):
    card_windows(kind, fill, shade)
key_button("zoom-in", "+")
key_button("zoom-out", "-")
for name, text in (("status", "Status"), ("decks", "Decks"), ("cards", "Cards"), ("map", "Map"), ("battle", "Battle")):
    for state in ("on", "off") + (("dim",) if name == "battle" else ()):
        pill(name, text, state)
print("ok", len(list(OUT.glob("*.png"))), "images")
