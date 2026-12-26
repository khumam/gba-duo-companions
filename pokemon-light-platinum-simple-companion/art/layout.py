"""Writes layout.json: the game's own menus on the second screen, 1 GBA pixel = 1 ap.

    python3 art/layout.py        (from the pack folder)

The screen is 248 x 216 ap. Each page is a 240 x 160 game screen (at 4, 10) built from the player's ROM by the Lua,
as up to four stacked pictures, with tap areas over the game's own spots. Under it, the tab row (240 x 24 at 4, 182).
Coordinates below are GBA pixels inside the game screen (see NOTES.md).
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
AP = 2.168


def px(v):
    return "%.3fpx" % (v * AP)


def rect(x, y, w, h):
    return {"left": px(x), "top": px(y), "width": px(w), "height": px(h)}


def box(cls, children=(), at=None, **kw):
    n = {"type": "box", "class": cls, "children": list(children), **kw}
    if at:
        n["style"] = rect(*at)
    return n


def image(cls, src, at=None, **kw):
    n = {"type": "image", "class": cls, "src": src, **kw}
    if at:
        n["style"] = rect(*at)
    return n


def hit(at, on_click, **kw):
    return {"type": "button", "class": "hit", "style": rect(*at), "children": [], "onClick": on_click, **kw}


def go(page):
    return {"navigate": page}


def setv(**kw):
    return {"set": kw}


def call(name, *args):
    return {"call": name, "args": list(args)}


def layers(prefix, names=("bg", "box", "txt", "obj", "win")):
    return [image("abs full", "$%s.%s" % (prefix, n)) for n in names]


CLEAR = setv(menu="", swap=-1, note="", move="")


def page_party():
    # the slot boxes sit a pixel lower than everything else, as the game scrolls that layer
    kids = [image("abs full", "$party.bg"), image("abs", "$party.box", (0, 1, 240, 160))]
    kids += layers("party", ("bars", "txt", "obj", "win"))
    kids.append(hit((0, 24, 88, 56), call("slot", 0, "{ui.swap}"), visibleIf="$party.s0"))
    for i in range(1, 6):
        kids.append(hit((88, 8 + (i - 1) * 24, 152, 24), call("slot", i, "{ui.swap}"), visibleIf="$party.s%d" % i))
    kids.append(hit((184, 132, 56, 24), CLEAR, visibleIf="$party.cancel"))
    # the action menu: SUMMARY, SWITCH, CANCEL, in a window whose first line is at y 104
    kids.append(box("abs fill", [
        hit((152, 104, 88, 16), [setv(**{"menu": "", "note": "", "tab": "0", "move": "", "from": "", "foe": ""}),
                                 go("summary")]),
        hit((152, 120, 88, 16), call("switch", "{ui.sel}")),
        hit((152, 136, 88, 16), CLEAR),
    ], visibleIf="$party.menu"))
    return kids


def page_bag():
    kids = layers("bag")
    # the pocket arrows beside the pocket's name, and the bag itself
    kids.append(hit((0, 74, 60, 28), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((60, 74, 52, 28), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((26, 8, 64, 64), call("pocket", 1, "{bag.pocket}")))
    for i in range(8):
        kids.append(hit((112, 16 + i * 16, 128, 16), call("bagRow", i, "{bag.pocket}", "{bag.top}")))
    # the list arrows (nothing happens at an end of the list)
    kids.append(hit((148, 0, 48, 16), call("bagScroll", -1, "{bag.pocket}", "{bag.row}", "{bag.top}")))
    kids.append(hit((148, 144, 48, 16), call("bagScroll", 1, "{bag.pocket}", "{bag.row}", "{bag.top}")))
    return kids


def page_dex():
    kids = layers("dex")
    # the rows of the list, four above the cursor and four below
    for k in range(-4, 5):
        kids.append(hit((136, 72 + k * 16, 96, 16), call("dexRow", k, "{dex.sel}")))
    # the pictures: the one above, the cursor's own, the one below
    kids.append(hit((64, 0, 64, 46), call("dexRow", -1, "{dex.sel}")))
    kids.append(hit((64, 48, 64, 64), call("dexRow", 0, "{dex.sel}")))
    kids.append(hit((64, 114, 64, 46), call("dexRow", 1, "{dex.sel}")))
    # the arrows: seven entries at a time
    kids.append(hit((160, 0, 48, 12), call("dexJump", -7, "{dex.sel}")))
    kids.append(hit((160, 148, 48, 12), call("dexJump", 7, "{dex.sel}")))
    return kids


def page_entry():
    kids = layers("entry", ("bg", "box", "txt")) + [image("abs", "$entry.obj", (0, 0, 240, 24))]
    kids.append(hit((176, 0, 64, 18), go("dex")))
    kids.append(hit((16, 24, 64, 64), call("dexNext", "{entry.sel}")))
    kids.append(hit((8, 0, 40, 18), call("dexPage", "{entry.desc}")))
    return kids


def page_card():
    # as the game scrolls its card: the card and its pictures 4 pixels lower than the striped backdrop, the words 3
    kids = [image("abs full", "$card.bg")]
    kids += [image("abs full", "$card.%s" % n, (0, dy, 240, 160)) for n, dy in (("box", 4), ("txt", 3), ("obj", 4))]
    kids.append(hit((8, 8, 224, 144), call("flip", "{ui.flip}")))
    return kids


# The region map's sections: (id, x, y, w, h) in the game's 28 x 15 cells (read from Light Platinum's own grid); big first, small on top.
SPOTS = [(26, 10, 2, 4, 2), (70, 14, 0, 2, 3), (1, 3, 10, 2, 2), (11, 11, 6, 2, 2), (34, 14, 3, 1, 4), (43, 26, 6, 2, 2), (47, 22, 13, 4, 1), (50, 26, 12, 2, 2), (58, 12, 13, 2, 2), (5, 18, 10, 3, 1), (2, 3, 3, 2, 1), (3, 7, 4, 1, 2), (4, 19, 7, 1, 2), (7, 10, 10, 2, 1), (8, 6, 1, 2, 1), (9, 24, 10, 2, 1), (10, 1, 6, 1, 2), (12, 21, 2, 2, 1), (13, 9, 3, 1, 2), (14, 14, 7, 2, 1), (15, 16, 0, 2, 1), (18, 5, 10, 2, 1), (19, 24, 4, 2, 1), (27, 22, 7, 2, 1), (28, 7, 6, 1, 2), (36, 9, 7, 2, 1), (51, 24, 6, 1, 2), (57, 3, 9, 2, 1), (59, 1, 8, 1, 2), (60, 7, 8, 1, 2), (61, 21, 4, 1, 2), (62, 22, 4, 2, 1), (0, 3, 13, 1, 1), (6, 22, 10, 1, 1), (16, 3, 12, 1, 1), (17, 2, 10, 1, 1), (20, 9, 10, 1, 1), (21, 1, 5, 1, 1), (22, 1, 4, 1, 1), (23, 1, 3, 1, 1), (24, 2, 3, 1, 1), (25, 4, 1, 1, 1), (29, 7, 10, 1, 1), (30, 7, 2, 1, 1), (31, 4, 2, 1, 1), (32, 13, 7, 1, 1), (33, 1, 10, 1, 1), (35, 11, 8, 1, 1), (38, 5, 1, 1, 1), (39, 7, 0, 1, 1), (40, 9, 5, 1, 1), (41, 22, 11, 1, 1), (42, 21, 6, 1, 1), (44, 21, 10, 1, 1), (45, 24, 5, 1, 1), (46, 24, 8, 1, 1), (48, 25, 7, 1, 1), (49, 7, 3, 1, 1), (52, 21, 7, 1, 1), (53, 20, 7, 1, 1), (54, 23, 10, 1, 1), (55, 10, 9, 1, 1), (56, 25, 9, 1, 1), (63, 11, 9, 1, 1), (64, 18, 4, 1, 1), (66, 21, 3, 1, 1), (67, 24, 12, 1, 1), (68, 8, 0, 1, 1), (69, 8, 10, 1, 1), (71, 17, 12, 1, 1), (72, 16, 7, 1, 1), (73, 22, 12, 1, 1), (74, 9, 6, 1, 1), (75, 10, 6, 1, 1), (77, 16, 12, 1, 1), (78, 24, 1, 1, 1), (79, 24, 9, 1, 1), (80, 19, 9, 1, 1), (82, 13, 1, 1, 1)]


def page_map():
    kids = layers("map", ("bg", "box", "txt", "obj", "win"))
    for sec, x, y, w, h in SPOTS:
        grow = 3 if w * h <= 2 else 0  # a town is one cell: a little more for a fingertip
        kids.append(hit((8 * x + 8 - grow, 8 * y + 16 - grow, 8 * w + 2 * grow, 8 * h + 2 * grow),
                        call("spot", str(sec))))
    kids.append(hit((104, 120, 136, 24), call("spot", "")))
    return kids


def page_option():
    kids = layers("option", ("bg", "head", "txt"))
    kids += [image("abs gc-on", "$option.changesOn", (120, 136, 88, 16), classIf={"granted": "$_writePerm"}),
             image("abs gc-off", "$option.changesOff", (120, 136, 88, 16), classIf={"granted": "$_writePerm"})]
    values = {0: ("speed", [(120, 30), (155, 26), (184, 30)]), 1: ("scene", [(120, 24), (190, 28)]),
              2: ("style", [(120, 44), (190, 28)]), 4: ("button", [(120, 44), (166, 20), (188, 28)])}
    for row in range(6):
        y = 40 + 16 * row
        kids.append(hit((16, y, 208, 16), call("option", str(row))))
        if row in values:
            field, at = values[row]
            for value, (x, w) in enumerate(at):
                kids.append(hit((x, y, w, 16), call("option", str(row), field, str(value))))
    kids.append(hit((112, 120, 104, 16), call("option", "5", "frame")))
    kids.append(hit((16, 136, 208, 16), call("writePermission")))
    # WIDE VIEW, the last row: the app's own action. Its value is a strip of three, slid by the app's state
    # (0 off, 1 wide, 2 XL)
    strip = box("strip", [image("abs full", "$option.wide")], (0, 0, 88, 48),
                bindStyle={"top": "calc({_wideMode} * -%s)" % px(16)})
    kids.append(box("clip", [strip], (120, 152, 88, 16)))
    pick = setv(opt="7")  # the cursor goes to the row too
    kids.append(hit((16, 152, 100, 16), [call("wideView", "toggle"), pick]))
    for mode, x, w in (("off", 118, 30), ("on", 153, 24), ("extra", 192, 22)):
        kids.append(hit((x, 152, w, 16), [call("wideView", mode), pick]))
    return kids


def page_battle():
    # 240 x 176: the windows, the cards (top 104), the commands (under it)
    kids = [image("abs full", "$battle.frame"), image("abs full", "$battle.windows")]
    kids += [image("abs", "$battle.%s" % n, (0, 0, 240, 104)) for n in ("cards", "bits", "mons")]
    kids += [image("abs", "$battle.%s" % n, (0, 104, 240, 72)) for n in ("cmd", "icons")]
    # a card opens that Pokemon's summary
    kids.append(hit((0, 0, 120, 104), call("peek", "foe")))
    kids.append(hit((120, 0, 120, 104), call("peek", "own")))
    # FIGHT, POKe BALL / BAG, POKeMON, RUN
    kids.append(hit((0, 104, 176, 32), call("setAction", "0"), visibleIf="$battle.action"))
    kids.append(hit((176, 104, 64, 32), call("ball"), visibleIf="$battle.canBall"))
    for i in range(1, 4):
        kids.append(hit((80 * (i - 1), 136, 80, 40), call("setAction", str(i)), visibleIf="$battle.action"))
    # the four moves and BACK
    for i in range(4):
        kids.append(hit((8 + 92 * (i % 2), 108 + 30 * (i // 2), 92, 30), call("setMove", str(i)), visibleIf="$battle.moves"))
    kids.append(hit((200, 104, 40, 72), call("back"), visibleIf="$battle.moves"))
    return kids


def page_summary():
    kids = layers("summary")
    # the page dots of the header
    for i in range(4):
        kids.append(hit((88 + i * 16, 0, 16, 18), setv(tab=str(i), move=""), visibleIf="$summary.tabs"))
    # the button at the top right: CANCEL / INFO, as the screen says
    top = (176, 0, 64, 18)
    kids.append(hit(top, [CLEAR, go("party")], visibleIf="$summary.back"))
    kids.append(hit(top, [CLEAR, setv(**{"from": "", "foe": ""}), go("battle")], visibleIf="$summary.fight"))
    kids.append(hit(top, setv(move="1"), visibleIf="$summary.pick"))
    kids.append(hit(top, setv(move=""), visibleIf="$summary.drop"))
    # the portrait: next Pokemon
    kids.append(hit((8, 32, 64, 64), call("next", "{ui.sel}"), visibleIf="$summary.own"))
    for i in range(4):
        kids.append(hit((80, 32 + i * 16, 160, 16), setv(move=str(i + 1)), visibleIf="$summary.m%d" % i))
    kids.append(hit((80, 96, 160, 16), setv(move=""), visibleIf="$summary.drop"))
    return kids


TALL = ("battle", "option")  # these pages are 176 high instead of 160 (style.src.css)

PAGES = [("party", page_party()), ("battle", page_battle()), ("summary", page_summary()), ("bag", page_bag()), ("dex", page_dex()),
         ("entry", page_entry()), ("card", page_card()), ("map", page_map()), ("option", page_option())]

# the tab row's cells, the same numbers as NAV in main.lua
NAV = [("party", 9, 43), ("bag", 57, 23), ("dex", 85, 43), ("card", 133, 28), ("map", 166, 23), ("option", 194, 37)]


def nav():
    kids = [image("abs full", "$nav")]
    for page, x, w in NAV:
        if page in ("card", "map"):  # during a battle BATTLE takes their cells (main.lua BATTLE_NAV)
            kids.append(hit((x, 0, w, 24), [CLEAR, go(page)], visibleIf="$noBattle"))
        else:
            kids.append(hit((x, 0, w, 24), [CLEAR, go(page)]))
    kids.append(hit((133, 0, 56, 24), [CLEAR, go("battle")], visibleIf="$inBattle"))
    return box("nav", kids)


layout = {
    "type": "box", "id": "screen",
    "classIf": {"page-party": "$onParty", "page-summary": "$onSummary", "page-bag": "$onBag", "girl": "$onBagGirl",
                "page-dex": "$onDex", "page-card": "$onCard", "page-map": "$onMap", "page-option": "$onOption", "page-entry": "$onEntry", "national": "$onNat",
                "page-battle": "$onBattle"},
    "children": [
        box("waiting", [
            image("abs gba-pic", "$wait"),
            hit((4 + 88, 10 + 104, 64, 24), setv(openEarly="1")),
        ], visibleIf="$waiting"),
        box("ready", [
            {"type": "pages", "class": "stage", "state": "page", "initial": "party",
             "pages": [{"name": n, "child": box("gba tall" if n in TALL else "gba", kids)} for n, kids in PAGES]},
            nav(),
        ], visibleIf="$ready"),
    ],
}

with open(os.path.join(HERE, "..", "layout.json"), "w") as f:
    json.dump(layout, f, separators=(",", ":"))
    f.write("\n")
print("ok layout.json")
