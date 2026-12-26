#!/usr/bin/env python3
"""Cuts the game's white glove cursor from the menu screenshot (art/ref/menu.png, harness capture of the US ROM):
the window's blue is made transparent.   python3 art/ui.py"""
import os
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
im = Image.open(os.path.join(here, "ref", "menu.png")).convert("RGB").resize((240, 160), Image.NEAREST)
hand = im.crop((154, 28, 168, 40)).convert("RGBA")
px = hand.load()
for y in range(hand.height):
    for x in range(hand.width):
        r, g, b, a = px[x, y]
        if b > r + 40:
            px[x, y] = (0, 0, 0, 0)
out = os.path.join(here, "..", "assets", "ui")
os.makedirs(out, exist_ok=True)
hand.save(os.path.join(out, "hand.png"))
print("ok", hand.size)
