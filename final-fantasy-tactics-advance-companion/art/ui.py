"""Draws the pack's art in the game's own palette (sampled from the Party screen, 2026-11-30).

    python3 art/ui.py        (from the pack folder)

assets/ui/floor.png: the Party / Status screens' floor, teal diamonds in a checker, one 24 x 24 tile (1 px = 1 ap).
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")
LIGHT, DARK = (0x64, 0x93, 0x96), (0x43, 0x6A, 0x73)

def floor(size=24):
    im = Image.new("RGB", (size, size), LIGHT)
    h = size // 2
    px = im.load()
    for y in range(size):
        for x in range(size):
            # a diamond whose corners touch the tile's edge midpoints: the tiles join into a diamond checker
            if abs(x - h + 0.5) + abs(y - h + 0.5) <= h:
                px[x, y] = DARK
    return im

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    floor().save(os.path.join(OUT, "floor.png"))
    print("wrote", os.path.join(OUT, "floor.png"))
