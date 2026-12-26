#!/usr/bin/env python3
"""Cuts the game's own menu portraits (one per character record 0-11) from the party screens captured in
the harness (art/ref/party-*.png, US ROM, party slots written so every record shows).   python3 art/ui.py"""
import os
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(here, "..", "assets")
def shot(n): return Image.open(os.path.join(here, "ref", n)).convert("RGB").resize((240, 160), Image.NEAREST)
for rec in range(12):
    im = shot("party-%d.png" % (rec // 5))
    k = rec % 5
    im.crop((5, 12 + 28 * k, 37, 36 + 28 * k)).save(os.path.join(OUT, "portraits", "p%d.png" % rec))
print("ok")  # the glove (assets/ui/hand.png) is the FFV pack's cut of the same white glove
# the later forms: character id 12 Paladin Cecil, 13 adult Rydia, 14 Golbez (record id written in the harness, Cecil's row)
for cid in (12, 13, 14):
    shot("id-%d.png" % cid).crop((5, 68, 37, 92)).save(os.path.join(OUT, "portraits", "p%d.png" % cid))
print("ok")
