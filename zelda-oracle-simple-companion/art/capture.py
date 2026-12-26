#!/usr/bin/env python3
"""Cut every picture the pack ships out of the two games, from headless mGBA captures.

  /usr/bin/python3 art/capture.py --harness .../gbch --roms ../ROMs --work SCRATCH_DIR

Writes assets/ages, assets/seasons and assets/ui, plus work/sheet-<game>.png to eyeball the crops.
The ROMs and the save are copied into WORK first; the originals are never opened for writing.
Seasons boots from the save (late game); Ages has no save, so it plays the intro of a new game and
the menus are filled by writing RAM (addresses from oracles-disasm include/wram.s).
"""
import argparse, json, os, shutil, subprocess
from PIL import Image, ImageChops, ImageDraw

PACK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WHITE = (255, 255, 255)
HUD = (255, 231, 156)
FIELD_HUD = (255, 214, 140)  # the status bar is a shade darker while playing than in the menus
MENU_INK = {(0, 0, 0): (16, 16, 16), (239, 8, 24): (255, 24, 41)}  # and so are its black and red
WIDTH = {0x0C: 16, 0x0E: 16, 0x11: 24}  # item pictures wider than the usual 8 px
ESSENCE_AT = [(32, 32), (56, 32), (72, 48), (72, 72), (56, 88), (32, 88), (16, 72), (16, 48)]  # clockwise
# key items with a number drawn to the right of an 8 px picture
COUNTED = {"seasons": {0x2D, 0x34}, "ages": {0x2D, 0x34, 0x4B}}

GAMES = {
    "seasons": dict(
        rom="Legend of Zelda, The - Oracle of Seasons (USA, Australia).gbc", save="ZELDASEA.SAV",
        b=0xC680, a=0xC681, bag=0xC682, flags=0xC692, health=0xC6A2, maxhealth=0xC6A3, pieces=0xC6A4,
        rupees=0xC6A5, essences=0xC6BB, ringbox=0xC6C0, ring=0xC6C5, boxlevel=0xC6C6,
        satchelseed=0xC6BE, shooterseed=0xC6BF, trade=0xC6BC, group=0xCC49, room=0xCC4C, season=0xCC4E,
        # item id -> (address that picks the picture, values)
        variants={0x01: (0xC6A9, [1, 2, 3]), 0x05: (0xC6AC, [1, 2, 3]), 0x06: (0xC6B1, [1, 2]),
                  0x08: (0xC6B2, [0, 1]), 0x13: (0xC6B3, [1, 2]), 0x17: (0xC6B4, [1, 2]),
                  0x0E: (0xC6AF, [1, 2, 3])},
        items=[0x01, 0x03, 0x05, 0x06, 0x07, 0x08, 0x0C, 0x0D, 0x0E, 0x13, 0x15, 0x16, 0x17, 0x19],
        worlds=[dict(origin=(16, 8), cols=16, rows=16), dict(origin=(32, 40), cols=11, rows=8)],
    ),
    "ages": dict(
        rom="Legend of Zelda, The - Oracle of Ages (USA, Australia).gbc", save=None,
        b=0xC688, a=0xC689, bag=0xC68A, flags=0xC69A, health=0xC6AA, maxhealth=0xC6AB, pieces=0xC6AC,
        rupees=0xC6AD, essences=0xC6BF, ringbox=0xC6C6, ring=0xC6CB, boxlevel=0xC6CC,
        satchelseed=0xC6C4, shooterseed=0xC6C5, trade=0xC6C0, group=0xCC2D, room=0xCC30, tileset=0xCC34,
        variants={0x01: (0xC6AF, [1, 2, 3]), 0x05: (0xC6B2, [1, 2, 3]), 0x0A: (0xC6B6, [1, 2]),
                  0x16: (0xC6B8, [1, 2]), 0x11: (0xC6B7, [1, 2, 3]), 0x0E: (0xC6B5, [1, 2, 3])},
        items=[0x01, 0x03, 0x04, 0x05, 0x06, 0x0A, 0x0C, 0x0D, 0x0E, 0x0F, 0x11, 0x15, 0x16, 0x17, 0x19],
        worlds=[dict(origin=(24, 16), cols=14, rows=14), dict(origin=(24, 16), cols=14, rows=14)],
    ),
}

ap = argparse.ArgumentParser()
ap.add_argument("--harness", required=True)
ap.add_argument("--roms", required=True)
ap.add_argument("--work", required=True)
args = ap.parse_args()


class Game:
    def __init__(self, name):
        self.name, self.g = name, GAMES[name]
        self.dir = os.path.abspath(os.path.join(args.work, name))
        os.makedirs(self.dir, exist_ok=True)
        shutil.copyfile(os.path.join(args.roms, self.g["rom"]), os.path.join(self.dir, "rom.gbc"))
        sav = os.path.join(self.dir, "rom.sav")
        if os.path.exists(sav):
            os.remove(sav)
        if self.g["save"]:
            shutil.copyfile(os.path.join(args.roms, self.g["save"]), sav)
        self.state = os.path.join(self.dir, "field.ss")
        self.out = os.path.join(PACK, "assets", name)
        os.makedirs(self.out, exist_ok=True)

    def run(self, steps):
        subprocess.run([os.path.abspath(args.harness), "rom.gbc"], input=steps, text=True, cwd=self.dir,
                       check=True, stdout=subprocess.DEVNULL)

    def boot(self):
        tap = lambda k, wait: "keys %x 6 run %d " % (k, wait)
        if self.g["save"]:  # title, file select, load
            s = "run 400 " + tap(8, 200) * 3 + tap(1, 200) + tap(1, 300)
        else:  # new file, name "A", intro, then every global flag so the pause menu is allowed
            s = ("run 500 " + tap(8, 200) * 2 + tap(1, 100) * 2 + tap(1, 60) + tap(8, 60) + tap(1, 200)
                 + tap(1, 200) + tap(1, 300) + "run 600 " + tap(1, 80) * 180
                 + " ".join("wr %x ff 1" % a for a in range(0xC6D0, 0xC6E0)) + " run 30 ")
        self.run(s + "ss %s" % self.state)

    def clean(self):
        """RAM writes for an empty inventory. Health and rupees stay as they are: the status bar counts
        towards a new value over many frames and draws garbage when max health shrinks."""
        g = self.g
        w = {g["b"]: 0, g["a"]: 0, g["essences"]: 0, g["pieces"]: 0, g["boxlevel"]: 0, g["ring"]: 0xFF}
        for i in range(16):
            w[g["bag"] + i] = 0
            w[g["flags"] + i] = 0
        for i in range(5):
            w[g["ringbox"] + i] = 0xFF
        return w

    def shots(self, wanted):
        """wanted: [(name, screen, writes)] -> {name: image}. screen: items, quest, essence, map, field."""
        open_keys = {"field": "run 5000", "items": "keys 8 6 run 90", "quest": "keys 8 6 run 90 keys 4 6 run 90",
                     "essence": "keys 8 6 run 90 keys 4 6 run 90 keys 4 6 run 90", "map": "keys 4 6 run 120"}
        steps = []
        for name, screen, writes in wanted:
            w = " ".join("wr %x %x 1" % kv for kv in writes.items())
            steps.append("load %s run 2 %s run 2 %s ppm %s/%s.ppm" % (self.state, w, open_keys[screen], self.dir, name))
        self.run(" ".join(steps))
        return {n: Image.open("%s/%s.ppm" % (self.dir, n)).convert("RGB") for n, _, _ in wanted}


def keyed(im, key=WHITE):
    """key colour -> transparent."""
    out = im.convert("RGBA")
    out.putdata([(0, 0, 0, 0) if p[:3] == key else p for p in out.getdata()])
    return out


def from_field(im):
    """a piece of the status bar cut while playing: background out, colours as the menus draw them."""
    out = keyed(im, FIELD_HUD)
    out.putdata([MENU_INK.get(p[:3], p[:3]) + (p[3],) for p in out.getdata()])
    return out


def changed(a, b, box):
    """bounding box (screen coordinates) of the pixels that differ inside box."""
    d = ImageChops.difference(a.crop(box), b.crop(box)).getbbox()
    return d and (d[0] + box[0], d[1] + box[1], d[2] + box[0], d[3] + box[1])


def clear_hud(im):
    d = ImageDraw.Draw(im)
    d.rectangle((80, 8, 103, 15), fill=HUD)    # rupee count
    d.rectangle((104, 0, 159, 15), fill=HUD)   # hearts


def clear_text(im):
    ImageDraw.Draw(im).rectangle((8, 120, 151, 138), fill=WHITE)


def frames(gm):
    g, c = gm.g, gm.clean()
    wanted = [("items", "items", c), ("essence", "essence", c)]
    for level in range(4):
        wanted.append(("quest%d" % level, "quest", {**c, g["boxlevel"]: level}))
    s = gm.shots(wanted)
    for name, im in s.items():
        f = im.copy()
        clear_hud(f)
        clear_text(f)
        d = ImageDraw.Draw(f)
        if name == "items":
            d.rectangle((8, 21, 151, 114), fill=WHITE)
        elif name == "essence":
            d.rectangle((8, 21, 95, 114), fill=WHITE)
        else:
            d.rectangle((8, 21, 151, 90), fill=WHITE)
        f.save(os.path.join(gm.out, "screen-%s.png" % name))
    return s


def items(gm, tiles):
    g, c = gm.g, gm.clean()
    wanted = [("empty", "items", c)]
    for item in g["items"]:
        addr, values = g["variants"].get(item, (None, [None]))
        for v in values:
            w = {**c, g["bag"]: item}
            if addr:
                w[addr] = v
            wanted.append(("item-%02x%s" % (item, "" if v is None else "-%d" % v), "items", w))
    for seed in range(5):  # the little seed drawn beside the satchel
        wanted.append(("seed-%d" % seed, "items", {**c, g["bag"]: 0x19, g["satchelseed"]: seed}))
    s = gm.shots(wanted)
    for name, im in s.items():
        if name.startswith("item-"):
            # a 24 x 16 cell holding only the picture: the pack writes the level / count itself
            width = WIDTH.get(int(name[5:7], 16), 8)
            cell = Image.new("RGBA", (24, 16))
            cell.paste(keyed(im.crop((24, 24, 24 + width, 40))), (0, 0))
            cell.save(os.path.join(gm.out, name + ".png"))
            tiles.append((name, cell))
        elif name.startswith("seed-"):
            keyed(im.crop((32, 24, 40, 32))).save(os.path.join(gm.out, name + ".png"))
    ui = os.path.join(PACK, "assets", "ui")
    if gm.name == "seasons":
        os.makedirs(ui, exist_ok=True)
        keyed(s["item-05-2"].crop((32, 32, 40, 40))).save(os.path.join(ui, "level.png"))  # "L-"
        for pole in (0, 1):  # the S / N beside the magnet gloves
            keyed(s["item-08-%d" % pole].crop((32, 32, 40, 40))).save(os.path.join(ui, "magnet-%d.png" % pole))
        keyed(s["empty"].crop((22, 24, 24, 40))).save(os.path.join(ui, "cursor-l.png"))
        keyed(s["empty"].crop((48, 24, 50, 40))).save(os.path.join(ui, "cursor-r.png"))
    return s


def keys(gm, tiles):
    g, c = gm.g, gm.clean()
    wanted = [("k-empty", "quest", c)]
    for t in range(0x20, 0x68):
        wanted.append(("k-%02x" % t, "quest", {**c, g["flags"] + t // 8: 1 << (t % 8)}))
    s = gm.shots(wanted)
    found = {}
    for t in range(0x20, 0x68):
        box = changed(s["k-%02x" % t], s["k-empty"], (8, 21, 152, 91))
        if not box:
            continue
        col, row = (box[0] - 24) // 24, (box[1] - 24) // 24
        found[t] = (col, row)
        x, y = 24 + 24 * col, 24 + 24 * row
        cell = Image.new("RGBA", (16, 16))
        cell.paste(keyed(s["k-%02x" % t].crop((x, y, x + (8 if t in COUNTED[gm.name] else 16), y + 16))), (0, 0))
        cell.save(os.path.join(gm.out, "key-%02x.png" % t))
        tiles.append(("key-%02x@%d,%d" % (t, col, row), cell))
    # the trade item's picture follows the trade step
    trade = gm.shots([("t-%d" % i, "quest", {**c, g["flags"] + 0x41 // 8: 1 << (0x41 % 8), g["trade"]: i}) for i in range(12)])
    x, y = 24 + 24 * found[0x41][0], 24 + 24 * found[0x41][1]
    for i in range(12):
        cell = keyed(trade["t-%d" % i].crop((x, y, x + 16, y + 16)))
        cell.save(os.path.join(gm.out, "trade-%d.png" % i))
        tiles.append(("trade-%d" % i, cell))
    return found


def essences(gm, tiles):
    g, c = gm.g, gm.clean()
    wanted = [("e-empty", "essence", c)]
    wanted += [("e-%d" % i, "essence", {**c, g["essences"]: 1 << i}) for i in range(8)]
    wanted += [("p-%d" % i, "essence", {**c, g["pieces"]: i}) for i in range(4)]
    if "season" in g:
        wanted += [("s-%d" % i, "essence", {**c, g["season"]: i}) for i in range(4)]
    s = gm.shots(wanted)
    found = {}
    for i, (x, y) in enumerate(ESSENCE_AT):
        found[i] = changed(s["e-%d" % i], s["e-empty"], (8, 21, 96, 115))
        crop = keyed(s["e-%d" % i].crop((x, y, x + 16, y + 16)))
        crop.save(os.path.join(gm.out, "essence-%d.png" % i))
        tiles.append(("essence-%d" % i, crop))
    for i in range(4):
        s["p-%d" % i].crop((104, 44, 152, 91)).save(os.path.join(gm.out, "heart-%d.png" % i))
    if "season" in g:
        for i in range(4):
            s["s-%d" % i].crop((104, 21, 152, 40)).save(os.path.join(gm.out, "season-%d.png" % i))
    return found


def rings(gm, tiles):
    g, c = gm.g, gm.clean()
    base = {**c, g["boxlevel"]: 3}
    wanted = [("r-empty", "quest", base)]
    wanted.append(("r-five", "quest", {**base, **{g["ringbox"] + i: i + 1 for i in range(5)}}))
    wanted += [("r-%02d" % r, "quest", {**base, g["ringbox"]: r}) for r in range(64)]
    wanted.append(("r-worn", "quest", {**base, g["ringbox"]: 1, g["ring"]: 1}))
    s = gm.shots(wanted)
    box = changed(s["r-five"], s["r-empty"], (8, 91, 152, 115))
    first = changed(s["r-01"], s["r-empty"], (8, 91, 152, 115))
    x0 = (first[0] // 8) * 8
    ui = os.path.join(PACK, "assets", "ui")
    os.makedirs(ui, exist_ok=True)
    for r in range(64):
        crop = s["r-%02d" % r].crop((x0, 96, x0 + 16, 112))
        keyed(crop).save(os.path.join(ui, "ring-%d.png" % r))
        if r % 8 == 0:
            tiles.append(("ring-%d" % r, crop))
    badge = Image.new("RGBA", (16, 16))
    worn, plain = s["r-worn"].crop((x0, 96, x0 + 16, 112)), s["r-01"].crop((x0, 96, x0 + 16, 112))
    for y in range(16):
        for x in range(16):
            if worn.getpixel((x, y)) != plain.getpixel((x, y)):
                badge.putpixel((x, y), worn.getpixel((x, y)) + (255,))
    badge.save(os.path.join(ui, "ring-worn.png"))
    tiles.append(("ring-worn", badge))
    return dict(first=first, five=box)


def hud(gm):
    g, c = gm.g, gm.clean()
    ui = os.path.join(PACK, "assets", "ui")
    os.makedirs(ui, exist_ok=True)
    wanted = [("d-%d" % i, "field", {g["rupees"]: (v & 0xFF), g["rupees"] + 1: v >> 8})
              for i, v in enumerate([0x012, 0x345, 0x678, 0x900])]
    wanted += [("h-%d" % q, "field", {g["maxhealth"]: 32, g["health"]: q}) for q in (4, 3, 2, 1)]
    s = gm.shots(wanted)
    for i, text in enumerate(["012", "345", "678", "900"]):
        for k, ch in enumerate(text):
            from_field(s["d-%d" % i].crop((80 + 8 * k, 8, 88 + 8 * k, 16))).save(os.path.join(ui, "digit-%s.png" % ch))
    for q in (4, 3, 2, 1):
        from_field(s["h-%d" % q].crop((104, 0, 112, 8))).save(os.path.join(ui, "heart-q%d.png" % q))
    from_field(s["h-4"].crop((112, 0, 120, 8))).save(os.path.join(ui, "heart-q0.png"))  # the second heart, empty
    return [("digit-%d" % i, Image.open(os.path.join(ui, "digit-%d.png" % i))) for i in range(10)] + \
           [("heart-q%d" % i, Image.open(os.path.join(ui, "heart-q%d.png" % i))) for i in range(5)]


def maps(gm):
    g = gm.g
    visited = {a: 0x10 for a in range(0xC700, 0xC900)}
    hidden = {a: 0 for a in range(0xC700, 0xC900)}

    def at(world, room, extra):
        w = {**extra, 0xC63A: world, 0xC63B: room, g["group"]: world, g["room"]: room}
        if "tileset" in g and world == 1:
            w[g["tileset"]] = 0x81
        return w

    for world, spec in enumerate(g["worlds"]):
        ox, oy = spec["origin"]
        # two positions of the marker: each capture is clean where the other has it
        r1 = (spec["rows"] - 3) * 16 + spec["cols"] - 3
        r2 = (spec["rows"] // 2) * 16 + spec["cols"] // 2
        s = gm.shots([("m1", "map", at(world, r1, visited)), ("m2", "map", at(world, r2, visited)),
                      ("dark", "map", at(world, r1, hidden))])

        def marker_box(room):
            x, y = ox + 8 * (room % 16), oy + 8 * (room // 16)
            return (x - 4, y - 4, x + 12, y + 12)

        clean = s["m1"].copy()
        clean.paste(s["m2"].crop(marker_box(r1)), marker_box(r1)[:2])
        clean.save(os.path.join(gm.out, "map%d.png" % world))
        s["dark"].crop((ox + 8, oy + 8, ox + 16, oy + 16)).save(os.path.join(gm.out, "cover%d.png" % world))
        # the marker is whatever differs from the clean map around its room, at either position
        marker = Image.new("RGBA", (16, 16))
        for shot, room in (("m1", r1), ("m2", r2)):
            part, under = s[shot].crop(marker_box(room)), clean.crop(marker_box(room))
            for y in range(16):
                for x in range(16):
                    if part.getpixel((x, y)) != under.getpixel((x, y)):
                        marker.putpixel((x, y), part.getpixel((x, y)) + (255,))
        marker.save(os.path.join(gm.out, "here%d.png" % world))


def sheet(path, tiles):
    cols, cw, ch = 8, 200, 150
    im = Image.new("RGB", (cols * cw, (len(tiles) + cols - 1) // cols * ch), (40, 40, 40))
    d = ImageDraw.Draw(im)
    for i, (name, t) in enumerate(tiles):
        x, y = (i % cols) * cw, (i // cols) * ch
        d.text((x + 4, y + 4), name, fill=WHITE)
        k = min((cw - 12) // t.width, (ch - 24) // t.height)
        im.paste(t.resize((t.width * k, t.height * k), Image.NEAREST), (x + 4, y + 18))
    im.save(path)


report = {}
for name in ("seasons", "ages"):
    gm = Game(name)
    gm.boot()
    tiles = []
    frames(gm)
    items(gm, tiles)
    report[name] = dict(keys={"%02x" % k: v for k, v in keys(gm, tiles).items()},
                        essences=essences(gm, tiles), rings=rings(gm, tiles))
    if name == "ages":
        tiles += hud(gm)
    maps(gm)
    sheet(os.path.join(args.work, "sheet-%s.png" % name), tiles)
bar = Image.open(os.path.join(PACK, "assets", "ages", "screen-items.png")).crop((0, 0, 160, 16))
folder = os.path.join(PACK, "assets", "seasons")
for f in sorted(os.listdir(folder)):
    if f.startswith("screen-"):
        im = Image.open(os.path.join(folder, f)).convert("RGB")
        im.paste(bar, (0, 0))
        im.save(os.path.join(folder, f))
json.dump(report, open(os.path.join(args.work, "report.json"), "w"), indent=1)
print(json.dumps(report))
