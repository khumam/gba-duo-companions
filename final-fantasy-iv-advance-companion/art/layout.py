#!/usr/bin/env python3
"""Writes layout.json for the FFIV Advance companion: the game's pause menu (Party with the game's portraits, Status, Equipment,
Items) in its blue windows, switched by the tab bar at the bottom. Same shell as the FFV pack.
    python3 art/layout.py && python3 ../skill/tools/packkit/css.py ."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))


def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}


grow = lambda: box("grow")
HAND = "asset:ui/hand.png"
win = lambda cls, kids, **kw: box("win " + cls, [box("win-in", list(kids))], **kw)
PAGES = [("party", "Party"), ("status", "Status"), ("equip", "Equipment"), ("items", "Items")]


FLAG = {"party": "$navParty", "status": "$navStatus", "equip": "$navEquip", "items": "$navItems"}
TABS = [("party", "Party"), ("status", "Status"), ("equip", "Equip"), ("items", "Items")]


def nav(i):
    """The tab bar (ui-principle 2026-12-01): one game window holding the four commands; the open one carries the white glove,
    as the game's own menu marks its command, and is white while the others are pale blue (nothing moves)."""
    return win("tabbar", [box("tabrow", [
        button("ntab", [{"navigate": pid}], [box("ncur", [img("hand", HAND, visibleIf=FLAG[pid])]), text("ntab-t", label)],
               classIf={"on": FLAG[pid]}) for pid, label in TABS])])


tabs = lambda: win("tabs", [lst("tablist", "$tabs", button("tab", [{"set": {"who": "{slot}"}}], [
    box("hand-w", [img("hand", HAND, visibleIf="$sel")]), text("tab-t", "{name}")], classIf={"sel": "$sel"}))])

mrow = button("mem", [{"set": {"who": "{idx}"}}, {"navigate": "status"}], [
    box("hand-w", [img("hand", HAND, visibleIf="$marked")]),
    img("face", "$face"),
    box("m-l", [text("m-name", "{name}"), text("m-cls", "{class}")]),
    box("m-r", [
        box("bar-row", [text("lab bl", "Lv"), text("num m-lv", "{level}")]),
        box("bar-row", [text("lab bl", "HP"), box("bar", [box("bar-f hp", [], bindStyle={"width": "{hpPct}"}, classIf={"low": "$low"})]),
                        text("num bn", "{hp}/{maxHp}", classIf={"low": "$low"})]),
        box("bar-row", [text("lab bl", "MP"), box("bar", [box("bar-f mp", [], bindStyle={"width": "{mpPct}"})]), text("num bn", "{mp}/{maxMp}")]),
    ]),
], classIf={"marked": "$marked", "ko": "$ko"})
party = box("page", [
    win("grow", [lst("members", "$party", mrow)]),
    win("info", [box("info-row", [text("lab", "Members"), text("num", "{members}/5"), grow(), text("lab", "Gil"), text("num", "{gil}")])]),
    nav(0),
])

stat = lambda l, v: box("st", [text("lab", l), grow(), text("num", v)])
status = box("page", [
    tabs(),
    win("s-head", [box("sh-wrap", [img("face-s", "$sel.face"), box("sh-t", [
        box("sh-row", [text("big", "{sel.name}"), text("s-job", "{sel.class}"), grow(), text("lab", "Lv"), text("num big", "{sel.level}")]),
        box("sh-row", [text("lab", "EXP"), text("num", "{sel.exp}"), grow(), text("lab", "HP"), text("num", "{sel.hp}/{sel.maxHp}"),
                       text("lab", "MP"), text("num", "{sel.mp}/{sel.maxMp}")])])])]),
    win("grow s-stats", [box("stgrid", [stat("Strength", "{sel.str}"), stat("Attack", "{sel.attack}"), stat("Agility", "{sel.agi}"),
                                       stat("Precision", "{sel.precision}"), stat("Stamina", "{sel.sta}"), stat("Defense", "{sel.defense}"),
                                       stat("Intellect", "{sel.int}"), stat("Evasion", "{sel.evasion}"), stat("Spirit", "{sel.spi}"),
                                       stat("Magic Def.", "{sel.mdefense}"), box("st"), stat("Magic Eva.", "{sel.mevasion}")])]),
    nav(1),
])

equip = box("page", [
    tabs(),
    win("grow", [box("eq-top", [img("face-s", "$sel.face"), box("sh-t", [text("big", "{sel.name}"), text("s-job", "{sel.class}")])]),
                 lst("gear", "$gear", box("g-row", [text("lab g-l", "{label}"), text("g-n", "{item}", classIf={"empty": "$empty"})]))]),
    nav(2),
])

items = box("page", [
    win("grow", [box("w-head", [text("lab", "Items"), grow(), text("num", "{itemCount}")]),
                 lst("itlist", "$items", button("it", [{"set": {"item": "{slot}"}}], [
                     box("hand-w", [img("hand", HAND, visibleIf="$sel")]), text("it-n", "{name}"), grow(), text("num it-q", "{qty}")],
                     classIf={"sel": "$sel"})),
                 text("empty", "No items.", visibleIf="$noItems")]),
    win("info", [box("info-row", [text("it-sel", "{selItem.name}"), grow(), text("lab", "x"), text("num", "{selItem.qty}")])]),
    nav(3),
])

pages = [("party", party), ("status", status), ("equip", equip), ("items", items)]
layout = box("main", [
    box("waiting", [win("wait", [text("w1", "FINAL FANTASY IV"), text("w2", "Load a game: the menu appears once the party is on the map.")])],
        visibleIf="$waiting"),
    box("ready", [{"type": "pages", "class": "stage", "state": "page", "initial": "party", "pages": [{"name": n, "child": c} for n, c in pages]}],
        visibleIf="$ready"),
], id="screen")
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
