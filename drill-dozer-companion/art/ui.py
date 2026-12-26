"""Draws the pack's backdrop in Drill Dozer's own palette (sampled from the trailer screens in art/ref/, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

assets/ui/rings.png   248 x 216 (1 px = 1 ap): the orange backdrop with the soft pink / peach rings that sweep in from
                      the left edge of the Equipment and Treasures screens. Close values only, so it stays calm.
"""
import math
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def rings(w=248, h=216):
    im = Image.new("RGB", (w, h), hx("#ffad18"))
    px = im.load()
    cx, cy = -40, 108                      # the rings' centre sits off the left edge, as in the game
    bands = [(110, "#ff9c52"), (128, "#ffad18"), (150, "#ffb84a"), (172, "#ffad18"), (196, "#ffc46a"), (214, "#ffad18")]
    for y in range(h):
        for x in range(w):
            r = math.hypot(x - cx, y - cy)
            col = "#ffd6ce"                # inner pink disc
            for edge, c in bands:
                if r >= edge:
                    col = c
            if r < bands[0][0]:
                col = "#ffd6ce" if r > 96 else "#ffc8be"
            px[x, y] = hx(col)
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    rings().save(os.path.join(OUT, "rings.png"))
    print("wrote", OUT)
