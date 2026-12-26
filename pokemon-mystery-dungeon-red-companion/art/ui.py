"""Draws the pack's art in Red Rescue Team's menu palette (sampled from art/ref/, 2026-12-01).

    python3 art/ui.py        (from the pack folder)

assets/ui/cursor.png  the menu's white cursor triangle (5 x 7, drawn here) with the black edge the game gives text
assets/ui/gear.png    the Settings gear, skill/assets/cog.svg in light pink (svgicon.py)
"""
import os
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(HERE, "..")
OUT = os.path.join(PACK, "assets", "ui")

CURSOR = [
    "k.....",
    "kwk...",
    "kwwk..",
    "kwwwk.",
    "kwwk..",
    "kwk...",
    "k.....",
]


def cursor():
    im = Image.new("RGBA", (6, 7), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(CURSOR):
        for x, c in enumerate(row):
            if c == "w":
                px[x, y] = (255, 255, 255, 255)
            elif c == "k":
                px[x, y] = (0, 0, 0, 255)
    return im.crop((0, 0, 5, 7))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    cursor().save(os.path.join(OUT, "cursor.png"))
    tools = os.path.join(PACK, "..", "skill")
    subprocess.run([sys.executable, "-I", os.path.join(tools, "tools", "packkit", "svgicon.py"), os.path.join(tools, "assets", "cog.svg"),
                    os.path.join(OUT, "gear.png"), "--color", "#ffc6ff"], check=True)
    print("wrote", OUT)
