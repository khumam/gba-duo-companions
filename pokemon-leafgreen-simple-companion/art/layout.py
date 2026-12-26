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
    kids = layers("party")
    # SUMMARY / SWITCH / CANCEL: a window of its own, over the slots and the message
    kids.append(image("abs full", "$party.list", visibleIf="$party.menu"))
    kids.append(hit((8, 24, 80, 56), call("slot", 0, "{ui.swap}"), visibleIf="$party.s0"))
    for i in range(1, 6):
        kids.append(hit((96, 8 + (i - 1) * 24, 144, 24), call("slot", i, "{ui.swap}"), visibleIf="$party.s%d" % i))
    kids.append(hit((184, 132, 56, 24), CLEAR, visibleIf="$party.cancel"))
    # the action menu: SUMMARY, SWITCH, CANCEL, in a window whose first line is at y 106
    kids.append(box("abs fill", [
        hit((144, 104, 96, 16), [setv(**{"menu": "", "note": "", "tab": "0", "move": "", "from": "", "foe": ""}),
                                 go("summary")]),
        hit((144, 120, 96, 16), call("switch", "{ui.sel}")),
        hit((144, 136, 96, 16), CLEAR),
    ], visibleIf="$party.menu"))
    return kids


def page_bag():
    kids = layers("bag", ("bg", "txt", "obj"))
    args = ("{bag.pocket}", "{bag.row}", "{bag.top}")
    # the pocket's name (left half, right half), its two arrows, and the bag itself (round all three pockets)
    kids.append(hit((0, 0, 44, 32), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((44, 0, 44, 32), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((0, 56, 20, 32), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((64, 56, 24, 32), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((20, 36, 44, 64), call("pocket", 0, "{bag.pocket}")))
    for i in range(6):
        kids.append(hit((88, 9 + i * 16, 150, 16), call("bagRow", i, *args)))
    # the list arrows (nothing happens at an end of the list)
    kids.append(hit((96, 0, 144, 9), call("bagScroll", -1, *args)))
    kids.append(hit((96, 105, 144, 16), call("bagScroll", 1, *args)))
    return kids


def page_case():
    kids = layers("case", ("bg", "disc", "front", "txt", "obj"))
    args = ("{case.kind}", "{case.row}", "{case.top}")
    # the case's name: back to the key items
    kids.append(hit((0, 0, 80, 32), [setv(pocket="1", row="0", top="0"), go("bag")]))
    for i in range(7):  # the TM CASE shows five rows, the BERRY POUCH seven
        only = {"visibleIf": "$case.berry"} if i >= 5 else {}
        kids.append(hit((88, 9 + i * 16, 150, 16), call("caseRow", i, "{case.kind}", "{case.top}"), **only))
    kids.append(hit((96, 0, 144, 9), call("caseScroll", -1, *args)))
    kids.append(hit((96, 89, 144, 12), call("caseScroll", 1, *args), visibleIf="$case.tm"))
    kids.append(hit((96, 121, 144, 10), call("caseScroll", 1, *args), visibleIf="$case.berry"))
    return kids


def page_dex():
    kids = layers("dex", ("bg", "txt", "obj"))
    for i in range(9):  # a tap moves the cursor to the row; on the cursor's row it opens the entry
        kids.append(hit((16, 18 + i * 14, 160, 14), call("dexRow", i, "{dex.sel}", "{dex.top}")))
    # the arrows: a screenful at a time
    kids.append(hit((176, 0, 64, 32), call("dexJump", -1, "{dex.sel}", "{dex.top}")))
    kids.append(hit((176, 128, 64, 32), call("dexJump", 1, "{dex.sel}", "{dex.top}")))
    return kids


def page_entry():
    kids = layers("entry", ("bg", "obj", "txt"))
    kids.append(hit((152, 24, 64, 64), call("dexNext", "{entry.sel}")))
    kids.append(hit((136, 142, 56, 18), call("dexNext", "{entry.sel}")))  # NEXT DATA
    kids.append(hit((192, 142, 48, 18), go("dex")))  # CANCEL
    return kids


def page_card():
    kids = layers("card", ("bg", "box", "txt", "obj"))
    kids.append(hit((8, 8, 224, 144), call("flip", "{ui.flip}")))
    return kids


def page_map():
    kids = layers("map", ("bg", "box", "obj", "txt"))
    # the margins bring the cursor back to the player
    kids.append(hit((0, 0, 240, 30), setv(spot="")))
    kids.append(hit((0, 32, 30, 128), setv(spot="")))
    kids.append(hit((210, 32, 30, 128), setv(spot="")))
    # the map in blocks of 2 x 2 cells: a fingertip each
    for j in range(8):
        for i in range(11):
            kids.append(hit((32 + 16 * i, 32 + 16 * j, 16, 16), call("spot", str(2 * i), str(2 * j))))
    return kids


def page_option():
    kids = layers("option", ("back", "bg", "title", "txt"))
    kids += [image("abs full gc-on", "$option.changesOn", classIf={"granted": "$_writePerm"}),
             image("abs full gc-off", "$option.changesOff", classIf={"granted": "$_writePerm"})]
    row = lambda k: 57 + 13 * k
    for k in range(6):  # the name moves the cursor; the value also steps the setting
        kids.append(hit((16, row(k), 120, 13), call("option", str(k), "0")))
        kids.append(hit((136, row(k), 88, 13), call("option", str(k), "1")))
    kids.append(hit((16, row(6), 208, 13), [call("writePermission"), setv(opt="6")]))
    # WIDE VIEW is the app's own action: a tap steps OFF, ON, XL. Its value is a strip of three, slid by the app's
    # state (0 off, 1 wide, 2 extra wide)
    strip = box("strip", [image("abs full", "$option.wide")], (0, 0, 48, 48),
                bindStyle={"top": "calc({_wideMode} * -%s)" % px(16)})
    kids.append(box("clip", [strip], (146, 58 + 13 * 7, 48, 15)))
    kids.append(hit((16, row(7), 208, 16), [call("wideView", "toggle"), setv(opt="7")]))
    return kids


def page_battle():
    # 240 x 176: the windows, the cards (top 104), the commands (under it)
    kids = [image("abs full", "$battle.frame")]
    kids += [image("abs", "$battle.%s" % n, (0, 0, 240, 104)) for n in ("cards", "bits", "mons")]
    kids += [image("abs", "$battle.%s" % n, (0, 104, 240, 72)) for n in ("cmd", "icons")]
    # a card opens that Pokemon's summary
    kids.append(hit((0, 0, 120, 104), call("peek", "foe")))
    kids.append(hit((120, 0, 120, 104), call("peek", "own")))
    # FIGHT, POKe BALL / BAG, POKeMON, RUN
    kids.append(hit((0, 104, 176, 40), call("setAction", "0"), visibleIf="$battle.action"))
    kids.append(hit((176, 104, 64, 40), call("ball"), visibleIf="$battle.canBall"))
    for i in range(1, 4):
        kids.append(hit((80 * (i - 1), 144, 80, 32), call("setAction", str(i)), visibleIf="$battle.action"))
    # the four moves and BACK
    for i in range(4):
        kids.append(hit((4 + 100 * (i % 2), 106 + 34 * (i // 2), 100, 34), call("setMove", str(i)),
                        visibleIf="$battle.moves"))
    kids.append(hit((208, 104, 32, 72), call("back"), visibleIf="$battle.moves"))
    return kids


def page_summary():
    kids = layers("summary", ("bg", "txt", "win", "obj"))
    # the three page dots of the header
    for i, (x, w) in enumerate(((96, 20), (116, 18), (134, 20))):
        kids.append(hit((x, 0, w, 18), setv(tab=str(i), move=""), visibleIf="$summary.tabs"))
    # the button hints at the top right: CANCEL / DETAIL, as the screen says
    top = (164, 0, 76, 18)
    kids.append(hit(top, [CLEAR, go("party")], visibleIf="$summary.back"))
    kids.append(hit(top, [CLEAR, setv(**{"from": "", "foe": ""}), go("battle")], visibleIf="$summary.fight"))
    kids.append(hit(top, setv(move="1"), visibleIf="$summary.pick"))
    kids.append(hit(top, setv(move=""), visibleIf="$summary.drop"))
    # the portrait: next Pokemon
    kids.append(hit((8, 30, 104, 66), call("next", "{ui.sel}"), visibleIf="$summary.picture"))
    for i in range(4):
        kids.append(hit((120, 16 + i * 28, 120, 28), setv(move=str(i + 1)), visibleIf="$summary.m%d" % i))
    kids.append(hit((120, 128, 120, 28), setv(move=""), visibleIf="$summary.drop"))
    return kids


TALL = ("battle", "option")  # these pages are 176 high instead of 160 (style.src.css)

PAGES = [("party", page_party()), ("battle", page_battle()), ("summary", page_summary()), ("bag", page_bag()),
         ("case", page_case()), ("dex", page_dex()), ("entry", page_entry()), ("card", page_card()),
         ("map", page_map()), ("option", page_option())]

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
    "classIf": {"page-party": "$onParty", "page-summary": "$onSummary", "page-bag": "$onBag", "page-case": "$onCase",
                "page-dex": "$onDex", "page-entry": "$onEntry", "page-card": "$onCard", "page-map": "$onMap",
                "page-option": "$onOption", "page-battle": "$onBattle"},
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
