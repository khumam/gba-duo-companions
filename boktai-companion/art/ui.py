"""Draws the pack's window art: the SELECT menu of Boktai (ITEM and WEAPON), copied from art/ref/ at one pixel
per game pixel. Colours are sampled from the game screens. Everything here is drawn in code; the gun, item pictures, list glyphs and the
map marker are not here: main.lua reads them from the player's ROM.

    python3 art/ui.py

The screen is 248 x 216 game pixels (the Thor at 5x): the game's menu stretched over the taller screen by giving
its windows more rows, never by stretching pixels, with the nav below. geometry.py holds the shared positions."""
import random
from pathlib import Path

from PIL import Image, ImageDraw

import gameglyphs
from geometry import BOTTOM, GEAR_W, HUD_DY, LEFT, LEFT_END, NAV_H, NAV_W, RIGHT, RIGHT_END, WHEEL

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"
OUT.mkdir(parents=True, exist_ok=True)

# sampled from the game (GBA 5-bit colours)
CREAM, CREAM2, CREAM3, CREAM4 = "#ffefbd", "#fff7c6", "#f7deb5", "#ffffd6"
PEACH, PEACH2, SAND = "#f7d6a5", "#f7ce94", "#f7bd5a"
MAROON, DARK, BROWN, ORANGE = "#731800", "#520800", "#9c4218", "#e77b29"
YELLOW, RIM, PALEYEL, WHITE = "#ffff6b", "#ff5200", "#ffff8c", "#ffffef"
GREEN, FLAME, GREY, GREYD = "#00ff00", "#ff9442", "#737373", "#212121"
W, H = 248, 216
X0 = 4


def rgba(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def canvas(w=W, h=H, colour=None):
    im = Image.new("RGBA", (w, h), rgba(colour) if colour else (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    im.save(OUT / f"{name}.png")


def rect(d, x0, y0, x1, y1, fill=None, outline=None):
    """Inclusive corners."""
    d.rectangle([x0, y0, x1, y1], fill=rgba(fill) if fill else None, outline=rgba(outline) if outline else None)


def dither_bg(im):
    """The page's cream, speckled the way the game's is (three close tones)."""
    rnd = random.Random(7)
    px = im.load()
    tones = [rgba(CREAM)] * 6 + [rgba(CREAM2)] * 2 + [rgba(CREAM3)] * 2
    for y in range(im.height):
        for x in range(im.width):
            px[x, y] = rnd.choice(tones)


def paste_text(im, x, y, text, fill, fringe=None):
    """The menu lettering baked at its own size (gameglyphs), top of the capitals at y."""
    gameglyphs.draw(im, x, y, text, rgba(fill), rgba(fringe) if fringe else None)


def centred(im, x0, x1, y, text, fill, fringe=None):
    paste_text(im, x0 + (x1 - x0 + 1 - gameglyphs.width(text)) // 2, y, text, fill, fringe)


def pentagon(d, x0, y0, x1, y1, pointing_left):
    """The L / R key heads: a maroon box with its outer end pointed."""
    mid = (y0 + y1) // 2
    if pointing_left:
        d.polygon([(x0, mid), (x0 + 5, y0), (x1, y0), (x1, y1), (x0 + 5, y1)], fill=rgba(MAROON))
    else:
        d.polygon([(x0, y0), (x1 - 5, y0), (x1, mid), (x1 - 5, y1), (x0, y1)], fill=rgba(MAROON))


def title(im, d, label, plate_w):
    """`L [ TITLE ] R` across the top, like the game's SELECT menu."""
    x = X0
    pentagon(d, x, 1, x + 13, 14, True)
    paste_text(im, x + 5, 2, "L", YELLOW, ORANGE)
    plate_x = x + 15
    rect(d, plate_x, 2, plate_x + plate_w, 14, MAROON)
    d.point((plate_x, 2), fill=(0, 0, 0, 0))
    d.point((plate_x + plate_w, 2), fill=(0, 0, 0, 0))
    d.point((plate_x, 14), fill=(0, 0, 0, 0))
    d.point((plate_x + plate_w, 14), fill=(0, 0, 0, 0))
    centred(im, plate_x, plate_x + plate_w, 3, label, YELLOW, ORANGE)
    bx = plate_x + plate_w + 2
    rect(d, bx, 2, bx + 3, 14, BROWN)
    rect(d, bx + 6, 2, bx + 9, 14, ORANGE)
    rx = bx + 13
    pentagon(d, rx, 1, rx + 13, 14, False)
    paste_text(im, rx + 4, 2, "R", YELLOW, ORANGE)


def box_window(d, x0, y0, x1, y1, fill, double_top=True):
    """The game's text windows: a dark frame, thicker on top and below."""
    rect(d, x0, y0, x1, y1, DARK)
    rect(d, x0 + 1, y0 + (2 if double_top else 1), x1 - 1, y1 - (2 if double_top else 1), fill)


def hud(im):
    """Clock pill, the life bar frame and the gun-energy frame (the live parts go on top), HUD_DY rows lower."""
    layer, d = canvas()
    # clock
    rect(d, 55, 119, 98, 129, PALEYEL)
    # life: heart cap + green well
    rect(d, X0, 128, X0 + 57, 136, DARK)
    rect(d, X0 + 1, 129, X0 + 15, 135, YELLOW)
    rect(d, X0 + 16, 129, X0 + 56, 135, GREYD)
    heart = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
    for r, row in enumerate(heart):
        for c, ch in enumerate(row):
            if ch == "#":
                d.point((X0 + 5 + c, 130 + r - 1), fill=rgba(BROWN))
    # energy: sun cap, gauge, gun cap
    rect(d, X0, 138, X0 + 96, 152, DARK)
    rect(d, X0 + 1, 139, X0 + 15, 151, YELLOW)
    rect(d, X0 + 16, 139, X0 + 80, 151, DARK)
    rect(d, X0 + 17, 140, X0 + 79, 145, GREYD)
    for i in range(8):
        rect(d, X0 + 17 + i * 8, 147, X0 + 17 + i * 8 + 6, 150, GREY)
    rect(d, X0 + 81, 139, X0 + 95, 151, YELLOW)
    sun = ["..#...#..", "#...#...#", "...###...", ".#######.", "...###...", "#...#...#", "..#...#.."]
    for r, row in enumerate(sun):
        for c, ch in enumerate(row):
            if ch == "#":
                d.point((X0 + 3 + c, 142 + r), fill=rgba(BROWN))
    gun = [".....##..", "..#####..", ".########", "##.#.....", ".#.##....", "...##...."]
    for r, row in enumerate(gun):
        for c, ch in enumerate(row):
            if ch == "#":
                d.point((X0 + 84 + c, 142 + r), fill=rgba(BROWN))
    rect(d, X0 + 81, 155, X0 + 95, 159, DARK)
    rect(d, X0 + 82, 156, X0 + 94, 158, FLAME)
    im.alpha_composite(layer.crop((0, 0, W, H - HUD_DY)), (0, HUD_DY))


def list_panel(d):
    rect(d, RIGHT, 11, RIGHT_END, BOTTOM, BROWN)
    rect(d, RIGHT + 1, 12, RIGHT_END - 1, BOTTOM - 1, PEACH)


def arrows(d, x, top, bottom):
    for dy, up in ((top, True), (bottom, False)):
        for i in range(3):
            if up:
                d.line([(x - i, dy + i), (x + i, dy + i)], fill=rgba(BROWN))
            else:
                d.line([(x - i, dy + 2 - i), (x + i, dy + 2 - i)], fill=rgba(BROWN))


# ------------------------------------------------------------------ pages
def page_bg():
    im, d = canvas(colour=CREAM)
    dither_bg(im)
    return im, ImageDraw.Draw(im)


NAV_ICONS = {
    # 13 x 12 pictures, ops are (x0, y0, x1, y1, colour key): "c" body, "d" detail. ITEM is a fruit like the game's items.
    "item": [(6, 0, 6, 2, "c"), (7, 0, 10, 1, "d"), (2, 3, 10, 3, "c"), (1, 4, 11, 9, "c"), (2, 10, 10, 10, "c"), (4, 11, 8, 11, "c"), (3, 5, 3, 6, "d")],
    "weapon": [(1, 2, 11, 4, "c"), (11, 1, 12, 2, "c"), (2, 3, 9, 3, "d"), (7, 5, 10, 11, "c"), (4, 5, 6, 7, "c"), (5, 5, 5, 6, "d")],
    "map": [(0, 1, 12, 1, "c"), (0, 10, 12, 10, "c"), (0, 1, 0, 10, "c"), (12, 1, 12, 10, "c")]
           + [(x, y, x, y, "d") for x, y in ((3, 3), (4, 4), (5, 5), (6, 6), (7, 7), (9, 3), (8, 4), (4, 8), (3, 7), (9, 7), (8, 8))],
}


def nav_plate(key, selected, w=NAV_W, h=NAV_H):
    """Solar tab: the icon beside a four-cell gauge; the open page fills orange with a full yellow gauge."""
    im, d = canvas(w, h)
    rect(d, 0, 0, w - 1, h - 1, DARK if selected else BROWN)
    rect(d, 1, 1, w - 2, h - 2, ORANGE if selected else PEACH)
    body, detail = (CREAM, MAROON) if selected else (MAROON, SAND)
    ox, oy = 6, 3
    for x0, y0, x1, y1, k in NAV_ICONS[key]:
        rect(d, ox + x0, oy + y0, ox + x1, oy + y1, body if k == "c" else detail)
    for i in range(4):
        rect(d, 24 + i * 11, 7, 24 + i * 11 + 8, 10, YELLOW if selected else GREY)
    return im


def build_item():
    im, d = page_bg()
    title(im, d, "ITEM", 53)
    # description window, then what the gun carries (lens, frame)
    box_window(d, LEFT, 46, LEFT_END, 108, CREAM3)
    box_window(d, LEFT, 111, LEFT_END, 144, PEACH)
    hud(im)
    list_panel(d)
    arrows(d, (RIGHT + RIGHT_END + 1) // 2, 6, 181)
    save(im, "bg-item")


WHEEL_LABEL = {"battery": "BATTERY", "frame": "FRAME", "grenade": "GRENADE", "lens": "LENS"}


def build_weapon():
    im, d = page_bg()
    title(im, d, "WEAPON", 58)
    # the wheel: four plates, the picked one is drawn live as a yellow plate (wheel-<name>-on)
    for key, (x, y, w, h) in WHEEL.items():
        label = WHEEL_LABEL[key]
        pl, pd = canvas(w, h)
        rect(pd, 0, 0, w - 1, h - 1, ORANGE)
        rect(pd, 1, 1, w - 2, h - 2, PEACH2)
        centred(pl, 0, w - 1, 1, label, BROWN, SAND)
        im.alpha_composite(pl, (x, y))
        on, od = canvas(w, h)
        rect(od, 0, 0, w - 1, h - 1, RIM)
        rect(od, 1, 1, w - 2, h - 2, YELLOW)
        centred(on, 0, w - 1, 1, label, BROWN, ORANGE)
        save(on, f"wheel-{key}-on")
    # equipment list window
    box_window(d, LEFT, 59, LEFT_END, 144, PEACH, double_top=True)
    arrows(d, (LEFT + LEFT_END + 1) // 2, 55, 145)
    # gun picture and description
    rect(d, RIGHT, 3, RIGHT_END, 124, DARK)
    rect(d, RIGHT + 2, 5, RIGHT_END - 2, 122, WHITE)
    box_window(d, RIGHT, 128, RIGHT_END, BOTTOM, CREAM3)
    hud(im)
    save(im, "bg-weapon")


def build_map():
    """The MAP page's fallback (an area card on sand, for an area with no map) and the pieces drawn over the live map:
    title plate and footer bar."""
    im, d = canvas(colour="#fff7c6")
    rnd = random.Random(11)
    px = im.load()
    tones = ["#fff7c6"] * 6 + ["#ffef9c"] * 3 + ["#f7de8c"]
    for y in range(H):
        for x in range(W):
            px[x, y] = rgba(rnd.choice(tones))
    for _ in range(40):
        x, y, s = rnd.randrange(6, 238), rnd.randrange(18, 168), rnd.choice((3, 4, 5, 6))
        for i in range(s):
            rect(d, x - i, y + i, x + i, y + i, "#efd65a")
        rect(d, x, y + s - 1, x + s - 1, y + s - 1, "#dead31")
    d = ImageDraw.Draw(im)
    title(im, d, "MAP", 44)
    # footer bar with the area name
    rect(d, 0, 172, W - 1, BOTTOM - 1, MAROON)
    # area card
    box_window(d, LEFT, 45, RIGHT_END, 101, PEACH, double_top=True)
    rect(d, LEFT + 3, 48, RIGHT_END - 3, 98, PEACH2)
    # note window
    box_window(d, LEFT, 107, RIGHT_END, 143, CREAM3)
    save(im, "bg-map")
    # drawn over the live map: the page's title plate and the footer bar
    top, td = canvas(W, 24)
    title(top, td, "MAP", 44)
    save(top, "map-title")
    foot, fd = canvas(W, 16)
    rect(fd, 0, 0, W - 1, 15, MAROON)
    save(foot, "map-foot")


GEAR = ("....##....", ".##.##.##.", ".########.", "..##..##..", "###....###",
        "###....###", "..##..##..", ".########.", ".##.##.##.", "....##....")


def gear_plate(selected, w=GEAR_W, h=NAV_H):
    im, d = canvas(w, h)
    rect(d, 0, 0, w - 1, h - 1, DARK if selected else BROWN)
    rect(d, 1, 1, w - 2, h - 2, ORANGE if selected else PEACH)
    ox, oy = (w - 10) // 2, (h - 10) // 2
    for j, line in enumerate(GEAR):
        for i, ink in enumerate(line):
            if ink == "#":
                d.point((ox + i, oy + j), fill=rgba(CREAM if selected else BROWN))
    return im


def build_options():
    im, d = page_bg()
    title(im, d, "OPTIONS", 70)
    box_window(d, LEFT, 24, RIGHT_END, 104, PEACH, double_top=True)
    rect(d, LEFT + 6, 67, RIGHT_END - 6, 68, PEACH2)      # divider between the two rows
    save(im, "bg-options")
    # the state pill of the GAME CHANGES row: off and on
    for key, fill, rim in (("off", PEACH2, BROWN), ("on", YELLOW, RIM)):
        p, pd = canvas(78, 18)
        rect(pd, 0, 0, 77, 17, rim)
        rect(pd, 1, 1, 76, 16, fill)
        save(p, f"pill-{key}")


def build_pills():
    for key in ("item", "weapon", "map"):
        save(nav_plate(key, True), f"nav-{key}-on")
        save(nav_plate(key, False), f"nav-{key}-off")
    save(gear_plate(True), "nav-gear-on")
    save(gear_plate(False), "nav-gear-off")
    im, d = canvas(9, 14)
    rect(d, 0, 0, 8, 13, RIM)
    rect(d, 1, 1, 7, 12, YELLOW)
    rect(d, 2, 2, 3, 11, BROWN)                     # a narrower E than the font's, to sit inside the tag
    for y0, x1 in ((2, 6), (6, 5), (10, 6)):
        rect(d, 2, y0, x1, y0 + 1, BROWN)
    save(im, "etag")
    # selection bar of a list row (rim + yellow)
    for name, w in (("sel-item", 134), ("sel-weapon", 100)):
        im, d = canvas(w, 16)
        rect(d, 0, 0, w - 1, 15, RIM)
        rect(d, 1, 1, w - 2, 14, YELLOW)
        save(im, name)
    # the message banner, over the three tabs (not the gear) while a message is up
    im, d = canvas(218, NAV_H)
    rect(d, 0, 0, 217, NAV_H - 1, DARK)
    rect(d, 1, 1, 216, NAV_H - 2, PALEYEL)
    save(im, "msg-bar")


def build_waiting():
    im, d = page_bg()
    rect(d, X0 + 20, 70, X0 + 220, 122, DARK)
    rect(d, X0 + 22, 72, X0 + 218, 120, MAROON)
    name = Image.new("RGBA", (gameglyphs.width("BOKTAI") + 2, 12), (0, 0, 0, 0))
    paste_text(name, 0, 0, "BOKTAI", YELLOW, ORANGE)
    name = name.resize((name.width * 2, name.height * 2), Image.NEAREST)
    im.alpha_composite(name, ((W - name.width) // 2, 78))
    centred(im, 0, W - 1, 104, "WAITING FOR THE GAME", PEACH)
    save(im, "bg-waiting")


def main():
    build_item()
    build_weapon()
    build_map()
    build_options()
    build_pills()
    build_waiting()
    print("ok", OUT)


if __name__ == "__main__":
    main()
