"""Writes layout.json: the game's pause menu on the second screen, 1 GBA pixel = 1 ap.

    python3 art/layout.py        (from the pack folder)

The screen is 248 x 216 ap. The GBA pause screen itself (240 x 160, centred, 10 ap down) is drawn from the ROM, with
every thing on it tappable. Under it, one row as wide as the name bar: the open page's buttons on the left, and on the
right the picture tabs (map, gear, items) with the Settings gear. Coordinates below are the game's own sprite
positions (art/ref/, NOTES.md).
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
AP = 2.168


def px(v):
    return "%.3fpx" % (v * AP)


def rect(x, y, w=None, h=None):
    s = {"left": px(x), "top": px(y)}
    if w is not None:
        s["width"] = px(w)
    if h is not None:
        s["height"] = px(h)
    return s


def node(kind, cls, at=None, **kw):
    n = {"type": kind, "class": cls}
    if at:
        n["style"] = rect(*at)
        n["class"] = "abs " + cls
    n.update(kw)
    return n


def box(cls, children=(), at=None, **kw):
    return node("box", cls, at, children=list(children), **kw)


def text(cls, t, at=None, **kw):
    return node("text", cls, at, text=t, **kw)


def image(cls, src, at=None, **kw):
    return node("image", cls, at, src=src, **kw)


def button(cls, children, on_click, at=None, **kw):
    return node("button", cls, at, children=list(children), onClick=on_click, **kw)


def go(page):
    return {"navigate": page}


def setv(**kw):
    return {"set": kw}


def cursor(color, show):
    """The game's four selection corners, filling the parent."""
    return box("abs fill cursor", [image("abs corner " + c, "$%s.%s" % (color, c)) for c in ("tl", "tr", "bl", "br")],
               visibleIf=show)


def namebar(value, cls="bar-t"):
    """The black name bar at the bottom of every pause screen (black edge, white line, grey line)."""
    return box("namebar", [box("barin", [text(cls, value)])], at=(12, 139, 216, 21))


# The Ezlo pattern is only whole over 240 x 160, but it repeats along (24, 48) and (-56, 16): copies moved by those
# steps fill the rest of the screen without a seam. The last one is the piece right behind the pause screen.
BACKDROP = [(-20, -48), (60, -16), (-28, 64), (108, 80), (4, 0)]


def dress(title, prev, nxt):
    """The screen's blue ribbon and the L / R plates, which turn the page like the buttons do."""
    return [
        image("title", title, at=(0, 0, 128, 32)),
        button("hit shoulder", [image("plate", "$btnL")], go(prev), at=(0, 56, 32, 32)),
        button("hit shoulder", [image("plate", "$btnR")], go(nxt), at=(208, 56, 32, 32)),
    ]


# ---- MAP -------------------------------------------------------------------------------------------------------------

REGIONS = [(40, 12, 40, 48), (40, 60, 40, 16), (40, 76, 40, 40), (40, 116, 40, 24), (80, 12, 20, 48),
           (80, 60, 20, 40), (80, 100, 20, 40), (100, 12, 40, 32), (100, 44, 40, 28), (100, 72, 40, 40),
           (100, 112, 40, 28), (140, 12, 20, 48), (140, 60, 28, 40), (140, 100, 20, 40), (160, 12, 40, 40),
           (168, 52, 32, 48), (160, 100, 40, 40)]
# Lake Hylia's rectangle laps over its neighbours, so it goes first (underneath).
ORDER = [15] + [i for i in range(17) if i != 15]


def world():
    kids = [image("frame", "$map.frame", at=(0, 4, 240, 160)), image("frame", "$map.terrain", at=(0, 4, 240, 160))]
    for i, (x, y, w, h) in enumerate(REGIONS):
        # 8 ap of room all round: some covers reach past their region (screen.lua)
        kids.append(image("cover", "$map.r%d.cover" % i, at=(x - 8, y - 8, w + 16, h + 16),
                          visibleIf="$map.r%d.hidden" % i))
    for i in ORDER:
        kids.append(button("hit", [], {"call": "tapRegion", "args": [i, "{map.sel}"]}, at=REGIONS[i]))
    for i, r in enumerate(REGIONS):
        kids.append(box("pass", [cursor("cur", "$map.r%d.sel" % i)], at=r))
    kids.append(box("pass linkhead", [image("head", "$map.link")], at=None, visibleIf="$map.hasLink",
                    bindStyle={"left": "{map.linkLeft}", "top": "{map.linkTop}"}))
    return box("abs fill", kids, visibleIf="$map.isWorld")


def zoom():
    return box("abs fill", [
        box("abs zclip", [box("abs zscroll", [image("zpic", "$map.zoomContent")],
                              bindStyle={"top": "{map.contentTop}"})], classIf={"low": "$map.low"}),
        box("abs zframe", [image("full", "$map.zoomFrame")], classIf={"low": "$map.low"}),
    ], visibleIf="$map.isZoom")


def dungeon():
    kids = [image("frame", "$map.dungeon.frame", at=(0, 0, 240, 160))]
    rows = []
    for i in range(5):
        rows.append(button("hit", [image("abs floor", "$map.dungeon.f%d.src" % i, visibleIf="$map.dungeon.f%d.show" % i)],
                           setv(floor=i), at=(20, i * 12, 60, 12), visibleIf="$map.dungeon.f%d.show" % i))
    for i in range(5):
        rows.append(box("pass", [image("full", "$map.dungeon.bossIcon")], at=(62, i * 12, 16, 16),
                        visibleIf="$map.dungeon.f%d.boss" % i))
    for i in range(5):
        rows.append(box("pass", [cursor("cur", "$map.dungeon.f%d.sel" % i)], at=(39, i * 12 - 1, 26, 18)))
    kids.append(box("abs floors", rows, bindStyle={"top": "{map.dungeon.top}"}))
    kids.append(box("pass linkhead dlink", [image("head", "$map.dungeon.link")],
                    bindStyle={"top": "{map.dungeon.linkTop}"}))
    for key, x, have in (("mapIcon", 16, "hasMap"), ("keyBigIcon", 38, "hasBigKey"), ("compassIcon", 60, "hasCompass")):
        kids.append(box("ditem", [image("full", "$map.dungeon." + key)], at=(x, 115, 16, 16),
                        classIf={"have": "$map.dungeon." + have}))
    kids.append(box("pass", [image("dmap-pic", "$map.dungeon.map.image")], at=(80, 16, 128, 128)))
    kids.append(node("list", "abs pass", (0, 0, 240, 160), items="$map.dungeon.map.chests",
                     template=box("pass dmark", [image("dmark-pic", "$icon")],
                                  bindStyle={"left": "{left}", "top": "{top}"})))
    kids.append(box("pass dmark", [image("dmark-pic", "$map.dungeon.map.linkIcon")],
                    visibleIf="$map.dungeon.map.showLink",
                    bindStyle={"left": "{map.dungeon.map.linkLeft}", "top": "{map.dungeon.map.linkTop}"}))
    kids.append(box("dkeys pass", [image("dkey", "$map.dungeon.keyIcon"), text("dkeys-t", "{map.dungeon.keys}")],
                    at=(210, 94, 16, 30)))
    kids.append(namebar("{map.dungeon.name}", "bar-t bold"))
    return box("abs fill", kids, visibleIf="$map.isDungeon")


def act(label, on_click, cls="", **kw):
    return button(("act " + cls).strip(), [text("act-t", label)], on_click, **kw)


def page_map():
    screen = box("gba", [world(), zoom(), dungeon()]
                 + dress("$titleMap", "items", "gear")
                 + [box("abs fill pass", [namebar("{map.name}", "bar-t bold")], visibleIf="$map.isWorld"),
                    box("abs fill pass", [namebar("{map.name}", "bar-t bold")], visibleIf="$map.isZoom")])
    actions = [
        box("actrow", [
            act("ZOOM", {"call": "zoom", "args": ["{map.sel}"]}, "grow", visibleIf="$map.canZoom"),
            box("act off grow", [text("act-t", "LOCKED")], visibleIf="$map.noZoom"),
            act("LINK", setv(region="{map.linkRegion}"), "side", visibleIf="$map.hasLink"),
            act("DUNGEON", setv(mapVisit=-1, floor=""), "side", visibleIf="$map.inDungeon"),
        ], visibleIf="$map.isWorld"),
        box("actrow", [
            act("WORLD", setv(mapMode="world"), "grow"),
            act("UP", {"call": "scrollMap", "args": [-1, "{map.scroll}", "{map.sel}"]}, "side",
                visibleIf="$map.scrollable", classIf={"dim": "$map.atTop"}),
            act("DOWN", {"call": "scrollMap", "args": [1, "{map.scroll}", "{map.sel}"]}, "side",
                visibleIf="$map.scrollable", classIf={"dim": "$map.atBottom"}),
        ], visibleIf="$map.isZoom"),
        box("actrow", [
            act("WORLD", setv(mapMode="world", mapVisit="{map.visit}"), "grow"),
            act("UP", setv(floor="{map.dungeon.upRow}"), "side"),
            act("DOWN", setv(floor="{map.dungeon.downRow}"), "side"),
        ], visibleIf="$map.isDungeon"),
    ]
    return [screen] + actions


# ---- GEAR ------------------------------------------------------------------------------------------------------------

def slot(area, color, children, on_click, selected):
    """A tappable spot on a pause screen. children are placed in screen coordinates."""
    x, y = area[0], area[1]
    for c in children:
        st = c.get("style")
        if st and "left" in st:
            st["left"] = px(float(st["left"][:-2]) / AP - x)
            st["top"] = px(float(st["top"][:-2]) / AP - y)
    return button("hit", children + [cursor(color, selected)], on_click, at=area)


def gear_slot(key, area, children):
    return slot(area, "green", children, setv(gear=key), "$gear.%s.sel" % key)


def page_gear():
    def icon(key, anchor_x, anchor_y):
        return image("icon", "$gear.%s.icon" % key, at=(anchor_x - 16, anchor_y - 32, 32, 40))

    def small(key, x, y, w=16, h=16):
        return image("sprite", "$gear.%s.icon" % key, at=(x, y, w, h))

    kids = [image("frame", "$gear.frame", at=(0, 0, 240, 160))] + dress("$titleGear", "map", "items")
    kids += [
        gear_slot("trophy", (35, 40, 36, 34), [icon("trophy", 53, 70)]),
        gear_slot("heart", (78, 38, 36, 36), [
            small("heart", 80, 38, 32, 32), text("count", "{gear.heart.count}", at=(78, 62, 36, 11))]),
        gear_slot("scrolls", (35, 78, 36, 30), [
            small("scrolls", 37, 82, 24, 24), text("count", "{gear.scrolls.count}", at=(52, 93, 20, 11))]),
        gear_slot("medal", (80, 78, 34, 30), [icon("medal", 96, 100)]),
        gear_slot("quest", (36, 110, 80, 22), [
            image("icon", "$gear.quest.i%d" % (n + 1), at=(36 + 24 * n, 93, 32, 40)) for n in range(3)]),
        gear_slot("wind", (150, 31, 24, 21), [small("wind", 154, 34)]),
        gear_slot("fire", (126, 44, 24, 21), [small("fire", 130, 47)]),
        gear_slot("water", (174, 44, 24, 21), [small("water", 178, 47)]),
        gear_slot("earth", (150, 57, 24, 21), [small("earth", 154, 60)]),
        gear_slot("grip", (124, 82, 25, 25), [icon("grip", 136, 99)]),
        gear_slot("brace", (150, 82, 25, 25), [icon("brace", 162, 99)]),
        gear_slot("flippers", (176, 82, 25, 25), [icon("flippers", 188, 99)]),
        gear_slot("purse", (118, 111, 48, 22), [
            box("abs fill tag", [text("tag-l", "RUPEES"), text("tag-v", "{gear.rupees}")])]),
        gear_slot("shell", (169, 111, 48, 22), [
            box("abs fill tag", [text("tag-l", "SHELLS"), text("tag-v", "{gear.shells}")])]),
        namebar("{gear.name}"),
    ]
    info = box("actrow", [box("info grow", [text("info-t", "{gear.text}")])])
    return [box("gba", kids), info]


# ---- ITEMS -----------------------------------------------------------------------------------------------------------

def page_items():
    kids = [image("frame", "$items.frame", at=(0, 0, 240, 160))] + dress("$titleItems", "gear", "map")
    spots = [(x, y, 36, 28) for y in (51, 75, 99) for x in (66, 102, 138, 174)] + [(x, 123, 24, 24) for x in (66, 90, 114, 138)]
    for i, (ax, ay, w, cw) in enumerate(spots):
        k = "items.s%d" % i
        left = ax - cw // 2
        children = [
            # the game marks what A or B holds with a light-blue patch and a white disc
            box("abs worn", at=(left + 1, ay - 15, cw - 2, 19), visibleIf="$%s.equipped" % k),
            box("abs disc", at=(ax - 9, ay - 16, 18, 18), visibleIf="$%s.equipped" % k),
            image("icon", "$%s.icon" % k, at=(ax - 16, ay - 32, 32, 40), visibleIf="$%s.owned" % k),
            text("ammo", "{%s.count}" % k, at=(ax - 2, ay - 5, 16, 11), visibleIf="$%s.hasCount" % k),
        ]
        area = (ax - w // 2, ay - 17, w, 24)
        for c in children:
            st = c["style"]
            st["left"] = px(float(st["left"][:-2]) / AP - area[0])
            st["top"] = px(float(st["top"][:-2]) / AP - area[1])
        children.append(box("abs pass", [cursor("cur", "$%s.sel" % k)], at=(left - area[0], 0, cw, 24)))
        kids.append(button("hit", children, setv(item=i, note=""), at=area))
    # what A and B hold, top right, as in the game
    kids += [
        image("glyph", "$glyphB", at=(178, 9, 16, 16)),
        image("icon", "$items.b", at=(168, -16, 32, 40)),
        image("glyph", "$glyphA", at=(202, 9, 16, 16)),
        image("icon", "$items.a", at=(192, -16, 32, 40)),
        # where the game has its SAVE button: the wallet
        button("hit", [box("abs fill tag", [text("tag-l", "RUPEES"), text("tag-v", "{items.rupees}")])],
               [setv(gear="purse"), go("gear")], at=(157, 108, 48, 22)),
        namebar("{items.name}"),
    ]

    def set_button(which):
        label = [image("act-glyph", "$glyph" + which), text("act-t", "SET " + which)]
        return button("act grow", label, {"call": "equip", "args": [which, "{items.selId}"]},
                      classIf={"on": "$items.on" + which, "dim": "$items.cantEquip"})

    return [box("gba", kids), box("actrow", [set_button("B"), set_button("A")])]


# ---- Settings, nav, waiting ------------------------------------------------------------------------------------------

def page_settings():
    def opt(title, desc, call, on, label, args=None):
        action = {"call": call}
        if args:
            action["args"] = args
        return button("opt", [
            box("opt-text", [text("opt-title", title), text("opt-desc", desc)]),
            box("pill", [text("pill-t", label)], classIf={"on": on}),
        ], action)

    return [box("settings", [
        box("set-head", [text("set-head-t", "SETTINGS")]),
        opt("WIDE VIEW", "More of the world beside the game", "wideView", "$_wide", "{_wideLabel}", ["toggle"]),
        opt("COLOR", "Softer shadows and warmer light", "ambientView", "$_ambient", "{_ambientLabel}", ["toggle"]),
        opt("GAME CHANGES", "Needed for SET A and SET B", "writePermission", "$_writePerm", "{_writePermLabel}"),
        act("BACK", "back", "back"),
    ])]


def nav():
    def tab(page, cls):
        return button("tab", [image(cls, "$tabIcon." + page)], go(page), classIf={"on": "$tab." + page})

    return box("nav", [
        tab("map", "tabicon"), tab("gear", "tabheart"), tab("items", "tabsword"),
        button("tab cog", [image("cog-i", "asset:ui/cog.png")], go("settings"), classIf={"on": "$tab.settings"}),
    ])


def waiting():
    return box("waiting", [
        text("boot-title", "THE MINISH CAP"),
        text("boot-sub", "GBA Duo companion pack"),
        button("act boot-open", [text("act-t", "OPEN")], [setv(openEarly="1")]),
    ], visibleIf="$waiting")


pages = [("map", page_map()), ("gear", page_gear()), ("items", page_items()), ("settings", page_settings())]
layout = box("", [
    *[image("backdrop", "$bg", at=(x, y, 240, 160)) for x, y in BACKDROP],
    waiting(),
    box("ready", [
        {"type": "pages", "class": "stage", "state": "page", "initial": "map",
         "pages": [{"name": n, "child": box("page", kids)} for n, kids in pages]},
        nav(),
    ], visibleIf="$ready"),
])
layout["id"] = "screen"
del layout["class"]


def tidy(n):
    if isinstance(n, dict):
        if isinstance(n.get("class"), str):
            n["class"] = re.sub(r"\s+", " ", " ".join(dict.fromkeys(n["class"].split())))
        for v in n.values():
            tidy(v)
    elif isinstance(n, list):
        for v in n:
            tidy(v)


tidy(layout)
with open(os.path.join(HERE, "..", "layout.json"), "w") as f:
    json.dump(layout, f, separators=(",", ":"))
    f.write("\n")
print("ok layout.json")
