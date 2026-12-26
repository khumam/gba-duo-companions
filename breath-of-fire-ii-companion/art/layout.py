#!/usr/bin/env python3
"""Writes layout.json for the Breath of Fire II companion (MOCKUP): the game's own field menu, flat blue windows with a thin
white rule, black label chips (HP / AP / EXP / LV), a pink selection band, GUTS as blue droplets. Pages follow the menu's
command list (ITEM SPEL EQIP STAT FORM OPTN); EQIP lives inside STATUS like the game's stat sheet shows the six slots.
    python3 art/layout.py && python3 ../skill/tools/packkit/css.py ."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))


def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}


grow = lambda: box("grow")
win = lambda cls, kids, **kw: box("win " + cls, [box("win-in", list(kids))], **kw)
chip = lambda t, cls="": text("chip " + cls, t)
portrait = lambda src, cls="": box("por " + cls, [img("por-i", src)])


def bar(cls, pct, low=None):
    kw = {"classIf": {"low": low}} if low else {}
    return box("bar " + cls, [box("bar-f", [], bindStyle={"width": pct}, **kw)])


# ---- NAV: icon-only tabs (the game's own icons), open tab = full colour + pink underline; gear = settings -------------
TABS = [("party", "$ico.party"), ("status", "$ico.status"), ("items", "$ico.items"), ("spells", "$ico.spells"),
        ("form", "$ico.form")]


def nav():
    tabs = [button("ntab", [{"navigate": pid}], [box("ntab-col", [
        box("ntab-pad"), box("ntab-i", [img("ntab-img", src)]), box("ntab-line", [], classIf={"on": "$nav_" + pid})])], classIf={"on": "$nav_" + pid}) for pid, src in TABS]
    return box("navrow", [
        win("tabwin", [box("tabrow", tabs)]),
        button("gearwin", [{"navigate": "settings"}], [box("gear-in", [img("gear", "asset:ui/gear.png")])],
               classIf={"on": "$nav_settings"}),
    ])


# ---- PARTY: the main menu (portrait, name, LV, HP / AP / EXP) -----------------------------------------------------------
mrow = button("mem", [{"set": {"who": "{slot}"}}, {"navigate": "status"}], [
    portrait("$por", "ko-por"),
    box("m-l", [text("m-name", "{name}"), box("lv-row", [chip("LV"), text("m-lv", "{lv}")])]),
    box("m-r", [
        box("bar-row", [chip("HP"), bar("hp", "{hpPct}", "$low"), text("bn", "{hp}", classIf={"low": "$low"})]),
        box("bar-row", [chip("AP"), bar("ap", "{apPct}"), text("bn", "{ap}")]),
    ]),
], classIf={"ko": "$ko"})

def sbar(label, cls, pct, val, mx, low=None):
    return box("s-row", [chip(label), bar(cls + " thick", pct, low),
                         text("s-v", val, **({"classIf": {"low": low}} if low else {})), text("s-max", mx)])


solo = button("mem1", [{"set": {"who": "0"}}, {"navigate": "status"}], [
    box("s-top", [box("s-por", [img("s-por-i", "$lead.por")]),
                  box("s-id", [text("s-name", "{lead.name}"), box("lv-row", [chip("LV"), text("s-lv", "{lead.lv}")]),
                               box("lv-row", [chip("EXP"), text("s-exp", "{lead.exp}")])])]),
    sbar("HP", "hp", "{lead.hpPct}", "{lead.hp}", "/{lead.maxHp}", "$lead.low"),
    sbar("AP", "ap", "{lead.apPct}", "{lead.ap}", "/{lead.maxAp}"),
], classIf={"ko": "$lead.ko"}, visibleIf="$solo")

party = box("page", [
    box("pair top", [
        win("zenwin", [chip("ZENNY"), box("zen-row", [text("hero", "{zenny}"), text("zen-z", "Z")])]),
        win("pcount", [chip("PARTY"), text("hero2", "{partyN}")]),
    ]),
    win("grow", [lst("members", "$party", mrow, visibleIf="$many"), solo]),
])

# ---- STATUS: the game's stat sheet (strip, stats band, six gear slots) ----------------------------------------------------
strip = win("strip", [box("strip-row", [
    button("step", [{"set": {"who": "{prevWho}", "pick": ""}}], [img("step-i", "asset:ui/prev.png")]),
    portrait("$sel.por", "ko-sel"),
    box("st-id", [text("big", "{sel.name}"), box("lv-row", [chip("LV"), text("m-lv", "{sel.lv}")])]),
    grow(),
    box("st-hp", [
        box("hp-row", [chip("HP"), text("hp-big", "{sel.hp}", classIf={"low": "$sel.low"}), text("num dim", "/{sel.maxHp}")]),
        box("hp-row", [chip("AP"), text("num", "{sel.ap}"), text("num dim", "/{sel.maxAp}")]),
        box("hp-row", [chip("EXP"), text("num", "{sel.exp}")]),
    ]),
    button("step", [{"set": {"who": "{nextWho}", "pick": ""}}], [img("step-i", "asset:ui/next.png")]),
])])

stat = box("stat", [text("lab", "{l}"), grow(), text("stat-v", "{v}")])
left = win("statwin", [lst("statcol", "$stats", stat)])
right = win("derwin", [lst("statcol", "$derived", stat),
                       box("stat guts", [text("lab", "GUTS"), grow(),
                                         lst("drops", "$drops", img("drop", "$src"))])])

slot = button("slot", [{"set": {"pick": "{k}"}}], [
    box("slot-top", [chip("{tag}", "tag"), img("slot-ico", "$icon")]),
    text("slot-n", "{name}", classIf={"empty": "$empty"})], classIf={"sel": "$sel", "empty": "$empty"})
equip = win("eqwin", [
    lst("slots", "$equip", slot, visibleIf="$noPick"),
    box("pickbox", [
        box("pick-head", [chip("{pickTag}", "tag"), img("slot-ico", "$pickIcon"), text("pick-t", "{pickName}"), grow(),
                          button("close", [{"set": {"pick": ""}}], [text("close-t", "BACK")])]),
        text("d-desc", "{pickDesc}")], visibleIf="$picking"),
])
status = box("page", [strip, box("pair mid", [left, right]), equip])

# ---- ITEMS: list + detail, USE on a member ------------------------------------------------------------------------------
it = button("it", [{"set": {"item": "{key}"}}], [img("it-ico", "$icon"), text("it-n", "{name}"), grow(),
                                                  text("num it-q", "{qtyTxt}")], classIf={"sel": "$sel"})
tgt = button("tgt", [{"call": "use", "args": ["{selItem.key}", "{slot}"]}], [
    portrait("$por", "ko-por"), text("tgt-hp", "{hp}", classIf={"low": "$low"})],
    classIf={"ko": "$ko", "off": "$off"})
items = box("page", [box("pair items", [
    win("listwin", [box("w-head", [chip("ITEM"), grow(), text("num dim", "{itemCount}")]), lst("itlist", "$items", it)]),
    win("detail", [
        box("d-top", [box("d-ico", [img("d-ico-i", "$selItem.icon")]), box("d-nm", [text("d-name", "{selItem.name}"),
                                                                                     text("num d-q", "x{selItem.qty}")])]),
        text("d-desc", "{selItem.desc}"),
        chip("{useChip}"),
        lst("targets", "$targets", tgt),
    ]),
])])

# ---- SPELLS: member strip, spell list, detail -----------------------------------------------------------------------------
mtab = button("mtab", [{"set": {"who": "{slot}", "spell": "-1"}}], [portrait("$por", "ko-por")],
              classIf={"sel": "$sel", "ko": "$ko"})
sp = button("sp", [{"set": {"spell": "{k}"}}], [
    img("sp-ico", "$icon"), text("sp-n", "{name}", classIf={"cant": "$cant", "locked": "$locked"}), grow(),
    text("num sp-ap", "{apCost}", classIf={"cant": "$cant"})], classIf={"sel": "$sel"})
spells = box("page", [
    win("mstrip", [lst("mtabs", "$party", mtab), grow(), box("ap-box", [chip("AP"), text("ap-big", "{selAp}")])]),
    box("pair spp", [
        win("spwin", [lst("splist", "$spells", sp)]),
        win("spdetail", [box("sd-top", [img("sd-ico", "$spInfo.icon"), text("d-name", "{spInfo.name}")]),
                         box("sub-row", [chip("AP"), text("num", "{spInfo.apCost}")]),
                         text("d-desc", "{spInfo.desc}")]),
    ]),
])

# ---- FORM: marching order + formation mode -------------------------------------------------------------------------------
orow = button("orow", [{"call": "pickOrder", "args": ["{slot}", "{swap}"]}], [
    text("o-num", "{pos}"), portrait("$por", "ko-por"),
    box("m-l", [text("m-name", "{name}"), box("lv-row", [chip("LV"), text("m-lv", "{lv}")])]), grow(),
    text("num o-hp", "{hp}", classIf={"low": "$low"})], classIf={"sel": "$swapSel", "ko": "$ko"})
mode = button("mode", [{"call": "setFormation", "args": ["{k}"]}], [text("mode-n", "{name}"), grow(),
                                                                     text("mode-on", "{on}")], classIf={"sel": "$sel"})
form = box("page", [box("bento-f", [
    win("orderwin", [box("w-head", [chip("ORDER"), grow(), text("num dim", "tap two to swap")]), lst("orders", "$order", orow)]),
    box("f-right", [
        win("modewin", [box("w-head", [chip("FORM")]), lst("modes", "$modes", mode)]),
        win("modetip", [text("d-desc", "{modeDesc}")]),
    ]),
])])

# ---- SETTINGS -------------------------------------------------------------------------------------------------------
def pill(label, flag, call, args, cap):
    return button("setrow", [{"call": call, "args": args}], [
        box("set-text", [text("set-l", label), text("set-c", cap)]),
        box("set-pill", [text("set-v", "{" + flag + "}")], classIf={"on": "$" + flag.replace("Label", "")})])


settings = box("page", [win("grow setwin", [
    box("w-head", [chip("OPTN")]),
    pill("COLOR", "_ambientLabel", "ambientView", ["toggle"], "A light grade and shadows over the picture."),
    pill("GAME CHANGES", "_writePermLabel", "writePermission", [],
         "Lets this pack use healing items, change the formation and reorder the party."),
])])

PAGES = [("party", party), ("status", status), ("items", items), ("spells", spells), ("form", form), ("settings", settings)]
alert = button("alert", [{"navigate": "party"}], [box("alert-in", [text("alert-t", "{alertText}")])], visibleIf="$hasAlert")
layout = box("main", [
    box("waiting", [box("wait", [
        text("w1", "BREATH OF FIRE II"), text("w2", "Start the game to begin"), text("w3", "GBA Duo companion pack"),
        button("wait-open", [{"set": {"openEarly": "1"}}], [text("wait-open-t", "OPEN")])])],
        visibleIf="$waiting"),
    box("ready", [{"type": "pages", "class": "stage", "state": "page", "initial": "party",
                   "pages": [{"name": n, "child": c} for n, c in PAGES]}, alert, nav()], visibleIf="$ready"),
], id="screen")
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
