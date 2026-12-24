"""Draws the pack's window art: the blue windows of Tales of Phantasia's menus, at one pixel per game pixel.
Colours are sampled from the game screens (art/ref/). Everything here is an original drawing.

    python3 art/ui.py

The screen is 248 x 216 game pixels (the Thor at 5x). The game's own 240 x 160 picture sits 4 px in from the left;
the rest of the height holds the nav. layout.py places the text on the same grid."""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui"
OUT.mkdir(parents=True, exist_ok=True)

FILL, DARK, LIGHT, LIGHT2 = "#5ab5f7", "#4284de", "#e7ffff", "#b5ffff"
BACK, YELLOW, WHITE, GREY = "#16337a", "#ffff63", "#ffffff", "#c6c6c6"   # BACK: deep menu blue behind the windows
W, H = 248, 216
X0 = 4


def rgba(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def save(im, name):
    im.save(OUT / f"{name}.png")


def rect(d, x0, y0, x1, y1, fill):
    d.rectangle([x0, y0, x1, y1], fill=rgba(fill))


def window(d, x, y, w, h, fill=FILL):
    """A game window: light 2 px edge top and left, dark 2 px edge bottom and right."""
    rect(d, x, y, x + w - 1, y + h - 1, fill)
    rect(d, x, y, x + w - 1, y + 1, LIGHT)
    rect(d, x, y, x + 1, y + h - 1, LIGHT2)
    rect(d, x, y + h - 2, x + w - 1, y + h - 1, DARK)
    rect(d, x + w - 2, y, x + w - 1, y + h - 1, DARK)
    rect(d, x + w - 2, y, x + w - 1, y + 1, LIGHT)      # the corners the game blends
    rect(d, x, y + h - 2, x + 1, y + h - 1, LIGHT2)


def page(draw_windows):
    im = Image.new("RGBA", (W, H), rgba(BACK))
    d = ImageDraw.Draw(im)
    draw_windows(d)
    return im


def game(d, x, y, w, h):          # coordinates inside the game picture
    window(d, X0 + x, y, w, h)


# ---------------------------------------------------------------- pages
def party(d):
    game(d, 0, 0, 56, 160)
    for k in range(4):
        game(d, 56, 40 * k, 184, 40)


def status(d):
    game(d, 0, 0, 240, 160)


def equip(d):
    game(d, 0, 0, 80, 24)
    game(d, 84, 0, 156, 24)
    game(d, 0, 24, 72, 136)
    game(d, 72, 24, 168, 136)


def equip_pick(d):                 # the same windows, but the list takes the whole width
    game(d, 0, 0, 80, 24)
    game(d, 84, 0, 156, 24)
    game(d, 0, 24, 240, 136)


def items(d):
    game(d, 0, 0, 80, 24)
    game(d, 156, 0, 84, 24)
    game(d, 0, 24, 240, 100)
    game(d, 0, 124, 240, 36)


def options(d):
    game(d, 0, 0, 240, 160)


def head_and_main(head_w=80):
    def draw(d):
        game(d, 0, 0, head_w, 24)
        game(d, 0, 24, 240, 136)
    return draw


def strat(d):
    game(d, 0, 0, 112, 24)
    game(d, 0, 24, 112, 136)
    for k in range(4):
        game(d, 112, 40 * k, 128, 40)


SKY = [(27, 32, "#a5adff"), (32, 40, "#b5bdff"), (40, 48, "#c6ceff"), (48, 56, "#d6deff"), (56, 64, "#deefff"), (64, 72, "#e7f7ff")]
GROUND = [(72, 80, "#5ad65a"), (80, 88, "#52de52"), (88, 93, "#4ae74a")]


def form(d):
    game(d, 0, 0, 80, 24)
    game(d, 0, 95, 120, 32)
    game(d, 120, 95, 120, 32)
    game(d, 0, 127, 120, 33)
    game(d, 120, 127, 120, 33)
    # the picture of the formation: a grey-white-grey frame round a sky and a lawn
    rect(d, X0, 24, X0 + 239, 94, "#c6c6c6")
    rect(d, X0 + 1, 25, X0 + 238, 93, "#ffffff")
    rect(d, X0 + 2, 26, X0 + 237, 92, "#c6c6c6")
    for y0, y1, c in SKY + GROUND:
        rect(d, X0 + 3, y0, X0 + 236, y1 - 1, c)


for name, fn in (("party", party), ("status", status), ("equip", equip), ("equip-pick", equip_pick), ("items", items), ("options", options),
                 ("skill", head_and_main()), ("strat", strat), ("form", form), ("cooking", head_and_main()),
                 ("custom", head_and_main())):
    save(page(fn), f"bg-{name}")

# ---------------------------------------------------------------- nav: one window, a sliding block marks the page
NAVW, NAVH = 240, 26                 # the bar, x 4..243, y 170..195
SEGW, GEARW, SEGH = 52, 26, 22       # four page segments, then a divider (2) and the gear segment; inside the 2 px edge
NAVY_ON, GOLD = "#2a5cb8", YELLOW
bar = Image.new("RGBA", (NAVW, NAVH), (0, 0, 0, 0))
d = ImageDraw.Draw(bar)
window(d, 0, 0, NAVW, NAVH)
DIVX = 2 + 4 * SEGW                  # 210
rect(d, DIVX, 4, DIVX, NAVH - 5, DARK)
rect(d, DIVX + 1, 4, DIVX + 1, NAVH - 5, LIGHT2)
save(bar, "nav-bar")

block = Image.new("RGBA", (SEGW, SEGH), (0, 0, 0, 0))
d = ImageDraw.Draw(block)
rect(d, 0, 0, SEGW - 1, SEGH - 1, GOLD)
rect(d, 1, 1, SEGW - 2, SEGH - 2, NAVY_ON)
save(block, "nav-seg-on")

gblock = Image.new("RGBA", (GEARW, SEGH), (0, 0, 0, 0))
d = ImageDraw.Draw(gblock)
rect(d, 0, 0, GEARW - 1, SEGH - 1, GOLD)
rect(d, 1, 1, GEARW - 2, SEGH - 2, NAVY_ON)
save(gblock, "nav-gear-seg-on")

notch = Image.new("RGBA", (9, 4), (0, 0, 0, 0))     # the pointer above the open segment
d = ImageDraw.Draw(notch)
for k in range(4):
    rect(d, k, k, 8 - k, k, GOLD)
save(notch, "nav-notch")

COG = [
    "..X.X.X..",
    ".XXXXXXX.",
    "XXX...XXX",
    ".X.....X.",
    "XX.....XX",
    ".X.....X.",
    "XXX...XXX",
    ".XXXXXXX.",
    "..X.X.X..",
]
for on in (False, True):
    im = Image.new("RGBA", (GEARW, SEGH), (0, 0, 0, 0))
    ox, oy = (GEARW - 9) // 2, (SEGH - 9) // 2
    for yy, row in enumerate(COG):
        for xx, ch in enumerate(row):
            if ch == "X":
                im.putpixel((ox + xx, oy + yy), rgba(YELLOW if on else WHITE))
    save(im, f"nav-gear-{'on' if on else 'off'}")

# ---------------------------------------------------------------- pills and small bits
def plate(w, h, on):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    window(d, 0, 0, w, h, fill="#2a5cb8" if on else FILL)
    return im, d


for on in (False, True):
    im, d = plate(60, 16, on)
    save(im, "pill-on" if on else "pill-off")

hl = Image.new("RGBA", (240, 16), (0, 0, 0, 0))
d = ImageDraw.Draw(hl)
d.rectangle([0, 0, 239, 15], outline=rgba(LIGHT), width=1)
save(hl, "sel-row")

chip = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(chip)
d.ellipse([9, 4, 22, 17], outline=rgba(WHITE), width=2)
d.rectangle([7, 20, 24, 30], outline=rgba(WHITE), width=2)
save(chip, "nosprite")
print("ok", OUT)
