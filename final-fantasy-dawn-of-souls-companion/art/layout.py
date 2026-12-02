#!/usr/bin/env python3
"""Writes layout.json for the Dawn of Souls companion: the game's own menu (FF1 and FF2 share it) in its blue windows,
switched by a command window at the bottom like the game's Items screen header ("Use  Sort | Items"): the commands in one
long window with the white glove on the open one, the gear alone in a small window at the right.
    python3 art/layout.py && python3 ../skill/tools/packkit/css.py ."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))


def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}


HAND = "asset:ui/hand.png"
grow = lambda: box("grow")
win = lambda cls, kids, **kw: box("win " + cls, [box("win-in", list(kids))], **kw)
glove = lambda flag: box("hand-w", [img("hand", HAND, visibleIf=flag)])


def bar(cls, pct, low=None):
    kw = {"classIf": {"low": low}} if low else {}
    return box("bar " + cls, [box("bar-f", [], bindStyle={"width": pct}, **kw)])


TABS = [("party", "PARTY", None), ("status", "STATUS", None), ("items", "ITEMS", None), ("magic", "MAGIC", None),
        ("words", "WORDS", "$isFF2")]


def nav():
    tabs = []
    for pid, label, vis in TABS:
        kw = {"visibleIf": vis} if vis else {}
        tabs.append(button("ntab", [{"navigate": pid}], [glove("$nav_" + pid), text("ntab-t", label)],
                           classIf={"on": "$nav_" + pid}, **kw))
    return box("navrow", [
        win("cmdwin", [box("tabrow", tabs)]),
        button("gearwin", [{"navigate": "settings"}], [box("gear-in", [img("gear", "asset:ui/gear.png")])],
               classIf={"on": "$nav_settings"}),
    ])


# ---- PARTY: the game's main menu party window, plus Gil / Time -------------------------------------------------------
mrow = button("mem", [{"set": {"who": "{slot}"}}, {"navigate": "status"}], [
    box("spr-w", [img("spr", "$spr")]),
    box("m-l", [text("m-name", "{name}"), text("m-sub", "{subLv}")]),
    box("m-r", [
        box("bar-row", [text("lab bl", "HP"), bar("hp", "{hpPct}", "$low"), text("num bn", "{hp}/{maxHp}", classIf={"low": "$low"})]),
        box("bar-row", [text("lab bl", "MP"), bar("mp", "{mpPct}"), text("num bn", "{mp}/{maxMp}")]),
    ]),
], classIf={"ko": "$ko"})

party = box("page", [
    win("grow", [lst("members", "$party", mrow)]),
    box("pair", [
        win("gilwin", [text("lab", "Gil"), text("hero", "{gil}"), box("sub-row", [text("lab", "Party HP"), grow(), text("num", "{partyHp}")])]),
        win("timewin", [text("lab", "Time"), text("hero", "{time}"),
                        box("sub-row", [text("lab", "Steps"), grow(), text("num", "{steps}")], visibleIf="$isFF2"),
                        box("sub-row", [text("lab ttl", "{title}")], visibleIf="$isFF1")]),
    ]),
])

# ---- STATUS: strip with L / R stepping, then an L-shaped bento --------------------------------------------------------
strip = win("strip", [box("strip-row", [
    button("step", [{"set": {"who": "{prevWho}", "eq": "0"}}], [text("step-t", "<")]),
    box("spr-w big", [img("spr", "$sel.spr")]),
    box("st-id", [text("big", "{sel.name}"), box("id-row", [text("s-sub", "{sel.sub}"), text("s-lv", "{sel.lvTxt}")])]),
    grow(),
    box("st-hp", [
        box("hp-row", [text("lab", "HP"), text("hp-big", "{sel.hp}", classIf={"low": "$sel.low"}), text("num dim", "/{sel.maxHp}")]),
        box("hp-row", [text("lab", "MP"), text("num mp-v", "{sel.mp}"), text("num dim", "/{sel.maxMp}")]),
    ]),
    button("step", [{"set": {"who": "{nextWho}", "eq": "0"}}], [text("step-t", ">")]),
])])

stat = box("stat", [text("lab", "{l}"), text("stat-v", "{v}")])
ff1_left = box("b-left", [
    win("grow attr", [box("w-head", [text("tag", "ATTRIBUTES")]), lst("statgrid", "$stats", stat)]),
    win("expwin", [box("w-head", [text("tag", "EXP"), grow(), text("lab", "Next"), text("num next", "{sel.next}")]),
                   text("exp-v", "{sel.exp}"), bar("xp wide", "{sel.expPct}")]),
], visibleIf="$isFF1")
ff2_left = box("b-left", [win("grow attr", [
    box("w-head", [
        button("toggle", [{"set": {"sview": "skills"}}], [text("tag", "SKILLS")], classIf={"on": "$showSkills"}),
        button("toggle", [{"set": {"sview": "stats"}}], [text("tag", "STATS")], classIf={"on": "$showStats"}),
    ]),
    lst("skills", "$skills", box("sk", [text("sk-n", "{name}"), text("sk-lv", "{lv}", classIf={"top": "$top"}), bar("xp", "{pct}")]),
        visibleIf="$showSkills"),
    box("stats2", [lst("statgrid2", "$stats", box("st2", [text("lab", "{l}"), grow(), text("num st2-v", "{v}")])),
                   lst("combat", "$combat", box("st2 cb", [text("lab", "{l}"), grow(), text("num st2-v", "{v}")]))],
        visibleIf="$showStats"),
])], visibleIf="$isFF2")

equip = win("eqwin", [box("w-head", [text("tag", "EQUIPMENT")]),
                      lst("eqlist", "$equip", button("g-row", [{"set": {"eq": "{k}"}}], [
                          glove("$sel"), text("lab g-l", "{lab}"), text("g-n", "{name}", classIf={"empty": "$empty"})],
                          classIf={"sel": "$sel"})),
                      box("eqdesc", [text("d-desc", "{eqDesc}")])])

status = box("page", [strip, box("bento", [ff1_left, ff2_left, equip])])

# ---- ITEMS: list window (with the game's command header) + detail window ---------------------------------------------
target = button("tgt", [{"call": "use", "args": ["{selItem.key}", "{slot}"]}], [
    box("spr-w", [img("spr", "$spr")]), text("tgt-hp", "{hp}"), bar("hp", "{hpPct}", "$low")], classIf={"ko": "$ko"})

items = box("page", [box("pair2", [
    win("listwin", [
        box("w-head groups", [lst("grplist", "$groups", button("grp", [{"set": {"grp": "{g}", "item": "-1"}}], [
            glove("$on"), text("grp-t", "{label}")], classIf={"on": "$on"}))]),
        lst("itlist", "$items", button("it", [{"set": {"item": "{key}"}}], [
            glove("$sel"), text("it-n", "{name}"), grow(), text("num it-q", "{qtyTxt}")], classIf={"sel": "$sel"})),
        text("empty", "Nothing here yet.", visibleIf="$noItems"),
    ]),
    win("detail", [
        text("d-name", "{selItem.name}"),
        box("sub-row", [text("lab", "Total"), grow(), text("num d-q", "{selItem.qty}")]),
        text("d-desc", "{selItem.desc}"),
        grow(),
        text("lab d-tip", "Use on", visibleIf="$selItem.single"),
        lst("targets", "$party", target, visibleIf="$selItem.single"),
        button("usebtn", [{"call": "use", "args": ["{selItem.key}", "0"]}], [text("use-t", "USE ON PARTY")], visibleIf="$selItem.party"),
        box("party-dim", [lst("targets dim", "$party", box("tgt", [box("spr-w", [img("spr", "$spr")]), text("tgt-hp", "{hp}")]))],
            visibleIf="$notUsable"),
    ], visibleIf="$selItem.has"),
])])

# ---- MAGIC: member strip + spells + the selected spell ---------------------------------------------------------------
mtab = button("mtab", [{"set": {"who": "{slot}", "spell": "-1"}}], [box("spr-w", [img("spr", "$spr")]), text("mt-n", "{name}")],
              classIf={"sel": "$sel"})
ff1_spells = lst("lvrows", "$spellRows", box("lvrow", [text("lab lv", "{lv}"), lst("lvspells", "$list", button("sp", [
    {"set": {"spell": "{k}"}}], [glove("$sel"), text("sp-n", "{name}", classIf={"black": "$black"})], classIf={"sel": "$sel"}))],
    classIf={"none": "$none"}), visibleIf="$isFF1")
ff2_spells = lst("splist", "$spells", button("sp2", [{"set": {"spell": "{k}"}}], [
    glove("$sel"), text("sp-n", "{name}"), grow(), text("num sp-lv", "{lv}"), bar("xp", "{pct}")], classIf={"sel": "$sel"}),
    visibleIf="$isFF2")
magic = box("page", [
    win("mstrip", [lst("mtabs", "$party", mtab)]),
    box("pair3", [
        win("spwin", [ff1_spells, ff2_spells, text("empty", "No magic learned yet.", visibleIf="$noSpells")]),
        win("spdetail", [text("d-name", "{spInfo.name}"), text("s-lv", "{spInfo.lv}"),
                         box("spbar", [bar("xp wide", "{spInfo.pct}")], visibleIf="$isFF2"),
                         text("d-desc", "{spInfo.desc}")], visibleIf="$spInfo.has"),
    ]),
])

# ---- WORDS (FF2): the Keywords screen -------------------------------------------------------------------------------
words = box("page", [box("pair4", [
    win("wlist", [box("w-head", [text("tag", "KEYWORDS"), grow(), text("num", "{wordCount}")]),
                  lst("wl", "$words", button("w", [{"set": {"word": "{v}"}}], [glove("$sel"), text("w-n", "{name}")],
                                                 classIf={"sel": "$sel", "locked": "$locked"}))]),
    win("wdetail", [box("wd-top", [box("spr-w big", [img("spr", "$leaderSpr")]), text("d-name", "{wInfo.name}")]),
                         text("d-desc wd", "{wInfo.desc}"),
                         text("empty", "Learn words by talking to people with the Learn command.", visibleIf="$noWords")]),
])])

# ---- SETTINGS -------------------------------------------------------------------------------------------------------
settings = box("page", [win("grow setwin", [
    box("w-head", [text("tag", "CONFIGURE")]),
    button("setrow", [{"call": "writePermission", "args": ["toggle"]}], [
        box("set-text", [text("set-l", "GAME CHANGES"),
                         text("set-c", "Lets this pack use Potions, Ethers, Elixirs and Cottages from the Items page, as the game's Use command does.")]),
        text("set-v", "{_writePermLabel}")]),
])])

PAGES = [("party", party), ("status", status), ("items", items), ("magic", magic), ("words", words), ("settings", settings)]
alert = button("alert", [{"navigate": "items"}], [box("alert-in", [text("alert-t", "{alertText}")])], visibleIf="$hasAlert")
layout = box("main", [
    box("waiting", [win("wait", [text("w1", "FINAL FANTASY I & II"), text("w2", "DAWN OF SOULS"),
                                 text("w3", "Load a save in either game: the menu appears once the party is on the map."),
                                 button("wait-open", [{"set": {"openEarly": "1"}}], [text("wait-open-t", "OPEN")])])],
        visibleIf="$waiting"),
    box("ready", [{"type": "pages", "class": "stage", "state": "page", "initial": "party",
                   "pages": [{"name": n, "child": c} for n, c in PAGES]}, alert, nav()], visibleIf="$ready"),
], id="screen")
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
