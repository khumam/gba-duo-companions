"""Writes layout.json: Pokemon Unbound's own menus on the second screen, 1 GBA pixel = 1 ap.

    python3 art/layout.py        (from the pack folder)

The screen is 248 x 216 ap. Each page is a 240 x 160 game screen (at 4, 8) built from the player's ROM by the Lua,
as up to four stacked pictures, with tap areas over the game's own spots. Under it, the tab row: the game's start menu bar (240 x 48 at 4, 168).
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
    kids = layers("party", ("bg", "box", "txt"))
    kids.append(image("abs full grid", "$party.grid"))
    kids += layers("party", ("obj", "win"))
    # SUMMARY / SWITCH / CANCEL: a window of its own, over the slots and the message
    kids.append(image("abs full", "$party.list", visibleIf="$party.menu"))
    # the six boxes: two columns, the left one a row ahead (112 x 40 each)
    for i, (x, y) in enumerate(((8, 0), (120, 8), (8, 40), (120, 48), (8, 80), (120, 88))):
        kids.append(hit((x, y, 112, 40), call("slot", i, "{ui.swap}"), visibleIf="$party.s%d" % i))
    kids.append(hit((184, 132, 56, 24), CLEAR, visibleIf="$party.cancel"))
    # the action menu: SUMMARY, SWITCH, CANCEL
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
    # the pocket's name (left half, right half), its two arrows, and the cube (round all three pockets)
    kids.append(hit((0, 0, 44, 32), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((44, 0, 44, 32), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((0, 56, 14, 32), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((64, 56, 24, 32), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((14, 36, 50, 64), call("pocket", 0, "{bag.pocket}")))
    for i in range(6):
        kids.append(hit((88, 10 + i * 16, 150, 16), call("bagRow", i, *args)))
    # the list arrows (nothing happens at an end of the list)
    kids.append(hit((96, 0, 144, 9), call("bagScroll", -1, *args)))
    kids.append(hit((96, 105, 144, 16), call("bagScroll", 1, *args)))
    return kids


def page_case():
    kids = layers("case", ("bg", "txt", "obj"))
    args = ("{case.kind}", "{case.row}", "{case.top}")
    # the case's name: back to the key items
    kids.append(hit((0, 0, 88, 24), [setv(pocket="1", row="0", top="0"), go("bag")]))
    for i in range(7):  # the TM CASE shows five rows, the BERRY POUCH seven
        only = {"visibleIf": "$case.berry"} if i >= 5 else {}
        kids.append(hit((88, 10 + i * 16, 150, 16), call("caseRow", i, "{case.kind}", "{case.top}"), **only))
    kids.append(hit((96, 0, 144, 9), call("caseScroll", -1, *args)))
    kids.append(hit((96, 89, 144, 12), call("caseScroll", 1, *args), visibleIf="$case.tm"))
    kids.append(hit((96, 121, 144, 10), call("caseScroll", 1, *args), visibleIf="$case.berry"))
    return kids


def page_dex():
    kids = layers("dex", ("bg", "txt", "obj"))
    args = ("{dex.sel}", "{dex.top}", "{dex.mode}")
    for i in range(9):  # a tap moves the cursor to the row; on the cursor's row it opens the entry
        kids.append(hit((16, 18 + i * 14, 160, 14), call("dexRow", i, *args)))
    # the arrows: a screenful at a time
    kids.append(hit((176, 0, 64, 32), call("dexJump", -1, *args)))
    kids.append(hit((176, 128, 64, 32), call("dexJump", 1, *args)))
    # the footer's left hint switches the numbering (Borrius / National)
    kids.append(hit((0, 142, 96, 18), call("dexMode", "{dex.mode}")))
    return kids


def page_entry():
    kids = layers("entry", ("bg", "obj", "txt"))
    kids.append(hit((152, 24, 64, 64), call("dexNext", "{entry.sel}", "{entry.mode}")))
    kids.append(hit((136, 142, 56, 18), call("dexNext", "{entry.sel}", "{entry.mode}")))  # NEXT DATA
    kids.append(hit((192, 142, 48, 18), go("dex")))  # CANCEL
    return kids


def page_card():
    kids = layers("card", ("bg", "txt", "obj"))
    kids.append(hit((8, 8, 224, 144), call("flip", "{ui.flip}")))
    return kids


def page_map():
    kids = layers("map", ("bg", "box", "dots", "dotsDim", "obj", "objDim", "txt"))
    # the margins bring the cursor back to the player
    kids.append(hit((0, 0, 240, 30), setv(spot="")))
    kids.append(hit((0, 32, 30, 128), setv(spot="")))
    kids.append(hit((210, 32, 30, 128), setv(spot="")))
    # the map in blocks of 2 x 2 cells: a fingertip each
    for j in range(8):
        for i in range(11):
            kids.append(hit((32 + 16 * i, 32 + 16 * j, 16, 16), call("spot", str(2 * i), str(2 * j))))
    return kids


def page_summary():
    kids = layers("summary", ("bg", "obj", "txt", "win"))
    # the three page dots of the header
    for i, x in enumerate((100, 116, 132)):
        kids.append(hit((x, 0, 16, 18), setv(tab=str(i), move=""), visibleIf="$summary.tabs"))
    # the button hints at the top right: CANCEL / DETAIL, as the screen says
    top = (164, 0, 76, 18)
    kids.append(hit(top, [CLEAR, go("party")], visibleIf="$summary.back"))
    kids.append(hit(top, [CLEAR, setv(**{"from": "", "foe": ""}), go("battle")], visibleIf="$summary.fight"))
    kids.append(hit(top, setv(move="1"), visibleIf="$summary.pick"))
    kids.append(hit(top, setv(move=""), visibleIf="$summary.drop"))
    # the portrait: next Pokemon
    kids.append(hit((172, 44, 64, 64), call("next", "{ui.sel}"), visibleIf="$summary.picture"))
    for i in range(4):
        kids.append(hit((0, 17 + i * 28, 120, 28), setv(move=str(i + 1)), visibleIf="$summary.m%d" % i))
    kids.append(hit((0, 132, 120, 28), setv(move=""), visibleIf="$summary.drop"))
    return kids


def page_battle():
    # 240 x 176: the windows, the cards (top 104), the commands (under it)
    kids = [image("abs full", "$battle.frame")]
    kids += [image("abs", "$battle.%s" % n, (0, 0, 240, 104)) for n in ("cards", "bits", "mons")]
    kids += [image("abs", "$battle.%s" % n, (0, 104, 240, 72)) for n in ("cmd", "icons")]
    # a card opens that Pokemon's summary
    kids.append(hit((0, 0, 120, 104), call("peek", "foe")))
    kids.append(hit((120, 0, 120, 104), call("peek", "own")))
    # FIGHT, POKe BALL / CUBE, POKeMON, RUN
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


def page_option():
    kids = layers("option", ("bg", "win", "txt"))
    # GAME CHANGES and WIDE VIEW are the app's: their words are pictures laid in the row of the Companion page
    kids += [image("abs full gc-on", "$option.changesOn", classIf={"granted": "$_writePerm"}),
             image("abs full gc-off", "$option.changesOff", classIf={"granted": "$_writePerm"})]
    strip = box("strip", [image("abs full", "$option.wide")], (0, 0, 112, 48),
                bindStyle={"top": "calc({_wideMode} * -%s)" % px(16)})
    kids.append(box("clip", [strip], (128, 56, 112, 14), visibleIf="$option.onCompanion"))
    top = lambda i: 42 + 14 * i
    # the game's rows: the name moves the cursor, the value also moves the setting on
    for i in range(6):
        kids.append(hit((0, top(i), 118, 14), call("option", str(i), "0"), visibleIf="$option.onGame"))
        kids.append(hit((118, top(i), 122, 14), call("option", str(i), "1"), visibleIf="$option.onGame"))
    # the pack's own two rows
    kids.append(hit((0, top(0), 240, 14), [call("writePermission"), setv(opt="0", optPage="3")],
                    visibleIf="$option.onCompanion"))
    kids.append(hit((0, top(1), 240, 14), [call("wideView", "toggle"), setv(opt="1", optPage="3")],
                    visibleIf="$option.onCompanion"))
    # the game's L and R page the screens; the strip above the list moves the cursor up, the description down
    kids.append(hit((60, 6, 44, 26), call("optionPage", "-1")))
    kids.append(hit((136, 6, 44, 26), call("optionPage", "1")))
    kids.append(hit((0, 30, 240, 10), call("optionRow", "-1")))
    kids.append(hit((0, 128, 240, 32), call("optionRow", "1")))
    return kids


TALL = ("battle",)  # pages that are taller than the game's 160 rows (style.src.css)

PAGES = [("party", page_party()), ("summary", page_summary()), ("bag", page_bag()), ("case", page_case()),
         ("dex", page_dex()), ("entry", page_entry()), ("card", page_card()), ("map", page_map()), ("option", page_option()),
         ("battle", page_battle())]

# the tab row's cells, the same numbers as TABS in tabs.lua; BATTLE shows only during a fight
NAV = [("party", 8), ("bag", 40), ("card", 72), ("map", 104), ("option", 136), ("dex", 168)]


def nav():
    kids = [image("abs", "$nav.bar", (0, 0, 240, 48)), image("abs", "$nav.obj", (0, 0, 240, 48))]
    for page, x in NAV:
        kids.append(hit((x, 4, 32, 44), [CLEAR, go(page)]))
    kids.append(hit((200, 4, 32, 44), [CLEAR, go("battle")], visibleIf="$inBattle"))
    return box("nav", kids)


layout = {
    "type": "box", "id": "screen",
    "classIf": {"page-party": "$onParty", "page-summary": "$onSummary", "page-bag": "$onBag", "page-case": "$onCase",
                "page-dex": "$onDex", "page-entry": "$onEntry", "page-card": "$onCard", "page-map": "$onMap",
                "page-option": "$onOption", "page-battle": "$onBattle"},
    "children": [
        box("waiting", [
            image("abs gba-pic", "$wait"),
            hit((4 + 88, 8 + 104, 64, 24), setv(openEarly="1")),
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
