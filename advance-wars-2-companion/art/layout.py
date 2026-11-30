#!/usr/bin/env python3
"""Writes layout.json for the Advance Wars 2 companion. Built like the game's own screens (art/ref/):
  * the cyan world-map backdrop of the CO / Rules screens, windows framed in the colour of the army whose turn it is
    (black line, thick army band, white line, pale pink paper, cell bands), a header row inside the window like Status,
  * the map menu (icon + word, the yellow arrow cursor) as the page nav on the right, the HUD's "G." funds plate under it,
  * CO = every army's CO and power meter (small stars = CO Power, big = Super CO Power), INTEL = the Status table +
    deployment bars, UNIT = the Build window (list + unit panel with damage bars), TERRAIN = tiles + defence / move cost,
    MAP = the live map with properties and units.
    python3 art/layout.py && python3 ../skill/tools/packkit/css.py ."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))


def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}


grow = lambda: box("grow")
ARROW = "asset:ui/arrow.png"


def window(cls, kids, head=None, **kw):
    """the game's window: black line, army-colour band, white line, paper; optional header row (icon, title, right text)"""
    inner = []
    if head:
        icon, title, right = head
        inner.append(box("head", [img("h-ic", icon) if icon else box("h-none"), text("h-t", title), grow(), *( [text("h-r", right)] if right else [] )]))
    return box("win " + cls, [box("win-in", inner + list(kids))], **kw)


# ---- CO ---------------------------------------------------------------------------------------------------------------------------
co_card = box("cocard", [
    box("arrow-w", [img("arrow", ARROW, visibleIf="$turn")]),
    box("co-top", [img("emblem", "$emblem"), box("co-plate", [text("co-name", "{name}")]), grow(),
                   box("co-ready", [text("co-ready-t", "{copTxt}")], visibleIf="$hasPower")]),
    box("co-army-row", [text("co-army", "{army}"), grow(), text("co-meter", "{meter}")]),
    lst("co-stars", "$stars", box("cs", [
        img("cs-img", "$src"),
        box("cs-track", [box("cs-part", [], bindStyle={"width": "{fill}"})], visibleIf="$part"),
    ], classIf={"big": "$big"})),
], classIf={"turn": "$turn"})
co = box("page", [window("cowin grow", [lst("cos", "$cos", co_card)], head=("asset:ui/menu-co.png", "CO", "Day {day}"))])

# ---- INTEL: Status ------------------------------------------------------------------------------------------------------------------
srow = box("srow", [
    box("arrow-w", [img("arrow", ARROW, visibleIf="$turn")]),
    box("s-em", [img("emblem", "$emblem")]),
    box("sc", [text("s-n", "{n}")]), box("sc", [text("s-n", "{props}")]),
    box("sc wide", [text("s-n", "{income}")]), box("sc wide", [text("s-n", "{funds}")]),
], classIf={"turn": "$turn"})
intel = box("page", [
    window("status", [
        box("shead", [box("s-em"), box("sh", [text("sh-t", "Units")]), box("sh", [text("sh-t", "Bases")]),
                      box("sh wide", [text("sh-t", "Income")]), box("sh wide", [text("sh-t", "Funds")])]),
        lst("srows", "$rows", srow),
    ], head=("asset:ui/menu-intel.png", "{mapName}", "Day {day}")),
    window("deploy grow", [
        lst("bars", "$bars", box("tug", [
            img("tug-ic", "$icon"), text("tug-n", "{a}"),
            box("track", [box("tug-a", [], bindStyle={"width": "{aw}"}), box("tug-b")]),
            text("tug-n foe", "{b}"),
        ])),
        text("nobars", "One army on the field.", visibleIf="$noBars"),
    ], head=("asset:ui/units.png", "Deployment", None)),
])

# ---- UNIT: the Build window -------------------------------------------------------------------------------------------------------
units = box("page", [
    window("blist", [
        lst("ulist", "$tiles", button("urow", [{"set": {"type": "{id}"}}], [
            box("arrow-w", [img("arrow", ARROW, visibleIf="$on")]),
            img("u-ic", "$icon"), text("u-name", "{name}"), grow(),
            text("u-own", "{ownedTxt}", visibleIf="$hasOwned"),
            text("u-cost", "{cost}", classIf={"poor": "$poor"}),
        ], classIf={"on": "$on"})),
    ], head=("asset:ui/menu-unit.png", "Build", "{tilesTxt}")),
    window("dossier grow", [
        box("dtop", [
            box("dwell", [img("d-big", "$pickIcon")]),
            box("dhead", [
                box("dname-row", [text("d-name", "{pickName}"), grow(), text("d-cost", "{pickCost}", classIf={"poor": "$pickPoor"})]),
                box("dline", [box("dl", [text("ds-l", "Mov"), text("ds-v", "{pickMove}")]), box("dl", [text("ds-l", "Vis"), text("ds-v", "{pickVision}")]),
                              box("dl", [text("ds-l", "Fuel"), text("ds-v", "{pickFuel}")]), box("dl", [text("ds-l", "Ammo"), text("ds-v", "{pickAmmo}")]),
                              box("dl", [text("ds-l", "Rng"), text("ds-v", "{pickRange}")])]),
            ]),
        ]),
        lst("dmg", "$dmg", box("drow", [img("dm-ic", "$icon"), box("dtrack", [box("dfill", [], bindStyle={"width": "{w}"}, classIf={"best": "$best"})]),
                                        text("dm-n", "{txt}", classIf={"none": "$none"})])),
    ]),
])

# ---- TERRAIN -------------------------------------------------------------------------------------------------------------------
terrain = box("page", [
    window("tgrid", [lst("tiles", "$terr", button("ttile", [{"set": {"terr": "{id}"}}], [img("t-img", "$img")], classIf={"on": "$on"}))],
           head=("asset:terrain/mountain.png", "Terrain", None)),
    window("tinfo grow", [
        box("ptop", [box("p-well", [img("p-tile", "$terrImg")]), box("p-t", [text("p-name", "{terrName}"),
            box("p-def", [text("ds-l", "Defense"), lst("starrow", "$stars", img("star", "$src")),
                          text("p-defn", "{defN}")])])]),
        box("band", [text("band-t", "Move cost")]),
        lst("costs", "$costs", box("cost", [img("c-ic", "$icon"), text("c-k", "{kind}"), text("c-n", "{txt}")], classIf={"blocked": "$blocked"})),
    ]),
])

# ---- MAP ----------------------------------------------------------------------------------------------------------------------------
mapnode = box("mapwrap", [
    img("mapbg", "$mapImg"),
    lst("mprops", "$mapProps", box("mp", [], bindStyle={"left": "{left}", "top": "{top}", "width": "{size}", "height": "{size}", "background-color": "{color}"}, classIf={"hq": "$hq"})),
    lst("munits", "$mapUnits", box("mu", [img("mui", "$icon")], bindStyle={"left": "{left}", "top": "{top}", "width": "{size}", "height": "{size}"})),
    box("view", [], bindStyle={"left": "{view.left}", "top": "{view.top}", "width": "{view.width}", "height": "{view.height}"}, visibleIf="$hasView"),
], bindStyle={"width": "{mapW}", "height": "{mapH}"}, visibleIf="$hasMap")
map_ = box("page", [
    window("mapwin grow", [box("mapzw", [
        box("mapwell", [mapnode, text("nomap", "Open the map in the game.", visibleIf="$noMap")], zoom={"min": 1, "max": 4, "state": "mapZoom"}),
        box("zoom-ctl", [button("zoom-key", {"zoom": "out", "state": "mapZoom"}, [text("zoom-key-t", "-")]),
                         button("zoom-key", {"zoom": "in", "state": "mapZoom"}, [text("zoom-key-t", "+")])], visibleIf="$hasMap")])],
        head=("asset:ui/tab-map.png", "{mapName}", None)),
    lst("mrows", "$mrows", box("mrow", [img("emblem", "$emblem"), img("m-ic", "$icon"), text("m-n", "{n}"),
                                       img("m-ic", "asset:terrain/city.png"), text("m-n", "{p}")], classIf={"turn": "$turn"})),
])

# ---- shell: the map menu + the G. funds plate ----------------------------------------------------------------------------------------
NAV = [("co", "CO", "asset:ui/menu-co.png", "onCo"), ("intel", "Intel", "asset:ui/menu-intel.png", "onIntel"),
       ("units", "Unit", "asset:ui/menu-unit.png", "onUnits"), ("terrain", "Terrain", "asset:terrain/mountain.png", "onTerrain"),
       ("map", "Map", "asset:ui/tab-map.png", "onMap")]
navrow = lambda p, label, src, flag: button("nrow", [{"navigate": p}], [box("narrow-w", [img("arrow", ARROW, visibleIf="$" + flag)]),
                                                                       box("n-icw", [img("n-ic n-" + p, src)]), text("n-t", label)], classIf={"on": "$" + flag})
side = box("side", [
    window("menu", [*[navrow(*n) for n in NAV]]),
    box("gplate", [
        box("g-band", [text("g-l", "G."), grow(), text("g-n", "{funds}")]),
        box("g-body", [img("emblem", "$emblem"), box("g-t", [text("g-army", "Day {day}"), text("g-inc", "+{income}", visibleIf="$hasIncome")])]),
    ]),
])

pages = [("co", co), ("intel", intel), ("units", units), ("terrain", terrain), ("map", map_)]
layout = box("main", [
    box("waiting", [box("wait", [text("w1", "ADVANCE WARS 2"), text("w2", "Black Hole Rising"), text("w3", "Start a battle: the intel appears when a day begins.")])],
        visibleIf="$waiting"),
    box("ready", [
        box("stage-w", [{"type": "pages", "class": "stage", "state": "page", "initial": "co", "pages": [{"name": n, "child": c} for n, c in pages]}]),
        side,
    ], visibleIf="$ready"),
], id="screen", bindStyle={"--acc": "{accent}", "--soft": "{soft}", "--foe": "{foeAcc}"})
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
