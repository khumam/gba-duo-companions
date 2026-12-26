"""Build the companion's original interface art.

Everything in assets/ui is drawn here from geometric shapes and original
pixel fonts. No pixels are copied from the game; the game's own icons are
represented by simple original pixel glyphs.
"""

import json
import math
import os
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

PACK = Path(__file__).resolve().parent.parent
UI = PACK / "assets" / "ui"
UI.mkdir(parents=True, exist_ok=True)
FONT_REG = PACK / "assets" / "fonts" / "BuuPixel.ttf"
FONT_BOLD = PACK / "assets" / "fonts" / "BuuTitle.ttf"

BLACK = (0, 0, 0, 255)
GREEN_BG = (0, 115, 0, 255)
GOLD = (255, 214, 0, 255)
GOLD_HI = (255, 255, 74, 255)
GOLD_LO = (115, 74, 0, 255)
GREEN_LINE = (0, 196, 0, 255)
WHITE = (255, 255, 255, 255)
YELLOW = (255, 255, 0, 255)
GREY = (198, 198, 198, 255)
GREY2 = (165, 165, 165, 255)
RED = (255, 0, 0, 255)
DARK = (30, 30, 30, 255)


def fnt(size, bold=False):
    # BuuTitle is drawn at 16 px (10 px caps) and BuuPixel at 10 px (7 px caps).
    if bold:
        return ImageFont.truetype(str(FONT_BOLD), 16)
    return ImageFont.truetype(str(FONT_REG), 10)


def txt(d, xy, s, size=7, fill=WHITE, anchor="la", bold=False, shadow=True):
    f = fnt(size, bold)
    x, y = xy
    if shadow:
        d.text((x + 1, y + 1), s, font=f, fill=BLACK, anchor=anchor)
    d.text((x, y), s, font=f, fill=fill, anchor=anchor)


def striped(img):
    d = ImageDraw.Draw(img)
    for y in range(0, 160, 2):
        d.line((0, y, 239, y), fill=GREEN_BG)
    return d


def frame(d):
    d.rectangle((8, 24, 231, 151), outline=GOLD_LO)
    d.rectangle((10, 26, 229, 149), outline=GOLD, width=3)
    d.rectangle((13, 29, 226, 146), outline=BLACK)
    d.rectangle((14, 30, 225, 145), outline=GREEN_LINE)


def shoulder(d, left=True, letter="L"):
    if left:
        box = (8, 5, 31, 21)
        cx = 15
    else:
        box = (209, 5, 232, 21)
        cx = 226
    d.rounded_rectangle(
        box, radius=4, fill=(184, 184, 184, 255), outline=(48, 48, 48, 255)
    )
    d.line((box[0] + 3, box[1] + 2, box[2] - 3, box[1] + 2), fill=(255, 255, 255, 255))
    txt(d, (cx, 10), letter, size=8, fill=(30, 30, 30, 255), anchor="ma", shadow=False)


def topbar(d, title, left, right):
    shoulder(d, True, "L")
    shoulder(d, False, "R")
    txt(d, (36, 13), left, size=7, fill=WHITE, anchor="la")
    txt(d, (204, 13), right, size=7, fill=WHITE, anchor="ra")
    txt(d, (120, 7), title, size=11, fill=YELLOW, anchor="ma", bold=True)


def chrome(title, left, right):
    img = Image.new("RGBA", (240, 160), BLACK)
    d = striped(img)
    frame(d)
    topbar(d, title, left, right)
    return img, d


def save(img, name):
    img.save(UI / name)


def arrow_icon(d, x, y, up=True):
    d.rounded_rectangle(
        (x, y, x + 10, y + 10),
        radius=2,
        fill=(150, 150, 150, 255),
        outline=(45, 45, 45, 255),
    )
    if up:
        d.polygon(
            [(x + 5, y + 2), (x + 2, y + 6), (x + 8, y + 6)], fill=(40, 40, 40, 255)
        )
    else:
        d.polygon(
            [(x + 5, y + 9), (x + 2, y + 5), (x + 8, y + 5)], fill=(40, 40, 40, 255)
        )


# ---- original small icons -------------------------------------------------
def canvas(w=16, h=16):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline_rect(d, box, fill, outline=(35, 35, 35, 255)):
    d.rectangle(box, fill=fill, outline=outline)


def pixel_border(d, box, fill, edge=(40, 40, 40, 255)):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1, y1), fill=edge)
    if x1 - x0 > 2 and y1 - y0 > 2:
        d.rectangle((x0 + 1, y0 + 1, x1 - 1, y1 - 1), fill=fill)


def draw_skill_icon(name, w=22, h=13):
    im, d = canvas(w, h)
    n = name.lower()
    d.rectangle((0, 0, w - 1, h - 1), outline=(30, 30, 30, 255), fill=(10, 20, 10, 255))
    cx, cy = w // 2, h // 2
    if "kame" in n or "beam" in n or "flash" in n or "electric" in n:
        col = (
            (250, 230, 60)
            if "flash" in n or "final" in n
            else ((255, 130, 40) if "flame" in n else (80, 190, 255))
        )
        d.rectangle((2, cy - 2, w - 3, cy + 2), fill=col)
        d.rectangle((4, cy - 1, w - 4, cy + 1), fill=(255, 255, 255))
        if "electric" in n:
            d.line((5, 1, 8, 5, 6, 7, 10, 11), fill=(255, 255, 0), width=1)
        if "flame" in n:
            d.point((4, 2), fill=(255, 80, 0))
            d.point((8, 10), fill=(255, 80, 0))
        if "burning" in n:
            pass
    elif "blade" in n or "sword" in n:
        d.polygon(
            [(3, cy + 2), (16, cy - 4), (18, cy - 3), (6, cy + 4)], fill=(120, 220, 255)
        )
    elif "punch" in n:
        d.rectangle((7, 3, 14, 10), fill=(255, 205, 160))
        d.rectangle((7, 3, 14, 4), fill=(180, 120, 80))
    elif "saiyan" in n:
        col = (255, 235, 70) if "3" in n else (255, 255, 160)
        d.polygon(
            [(cx, 1), (cx + 6, 6), (cx + 3, 11), (cx - 3, 11), (cx - 6, 6)], fill=col
        )
        d.polygon([(cx, 3), (cx + 3, 7), (cx, 10), (cx - 3, 7)], fill=(255, 255, 255))
    elif "transmission" in n:
        d.ellipse(
            (cx - 5, cy - 5, cx + 5, cy + 5),
            outline=(100, 200, 255),
            fill=(40, 50, 160),
        )
        d.ellipse((cx - 2, cy - 2, cx + 3, cy + 3), fill=(160, 240, 255))
    elif (
        "masenko" in n
        or "big bang" in n
        or "blast" in n
        or "ghost" in n
        or "volleyball" in n
        or "dragon" in n
        or "kamikaze" in n
    ):
        col = (255, 160, 60) if "bang" in n else (255, 225, 80)
        d.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=col)
        d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=(255, 255, 255))
    else:
        d.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=(255, 220, 80))
        d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=(255, 255, 255))
    return im


def draw_item_icon(name, w=16, h=16):
    im, d = canvas(w, h)
    n = name.lower()
    cx, cy = w // 2, h // 2
    if "soup" in n or "miso" in n or "curry" in n or "stew" in n or "course" in n:
        d.ellipse((2, 6, w - 3, h - 3), fill=(190, 190, 190), outline=(40, 40, 40))
        d.ellipse((4, 4, w - 5, h - 8), fill=(200, 120, 30), outline=(90, 50, 10))
        if "miso" in n:
            d.rectangle((5, 4, 9, 6), fill=(80, 180, 80))
        d.line((3, 5, 6, 2), fill=(255, 255, 255))
    elif "rice" in n or "onigiri" in n:
        d.polygon(
            [(cx, 2), (w - 3, h - 4), (2, h - 4)],
            fill=(250, 250, 250),
            outline=(40, 40, 40),
        )
        d.rectangle((cx - 3, h - 6, cx + 3, h - 3), fill=(30, 80, 30))
    elif "chicken" in n or "turkey" in n:
        d.ellipse((4, 4, w - 3, h - 3), fill=(200, 130, 60), outline=(70, 40, 10))
        d.rectangle((2, h - 6, 5, h - 3), fill=(245, 245, 235), outline=(50, 50, 50))
    elif "hamburger" in n:
        d.rounded_rectangle(
            (2, 3, w - 3, 7), radius=2, fill=(215, 155, 70), outline=(60, 35, 10)
        )
        d.rectangle((2, 7, w - 3, 10), fill=(90, 50, 20))
        d.rectangle((3, 8, w - 4, 9), fill=(80, 170, 60))
        d.rounded_rectangle(
            (2, 10, w - 3, h - 2), radius=2, fill=(215, 155, 70), outline=(60, 35, 10)
        )
    elif "steak" in n:
        d.ellipse((2, 4, w - 3, h - 3), fill=(165, 75, 45), outline=(70, 30, 15))
        d.line((5, 7, w - 6, 7), fill=(230, 160, 130))
    elif "fish" in n or "snapper" in n:
        col = (220, 60, 50) if "snapper" in n else (90, 170, 220)
        d.ellipse((2, cy - 4, w - 5, cy + 4), fill=col, outline=(30, 40, 60))
        d.polygon(
            [(w - 4, cy), (w - 1, cy - 4), (w - 1, cy + 4)],
            fill=col,
            outline=(30, 40, 60),
        )
        d.point((5, cy - 1), fill=(255, 255, 255))
    elif "key" in n:
        d.ellipse((2, cy - 4, 7, cy + 2), outline=(255, 225, 60), width=2)
        d.line((7, cy - 1, w - 2, cy - 1), fill=(255, 225, 60), width=2)
        d.line((w - 5, cy - 1, w - 5, cy + 2), fill=(255, 225, 60), width=1)
        if "ninja" in n:
            d.line((3, cy - 2, 6, cy + 1), fill=(180, 180, 180), width=1)
    elif "milk" in n or "carton" in n:
        d.polygon(
            [(4, 3), (10, 2), (12, 5), (12, h - 3), (4, h - 3)],
            fill=(245, 245, 250),
            outline=(70, 70, 80),
        )
        d.rectangle((5, 6, 6, h - 4), fill=(120, 160, 230))
        if "dinosaur" in n:
            d.ellipse((6, 6, 11, 10), fill=(150, 220, 150))
    elif "exhibit" in n:
        d.rectangle((2, 3, w - 3, h - 3), fill=(190, 140, 60), outline=(60, 35, 15))
        d.rectangle((2, 3, w - 3, 6), fill=(220, 180, 90), outline=(60, 35, 15))
        zed = "z" in n
        d.rectangle((4, 8, 11, 12), fill=(40, 40, 40))
        if zed:
            d.line((5, 9, 10, 9), fill=(120, 230, 120))
            d.line((10, 9, 5, 11), fill=(120, 230, 120))
            d.line((5, 11, 10, 11), fill=(120, 230, 120))
        else:
            d.line((5, 10, 10, 10), fill=(255, 220, 90))
    elif "capsule" in n:
        d.rounded_rectangle((3, 5, w - 4, h - 6), radius=4, fill=(240, 240, 245), outline=(50, 50, 70))
        d.rectangle((w // 2, 5, w // 2 + 1, h - 6), fill=(50, 50, 70))
        d.rectangle((5, 5, w // 2 - 1, 7), fill=(80, 180, 230))
    elif "tea" in n:
        d.rounded_rectangle(
            (3, 4, w - 5, h - 3), radius=2, fill=(90, 170, 70), outline=(30, 70, 30)
        )
        d.arc((w - 7, 6, w - 2, 12), 270, 90, fill=(230, 230, 230), width=1)
    elif (
        "soda" in n
        or "root beer" in n
        or "hercule" in n
        or "elixir" in n
        or "water" in n
        or "ade" in n
    ):
        col = (
            (200, 80, 60)
            if "elixir" in n
            else ((120, 170, 240) if "water" in n else (220, 100, 30))
        )
        if "hercule" in n:
            col = (230, 190, 60)
        if "senzu" in n:
            d.ellipse((4, 4, w - 4, h - 4), fill=(110, 210, 80), outline=(30, 90, 30))
        else:
            d.rounded_rectangle(
                (4, 3, w - 5, h - 2), radius=2, fill=col, outline=(40, 40, 40)
            )
            d.rectangle((5, 5, 7, h - 5), fill=(255, 255, 255))
    elif "cookie" in n:
        d.ellipse((2, 4, w - 3, h - 4), fill=(200, 150, 80), outline=(70, 40, 10))
        for px, py in [(5, 6), (8, 8), (6, 10)]:
            d.point((px, py), fill=(60, 30, 10))
    elif "tail" in n:
        d.ellipse((2, cy - 4, 10, cy + 4), fill=(210, 90, 50), outline=(60, 30, 10))
        d.arc((8, cy - 6, w - 1, cy + 6), 270, 90, fill=(60, 30, 10))
    elif "shoe" in n:
        d.rectangle((4, 4, 9, h - 5), fill=(200, 80, 60), outline=(50, 30, 20))
        d.rectangle(
            (2, h - 5, w - 3, h - 3), fill=(230, 220, 190), outline=(40, 40, 40)
        )
    else:
        d.rounded_rectangle(
            (3, 4, w - 4, h - 4), radius=2, fill=(230, 200, 80), outline=(50, 45, 25)
        )
    return im


def draw_equip_icon(name, slot, w=16, h=16):
    im, d = canvas(w, h)
    n = name.lower()
    if slot == "body":
        col = (
            (60, 180, 220)
            if "clean" in n or "gi" in n
            else ((140, 140, 150) if "armor" in n or "plate" in n else (160, 100, 200))
        )
        if "halloween" in n:
            col = (240, 240, 240)
        if "iron" in n:
            col = (130, 130, 130)
        if "mystic" in n:
            col = (170, 95, 55)
        d.polygon(
            [(3, 2), (6, 1), (10, 3), (13, 1), (w - 2, 4), (w - 4, h - 2), (3, h - 2)],
            fill=col,
            outline=(35, 35, 35),
        )
        d.line((6, 5, 10, 5), fill=(255, 255, 255))
    elif slot == "hands":
        col = (
            (220, 95, 95)
            if "reflect" in n or "pilaf" in n
            else ((210, 150, 50) if "super" in n else (80, 140, 210))
        )
        d.ellipse((3, 3, w - 5, h - 5), fill=col, outline=(40, 30, 20))
        d.rectangle((w - 6, 6, w - 2, 9), fill=col, outline=(40, 30, 20))
        d.ellipse((4, 4, 7, 6), fill=(255, 230, 200))
    elif slot == "feet":
        col = (
            (80, 190, 220)
            if "clean" in n or "sneaker" in n
            else ((180, 90, 50) if "geta" in n or "boot" in n else (120, 120, 130))
        )
        d.rectangle((5, 2, 10, h - 5), fill=col, outline=(40, 40, 40))
        d.rectangle((2, h - 5, w - 2, h - 2), fill=col, outline=(40, 40, 40))
        d.line((2, h - 3, w - 2, h - 3), fill=(240, 240, 240))
    else:
        col = (
            (240, 220, 80)
            if "quartz" in n or "amulet" in n
            else ((80, 190, 110) if "green" in n else (170, 170, 190))
        )
        if "skull" in n or "ring" in n:
            col = (160, 160, 170)
        if "rabbit" in n:
            col = (235, 225, 200)
        if "belt" in n:
            d.rectangle((2, 6, w - 2, 9), fill=col, outline=(40, 40, 40))
            d.rectangle((6, 5, 10, 10), fill=(230, 190, 60), outline=(40, 40, 40))
        elif "foot" in n:
            d.rectangle((4, 2, 9, 8), fill=col, outline=(40, 40, 40))
            d.rectangle((6, 1, 7, 4), fill=col)
        else:
            d.ellipse((3, 3, w - 3, h - 3), fill=col, outline=(40, 40, 40))
            d.ellipse((6, 6, w - 6, h - 6), fill=(20, 20, 30))
            if "quartz" in n:
                d.polygon([(8, 2), (11, 7), (8, 12), (5, 7)], fill=(120, 220, 240))
    return im


# ---- skill sets -----------------------------------------------------------
SKILLS = {
    "goku": ["energy_blast", "kamehameha", "instant_transmission", "super_saiyan"],
    "gohan": ["energy_blast", "super_saiyan", "electric_kamehameha", "masenko"],
    "goten": ["energy_blast", "super_saiyan", "kamehameha", "energy_punch"],
    "trunks": ["energy_blast", "super_saiyan", "burning_attack", "flame_kamehameha"],
    "vegeta": ["energy_blast", "super_saiyan", "final_flash", "big_bang"],
}
SKILL_FILES = [
    "energy_blast",
    "kamehameha",
    "instant_transmission",
    "super_saiyan",
    "electric_kamehameha",
    "masenko",
    "energy_punch",
    "burning_attack",
    "flame_kamehameha",
    "final_flash",
    "big_bang",
]
# unused extras kept for data completeness
for extra in [
    "big_bang_kamehameha",
    "energy_sword",
    "super_ghost_attack",
    "super_kamikaze_ghost_attack",
    "ultra_volleyball_attack",
    "super_saiyan_3",
    "masenkoha",
    "dragon_fist",
]:
    SKILL_FILES.extend([extra])


def draw_portrait(who):
    W, H = 56, 68
    im = Image.new("RGBA", (W, H), (0, 30, 0, 255))
    d = ImageDraw.Draw(im)
    # frame
    d.rounded_rectangle(
        (0, 0, W - 1, H - 1),
        radius=4,
        fill=(255, 214, 0, 255),
        outline=(90, 50, 0, 255),
    )
    d.rounded_rectangle((3, 3, W - 4, H - 4), radius=2, fill=(230, 190, 20, 255))
    d.rectangle((5, 5, W - 6, H - 6), fill=(0, 70, 0, 255))
    # simple original bust: shoulders + face + spiky hair
    skin = (247, 198, 150, 255)
    hair = {
        "goku": (20, 20, 25, 255),
        "gohan": (25, 25, 30, 255),
        "goten": (25, 25, 30, 255),
        "trunks": (170, 130, 210, 255),
        "vegeta": (25, 25, 30, 255),
    }[who]
    gi = {
        "goku": (235, 110, 30, 255),
        "gohan": (90, 110, 200, 255),
        "goten": (235, 110, 30, 255),
        "trunks": (90, 90, 110, 255),
        "vegeta": (70, 100, 190, 255),
    }[who]
    d.polygon(
        [(12, H - 6), (20, 46), (36, 46), (44, H - 6)],
        fill=gi,
        outline=(30, 30, 30, 255),
    )
    d.ellipse((17, 18, 39, 48), fill=skin, outline=(60, 35, 20, 255))
    # hair spikes
    if who == "vegeta":
        d.polygon(
            [
                (16, 24),
                (20, 7),
                (24, 18),
                (28, 4),
                (32, 18),
                (37, 7),
                (40, 24),
                (36, 18),
                (20, 18),
            ],
            fill=hair,
        )
    elif who == "trunks":
        d.polygon(
            [
                (15, 22),
                (18, 8),
                (24, 16),
                (28, 7),
                (33, 16),
                (40, 10),
                (41, 23),
                (33, 14),
                (24, 16),
                (16, 18),
            ],
            fill=hair,
        )
    else:
        d.polygon(
            [
                (15, 23),
                (17, 8),
                (23, 17),
                (25, 5),
                (30, 16),
                (35, 6),
                (38, 18),
                (41, 11),
                (41, 24),
                (34, 14),
                (25, 16),
                (17, 20),
            ],
            fill=hair,
        )
    d.rectangle((22, 29, 25, 30), fill=(20, 20, 60, 255))
    d.rectangle((31, 29, 34, 30), fill=(20, 20, 60, 255))
    d.line((23, 38, 33, 38), fill=(140, 60, 50, 255))
    if who in ("goku", "goten", "gohan"):
        d.rectangle((26, 42, 31, 44), fill=(230, 230, 230, 255))
    return im


def draw_equip_bg(title, kind):
    img, d = chrome(
        title,
        "Inventory" if title == "Equip" else "Status",
        "Options" if title == "Equip" else "Equip",
    )
    # 3-line horizontal separator (dark/mid/light)
    d.rectangle((13, 93, 227, 95), fill=(0, 74, 0, 255))
    d.line((13, 94, 227, 94), fill=(0, 115, 0, 255))
    d.line((13, 95, 227, 95), fill=(0, 165, 0, 255))
    # 3-line vertical divider
    if kind == "list":
        y0, y1 = 45, 74
        arrow_icon(d, 160, 32, True)
        arrow_icon(d, 160, 77, False)
    else:
        y0, y1 = 33, 85
    d.rectangle((164, y0, 164, y1), fill=(0, 74, 0, 255))
    d.line((165, y0, 165, y1), fill=(0, 115, 0, 255))
    d.line((166, y0, 166, y1), fill=(0, 165, 0, 255))
    return img


def draw_skills_bg(who):
    img, d = chrome("Status", "Journal", "Inventory")
    d.rectangle((38, 70, 110, 71), fill=(0, 150, 0, 255))
    d.rectangle((132, 70, 204, 71), fill=(0, 150, 0, 255))
    arrow_icon(d, 207, 43, True)
    arrow_icon(d, 207, 111, False)
    d.rectangle((212, 55, 212, 110), fill=GREEN_LINE)
    sk = SKILLS[who]
    for k, key in enumerate(sk):
        ic = draw_skill_icon(key)
        col, row = k % 2, k // 2
        x = 52 if col == 0 else 148
        wrap = key in ("instant_transmission", "electric_kamehameha")
        y = 46 if row == 0 else (107 if wrap else 96)
        img.alpha_composite(ic, (x, y))
    return img


def draw_status_bg(who):
    img, d = chrome("Status", "Journal", "Inventory")
    names = ["GOKU", "GOHAN", "GOTEN", "TRUNKS", "VEGETA"]
    bounds = [(17, 43), (50, 83), (84, 122), (123, 167), (168, 211)]
    for i, (x0, x1) in enumerate(bounds):
        fill = (0, 255, 0, 255) if i == 0 and who == "goku" else RED
        if who == "gohan" and i == 1:
            fill = (0, 255, 0, 255)
        elif who == "gohan":
            fill = RED
        if who == "goten" and i == 2:
            fill = (0, 255, 0, 255)
        elif who == "goten" and i != 0:
            fill = RED
        if who == "trunks" and i == 3:
            fill = (0, 255, 0, 255)
        elif who == "trunks" and i != 0:
            fill = RED
        if who == "vegeta" and i == 4:
            fill = (0, 255, 0, 255)
        elif who == "vegeta" and i != 0:
            fill = RED
        if i == 0 and who != "goku":
            fill = RED
        d.rectangle((x0, 30, x1 - 1, 43), fill=fill, outline=(255, 255, 255, 255))
        txt(
            d,
            ((x0 + x1) // 2, 32),
            names[i],
            size=8,
            fill=WHITE,
            anchor="ma",
            shadow=False,
        )
    # labels baked like the original screen
    for y, s in [
        (60, "HP:"),
        (72, "EP:"),
        (84, "XP:"),
        (96, "NXT LVL:"),
        (108, "ZENIE:"),
        (120, "TIME:"),
    ]:
        txt(d, (82, y), s, size=7, fill=YELLOW, shadow=False)
    for y, s in [(72, "STR:"), (84, "POW:"), (96, "END:"), (108, "SPD:")]:
        txt(d, (174, y), s, size=7, fill=YELLOW, shadow=False)
    # portrait
    p = draw_portrait(who)
    img.alpha_composite(p, (17, 59))
    return img


def draw_inv_bg(active):
    img, d = chrome("Inventory", "Status", "Equip")
    tabs = [
        (
            (15, 31, 71, 44),
            "SUPPLIES",
            (0, 255, 0, 255) if active == "supplies" else RED,
        ),
        (
            (75, 31, 154, 44),
            "STORY ITEMS",
            (0, 255, 0, 255) if active == "story" else RED,
        ),
    ]
    for box, lab, col in tabs:
        d.rectangle(box, fill=col, outline=(255, 255, 255, 255))
        txt(
            d,
            ((box[0] + box[2]) // 2, box[1] + 2),
            lab,
            size=8,
            fill=WHITE,
            anchor="ma",
            shadow=False,
        )
    arrow_icon(d, 207, 43, True)
    arrow_icon(d, 207, 113, False)
    d.rectangle((212, 55, 212, 112), fill=GREEN_LINE)
    # small HP/EP bars
    d.rectangle(
        (176, 135, 221, 139), fill=(180, 40, 40, 255), outline=(255, 255, 255, 255)
    )
    d.rectangle(
        (176, 141, 221, 145), fill=(30, 200, 60, 255), outline=(255, 255, 255, 255)
    )
    return img


def draw_journal_bg(active):
    img, d = chrome("Journal", "Options", "Status")
    tabs = [
        ((15, 31, 58, 44), "GOALS", (0, 255, 0, 255) if active == "goals" else RED),
        (
            (62, 31, 158, 44),
            "COMPLETED GOALS",
            (0, 255, 0, 255) if active == "completed" else RED,
        ),
    ]
    for box, lab, col in tabs:
        d.rectangle(box, fill=col, outline=(255, 255, 255, 255))
        txt(
            d,
            ((box[0] + box[2]) // 2, box[1] + 2),
            lab,
            size=8,
            fill=WHITE,
            anchor="ma",
            shadow=False,
        )
    if active == "completed":
        arrow_icon(d, 207, 43, True)
        arrow_icon(d, 207, 113, False)
        d.rectangle((212, 55, 212, 112), fill=GREEN_LINE)
    return img


def draw_options_bg():
    img, _d = chrome("Options", "Equip", "Journal")
    return img


def draw_popups():
    for name, box in [
        ("popup_big.png", (24, 40, 215, 135)),
        ("popup_small.png", (32, 40, 207, 127)),
    ]:
        x0, y0, x1, y1 = box
        img = Image.new("RGBA", (240, 160), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        for y in range(y0, y1 + 1):
            if (y - y0) % 2 == 0:
                d.line((x0, y, x1, y), fill=BLACK)
            else:
                d.line((x0, y, x1, y), fill=GREEN_BG)
        d.rectangle(box, outline=GOLD_LO)
        d.rectangle((x0 + 2, y0 + 2, x1 - 2, y1 - 2), outline=GOLD, width=3)
        d.rectangle((x0 + 6, y0 + 6, x1 - 6, y1 - 6), outline=BLACK)
        d.rectangle((x0 + 7, y0 + 7, x1 - 7, y1 - 7), outline=GREEN_LINE)
        save(img, name)


def draw_maps():
    # local map
    im = Image.new("RGBA", (240, 160), (0, 60, 0, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 239, 159), fill=(0, 140, 0, 255))
    d.polygon([(0, 0), (240, 0), (240, 24), (0, 24)], fill=(0, 190, 0, 255))
    d.rectangle((0, 0, 29, 21), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    d.rectangle((210, 0, 239, 21), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    txt(d, (14, 5), "L", size=10, fill=(0, 70, 0, 255), anchor="ma", shadow=False)
    txt(d, (225, 5), "R", size=10, fill=(0, 70, 0, 255), anchor="ma", shadow=False)
    d.rectangle((20, 25, 220, 137), fill=(0, 0, 0, 255), outline=(0, 80, 0, 255))
    d.rectangle((0, 34, 16, 126), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    d.rectangle((224, 34, 239, 126), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    arrow_icon(d, 4, 42, True)
    arrow_icon(d, 4, 104, False)
    arrow_icon(d, 226, 42, True)
    arrow_icon(d, 226, 104, False)
    # local city blocks, original approximation
    blue = (25, 50, 245, 255)
    cyan = (80, 200, 255, 255)
    blocks = [
        (92, 34, 144, 70),
        (148, 44, 206, 92),
        (90, 76, 168, 110),
        (172, 96, 202, 110),
        (104, 112, 130, 128),
        (136, 116, 168, 130),
    ]
    for i, b in enumerate(blocks):
        d.rectangle(b, fill=blue, outline=cyan)
        if i < 3:
            d.rectangle((b[0] + 4, b[1] + 4, b[2] - 6, b[1] + 8), fill=(0, 0, 0, 255))
    d.rectangle((110, 92, 114, 96), fill=(255, 150, 0, 255))
    d.rectangle((160, 74, 164, 78), fill=(255, 255, 255, 255))
    for y in range(50, 120, 16):
        d.line((150, y, 190, y + 10), fill=cyan)
    # side labels/boxes
    d.rectangle((6, 66, 26, 82), fill=(0, 0, 0, 255), outline=cyan)
    save(im, "map_local.png")
    # world map
    im = Image.new("RGBA", (240, 160), (0, 60, 0, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 239, 159), fill=(0, 140, 0, 255))
    d.rectangle((18, 24, 221, 138), fill=(0, 0, 0, 255), outline=(0, 80, 0, 255))
    for x in range(20, 222, 8):
        d.line((x, 25, x, 137), fill=(0, 80, 0, 255))
    for y in range(26, 138, 8):
        d.line((19, y, 220, y), fill=(0, 80, 0, 255))
    # continents
    land = [
        (45, 40),
        (82, 28),
        (122, 35),
        (165, 35),
        (195, 50),
        (190, 78),
        (160, 96),
        (120, 115),
        (86, 112),
        (66, 92),
        (70, 68),
        (50, 60),
    ]
    d.polygon(land, fill=(0, 0, 0, 255), outline=(40, 220, 60, 255))
    d.polygon(
        [(38, 84), (70, 92), (86, 112), (80, 132), (45, 126), (36, 106)],
        fill=(0, 0, 0, 255),
        outline=(40, 220, 60, 255),
    )
    d.polygon(
        [(105, 120), (140, 116), (165, 124), (155, 134), (110, 134)],
        fill=(0, 0, 0, 255),
        outline=(40, 220, 60, 255),
    )
    markers = [
        (74, 52),
        (108, 62),
        (150, 55),
        (166, 68),
        (118, 84),
        (148, 96),
        (100, 92),
        (72, 112),
        (150, 124),
    ]
    for mx, my in markers:
        d.line((mx - 2, my - 2, mx + 2, my + 2), fill=(255, 40, 40, 255))
        d.line((mx - 2, my + 2, mx + 2, my - 2), fill=(255, 40, 40, 255))
    d.rectangle((104, 62, 108, 66), fill=(255, 180, 30, 255))
    d.rectangle((0, 0, 29, 21), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    d.rectangle((210, 0, 239, 21), fill=(0, 150, 0, 255), outline=(0, 80, 0, 255))
    txt(d, (14, 5), "L", size=10, fill=(0, 70, 0, 255), anchor="ma", shadow=False)
    txt(d, (225, 5), "R", size=10, fill=(0, 70, 0, 255), anchor="ma", shadow=False)
    save(im, "map_world.png")


def draw_map_layers():
    """Split reference map screens into a transparent frame overlay and a pannable content layer."""
    refs = os.path.join(os.path.dirname(os.path.abspath(__file__)), "refs")
    viewports = {"local": (16, 16, 208, 128), "world": (16, 29, 208, 101)}
    for kind, (vx, vy, vw, vh) in viewports.items():
        src = os.path.join(refs, f"map_{kind}.png")
        im = Image.open(src).convert("RGBA")
        if im.size != (240, 160):
            im = im.resize((240, 160), Image.Resampling.NEAREST)
        frame = im.copy()
        d = ImageDraw.Draw(frame)
        d.rectangle((vx, vy, vx + vw - 1, vy + vh - 1), fill=(0, 0, 0, 0))
        save(frame, f"map_{kind}_frame.png")
        content = Image.new("RGBA", (240, 160), (0, 0, 0, 255))
        content.paste(im.crop((vx, vy, vx + vw, vy + vh)), (0, 0))
        save(content, f"map_{kind}_content.png")

def main():
    # chrome pages
    for who in ["goku", "gohan", "goten", "trunks", "vegeta"]:
        save(draw_status_bg(who), f"status_{who}.png")
        save(draw_skills_bg(who), f"skills_{who}.png")
    save(draw_inv_bg("supplies"), "inventory_supplies.png")
    save(draw_inv_bg("story"), "inventory_story.png")
    save(draw_equip_bg("Equip", "main"), "equip_main.png")
    save(draw_equip_bg("Equip", "list"), "equip_list.png")
    save(draw_journal_bg("goals"), "journal_goals.png")
    save(draw_journal_bg("completed"), "journal_completed.png")
    save(draw_options_bg(), "options_bg.png")
    draw_popups()
    draw_maps()
    draw_map_layers()

    # buttons / cursors / bars
    for name, letter in [("btn_a.png", "A"), ("btn_b.png", "B"), ("btn_down.png", "")]:
        im, d = canvas(11, 11)
        if letter:
            d.ellipse(
                (0, 0, 10, 10), fill=(180, 180, 180, 255), outline=(60, 60, 60, 255)
            )
            txt(
                d,
                (5, 1),
                letter,
                size=8,
                fill=(40, 40, 40, 255),
                anchor="ma",
                shadow=False,
            )
        else:
            d.rounded_rectangle(
                (0, 0, 10, 10),
                radius=2,
                fill=(160, 160, 160, 255),
                outline=(60, 60, 60, 255),
            )
            d.polygon([(5, 7), (2, 3), (8, 3)], fill=(40, 40, 40, 255))
        save(im, name)
    for name, letter in [("popup_a.png", "A"), ("popup_b.png", "B")]:
        im, d = canvas(11, 11)
        d.ellipse((0, 0, 10, 10), fill=(180, 180, 180, 255), outline=(60, 60, 60, 255))
        txt(
            d, (5, 1), letter, size=8, fill=(40, 40, 40, 255), anchor="ma", shadow=False
        )
        save(im, name)
    # allocation cursor 8x9
    im, d = canvas(8, 9)
    d.polygon(
        [(1, 0), (7, 4), (1, 8)], fill=(255, 150, 0, 255), outline=(90, 40, 0, 255)
    )
    save(im, "cursor.png")
    # selection arrow 15x9 (points right, toward the selected row)
    im, d = canvas(15, 9)
    d.polygon(
        [(14, 4), (8, 0), (8, 2), (0, 2), (0, 6), (8, 6), (8, 8)],
        fill=(255, 150, 0, 255),
        outline=(90, 40, 0, 255),
    )
    d.rectangle((2, 3, 8, 5), fill=(255, 220, 80, 255))
    save(im, "cursor_arrow.png")
    # bars
    for name, rows in [
        (
            "bar_track.png",
            [(0, 0, 0), (57, 57, 57), (57, 57, 57), (57, 57, 57), (123, 123, 123)],
        ),
        (
            "bar_fill.png",
            [(255, 132, 132), (255, 0, 0), (255, 0, 0), (255, 0, 0), (173, 8, 16)],
        ),
    ]:
        im = Image.new("RGBA", (110, 5))
        d = ImageDraw.Draw(im)
        for y, c in enumerate(rows):
            d.line((0, y, 109, y), fill=c + (255,))
        save(im, name)
    # star
    im, d = canvas(19, 16)
    cx, cy = 9, 8
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 7 if i % 2 == 0 else 3
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    d.polygon(pts, fill=(255, 210, 40, 255), outline=(110, 70, 0, 255))
    save(im, "star.png")
    # slot icons
    for name, shape in [
        ("slot_body.png", "body"),
        ("slot_hands.png", "hands"),
        ("slot_feet.png", "feet"),
        ("slot_acc.png", "acc"),
    ]:
        im, d = canvas(15, 13)
        if shape == "body":
            d.polygon(
                [(2, 1), (5, 0), (8, 2), (11, 0), (14, 2), (12, 12), (3, 12)],
                fill=(60, 160, 60, 255),
                outline=(0, 70, 0, 255),
            )
        elif shape == "hands":
            d.ellipse((3, 2, 10, 9), fill=(60, 160, 60, 255), outline=(0, 70, 0, 255))
            d.rectangle((9, 5, 12, 8), fill=(60, 160, 60, 255))
        elif shape == "feet":
            d.rectangle((4, 1, 8, 10), fill=(60, 160, 60, 255), outline=(0, 70, 0, 255))
            d.rectangle((2, 10, 11, 12), fill=(60, 160, 60, 255))
        else:
            d.polygon(
                [(7, 1), (12, 6), (7, 12), (2, 6)],
                fill=(60, 160, 60, 255),
                outline=(0, 70, 0, 255),
            )
        save(im, name)
    save(Image.new("RGBA", (1, 2), (0, 0, 0, 255)), "stripe.png")

    # item icons (original)
    items = [
        "item_miso_soup.png",
        "item_rice_ball.png",
        "item_chicken_leg.png",
        "item_hamburger.png",
        "item_onigiri.png",
        "item_large_fish.png",
        "item_small_fish.png",
        "item_red_snapper.png",
        "item_key.png",
        "item_ninja_key.png",
    ]
    extra_items = [
        "curry_plates",
        "turkeys",
        "steaks",
        "three_course_meals",
        "dinosaur_tails",
        "milk",
        "tea",
        "sodas",
        "vanilla_sodas",
        "cherry_sodas",
        "root_beers",
        "hercule_ades",
        "elixirs",
        "super_elixirs",
        "dinosaur_milk",
        "holy_waters",
        "senzu_beans",
        "lazarus_crystal",
        "cookies",
        "switch",
        "grandpas_key",
        "headdress_of_totenhotep",
        "old_shoes",
        "hercule_exhibit",
        "z_fighter_exhibit",
        "capsule",
    ]
    for n in items + ["item_" + x + ".png" for x in extra_items]:
        key = re.sub(r"^item_|\.png$", "", n)
        save(draw_item_icon(key), n)
    # equipment icons
    with (PACK / "art" / "equip.json").open() as fh:
        eq = json.load(fh)
    for slot, entries in eq.items():
        for e in entries:
            slug = re.sub(r"[^a-z0-9]+", "_", e["name"].lower()).strip("_")
            save(draw_equip_icon(e["name"], slot), f"equip_{slug}.png")
    # legacy slugs used by layout for starter equipment
    for slot, entries in eq.items():
        for e in entries[:4]:
            slug = re.sub(r"[^a-z0-9]+", "_", e["name"].lower()).strip("_")
            save(draw_equip_icon(e["name"], slot), f"equip_{slug}.png")
    # skill icons
    for s in SKILL_FILES:
        save(draw_skill_icon(s), f"skill_{s}.png")
    print("wrote", len(list(UI.glob("*.png"))), "original PNGs")


if __name__ == "__main__":
    main()
