"""Draws the pack's own art in Battle Network 4's PET colours: red for Red Sun, purple for Blue Moon.

    python3 art/ui.py        (from the pack folder)

assets/ui/grid.png    the backdrop: the PET's salmon ground with a darker grid every 8 px
assets/ui/emblem.png  an original sun mark for the slots where the game shows a character, 32 x 32
assets/ui/grid-bm.png, emblem-bm.png   the same two for Blue Moon (a crescent mark)
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def grid(ground="#e76b63", line="#d65a52"):
    im = Image.new("RGBA", (16, 16), hx(ground))
    px = im.load()
    for i in range(16):
        for j in (7, 15):
            px[i, j] = hx(line)
            px[j, i] = hx(line)
    return im


def emblem():
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(16, 0), (31, 15), (31, 16), (16, 31), (15, 31), (0, 16), (0, 15), (15, 0)], fill=hx("#f7fff7"))
    d.polygon([(16, 2), (29, 15), (29, 16), (16, 29), (15, 29), (2, 16), (2, 15), (15, 2)], fill=hx("#4a637b"))
    for a, b in (((15, 6), (16, 9)), ((15, 22), (16, 25)), ((6, 15), (9, 16)), ((22, 15), (25, 16))):
        d.rectangle([a, b], fill=hx("#ffe000"))
    for x, y in ((9, 9), (21, 9), (9, 21), (21, 21)):
        d.rectangle([x, y, x + 1, y + 1], fill=hx("#ffe000"))
    d.ellipse([11, 11, 20, 20], fill=hx("#ef5a21"), outline=hx("#ffe000"))
    return im


def emblem_bm():
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(16, 0), (31, 15), (31, 16), (16, 31), (15, 31), (0, 16), (0, 15), (15, 0)], fill=hx("#f7fff7"))
    d.polygon([(16, 2), (29, 15), (29, 16), (16, 29), (15, 29), (2, 16), (2, 15), (15, 2)], fill=hx("#4a637b"))
    d.ellipse([8, 8, 23, 23], fill=hx("#5ad6ff"))
    d.ellipse([13, 5, 27, 19], fill=hx("#4a637b"))
    for x, y in ((20, 13), (22, 19), (17, 6)):
        d.rectangle([x, y, x + 1, y + 1], fill=hx("#f7fff7"))
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    grid().save(os.path.join(OUT, "grid.png"))
    emblem().save(os.path.join(OUT, "emblem.png"))
    grid("#ad73d6", "#9c63c6").save(os.path.join(OUT, "grid-bm.png"))
    emblem_bm().save(os.path.join(OUT, "emblem-bm.png"))
    print("wrote", OUT)
