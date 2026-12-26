"""Cuts the Scrapbook photos out of the screenshots art/harness/scrap.py takes.
    /usr/bin/python3 art/photos.py OUT_DIR      (scrap.py's OUT_DIR)"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw

PACK = Path(__file__).resolve().parents[1]
RUNS = Path(sys.argv[1])
sys.path.insert(0, str(PACK / "art"))
from pages_def import RECTS  # noqa: E402

K = 117 / 160  # the page is drawn 175 x 117 units
out, n = [], 0
for p, rects in enumerate(RECTS):
    full = Image.open(RUNS / "all" / f"p{p:02d}.png").convert("RGB").resize((240, 160), Image.NEAREST)
    page = []
    for r in rects:
        inner = full.crop(r)
        outer = (r[0] - 6, max(0, r[1] - 6), r[2] + 6, min(155, r[3] + 6))
        big = full.crop(outer)
        if outer[2] > 206 and outer[3] > 148:   # the "n/19" sits on this frame corner: mirror the left one over it
            w, h = big.width, big.height
            cw, ch = outer[2] - 204, outer[3] - 149
            big.paste(big.crop((0, h - ch, cw, h)).transpose(Image.FLIP_LEFT_RIGHT), (w - cw, h - ch))
        hidden = big.copy()
        ImageDraw.Draw(hidden).rectangle((r[0] - outer[0], r[1] - outer[1], r[2] - outer[0] - 1, r[3] - outer[1] - 1),
                                         fill=(0, 0, 0))
        size = (round(big.width * K), round(big.height * K))
        for tag, im in (("t", big), ("h", hidden)):
            im.resize(size, Image.LANCZOS).quantize(96, dither=Image.Dither.NONE).save(
                PACK / f"assets/photo/{tag}{n:02d}.png", optimize=True)
        inner.quantize(128, dither=Image.Dither.NONE).save(PACK / f"assets/photo/{n:02d}.png", optimize=True)
        page.append({"n": n, "x": round(outer[0] * K), "y": round(outer[1] * K),
                     "w": size[0], "h": size[1], "fw": inner.width, "fh": inner.height})
        n += 1
    out.append(page)
(PACK / "art/photos.json").write_text(json.dumps(out))
print(n, "photos")
