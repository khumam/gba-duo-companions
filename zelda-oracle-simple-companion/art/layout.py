"""Writes layout.json: the Oracle games' own menus on the second screen, 1 Game Boy pixel = 1.2 ap.

    python3 art/layout.py        (from the pack folder)

The screen is 248 x 216 ap. The Game Boy screen (160 x 144, so 192 x 172.8 ap, 6 device pixels to one of the game's)
sits centred at the top, with every thing on it tappable. Under it, one row exactly as wide: the open page's two buttons
on the left, the picture tabs (map, items, gear) and Settings on the right. Positions below are in the game's own
pixels; the pictures are captures from the game (art/capture.py).
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
AP = 2.168    # CSS px in one ap
GAME = 1.2    # ap in one Game Boy pixel
KEY_COLS, KEY_ROWS = 5, 3
ESSENCE_AT = [(32, 32), (56, 32), (72, 48), (72, 72), (56, 88), (32, 88), (16, 72), (16, 48)]


def rect(x, y, w, h):
    """A rectangle given in game pixels."""
    k = GAME * AP
    return {"left": "%.3fpx" % (x * k), "top": "%.3fpx" % (y * k),
            "width": "%.3fpx" % (w * k), "height": "%.3fpx" % (h * k)}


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


def cursor(x, y, w, show):
    """The game's own [ ] around something w pixels wide whose top left is (x, y)."""
    return [image("cur", "asset:ui/cursor-l.png", at=(x - 2, y, 2, 16), visibleIf=show),
            image("cur", "asset:ui/cursor-r.png", at=(x + w, y, 2, 16), visibleIf=show)]


def pictures(key, x, y):
    """What an item slot shows: its picture, the little seed beside it, and its level or count."""
    return [
        image("pix", "$%s.icon" % key, at=(x, y, 24, 16), visibleIf="$%s.has" % key),
        image("pix", "$%s.seed" % key, at=(x + 8, y, 8, 8), visibleIf="$%s.hasSeed" % key),
        image("pix", "$%s.t1" % key, at=(x + 8, y + 8, 8, 8), visibleIf="$%s.hasT1" % key),
        image("pix", "$%s.t2" % key, at=(x + 16, y + 8, 8, 8), visibleIf="$%s.hasT2" % key),
    ]


def status_bar(on_b, on_a):
    """The strip along the top: what B and A hold, rupees, hearts."""
    kids = []
    for key, x, action in (("hud.b", 6, on_b), ("hud.a", 46, on_a)):
        inside = pictures(key, 2, 0) + [box("outline", at=(0, 0, 34, 16), visibleIf="$%s.sel" % key)]
        kids.append(button("hit", inside, action, at=(x, 0, 34, 16)))
    for i in range(3):
        kids.append(image("pix", "$hud.d%d" % (i + 1), at=(80 + 8 * i, 8, 8, 8)))
    for i in range(14):
        kids.append(image("pix", "$hud.heart%d" % i, at=(104 + 8 * (i % 7), 8 * (i // 7), 8, 8),
                          visibleIf="$hud.hasHeart%d" % i))
    return kids


def message(key):
    """The game's text box: what is selected."""
    return box("msg", [text("msg-name", "{%s.name}" % key), text("msg-text", "{%s.text}" % key)], at=(8, 120, 144, 19))


def act(label, on_click, cls="", **kw):
    return button(("act " + cls).strip(), [text("act-t", label)], on_click, **kw)


# ---- MAP -------------------------------------------------------------------------------------------------------------

def page_map():
    screen = box("gb", [
        image("abs fill", "$map.bg"),
        {"type": "list", "class": "abs fill covers", "items": "$map.covers",
         "template": box("cvr", [image("full", "$cover")], bindStyle={"left": "{x}", "top": "{y}"})},
        box("here", [image("full", "$map.marker")], visibleIf="$map.hasHere",
            bindStyle={"left": "{map.hereLeft}", "top": "{map.hereTop}"}),
    ])
    worlds = box("actrow", [
        act("{map.w0}", {"call": "world", "args": [0]}, "grow", classIf={"on": "$map.on0"}),
        act("{map.w1}", {"call": "world", "args": [1]}, "grow",
            classIf={"on": "$map.on1", "dim": "$map.locked1"}),
    ])
    return [screen, worlds]


# ---- ITEMS -----------------------------------------------------------------------------------------------------------

def page_items():
    kids = [image("abs fill", "$items.frame")]
    kids += status_bar(setv(item="b", note=""), setv(item="a", note=""))
    for i in range(16):
        x, y = 24 + 32 * (i % 4), 24 + 24 * (i // 4)
        key = "items.s%d" % i
        inside = pictures(key, 6, 4) + cursor(6, 4, 24, "$%s.sel" % key)
        kids.append(button("hit", inside, setv(item=str(i), note=""), at=(x - 6, y - 4, 32, 24)))
    kids.append(message("items"))

    def put(which):
        return act("PUT ON " + which, {"call": "put", "args": [which, "{items.sel}"]}, "grow",
                   classIf={"dim": "$items.nothing"})

    return [box("gb", kids), box("actrow", [put("B"), put("A")])]


# ---- GEAR ------------------------------------------------------------------------------------------------------------

def quest_screen():
    kids = [image("abs fill", "$gear.quest.frame")]
    for spot in range(KEY_COLS * KEY_ROWS):
        x, y = 24 + 24 * (spot % KEY_COLS), 24 + 24 * (spot // KEY_COLS)
        key = "gear.quest.k%d" % spot
        inside = [image("pix", "$%s.l%d" % (key, n), at=(4, 4, 16, 16), visibleIf="$%s.has%d" % (key, n))
                  for n in range(1, 5)]
        inside += [image("pix", "$%s.t1" % key, at=(12, 12, 8, 8), visibleIf="$%s.hasCount" % key),
                   image("pix", "$%s.t2" % key, at=(20, 12, 8, 8), visibleIf="$%s.hasCount" % key)]
        inside += cursor(4, 4, 16, "$%s.sel" % key)
        kids.append(button("hit", inside, setv(key="k%d" % spot, note=""), at=(x - 4, y - 4, 24, 24)))
    for i in range(5):
        key = "gear.quest.r%d" % i
        inside = [image("pix", "$%s.icon" % key, at=(4, 4, 16, 16), visibleIf="$%s.has" % key),
                  image("pix", "asset:ui/ring-worn.png", at=(4, 4, 16, 16), visibleIf="$%s.worn" % key)]
        inside += cursor(4, 4, 16, "$%s.sel" % key)
        kids.append(button("hit", inside, {"call": "ring", "args": [i, "{gear.quest.sel}"]},
                           at=(28 + 24 * i, 92, 24, 24), visibleIf="$%s.there" % key))
    kids.append(message("gear.quest"))
    return kids


def essence_screen():
    kids = [image("abs fill", "$gear.ess.frame")]
    for i, (x, y) in enumerate(ESSENCE_AT):
        key = "gear.ess.e%d" % i
        inside = [image("pix", "$%s.icon" % key, at=(4, 4, 16, 16), visibleIf="$%s.has" % key)]
        inside += cursor(4, 4, 16, "$%s.sel" % key)
        kids.append(button("hit", inside, setv(essence="e%d" % i, note=""), at=(x - 4, y - 4, 24, 24)))

    def side(name, area, children, flag, **kw):
        w, h = area[2], area[3]
        return button("hit", children + [box("outline", at=(0, 0, w, h), visibleIf="$gear.ess.%s" % flag)],
                      setv(essence=name, note=""), at=area, **kw)

    kids += [
        side("season", (104, 21, 48, 19), [image("pix", "$gear.ess.season", at=(0, 0, 48, 19))], "seasonSel",
             visibleIf="$gear.ess.hasSeason"),
        side("heart", (104, 44, 48, 47), [image("pix", "$gear.ess.heart", at=(0, 0, 48, 47))], "heartSel"),
        side("save", (104, 95, 48, 20), [], "saveSel"),
        message("gear.ess"),
    ]
    return kids


def page_gear():
    bar = status_bar([setv(item="b", note=""), go("items")], [setv(item="a", note=""), go("items")])
    screen = box("gb", [
        box("abs fill", quest_screen(), visibleIf="$gear.isQuest"),
        box("abs fill", essence_screen(), visibleIf="$gear.isEssence"),
    ] + bar)
    views = box("actrow", [
        act("KEY ITEMS", setv(gearView="quest", note=""), "grow", classIf={"on": "$gear.isQuest"}),
        act("ESSENCES", setv(gearView="essence", note=""), "grow", classIf={"on": "$gear.isEssence"}),
    ])
    return [screen, views]


# ---- Settings, nav, waiting ------------------------------------------------------------------------------------------

def page_settings():
    option = button("opt", [
        box("opt-text", [text("opt-title", "GAME CHANGES"), text("opt-desc", "Needed to equip items and rings")]),
        box("pill", [text("pill-t", "{_writePermLabel}")], classIf={"on": "$_writePerm"}),
    ], {"call": "writePermission"})
    return [box("settings", [
        box("set-head", [text("set-head-t", "SETTINGS")]),
        option,
        box("help", [
            text("help-t", "ITEMS: tap one, then PUT ON B or A."),
            text("help-t", "RINGS: tap a ring twice to wear it."),
            text("help-t", "Close the game's own menu first."),
        ]),
        act("BACK", "back", "back"),
    ])]


def nav():
    def tab(page, picture):
        return button("tab", [picture], [setv(note=""), go(page)], classIf={"on": "$tab." + page})

    return box("nav", [
        tab("map", image("tabmap", "$icon.map")),
        tab("items", image("tabsword", "$icon.items")),
        tab("gear", image("tabheart", "asset:ui/heart-q4.png")),
        button("tab cog", [image("cog-i", "asset:ui/cog.png")], [setv(note=""), go("settings")],
               classIf={"on": "$tab.settings"}),
    ])


def waiting():
    return box("waiting", [
        text("boot-title", "{title}"),
        text("boot-sub", "Start or load a game"),
        button("act boot-open", [text("act-t", "OPEN")], [setv(openEarly="1")]),
    ], visibleIf="$waiting")


pages = [("map", page_map()), ("items", page_items()), ("gear", page_gear()), ("settings", page_settings())]
layout = box("", [
    waiting(),
    box("ready", [
        {"type": "pages", "class": "stage", "state": "page", "initial": "map",
         "pages": [{"name": n, "child": box("page", kids)} for n, kids in pages]},
        nav(),
    ], visibleIf="$ready"),
], classIf={"ages": "$isAges"})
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
