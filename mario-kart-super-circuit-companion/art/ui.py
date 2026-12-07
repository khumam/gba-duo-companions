"""Draws assets/img/n-*.png (nav icons, white with a dark navy shadow). Run from the pack folder: python3 art/ui.py"""
from PIL import Image, ImageDraw
S = 4
N = 72


def icon(name, draw):
    big = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    draw(d, S, 255)
    sh = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sh)
    draw(ds, S, 0)
    out = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    shadow = Image.new("RGBA", big.size, (28, 32, 80, 255))
    mask = Image.new("L", big.size, 0)
    mask.paste(sh.getchannel("A"), (0, 3 * S))
    out.paste(shadow, (0, 0), mask)
    out.alpha_composite(big)
    out.resize((N, N), Image.LANCZOS).save("assets/img/n-%s.png" % name)


W = (255, 255, 255, 255)


def p(v, s):
    return v * s


def home(d, s, _):
    d.polygon([(36 * s, 12 * s), (62 * s, 36 * s), (54 * s, 36 * s), (54 * s, 58 * s), (18 * s, 58 * s), (18 * s, 36 * s), (10 * s, 36 * s)], fill=W)
    d.rectangle([30 * s, 42 * s, 42 * s, 58 * s], fill=(0, 0, 0, 0))


def racers(d, s, _):
    d.ellipse([25 * s, 10 * s, 47 * s, 32 * s], fill=W)
    d.pieslice([14 * s, 36 * s, 58 * s, 80 * s], 180, 360, fill=W)


def cups(d, s, _):
    d.rectangle([20 * s, 12 * s, 52 * s, 30 * s], fill=W)
    d.pieslice([20 * s, 14 * s, 52 * s, 46 * s], 0, 180, fill=W)
    d.rectangle([32 * s, 44 * s, 40 * s, 54 * s], fill=W)
    d.rectangle([22 * s, 54 * s, 50 * s, 60 * s], fill=W)
    d.arc([8 * s, 14 * s, 26 * s, 34 * s], 90, 270, fill=W, width=3 * s)
    d.arc([46 * s, 14 * s, 64 * s, 34 * s], 270, 90, fill=W, width=3 * s)


def records(d, s, _):
    d.ellipse([12 * s, 14 * s, 60 * s, 62 * s], outline=W, width=5 * s)
    d.line([36 * s, 26 * s, 36 * s, 38 * s, 46 * s, 44 * s], fill=W, width=5 * s, joint="curve")
    d.rectangle([30 * s, 6 * s, 42 * s, 11 * s], fill=W)


def race(d, s, _):
    d.rectangle([16 * s, 10 * s, 21 * s, 62 * s], fill=W)
    for r in range(4):
        for c in range(4):
            if (r + c) % 2 == 0:
                d.rectangle([(21 + c * 10) * s, (10 + r * 9) * s, (31 + c * 10) * s, (19 + r * 9) * s], fill=W)


for n, f in [("start", home), ("racers", racers), ("cups", cups), ("records", records), ("race", race)]:
    icon(n, f)
print("ok")
