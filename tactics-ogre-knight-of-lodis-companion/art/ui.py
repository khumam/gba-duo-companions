"""Draws the pack's textures in the game's own palette (sampled from the Organize / Data screens, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

The Knight of Lodis paints every surface with short diagonal brush strokes: the pale-yellow menu windows
(#ffff8c with #dee78c strokes) and the olive cloth behind the Organize grid (#6f7346 with #807f46 / #535631).
Each texture is one seamless 24 x 24 tile at 1 px = 1 ap (one GBA pixel), so it lines up with the 248 x 216 ap grid.

assets/ui/cloth.png   the olive backdrop (the quiet 60 %)
assets/ui/paper.png   the parchment window fill
assets/ui/slot.png    a dimmed parchment: an unselected unit / item slot, as the game greys the ones not chosen
"""
import os
import random

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")
SIZE = 24


def hex2(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def strokes(base, ink, light=None, n=26, seed=7, length=(2, 4)):
    """Short '/' strokes, wrapped at the edges so the tile repeats without a seam."""
    rnd = random.Random(seed)
    im = Image.new("RGB", (SIZE, SIZE), hex2(base))
    px = im.load()
    for _ in range(n):
        x, y = rnd.randrange(SIZE), rnd.randrange(SIZE)
        for k in range(rnd.randint(*length)):
            px[(x + k) % SIZE, (y - k) % SIZE] = hex2(ink)
        if light and rnd.random() < 0.35:   # a lit pixel on the stroke's upper edge, as the game's brushwork has
            px[(x + 1) % SIZE, (y - 2) % SIZE] = hex2(light)
    return im


def cloth():
    im = strokes("#6f7346", "#807f46", n=34, seed=3, length=(2, 5))
    px = im.load()
    rnd = random.Random(11)
    for _ in range(22):   # darker fibres between the light ones
        x, y = rnd.randrange(SIZE), rnd.randrange(SIZE)
        for k in range(rnd.randint(2, 3)):
            px[(x + k) % SIZE, (y - k) % SIZE] = hex2("#63673d")
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    cloth().save(os.path.join(OUT, "cloth.png"))
    strokes("#ffff8c", "#dee78c", light="#ffffef", n=30, seed=5).save(os.path.join(OUT, "paper.png"))
    strokes("#a5ad63", "#9a9f58", light="#b8bf74", n=26, seed=9).save(os.path.join(OUT, "slot.png"))
    print("wrote", OUT)
