"""Writes layout.json: the companion built from Drill Dozer's Red Dozer Trailer screens (art/ref/, 2026-12-01).

    python3 art/layout.py        (from the pack folder)

The trailer's look: an orange backdrop with pink rings sweeping in from the left, blue title tags ("Equipment",
"Treasures", "Map"), red label pills with white letters next to light-blue value pills, white list windows with a green
edge and orange number badges, and dark-red message windows with cream text. Pages follow the trailer menu:
Equipment, Treasures, Map (Save is the game's own job). The Equipment page is a game-window bento (ui-principle 7):
a tall hero window, a wide stats window and an uneven pair, no two neighbours the same size. Nothing to set: no gear.
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def box(cls, children=(), **kw):
    n = {"type": "box", "class": cls, "children": list(children)}
    n.update(kw)
    return n


def text(cls, t, **kw):
    n = {"type": "text", "class": cls, "text": t}
    n.update(kw)
    return n


def image(cls, src, **kw):
    n = {"type": "image", "class": cls, "src": src}
    n.update(kw)
    return n


def button(cls, children, on_click, **kw):
    n = {"type": "button", "class": cls, "onClick": on_click, "children": list(children)}
    n.update(kw)
    return n


def lst(cls, items, template, **kw):
    n = {"type": "list", "class": cls, "items": items, "template": template}
    n.update(kw)
    return n


def tag(t, right=None):
    """The game's blue title tag at the top left, with an optional counter at the right like "31/31"."""
    kids = [box("btag", [text("btag-t", t)]), box("grow")]
    if right:
        kids.append(text("count", right))
    return box("top", kids)


def message(children, **kw):
    return box("msg", children, **kw)


# ---- pages -----------------------------------------------------------------------------------------------------------

def page_equip():
    def stat(key, label, icon, value, extra=None):
        kids = [box("lpill", [text("lpill-t", label)]), image("sicon", "$icons.%s" % icon),
                box("vpill", [text("vpill-t", value)])]
        row = button("srow", kids, [{"set": {"info": key}}], classIf={"on": "$on" + key.capitalize()})
        return [row] + ([extra] if extra else [])
    pip = box("tpip", classIf={"on": "$on"})
    bitchip = box("bchip", [text("bchip-t", "{name}")], classIf={"on": "$on", "got": "$got"})
    return [
        tag("Equipment"),
        box("bento", [
            box("hero", [image("jill", "$jill"), box("where", [text("where-t", "{where}")])]),
            box("bright", [
                box("stats", stat("bit", "Drill Bit", "bit", "{bitName}")
                    + stat("energy", "Energy", "energy", "{energy}", lst("tpips", "$tankPips", pip))
                    + stat("chips", "Chips", "chips", "{chips}")),
                box("pair", [
                    button("cnt wide", [text("cnt-l", "TREASURES"), text("cnt-v", "{treasN}/31")], [{"navigate": "treasures"}]),
                    button("cnt narrow", [text("cnt-l", "STAGES"), text("cnt-v", "{stageN}/18")], [{"navigate": "map"}]),
                ]),
            ]),
        ]),
        message([
            box("minfo", [text("msg-t", "Drill bits"), lst("bchips", "$bits", bitchip)], visibleIf="$infoBit"),
            box("minfo", [text("msg-t", "Energy {energy}  -  {tanks} tanks, +100 each")], visibleIf="$infoEnergy"),
            box("minfo", [text("msg-t", "Chips {chips}  -  secret areas {secretN}/6")], visibleIf="$infoChips"),
        ]),
    ]


def page_treasures():
    tile = button("ttile", [image("tpic", "$pic", visibleIf="$got"), text("tq", "?", visibleIf="$missing"),
                            box("tno", [text("tno-t", "{no}")])],
                  [{"set": {"treasure": "{i}"}}], classIf={"on": "$on", "missing": "$missing"})
    return [
        tag("Treasures", "{treasN}/31"),
        box("tsplit", [
            box("twin", [lst("tgrid", "$treasures", tile)]),
            box("tdetail", [
                box("tbig", [image("tbig-i", "$tsel.pic", visibleIf="$tsel.got"), text("tq big", "?", visibleIf="$tsel.missing")]),
                box("tname", [box("tno big", [text("tno-t", "{tsel.no}")]), text("tname-t", "{tsel.name}")]),
            ]),
        ]),
        message([text("msg-t", "{tsel.text}")]),
    ]


def page_map():
    row = button("mrow", [text("m-area", "{area}"), text("m-place", "{place}"), box("grow"),
                          box("mflag", [text("mflag-t", "CLEAR")], visibleIf="$done"),
                          box("mflag todo", [text("mflag-t", "---")], visibleIf="$todo")],
                 [{"set": {"stage": "{i}"}}], classIf={"on": "$on", "odd": "$odd", "secret": "$secret"})
    return [
        tag("Map", "{stageN}/18  +{secretN}"),
        box("mwin", [lst("mrows", "$stages", row)]),
        message([text("msg-t", "{ssel.area}  {ssel.place}")]),
    ]


PAGES = [("equip", "Equipment", page_equip), ("treasures", "Treasures", page_treasures), ("map", "Map", page_map)]


def tabbar():
    """The trailer menu's pale-blue bar with purple words; the open page is the blue tag with white letters."""
    tabs = [button("ntab", [text("ntab-t", label)], [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("wcard", [
        box("btag", [text("btag-t", "Red Dozers")]),
        text("w1", "DRILL DOZER"),
        text("w2", "Load a file to open the trailer."),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    alerts = [button("alert", [text("alert-t", "{alertText}")], [{"set": {"treasure": "{alertId}"}}, {"navigate": "treasures"}],
                     visibleIf="$alertTreasure"),
              button("alert", [text("alert-t", "{alertText}")], [{"navigate": "map"}], visibleIf="$alertMap")]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, *alerts, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
