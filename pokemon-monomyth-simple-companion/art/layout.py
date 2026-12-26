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


CLEAR = setv(menu="", swap=-1, note="", mcur=0, **{"from": ""})


def page_party():
    kids = layers("party", ("bg", "box", "bars", "txt", "obj", "win", "msg"))
    # the boxes: slot 0 at the left, the others down the two columns (party.lua BOX)
    BOXES = [(8, 0), (120, 8), (8, 40), (120, 48), (8, 80), (120, 88)]
    for i, (x, y) in enumerate(BOXES):
        kids.append(hit((x, y, 112, 40), call("slot", i, "{ui.swap}"), visibleIf="$party.s%d" % i))
    kids.append(hit((184, 132, 56, 24), CLEAR, visibleIf="$party.cancel"))
    # the action menu: Summary, Switch, Item, Cancel, in a window whose first line is at y 88
    rows = [
        [setv(**{"menu": "", "note": "", "tab": "0", "from": ""}), go("summary")],
        call("switch", "{ui.sel}"),
        [CLEAR, go("bag")],
        CLEAR,
    ]
    kids.append(box("abs fill", [hit((144, 84 + 16 * k, 96, 16), on) for k, on in enumerate(rows)], visibleIf="$party.menu"))
    return kids


def page_summary():
    kids = layers("summary", ("bg", "box", "obj", "win", "txt"))
    kids.append(image("abs", "$summary.mon", (175, 42, 64, 64)))
    # the page dots of the header
    for i in range(5):
        kids.append(hit((155 + i * 16, 0, 16, 16), setv(tab=str(i)), visibleIf="$summary.tabs"))
    # the name bar goes back to the party
    kids.append(hit((0, 0, 148, 16), [CLEAR, go("party")], visibleIf="$summary.back"))
    kids.append(hit((0, 0, 148, 16), [CLEAR, go("battle")], visibleIf="$summary.fight"))
    # the portrait: next Pokemon
    kids.append(hit((170, 40, 70, 70), call("next", "{ui.sel}"), visibleIf="$summary.own"))
    return kids


def page_bag():
    kids = layers("bag", ("bg", "l0", "l1", "txt", "obj"))
    # the pocket arrows beside the pocket's name, and the bag itself
    kids.append(hit((0, 0, 56, 32), call("pocket", -1, "{bag.pocket}")))
    kids.append(hit((56, 0, 56, 32), call("pocket", 1, "{bag.pocket}")))
    kids.append(hit((36, 34, 64, 64), call("pocket", 1, "{bag.pocket}")))
    for i in range(8):
        kids.append(hit((112, 16 + i * 16, 128, 16), call("bagRow", i, "{bag.pocket}", "{bag.top}")))
    # the list arrows (nothing happens at an end of the list)
    kids.append(hit((148, 0, 48, 16), call("bagScroll", -1, "{bag.pocket}", "{bag.row}", "{bag.top}")))
    kids.append(hit((148, 144, 48, 16), call("bagScroll", 1, "{bag.pocket}", "{bag.row}", "{bag.top}")))
    return kids


def page_card():
    kids = layers("card", ("bg", "l0", "l3"))
    kids.append(image("abs", "$card.pic", (152, 40, 72, 72)))
    kids.append(image("abs full", "$card.txt"))
    # a tap turns the card over, as the game's A does
    kids.append(hit((8, 8, 224, 144), call("flip", "{ui.flip}")))
    return kids


def page_battle():
    # 240 x 176: the windows, the cards (top 104), the commands (under it)
    kids = [image("abs full", "$battle.frame")]
    kids += [image("abs", "$battle.%s" % n, (0, 0, 240, 104)) for n in ("cards", "bits", "mons")]
    kids += [image("abs", "$battle.%s" % n, (0, 104, 240, 72)) for n in ("cmd", "icons")]
    # the player's own card opens that Pokemon's summary
    kids.append(hit((120, 0, 120, 104), call("peek")))
    # FIGHT, POKe BALL / BAG, POKeMON, RUN
    kids.append(hit((0, 104, 176, 40), call("setAction", "0"), visibleIf="$battle.action"))
    kids.append(hit((176, 104, 64, 40), call("ball"), visibleIf="$battle.canBall"))
    for i in range(1, 4):
        kids.append(hit((80 * (i - 1), 144, 80, 32), call("setAction", str(i)), visibleIf="$battle.action"))
    # the four moves and BACK
    for i in range(4):
        kids.append(hit((8 + 98 * (i % 2), 106 + 34 * (i // 2), 98, 34), call("setMove", str(i)), visibleIf="$battle.moves"))
    kids.append(hit((208, 104, 32, 72), call("back"), visibleIf="$battle.moves"))
    return kids


def page_option():
    # the page is 176 high: the title bar, six rows, the description (option.lua)
    kids = layers("option", ("bg", "txt", "lit", "changesOn", "changesOff"))
    kids[3] = image("abs full gc-on", "$option.changesOn", classIf={"granted": "$_writePerm"})
    kids[4] = image("abs full gc-off", "$option.changesOff", classIf={"granted": "$_writePerm"})
    # WIDE VIEW's value is a strip of its three states, slid by the app's own mode (0 off, 1 wide, 2 XL)
    strip = box("strip", [image("abs full", "$option.wide")], (0, 0, 72, 48),
                bindStyle={"top": "calc({_wideMode} * -%s)" % px(16)})
    kids.append(box("clip", [strip], (120, 104, 72, 16), visibleIf="$option.low"))
    kids += layers("option", ("desc", "obj"))
    # the rows: a tap puts the cursor there; on a value it also sets it
    for slot in range(6):
        y = 24 + 16 * slot
        kids.append(hit((16, y, 208, 16), call("option", "{ui.top}", str(slot))))
        for zone, (x, w) in enumerate(((112, 44), (156, 36), (192, 32))):
            kids.append(hit((x, y, w, 16), call("option", "{ui.top}", str(slot), str(zone))))
    # GAME CHANGES and WIDE VIEW are the app's: they sit in the last two slots of the second screen
    pick = setv(opt="10", top="6")
    kids.append(hit((16, 88, 208, 16), [call("writePermission"), pick], visibleIf="$option.low"))
    pick = setv(opt="11", top="6")
    kids.append(hit((16, 104, 100, 16), [call("wideView", "toggle"), pick], visibleIf="$option.low"))
    for mode, x, w in (("off", 118, 28), ("on", 146, 24), ("extra", 170, 24)):
        kids.append(hit((x, 104, w, 16), [call("wideView", mode), pick], visibleIf="$option.low"))
    # the arrows flip between the two screens
    kids.append(hit((104, 4, 32, 22), call("optpage", "0", "{ui.opt}"), visibleIf="$option.low"))
    kids.append(hit((104, 114, 32, 14), call("optpage", "6", "{ui.opt}"), visibleIf="$option.high"))
    return kids


TALL = ("battle", "option")  # these pages are 176 high instead of 160 (style.src.css)

PAGES = [("party", page_party()), ("battle", page_battle()), ("summary", page_summary()), ("bag", page_bag()), ("card", page_card()),
         ("option", page_option())]

# the tab row's cells, the same numbers as NAV in main.lua
NAV = [("party", 9, 43), ("bag", 57, 23), ("card", 85, 28), ("option", 118, 37)]


def nav():
    kids = [image("abs full", "$nav")]
    for page, x, w in NAV:
        kids.append(hit((x, 0, w, 24), [CLEAR, go(page)]))
    # during a battle a fifth tab shows (main.lua BATTLE_NAV)
    kids.append(hit((160, 0, 48, 24), [CLEAR, go("battle")], visibleIf="$inBattle"))
    return box("nav", kids)


layout = {
    "type": "box", "id": "screen",
    "classIf": {"page-party": "$onParty", "page-summary": "$onSummary", "page-option": "$onOption", "page-bag": "$onBag", "page-card": "$onCard", "girl": "$onGirl",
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
