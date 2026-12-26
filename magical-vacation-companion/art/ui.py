"""Cuts the menu art out of the game screens in art/ref and draws the window frames.
Portraits, names, digits and item / spirit names are not here: main.lua draws them from the ROM.

    python3 art/ui.py"""
from pathlib import Path
from PIL import Image, ImageDraw

PACK = Path(__file__).resolve().parents[1]
REF = PACK / "art" / "ref"
OUT = PACK / "assets" / "ui"
BLUE, EDGE, LIGHT, DARK, FILL = (33, 33, 198), (214, 198, 173), (255, 239, 214), (99, 82, 66), (239, 222, 198)


def ref(name):
    return Image.open(REF / f"{name}.png").convert("RGB").resize((240, 160), Image.NEAREST)


def save(im, name):
    im.save(OUT / f"{name}.png")


def cut(name, box, key=True):
    im = ref(name).crop(box).convert("RGBA")
    if key:
        im.putdata([(0, 0, 0, 0) if p[:3] in (FILL,) else p for p in im.get_flattened_data()])
    return im


def title(name, box):
    im = ref(name).crop(box).convert("RGBA")
    im.putdata([(0, 0, 0, 0) if p[:3] in (FILL, LIGHT, EDGE) else p for p in im.get_flattened_data()])
    return im


def window(name, w, h, label=None):
    im = Image.new("RGBA", (w, h), EDGE + (255,))
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, w - 2, h - 2], fill=LIGHT)
    d.rectangle([6, 7, w - 3, h - 3], fill=DARK)
    d.rectangle([7, 8, w - 4, h - 4], fill=EDGE)
    d.rectangle([7, 8, w - 5, h - 5], fill=FILL)
    if label:
        im.alpha_composite(label, (9, 0))
    save(im, name)


def chosen(name, w, h):
    im = Image.new("RGBA", (w, h))
    ImageDraw.Draw(im).rectangle([0, 0, w - 1, h - 1], fill=LIGHT, outline=DARK)
    save(im, name)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    t_menu = title("status-1", (8, 0, 40, 8))
    t_party = title("party", (56, 0, 84, 8))
    t_status = title("status-1", (56, 0, 88, 8))
    t_items = title("menu-items-s1", (56, 0, 86, 8))
    t_memo = title("menu-memo-s2", (56, 0, 84, 8))
    t_form = title("menu-formation-s1", (56, 0, 101, 8))
    window("w-rail", 47, 216, t_menu)
    window("w-party", 200, 176, t_party)
    window("w-foot", 200, 39)
    foot = Image.open(OUT / "w-foot.png").convert("RGBA")
    foot.alpha_composite(title("party", (57, 121, 78, 128)), (9, 0))
    foot.alpha_composite(title("party", (126, 120, 152, 128)), (102, 0))
    save(foot, "w-foot")
    window("w-strip", 200, 43, t_party)
    window("w-detail", 200, 119, t_status)
    window("w-tabs", 200, 52)
    window("w-cats", 200, 46, t_items)
    window("w-list", 200, 169)
    window("w-spirits", 200, 100, t_memo)
    window("w-spirit", 200, 115)
    window("w-finfo", 200, 58, t_form)
    window("w-board", 200, 113)
    window("w-fbar", 200, 43)
    window("w-set", 200, 216)
    window("w-pop", 184, 100)
    chosen("sel-btn", 60, 20)
    chosen("sel-rail", 34, 38)
    chosen("sel-face", 31, 32)
    chosen("sel-tab", 62, 16)
    chosen("sel-cat", 40, 34)
    chosen("sel-row", 168, 16)
    chosen("sel-spirit", 38, 18)
    chosen("sel-slot", 36, 36)
    save(cut("status-1", (65, 52, 83, 70)), "quill")
    for key, box in {"party": (16, 12, 32, 28), "bag": (16, 36, 32, 52), "memo": (16, 60, 32, 76),
                     "form": (16, 84, 32, 100), "set": (16, 132, 32, 148)}.items():
        save(cut("status-1", box, key=False), f"rail-{key}")
    save(cut("menu-memo-s2", (155, 29, 163, 37)), "star")
    for up, tri in ((True, "tri-up"), (False, "tri-down")):
        im = Image.new("RGBA", (12, 8))
        ImageDraw.Draw(im).polygon([(6, 0), (11, 7), (0, 7)] if up else [(0, 0), (11, 0), (6, 7)], fill=DARK + (255,))
        save(im, tri)
    for i in range(4):
        save(cut("menu-items-s1", (84, 18 + i * 24, 100, 34 + i * 24), key=False), f"cat{i}")
    save(cut("status-1", (95, 16, 111, 28)), "lv")
    save(cut("status-1", (87, 63, 104, 76)), "hp")
    save(cut("status-1", (87, 79, 104, 92)), "mp")
    for key, box in {"str": (80, 93, 96, 110), "def": (126, 93, 142, 110), "spd": (80, 111, 96, 127),
                     "spi": (126, 111, 142, 127), "rec": (172, 111, 189, 127)}.items():
        save(cut("status-1", box), f"st-{key}")
    for i in range(5):
        save(cut("menu-party-s2", (119, 40 + i * 20, 192 if i == 4 else 180, 52 + i * 20)), f"tab{i}")
    # spirit icons (the 16 of the memo grid) and the good / bad icon rows of each spirit page
    for n in range(16):
        r, c = divmod(n, 4)
        icon = cut("menu-memo-s2", (64 + c * 42, 37 + r * 32, 80 + c * 42, 53 + r * 32))
        if n == 0:
            ImageDraw.Draw(icon).rectangle([0, 0, 1, 7], fill=(0, 0, 0, 0))
        save(icon, f"sp{n}")
        big = cut(f"spirits/{n}", (56, 10, 88, 42), key=False)
        save(big, f"spbig{n}")
    for n in range(16):                      # the good / bad rows, labels included
        top = 95 if n == 13 else 108           # the dark spirit's "good at" list takes two rows
        row = Image.new("RGBA", (168, 44))
        row.alpha_composite(cut(f"spirits/{n}", (64, top, 232, 139)), (0, top - 95))
        save(row, f"vs{n}")
    # the board: a 2 x 3 isometric grid, one side (32, 16) a cell; screen (64, 112) is its left corner
    board = Image.new("RGBA", (164, 87))
    d = ImageDraw.Draw(board)

    def at(i, j):
        return (2 + 32 * (i + j), 50 + 16 * (i - j))
    for i in range(3):
        d.line([at(i, 0), at(i, 3)], fill=(255, 255, 255, 255))
    for j in range(4):
        d.line([at(0, j), at(2, j)], fill=(255, 255, 255, 255))
    save(board, "board")


if __name__ == "__main__":
    main()
