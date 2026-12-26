"""Writes preview-data.json and assets/_preview/ for renders of the design: sample values read off the game's screens
(art/ref/), chip icons and card art decoded from the player's ROM, and character art cut from the screenshots as
stand-ins until the pack draws it from the ROM. None of this ships.

    python3 art/preview.py        (from the pack folder)"""
import json
import struct
from pathlib import Path

from PIL import Image

PACK = Path(__file__).resolve().parents[1]
ROM = (PACK / "../ROMs/Mega Man Battle Network 5 - Team Colonel (USA).gba").read_bytes()
OUT = PACK / "assets" / "_preview"
CHIPS, ICON_PAL = 0x0801E210, 0x0874BDBC          # 44 bytes a chip; see NOTES.md


def u16(a):
    return struct.unpack_from("<H", ROM, a - 0x08000000)[0]


def u32(a):
    return struct.unpack_from("<I", ROM, a - 0x08000000)[0]


def rec(i):
    return CHIPS + 44 * i


def decode(tiles, palette, w, h):
    im = Image.new("RGBA", (w, h))
    px = im.load()
    a = tiles - 0x08000000
    for ty in range(h // 8):
        for tx in range(w // 8):
            for y in range(8):
                for x in range(8):
                    v = ROM[a + y * 4 + x // 2] >> (4 * (x & 1)) & 15
                    c = u16(palette + 2 * v)
                    px[tx * 8 + x, ty * 8 + y] = tuple(((c >> s) & 31) * 255 // 31 for s in (0, 5, 10)) + (255 if v else 0,)
            a += 32
    return im


def asset(name):
    return f"asset:_preview/{name}.png"


def icon(i):
    decode(u32(rec(i) + 32), ICON_PAL, 16, 16).save(OUT / f"chip-{i}.png")
    return asset(f"chip-{i}")


def picture(i):
    decode(u32(rec(i) + 36), u32(rec(i) + 40), 56, 48).save(OUT / f"pic-{i}.png")
    return asset(f"pic-{i}")


def element(i):
    return f"asset:ui/el-{ROM[rec(i) + 6 - 0x08000000]}.png"


def stars(i):
    return f"asset:ui/stars-{ROM[rec(i) + 5 - 0x08000000] + 1}.png"


def digits():
    """The folder list's tiny MB column: 5 row lime figures, drawn here as part of the pack."""
    rows = {"0": "###|#.#|#.#|#.#|###", "1": ".#.|##.|.#.|.#.|###", "2": "###|..#|###|#..|###", "3": "###|..#|###|..#|###",
            "4": "#.#|#.#|###|..#|..#", "5": "###|#..|###|..#|###", "6": "###|#..|###|#.#|###", "7": "###|..#|..#|.#.|.#.",
            "8": "###|#.#|###|#.#|###", "9": "###|#.#|###|..#|###"}

    def draw(pattern, width, colour):
        im = Image.new("RGBA", (6 if width == 3 else 12, 6), (0, 0, 0, 0))
        px = im.load()
        for dx, dy, fill in ((1, 1, (41, 41, 49, 255)), (0, 0, colour)):
            for j, line in enumerate(pattern.split("|")):
                for i, ink in enumerate(line):
                    if ink == "#":
                        px[i + dx + (1 if width == 3 else 0), j + dy] = fill
        return im

    ui = PACK / "assets" / "ui"
    for d, pattern in rows.items():
        draw(pattern, 3, (189, 231, 123, 255)).save(ui / f"n-{d}.png")
    draw("......##..|##.#..#.#.|#.#.#.##..|#.#.#.#.#.|#.#.#.##..", 10, (247, 255, 247, 255)).save(ui / "mb.png")
    draw("..#|..#|.#.|#..|#..", 3, (189, 231, 123, 255)).save(ui / "slash.png")


def crop(shot, box, name):
    im = Image.open(PACK / "art" / "ref" / f"{shot}.png").convert("RGBA").resize((240, 160), Image.NEAREST)
    im.crop(box).save(OUT / f"{name}.png")
    return asset(name)


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    digits()
    folder_ids = [(73, "DrilArm2", "S"), (5, "AirHoc", "S"), (162, "SideBub3", "E")] + [(10, "WideSht2", "E")] * 3 + \
                 [(11, "WideSht3", "S")] * 2 + [(162, "SideBub3", "E")] + [(10, "WideSht2", "E")] * 3
    folder = []
    for n, (i, name, code) in enumerate(folder_ids):
        mb = ROM[rec(i) + 8 - 0x08000000]
        folder.append({"slot": n, "name": name, "code": code, "icon": icon(i), "el": element(i),
                       "mb1": f"asset:ui/n-{mb // 10}.png", "mb2": f"asset:ui/n-{mb % 10}.png", "on": n == 3})
    names = [(1, "Cannon"), (2, "HiCannon"), (3, "M-Cannon"), (4, "AirShot"), (15, "Vulcan1"), (16, "Vulcan2"),
             (17, "Vulcan3"), (18, "Spreader"), (12, "MrkCan1"), (9, "WideSht1"), (10, "WideSht2"), (11, "WideSht3")]
    library = [{"id": i, "no": u16(rec(i) + 28), "name": name, "icon": icon(i), "stars": stars(i), "on": i == 1}
               for i, name in names]
    pack = [{"slot": n, "name": name, "code": code, "icon": icon(i), "el": element(i), "count": count, "on": i == 10}
            for n, (i, name, code, count) in enumerate(
                [(1, "Cannon", "A", 4), (1, "Cannon", "B", 2), (2, "HiCannon", "D", 1), (4, "AirShot", "*", 4),
                 (9, "WideSht1", "L", 2), (10, "WideSht2", "E", 1), (15, "Vulcan1", "C", 3), (18, "Spreader", "*", 2),
                 (12, "MrkCan1", "M", 1), (3, "M-Cannon", "F", 1)])]

    pink, white, green, blue, deep = "#de8cc6", "#dedede", "#18c600", "#2984de", "#185273"
    grid = [pink] * 4 + [white] + [pink] * 3 + [white] * 2 + [white, green, green, blue, blue] + \
           [deep, deep, blue, blue, blue] + [pink, pink, blue, blue, deep]
    edge = {pink: "#bd6ba5", white: "#bdbdbd", green: "#18a500", blue: "#2973c6", deep: "#10425a"}
    records = [("Colonel", "0:01:70", 300), ("ShadoMan", "0:01:73", 70), ("NumbrMan", "0:01:71", 90),
               ("TmhkMan", "0:01:66", 280), ("KnightMn", "0:03:75", 320), ("ToadMan", "0:02:51", 220),
               ("BlizMan", "-:--:--", 130)]
    records = [{"name": n, "mine": t, "rs": t, "atk": a} for n, t, a in records]
    face = crop("p5", (29, 19, 65, 65), "face-baryl")
    subjects = ("ColSoul", "ToadSoul", "Neb. Attack", "For You", "Thanks!", "NumSoul")
    subs = [("MiniEnrg", "Recovers 50HP!"), ("FullEnrg", ""), ("SneakRun", ""), ("Untrap", ""), ("LocEnemy", ""),
            ("Unlocker", "")]
    keys = ("PET", "Dad's ID", "MineKey", "WorkMemo", "DrilProg", "VacuProg", "StopKey", "SciKey")
    data = {
        "waiting": False, "ready": True, "title": "BATTLE NETWORK 5", "nav_folder": True,
        "alertMail": False, "alertLib": False, "alertText": "New mail from Baryl!",
        "alertsOn": True, "alertsLabel": "ON", "alertsNext": "off",
        "note": "Design preview. This pack does not read the game yet.",
        "folderName": "Folder1", "folderEq": True, "f1on": True, "folder": folder,
        "chip": {"picture": picture(10), "el": element(10), "atk": str(u16(rec(10) + 26)),
                 "desc": "Fires 3sq shotgun blast!"},
        "so_id": True, "pack": pack,
        "lt1": True, "libName": "StdChip", "libCount": "180/180", "library": library,
        "lchip": {"picture": picture(1), "el": element(1), "atk": str(u16(rec(1) + 26)),
                  "desc": "Cannon to attack 1 enemy"},
        "hpText": "1200/1200", "naviArt": crop("mm", (15, 36, 98, 86), "navi"), "hasNavi": True,
        "atkLv": 5, "spdLv": 5, "chgLv": 5, "chargeShot": "Custom",
        "cells": [{"color": c, "edge": edge[c], "tex": "" if c == deep else "asset:ui/nc-tex.png"} for c in grid],
        "records": records, "records5": records[:5],
        "mails": [{"id": n, "subject": s, "on": n == 0, "odd": n % 2 == 1} for n, s in enumerate(subjects)],
        "mail": {"sender": "Baryl", "face": face,
                 "body": "ColSoul lets you sync by using Summon-based chips. It lets you plan out sneak attacks. "
                         "Use B Button PwrAtk"},
        "subs": [{"id": n, "name": s, "c1": "asset:ui/n-8.png", "c2": "asset:ui/n-8.png", "on": n == 0} for n, (s, _) in enumerate(subs)],
        "keys": [{"id": 100 + n, "name": k, "on": False} for n, k in enumerate(keys)],
        "sel": {"id": 176, "name": "MiniEnrg", "desc": subs[0][1], "canUse": True},
        "parts": [{"n": n, "name": s, "color": c, "on": n == 0} for n, (s, c) in enumerate(
            (("SprArmr", pink), ("Custom1", white), ("MegFldr1", green), ("MegFldr2", blue)))],
        "part": {"desc": "Won't be pushed!"},
        "ui": {"set": {}},
    }
    (PACK / "preview-data.json").write_text(json.dumps(data, indent=1) + "\n")
    print("wrote", PACK / "preview-data.json")


if __name__ == "__main__":
    build()
