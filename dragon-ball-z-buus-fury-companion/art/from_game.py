#!/usr/bin/env python3
"""Build the pack's page backgrounds from the game's own menu screenshots (art/ref/*.png, 720x480 = 3x).

The game draws every menu on a scanline panel (black on even rows, 0,115,0 on odd rows). A page background is the
screenshot with the dynamic text (names, numbers, tabs, footer) painted over with that pattern; the layout then
draws the live values at the game's own coordinates. Run from the pack folder: python3 art/from_game.py
"""
from pathlib import Path
from collections import deque
from PIL import Image

HERE = Path(__file__).resolve().parent
REF = HERE / "ref"
UI = HERE.parent / "assets" / "ui"


def load(name):
    return Image.open(REF / name).convert("RGB").resize((240, 160), Image.NEAREST)


def scan(y):
    return (0, 115, 0) if y % 2 else (0, 0, 0)


def erase(img, *rects):
    px = img.load()
    for x0, y0, x1, y1 in rects:  # inclusive
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = scan(y)


def to_rgba(img):
    return img.convert("RGBA")


def cut(img, box, name, transparent_corners=True):
    """Crop a sprite; scanline pixels connected to the box edge become transparent."""
    c = to_rgba(img.crop(box))
    if transparent_corners:
        px = c.load()
        w, h = c.size
        seen = set()
        q = deque()
        for x in range(w):
            q.append((x, 0)); q.append((x, h - 1))
        for y in range(h):
            q.append((0, y)); q.append((w - 1, y))
        while q:
            x, y = q.popleft()
            if (x, y) in seen or not (0 <= x < w and 0 <= y < h):
                continue
            seen.add((x, y))
            if px[x, y][:3] != scan(box[1] + y):
                continue
            px[x, y] = (0, 0, 0, 0)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q.append((x + dx, y + dy))
    c.save(UI / name)


def status():
    g = load("status_ng_0.png")
    bg = g.copy()
    erase(
        bg,
        (36, 31, 205, 44),      # tab strip (arrows at x<=33 and x>=206 stay)
        (14, 45, 168, 58),      # name + level
        (98, 59, 168, 69),      # HP value
        (97, 71, 168, 81),      # EP value
        (98, 83, 168, 93),      # XP value
        (123, 95, 168, 105),    # NXT LVL value
        (110, 107, 168, 117),   # ZENIE value
        (107, 119, 168, 129),   # TIME value
        (199, 69, 225, 117),    # STR POW END SPD values
        (14, 62, 81, 131),      # portrait frame (drawn on top by the layout)
        (14, 132, 225, 145),    # footer (buttons change with state)
    )
    to_rgba(bg).save(UI / "status_bg.png")
    names = ["goku", "gohan", "goten", "trunks", "vegeta", "gotenks"]
    for i, n in enumerate(names):
        cut(load(f"status_ng_{i}.png"), (17, 64, 81, 129), f"portrait_{n}.png")


def buttons():
    g = load("status_ng_0.png")
    cut(g, (14, 134, 25, 145), "btn_b.png")
    cut(g, (185, 134, 196, 145), "btn_down.png")
    cut(load("save_inventory.png"), (14, 134, 25, 145), "btn_a.png")


def waiting():
    g = load("status_ng_0.png")
    erase(g, (34, 3, 206, 22), (14, 30, 225, 145))
    to_rgba(g).save(UI / "waiting_bg.png")


def decursor(img):
    """The selection arrow blinks over the frame's left edge; take that strip from the Journal page (never has one)."""
    j = load("save_journal_goals.png")
    img.paste(j.crop((0, 26, 14, 142)), (0, 26))
    return img


def save(img, name):
    to_rgba(img).save(UI / name)


def skills():
    from collections import deque as dq
    refs = {"goku": "save_skills.png", "gohan": "skills_k1.png", "goten": "skills_k2.png",
            "trunks": "skills_k3.png", "vegeta": "skills_k4.png", "gotenks": "skills_k5.png"}
    for ch, ref in refs.items():
        g = load(ref)
        decursor(g)
        icons = find_icons(g)
        keep = [(b, g.crop(b)) for b in [(x - 1, y - 1, x2 + 1, y2 + 1) for x, y, x2, y2 in icons]]
        bg = g.copy()
        erase(bg, (16, 29, 205, 76), (16, 83, 205, 131))
        for b, im in keep:
            bg.paste(im, b[:2])
        # the footer stays (Select / Cancel are static on this page)
        save(bg, f"skills_{ch}.png")
        names = SKILL_ORDER[ch]
        for (x, y, x2, y2), n in zip(icons, names):
            if n:
                cut(g, (x - 1, y - 1, x + 21, y + 12), f"skill_{n}.png", True)


SKILL_ORDER = {
    "goku": ["energy_blast", "kamehameha", "instant_transmission", "super_saiyan"],
    "gohan": ["energy_blast", "super_saiyan", "electric_kamehameha", "masenkoha"],
    "goten": ["energy_blast", "super_saiyan", None, "energy_punch"],
    "trunks": ["energy_blast", "super_saiyan", "burning_attack", "flame_kamehameha"],
    "vegeta": ["energy_blast", "super_saiyan", "final_flash", "big_bang"],
    "gotenks": ["energy_blast", "super_saiyan", "super_kamikaze_ghost_attack", "ultra_volleyball_attack"],
}


def find_icons(g):
    """The four skill icons (20x11 white-edged plates) in reading order."""
    px = g.load()
    mask = [[px[x, y] != scan(y) for x in range(240)] for y in range(160)]
    seen = set()
    found = []
    for y in range(40, 130):
        for x in range(14, 205):
            if mask[y][x] and (x, y) not in seen:
                q = deque([(x, y)]); seen.add((x, y)); xs = [x]; ys = [y]
                while q:
                    cx, cy = q.popleft()
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 14 <= nx < 205 and 26 <= ny < 130 and mask[ny][nx] and (nx, ny) not in seen:
                                seen.add((nx, ny)); q.append((nx, ny)); xs.append(nx); ys.append(ny)
                bw = max(xs) - min(xs) + 1; bh = max(ys) - min(ys) + 1
                if 18 <= bw <= 22 and 10 <= bh <= 12:
                    found.append((min(xs), min(ys), max(xs) + 1, max(ys) + 1))
    found.sort(key=lambda b: (b[1] // 30, b[0]))
    return found


def equip():
    g = load("save_equip.png")
    decursor(g)
    for n, cy in zip(("body", "hands", "feet", "acc"), (36, 52, 68, 84)):
        cut(g, (16, cy - 8, 32, cy + 8), f"slot_{n}.png")
    bg = g.copy()
    erase(bg, (16, 29, 160, 91), (170, 30, 224, 90))
    save(bg, "equip_main.png")
    g = load("save_eqlist.png")
    decursor(g)
    erase(g, (16, 29, 159, 92), (173, 30, 224, 90), (18, 97, 224, 125))
    save(g, "equip_list.png")


def inventory():
    for ref, name in (("save_inventory.png", "inventory_supplies.png"), ("save_inv_story.png", "inventory_story.png")):
        g = load(ref)
        decursor(g)
        erase(g, (24, 44, 207, 133))
        save(g, name)


def journal():
    g = load("save_journal_goals.png")
    erase(g, (14, 45, 207, 132))
    save(g, "journal_goals.png")
    g = load("save_journal_done.png")
    erase(g, (14, 45, 207, 132))
    save(g, "journal_completed.png")


def options():
    g = load("save_options.png")
    decursor(g)
    erase(g, (16, 29, 224, 127))
    save(g, "options_bg.png")


HV = Path("/tmp/bf2")  # harvest captures (scrolled lists) made with the headless harness, see NOTES.md


def lua_icons(block, kind):
    import re
    src = (HERE.parent / "main.lua").read_text()
    i = src.index(f"local {block} =")
    j = src.index("\n}\n", i)
    return re.findall(kind, src[i:j])


def harvest_items():
    """Item icons: scroll the Inventory lists in the game (one screenshot per press) and cut every row's icon."""
    import re
    src = (HERE.parent / "main.lua").read_text()

    def rows(block):
        i = src.index(f"local {block} =")
        j = src.index("\n}\n", i)
        return {int(m.group(1)): m.group(2) for m in re.finditer(r'slot = (\d+).*?icon = "([^"]+)"', src[i:j])}

    dump = (HV / "us" / "menu.bin").read_bytes()
    for block, pre, off, n, nrows in (("SUPPLIES", "s", 0x106A, 25, 24), ("STORY_ITEMS", "t", 0x108C, 49, 6)):
        icons = rows(block)
        slots = [k for k in range(n) if dump[off + k]]
        for j, slot in enumerate(slots[:nrows]):
            k, r = (0, j) if j < 5 else (j, 4)
            g = Image.open(HV / "hv_inv" / f"{pre}{k}.png").convert("RGB").resize((240, 160), Image.NEAREST)
            cy = 52 + 18 * r
            if slot in icons:
                cut(g, (29, cy - 8, 45, cy + 8), icons[slot])


def harvest_equip():
    import re
    src = (HERE.parent / "main.lua").read_text()
    icons = re.findall(r'icon = "(equip_[^"]+)"', src)
    groups = (("b", icons[0:13]), ("h", icons[13:26]), ("f", icons[26:39]), ("c", icons[39:67]))
    for pre, lst in groups:
        for j, name in enumerate(lst):
            k, r = (0, j) if j < 4 else (j, 3)
            g = Image.open(HV / "hv_eq" / f"{pre}{k}.png").convert("RGB").resize((240, 160), Image.NEAREST)
            cy = 36 + 16 * r
            cut(g, (16, cy - 8, 32, cy + 8), name)


if __name__ == "__main__":
    status()
    buttons()
    waiting()
    skills()
    equip()
    inventory()
    journal()
    options()
    harvest_items()
    harvest_equip()
    print("ok")
