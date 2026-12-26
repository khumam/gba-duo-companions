"""Renders the formation sprites (assets/spr<id>.png) from the game's sprite memory.

Make the captures first, with the harness (skills/tools/harness), from the pack folder. Each run puts six characters on
the formation cells (value = character id + 1), opens the formation page and dumps VRAM:

    play.py --harness H --rom ROM --save SAVE --base art/harness/field.steps --out OUT/g0 \\
      wr:0202D7A0=1:2 wr:0202D7A2=2:2 ... st w90 d d d a w90 vram:v

    python3 art/sprites.py OUT 0,1,2,3,4,5 6,7,8,9,10,11 12,13,14,15,0,1

The n-th list is the ids put on cells 0..5 in capture OUT/g<n>. A sprite the cursor hid comes from another capture."""
import struct
import sys
from pathlib import Path
from PIL import Image

PACK = Path(__file__).resolve().parents[1]
CELL = [(160, 70), (128, 86), (96, 102), (192, 86), (160, 102), (128, 118)]   # sprite centre of each cell


def main(out, groups):
    for n, ids in enumerate(groups):
        base = Path(out) / f"g{n}"
        vram, oam, pal = (base.joinpath(f"v.{k}").read_bytes() for k in ("vram", "oam", "pal"))
        for i in range(128):
            a0, a1, a2 = struct.unpack_from("<3H", oam, i * 8)
            if (a0 >> 8) & 3 == 2 or a0 >> 14 != 0 or a1 >> 14 != 2:          # 32 x 32 sprites only
                continue
            x, y, tile = a1 & 511, a0 & 255, a2 & 1023
            if not (40 <= y < 150 and x >= 40):
                continue
            cell = min(range(6), key=lambda c: (CELL[c][0] - x - 16) ** 2 + (CELL[c][1] - y - 16) ** 2)
            colours = struct.unpack_from("<16H", pal, 0x200 + (a2 >> 12) * 32)
            im = Image.new("RGBA", (32, 32))
            for row in range(4):
                for col in range(4):
                    data = vram[0x10000 + (tile + row * 32 + col) * 32:][:32]        # 2D sprite mapping
                    for yy in range(8):
                        for xx in range(8):
                            v = (data[yy * 4 + xx // 2] >> ((xx & 1) * 4)) & 15
                            if v:
                                c = colours[v]
                                im.putpixel((col * 8 + xx, row * 8 + yy),
                                            ((c & 31) * 255 // 31, (c >> 5 & 31) * 255 // 31,
                                             (c >> 10 & 31) * 255 // 31, 255))
            if (a1 >> 12) & 1:
                im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if im.getbbox():
                im.resize((160, 160), Image.NEAREST).save(PACK / "assets" / f"spr{ids[cell]}.png")


if __name__ == "__main__":
    main(sys.argv[1], [[int(v) for v in g.split(",")] for g in sys.argv[2:]])
