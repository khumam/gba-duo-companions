#!/usr/bin/env python3
"""Writes layout.json for the FFV Advance companion: the game's pause menu pages (Party, Status, Jobs, Abilities, Magic, Items)
in its blue windows, switched by the tab bar at the bottom (five commands + More). Character pages have name tabs.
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

# The tab bar (ui-principle 2026-12-01): five commands and More in one game window; the open one sits on the game's lighter
# selection band (as the Jobs list marks the current job) and is white, the others pale blue (nothing moves).
TABS = [("party", "Party", "$navParty"), ("jobs", "Job", "$navJobs"), ("abilities", "Ability", "$navAbil"),
        ("magic", "Magic", "$navMagic"), ("items", "Item", "$navItems"), ("more", "More", "$navMore")]


def nav(i=None):
    return win("tabbar", [box("tabrow", [
        button("ntab" + (" nmore" if pid == "more" else ""), [{"navigate": pid}],
               [img("ntab-i", "asset:ui/more.png")] if pid == "more" else [text("ntab-t", label)], classIf={"on": flag})
        for pid, label, flag in TABS])])


tabs = lambda: win("tabs", [lst("tablist", "$tabs", button("tab", [{"set": {"who": "{slot}"}}], [
    box("hand-w", [img("hand", HAND, visibleIf="$sel")]), text("tab-t", "{name}")], classIf={"sel": "$sel"}))])

# ---- Party -------------------------------------------------------------------------------------------------------------------
mrow = button("mem", [{"set": {"who": "{slot}"}}, {"navigate": "status"}], [
    box("hand-w", [img("hand", HAND, visibleIf="$marked")]),
    box("m-l", [text("m-name", "{name}"), box("m-lvr", [text("lab", "LV"), text("num m-lv", "{level}")])]),
    box("m-r", [
        box("m-top", [text("m-job", "{jobName}"), grow(), text("lab", "LV"), text("num", "{jobLv}"), text("m-abp", "{abp} ABP")]),
        box("bar-row", [text("lab bl", "HP"), box("bar", [box("bar-f hp", [], bindStyle={"width": "{hpPct}"}, classIf={"low": "$low"})]),
                        text("num bn", "{hp}/{maxHp}", classIf={"low": "$low"})]),
        box("bar-row", [text("lab bl", "MP"), box("bar", [box("bar-f mp", [], bindStyle={"width": "{mpPct}"})]), text("num bn", "{mp}/{maxMp}")]),
    ]),
], classIf={"marked": "$marked", "ko": "$ko"})
party = box("page", [
    win("grow", [lst("members", "$party", mrow)]),
    win("info", [box("info-row", [text("lab", "Time"), text("num", "{time}"), grow(), text("lab", "Battles"), text("num", "{battles}"),
                                  grow(), text("lab", "Gil"), text("num", "{gil}")])]),
    nav(0),
])

# ---- Status ------------------------------------------------------------------------------------------------------------------
stat = lambda l, v: box("st", [text("lab", l), grow(), text("num", v)])
status = box("page", [
    tabs(),
    win("s-head", [box("sh-row", [text("big", "{sel.name}"), text("s-job", "{sel.jobName}"), grow(),
                                  text("lab", "LV"), text("num big", "{sel.level}")]),
                   box("sh-row", [text("lab", "Job LV"), text("num", "{sel.jobLv}"), text("lab", "ABP"), text("num", "{sel.abp}"), grow(),
                                  text("lab", "Next"), text("num", "{sel.next}")])]),
    win("grow s-stats", [box("stgrid", [stat("Strength", "{sel.str}"), stat("Attack", "{sel.attack}"), stat("Agility", "{sel.agi}"),
                                       stat("Defense", "{sel.def}"), stat("Stamina", "{sel.sta}"), stat("Evasion", "{sel.eva}%"),
                                       stat("Magic", "{sel.mag}"), stat("Magic Def.", "{sel.mdef}"), stat("Weight", "{sel.weight}"),
                                       stat("Magic Eva.", "{sel.meva}%")])]),
    nav(1),
])

# ---- Equip --------------------------------------------------------------------------------------------------------------------
equip = box("page", [
    tabs(),
    win("grow", [lst("gear", "$gear", box("g-row", [text("lab g-l", "{label}"), text("g-n", "{item}", classIf={"empty": "$empty"})]))]),
    win("cmdw", [box("w-head", [text("lab", "Command")]), lst("cmds", "$cmds", text("cmd", "{name}", classIf={"empty": "$empty"}))]),
    nav(2),
])

# ---- Jobs ---------------------------------------------------------------------------------------------------------------------
jobs = box("page", [
    tabs(),
    win("grow", [
        box("w-head", [text("lab", "Jobs"), grow(), text("num", "{jobsOpen}")]),
        lst("joblist", "$jobs", box("job", [box("hand-w", [img("hand", HAND, visibleIf="$cur")]),
                                            text("j-n", "{name}"), grow(), text("j-lv", "{lvTxt}")], classIf={"cur": "$cur", "locked": "$locked"})),
    ]),
    nav(3),
])

# ---- Abilities ----------------------------------------------------------------------------------------------------------------
abil = box("page", [
    tabs(),
    win("grow", [
        box("w-head", [text("lab", "Abilities"), grow(), text("num", "{learnedTxt}")]),
        lst("ablist", "$learned", box("ab", [box("hand-w", [img("hand", HAND, visibleIf="$on")]), text("ab-n", "{name}")],
                                      classIf={"on": "$on", "passive": "$passive"})),
        text("empty", "No abilities learned yet.", visibleIf="$noLearned"),
    ]),
    nav(4),
])

# ---- Magic --------------------------------------------------------------------------------------------------------------------
magic = box("page", [
    win("mtabs", [lst("mtablist", "$mtabs", button("mtab", [{"set": {"school": "{key}"}}], [text("mt-n", "{name}"), text("mt-c", "{count}")],
                                                   classIf={"sel": "$sel"}))]),
    win("grow", [lst("splist", "$spells", text("sp", "{name}")), text("empty", "None learned yet.", visibleIf="$noSpells")]),
    nav(5),
])

# ---- Items --------------------------------------------------------------------------------------------------------------------
items = box("page", [
    win("grow", [lst("itlist", "$items", button("it", [{"set": {"item": "{slot}"}}], [
        box("hand-w", [img("hand", HAND, visibleIf="$sel")]), text("it-n", "{name}"), grow(), text("num it-q", "{qty}")], classIf={"sel": "$sel"})),
        text("empty", "No items.", visibleIf="$noItems")]),
    win("info", [box("info-row", [text("it-sel", "{selItem.name}"), grow(), text("lab", "x"), text("num", "{selItem.qty}")])]),
    nav(6),
])

# ---- More: the character pages not on the bar --------------------------------------------------------------------------------
mtile = lambda pid, t, sub: button("mtile", [{"navigate": pid}], [text("mtile-t", t), text("mtile-s", sub)])
more = box("page", [
    win("grow", [box("w-head", [text("lab", "More")]),
                 box("mtiles", [mtile("status", "Status", "Stats, job level and EXP"), mtile("equip", "Equip", "Gear and battle commands"),
                              mtile("map", "Map", "The world, and where you are")])]),
    nav(),
])

# ---- Map: the overworld decoded from the ROM (worldmap.lua), pinch / + - to zoom, a dot for the party ----------------------
zkey = lambda t, how: button("zkey", {"zoom": how, "state": "mapZoom"}, [text("zkey-t", t)])
map_page = box("page", [
    win("grow", [box("map-stage", [
        box("mapwin", [img("mapimg", "$mapImg", visibleIf="$mapReady"),
                       box("mdot", [], bindStyle={"left": "{dotLeft}", "top": "{dotTop}"}, visibleIf="$mapDot")],
            zoom={"min": 1, "max": 6, "state": "mapZoom"}),
        text("map-note", "{mapNote}", visibleIf="$mapWait"),
        box("zoom-ctl", [zkey("-", "out"), zkey("+", "in")])])]),
    win("info", [box("info-row", [text("lab", "World"), text("num", "{mapWorld}"), grow(), text("lab", "At"), text("num", "{mapPos}"),
                                  text("lab live", "On map", visibleIf="$mapLive"), text("lab stale", "Last seen", visibleIf="$mapStale")])]),
    nav(),
])

pages = [("party", party), ("status", status), ("equip", equip), ("jobs", jobs), ("abilities", abil), ("magic", magic), ("items", items),
         ("more", more), ("map", map_page)]
layout = box("main", [
    box("waiting", [win("wait", [text("w1", "FINAL FANTASY V"), text("w2", "Load a game: the menu appears once the party is on the map.")])],
        visibleIf="$waiting"),
    box("ready", [{"type": "pages", "class": "stage", "state": "page", "initial": "party", "pages": [{"name": n, "child": c} for n, c in pages]}],
        visibleIf="$ready"),
], id="screen")
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
