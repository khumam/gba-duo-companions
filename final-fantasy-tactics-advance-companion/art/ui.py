"""Draws the pack's art in the game's own palette (sampled from the Party screen, 2026-11-30).

    python3 art/ui.py        (from the pack folder)

assets/ui/floor.png: the Party / Status screens' floor, teal diamonds in a checker, one 24 x 24 tile (1 px = 1 ap).
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")
LIGHT, DARK = (0x60, 0x85, 0x88), (0x50, 0x74, 0x7A)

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

def corner_atlas(face, rim):
    """Four 4×4 stepped corners in one 8×8 image, with an ink outline."""
    tile = Image.new("RGBA", (4, 4))
    draw = ImageDraw.Draw(tile)
    colors = {"#": "#14232b", "r": rim, "f": face}
    for y, row in enumerate(("..##", ".#rr", "#rff", "#rff")):
        for x, key in enumerate(row):
            if key in colors:
                draw.point((x, y), fill=colors[key])
    atlas = Image.new("RGBA", (8, 8))
    atlas.paste(tile, (0, 0))
    atlas.paste(tile.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (4, 0))
    atlas.paste(tile.transpose(Image.Transpose.FLIP_TOP_BOTTOM), (0, 4))
    atlas.paste(tile.transpose(Image.Transpose.ROTATE_180), (4, 4))
    return atlas


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    floor().save(os.path.join(OUT, "floor.png"))
    print("wrote", os.path.join(OUT, "floor.png"))

    for name, face, rim in (
        ("olive", "#adbd4a", "#efff84"),
        ("slate", "#294b83", "#769ac4"),
        ("sand", "#d6a55a", "#ffce84"),
        ("gold", "#edcf85", "#fff0bc"),
        ("teal", "#395961", "#66898a"),
    ):
        corner_atlas(face, rim).save(os.path.join(OUT, f"trim-{name}.png"))
