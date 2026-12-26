"""Draws the pack's art from captures of the game (art/src) on the 248 x 216 grid, one image pixel per game pixel.
    /usr/bin/python3 art/ui.py          (the font, assets/fonts/dkc.ttf, is the DKC1 pack's)"""
from pathlib import Path

from PIL import Image, ImageDraw

PACK = Path(__file__).resolve().parents[1]
SRC, UI, PHOTO = PACK / "art/src", PACK / "assets/ui", PACK / "assets/photo"
load = lambda n: Image.open(SRC / f"{n}.png").convert("RGBA")
cut = lambda im, box: (lambda c: c.crop(c.getbbox()))(im.crop(box))


def save(im, name, where=UI):
    im.save(where / f"{name}.png", optimize=True)


save_obj, lst, mp, hlp = load("save_obj"), load("list_obj"), load("map_obj"), load("help_obj")
paper = load("help_bg0").resize((248, 216), Image.NEAREST)
diddy = cut(save_obj, (36, 24, 62, 49))
dixie = cut(mp, (55, 92, 82, 122))
save(diddy, "diddy")
save(dixie, "dixie")
# Save Game page, in its own order: DK coins, banana coins, Kremkoins, golden feathers
for name, src in (("dk", "krem"), ("banana", "thin"), ("krem", "thin2"), ("feather", "bird")):
    c = load(f"coin_{src}")
    c = c.crop(c.getbbox())
    save(c, f"coin-{name}")
    s = c.copy()
    s.thumbnail((11, 13), Image.NEAREST)
    save(s, f"coin-{name}-s")
save(cut(save_obj, (0, 0, 40, 24)), "btn-l")
save(cut(save_obj, (200, 0, 240, 24)), "btn-r")
save(cut(hlp, (44, 54, 60, 70)), "star")


def titled(spr, name):
    t = Image.new("RGBA", (240, 28))
    t.alpha_composite(spr, ((240 - spr.width) // 2, (28 - spr.height) // 2))
    save(t, name)


for i in range(7):
    titled(cut(load(f"w{i + 1}_obj"), (0, 24, 240, 52)), f"world{i}")
titled(cut(lst, (66, 44, 180, 67)), "title-gyro")
titled(cut(lst, (66, 86, 172, 108)), "title-scrap")

# ------------------------------------------------------------------ backgrounds
line = (120, 86, 40)


def page(name, boxes=(), base=paper):
    im = base.copy()
    d = ImageDraw.Draw(im)
    d.line((18, 170, 229, 170), fill=line)
    for b in boxes:
        d.rounded_rectangle(b, 7, outline=line)
    save(im.convert("RGB"), name)


page("bg", ())
page("bg-set", ((20, 40, 227, 68), (20, 76, 227, 104)))
page("bg-scrap", (), load("scrap_bg2").resize((248, 216), Image.NEAREST))
wait = paper.copy()
ImageDraw.Draw(wait).rounded_rectangle((20, 70, 227, 144), 7, outline=line, width=2)
save(wait.convert("RGB"), "bg-wait")
pop = Image.new("RGBA", (248, 216))
pop.paste(paper.crop((20, 40, 228, 151)), (20, 40))
ImageDraw.Draw(pop).rounded_rectangle((20, 40, 227, 150), 5, outline=(90, 12, 8), width=3)
save(pop, "pop")

# Scrapbook pages without photos: the game's x 14..226, y 3..156, with the spinning coin and page number painted out
def boxes(im):
    px = im.convert("L").load()
    seen, found = set(), []
    for y in range(6, 150, 4):
        for x in range(18, 224, 4):
            if px[x, y] < 8 and not any(a <= x <= c and b <= y <= d for a, b, c, d in found):
                x0 = x1 = x
                y0 = y1 = y
                while x0 > 0 and px[x0 - 1, y] < 8:
                    x0 -= 1
                while x1 < 239 and px[x1 + 1, y] < 8:
                    x1 += 1
                col = x0 + 40
                while y0 > 0 and px[col, y0 - 1] < 8:
                    y0 -= 1
                while y1 < 159 and px[col, y1 + 1] < 8:
                    y1 += 1
                if x1 - x0 > 50 and y1 - y0 > 40:
                    found.append((x0, y0, x1, y1))
    return found


for n in range(1, 16):
    im = load(f"page{n:02d}_blank")
    # below the frames: plain parchment
    for x0 in (14, 196):
        im.paste(im.crop((40, 0, 70, 2)).resize((30, 6)), (x0, 154))
    for x0, y0, x1, y1 in boxes(im):
        if y1 < 120:
            continue
        if x0 < 40:  # the coin: stretch the side of the frame down over it
            row = im.crop((14, y1 - 40, x0 + 10, y1 - 39))
            im.paste(row.resize((row.width, 31)), (14, y1 - 36))
        flip = lambda bx: im.crop(bx).transpose(Image.FLIP_TOP_BOTTOM)
        h = 14
        for cx in ([x0 - 5] if x0 < 40 else []) + ([x1 - 10] if x1 > 200 else []):
            im.paste(flip((cx, y0 - 5, cx + 16, y0 - 5 + h)), (cx, y1 + 6 - h))
        if x1 > 200:  # the page number left of the corner
            im.paste(im.crop((x1 - 60, y1 - 8, x1 - 44, y1 + 6)), (x1 - 26, y1 - 8))
    # what is left of the arrows, and of the coin and number where no frame covers them
    bs = boxes(im)
    for x in (14, 222):
        im.paste(im.crop((x, 56, x + 4, 72)).resize((4, 20)), (x, 70))
    if not any(x0 < 40 and y1 > 120 for x0, y0, x1, y1 in bs):
        im.paste(im.crop((34, 92, 48, 120)), (14, 128))
    if not any(x1 > 200 and y1 > 120 for x0, y0, x1, y1 in bs):
        im.paste(im.crop((184, 92, 216, 112)), (196, 136))
    save(im.crop((14, 3, 226, 156)).resize((180, 130), Image.LANCZOS).convert("RGB"), f"page{n:02d}", PHOTO)
for n in range(40):
    save(load(f"photo{n:02d}"), f"{n:02d}", PHOTO)


# ------------------------------------------------------------------ bottom icons
def gear():
    t = Image.new("RGBA", (22, 22))
    d = ImageDraw.Draw(t)
    c = (60, 34, 12)
    for b in ((9, 1, 12, 20), (1, 9, 20, 12)):
        d.rectangle(b, fill=c)
    d.polygon([(3, 6), (6, 3), (18, 15), (15, 18)], fill=c)
    d.polygon([(15, 3), (18, 6), (6, 18), (3, 15)], fill=c)
    d.ellipse((4, 4, 17, 17), fill=c)
    d.ellipse((8, 8, 13, 13), fill=(226, 200, 130))
    return t


def fit(spr, w, h):
    s = spr.copy()
    s.thumbnail((w, h), Image.NEAREST)
    return s


photo = load("scrap_bg0").crop((2, 6, 90, 76))
gyro = load("gyro").resize((240, 160), Image.NEAREST).crop((60, 30, 180, 150))
ICONS = {"status": fit(diddy, 24, 24), "levels": fit(cut(mp, (153, 2, 176, 36)), 24, 26),
         "island": gyro.resize((24, 24), Image.BOX), "scrap": photo.resize((28, 22), Image.BOX), "set": gear()}
for name, icon in ICONS.items():
    for on in (False, True):
        t = Image.new("RGBA", (36, 34))
        d = ImageDraw.Draw(t)
        if on:
            d.rounded_rectangle((0, 0, 35, 33), 8, fill=(214, 36, 28), outline=(90, 12, 8))
            d.rounded_rectangle((3, 3, 32, 30), 6, fill=(240, 224, 170))
        t.alpha_composite(icon.convert("RGBA"), ((36 - icon.width) // 2, (34 - icon.height) // 2))
        save(t, f"nav-{name}" + ("-on" if on else ""))
print("ok")
