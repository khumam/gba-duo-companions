"""Draws the pack's art in Battle Network 3's own palette (sampled from the PET screens in art/ref/, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

assets/ui/grid.png     the backdrop: the MegaMan / Navi Customizer screen's dark grey with a teal grid every 8 px
assets/ui/cursor.png   the PET's green arrow for list rows, 8 x 8 (the tab bar uses cursor-green.png, as in Battle Network 1)
assets/ui/emblem.png   an original net-node mark for the character slots, 32 x 32
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def grid():
    im = Image.new("RGB", (16, 16), hx("#5a5a5a"))
    px = im.load()
    for i in range(16):
        for j in (7, 15):
            px[i, j] = hx("#4a7a63")
            px[j, i] = hx("#4a7a63")
    return im


CURSOR = ["kkkk....", "kgGgk...", "kgGGgk..", "kgGGGgk.", "kgGGGgk.", "kgGGgk..", "kgGgk...", "kkkk...."]


def cursor():
    col = {"k": hx("#184a10") + (255,), "g": hx("#21ad10") + (255,), "G": hx("#52ef21") + (255,)}
    im = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(CURSOR):
        for x, c in enumerate(row):
            if c in col:
                px[x, y] = col[c]
    return im


def emblem():
    """The pack's own mark for the slots where the game shows a character: a net node in a chip frame, 32 x 32."""
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, 30, 30], fill=hx("#4a5a63") + (255,), outline=hx("#ef8452") + (255,))
    for a, b in (((16, 16), (7, 7)), ((16, 16), (25, 9)), ((16, 16), (9, 25)), ((16, 16), (24, 24))):
        d.line([a, b], fill=hx("#4a7a63") + (255,), width=2)
        d.rectangle([b[0] - 2, b[1] - 2, b[0] + 2, b[1] + 2], fill=hx("#fff7ce") + (255,))
    d.polygon([(16, 10), (22, 16), (16, 22), (10, 16)], fill=hx("#52ef21") + (255,), outline=hx("#184a10") + (255,))
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    grid().save(os.path.join(OUT, "grid.png"))
    cursor().save(os.path.join(OUT, "cursor.png"))
    emblem().save(os.path.join(OUT, "emblem.png"))
    print("wrote", OUT)
