"""Draws the pack's art in Battle Network 2's own palette (sampled from the PET screens in art/ref/, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

assets/ui/grid.png     the PET's backdrop: dark slate with a lighter 1 px grid every 8 px (Subchips / MegaMan screens)
assets/ui/cursor.png   the green arrow for list rows (the tab bar uses cursor-green.png, Battle Network 1 pack)

"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def grid():
    im = Image.new("RGB", (16, 16), hx("#313939"))
    px = im.load()
    for i in range(16):
        for j in (7, 15):
            px[i, j] = hx("#4a5a63")
            px[j, i] = hx("#4a5a63")
    for j in (7, 15):
        for k in (7, 15):
            px[j, k] = hx("#5a6b6b")
    return im


CURSOR = [
    "kkkk....",
    "kgGgk...",
    "kgGGgk..",
    "kgGGGgk.",
    "kgGGGgk.",
    "kgGGgk..",
    "kgGgk...",
    "kkkk....",
]


def cursor():
    col = {"k": hx("#184a10") + (255,), "g": hx("#21ad10") + (255,), "G": hx("#52ef21") + (255,)}
    im = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(CURSOR):
        for x, c in enumerate(row):
            if c in col:
                px[x, y] = col[c]
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    grid().save(os.path.join(OUT, "grid.png"))
    cursor().save(os.path.join(OUT, "cursor.png"))
    print("wrote", OUT)
