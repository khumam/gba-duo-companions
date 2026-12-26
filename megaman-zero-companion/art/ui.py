"""Draws the pack's art in Mega Man Zero's pause-screen palette (sampled from art/ref/, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

assets/ui/grid.png        the pause screen's floor: dark brown with a brown 1 px grid every 8 px
assets/ui/w-<weapon>.png  original 16 x 16 icons for the four weapons (drawn here, not cut from the game), in the
                          pause screen's colours: Z Buster, Z Saber, Triple Rod, Shield Boomerang
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "ui")


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def grid():
    im = Image.new("RGB", (16, 16), hx("#291008")[:3])
    px = im.load()
    for i in range(16):
        for j in (7, 15):
            px[i, j] = hx("#3d200c")[:3]
            px[j, i] = hx("#3d200c")[:3]
    return im


# 16 x 16 pixel art, one letter per colour
PAL = {
    "k": "#1a0a04", "w": "#ffffff", "s": "#adb5bd", "d": "#6b6363", "g": "#39d639", "G": "#a5ff8c",
    "r": "#d63131", "R": "#ff8c84", "y": "#ffbd42", "b": "#3973de", "B": "#8cc6ff",
}

ICONS = {
    "buster": [
        "................",
        "................",
        "................",
        "....kkkkkkk.....",
        "...kssssssskk...",
        "..ksswwwssssskkk",
        "..ksssssssssBBBk",
        "..kdddsssssskkk.",
        "...kkdddkkkk....",
        "....kddk........",
        "....kddk........",
        "....kdddk.......",
        ".....kkkk.......",
        "................",
        "................",
        "................",
    ],
    "saber": [
        "...........kk...",
        "..........kGGk..",
        ".........kGgGk..",
        "........kGgGk...",
        ".......kGgGk....",
        "......kGgGk.....",
        ".....kGgGk......",
        "....kGgGk.......",
        "...kkGGk........",
        "..kssk.k........",
        ".ksswk..........",
        "kdsskk..........",
        "kddk.k..........",
        ".kk.............",
        "................",
        "................",
    ],
    "rod": [
        "............kkk.",
        "...........kwsk.",
        "..........kwsk..",
        ".........kssk...",
        "........kssk....",
        ".......kssk.....",
        "......kssk......",
        ".....kssk.......",
        "....kssk........",
        "...kyyk.........",
        "..kyyk..........",
        ".kddk...........",
        "kddk............",
        "kkk.............",
        "................",
        "................",
    ],
    "crystal": [
        "................",
        ".......kk.......",
        "......kBBk......",
        ".....kBwBbk.....",
        "....kBwBBbbk....",
        "...kBwBBBbbbk...",
        "...kBBBBbbbbk...",
        "..kBBBBbbbbbbk..",
        "..kbBBBbbbbbdk..",
        "...kbBBbbbbdk...",
        "...kbbBbbbddk...",
        "....kbbbbddk....",
        ".....kbbddk.....",
        "......kbdk......",
        ".......kk.......",
        "................",
    ],
    "boomerang": [
        "................",
        ".....kkkkkk.....",
        "...kkGGGGGGkk...",
        "..kGGgggggggGk..",
        "..kGgkkkkkkgGk..",
        ".kGgk.kggk.kgGk.",
        ".kGgk.kgGk.kgGk.",
        ".kGgk..kk..kgGk.",
        ".kGgk..kk..kgGk.",
        ".kGgk.kgGk.kgGk.",
        "..kGgkkkkkkgGk..",
        "..kGGgggggggGk..",
        "...kkGGGGGGkk...",
        ".....kkkkkk.....",
        "................",
        "................",
    ],
}


def icon(rows):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in PAL:
                px[x, y] = hx(PAL[c])
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    grid().save(os.path.join(OUT, "grid.png"))
    for k, rows in ICONS.items():
        icon(rows).save(os.path.join(OUT, ("%s.png" if k == "crystal" else "w-%s.png") % k))
    print("wrote", OUT)
