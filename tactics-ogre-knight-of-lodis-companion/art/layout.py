"""Writes layout.json: the companion built from the game's own screens (2026-12-01).

    python3 art/layout.py        (from the pack folder)

The game's look (screens in art/ref/): olive brushed cloth behind everything, pale-yellow parchment windows with a dark
ink edge, black tag chips naming each window ("EQUIP.", "TALENT", "POW"), blue HP / pink MP / green SP labels, and a
selection shown by light: the chosen slot is lit parchment, the others are dimmed. That light is the one accent.

Pages follow the Organize menu: ARMY (the unit grid), UNIT (START: DATA), ITEMS (Item), SPELLS (Spell) and
SUPPLY (Expendables). Five tabs, nothing to set, so no More and no gear (ui-principle).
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


def bar(cls, value):
    return {"type": "bar", "class": cls, "value": value}


def tag(t, cls=""):
    """The game's black tag chip that names a window: EQUIP., TALENT, POW, WAR FUNDS."""
    return box(("tag " + cls).strip(), [text("tag-t", t)])


def name(cls, key="n", prefix=""):
    """An item / spell / class name: letters as text, or the picture the ROM draws for a long name."""
    p = prefix + key
    return box("nm " + cls, [
        text("nm-t", "{%s}" % p),
        image("nm-i", "$%sImg" % p, visibleIf="$%sBig" % p, bindStyle={"width": "{%sW}" % p}),
    ])


def icon(src, vis, cls="ico"):
    return box("icobox " + cls, [image("ico-i", src, visibleIf=vis)])


# ---- pages -----------------------------------------------------------------------------------------------------------

def page_army():
    tile = button("utile", [
        box("uhp", [box("uhp-fill", bindStyle={"height": "{hpBar}"})]),
        box("ubody", [
            box("urow", [icon("$wicon", "$hasIcon", "uico"), text("uname", "{name}")]),
            box("urow2", [text("ulv", "Lv{level}"), name("ujob", "job")]),
        ]),
    ], [{"set": {"unit": "{idx}"}}, {"navigate": "unit"}], classIf={"on": "$on", "low": "$low"})
    status = box("win bar-top", [
        box("st-place", [text("st-where", "{where}"), text("st-date", "{date}")]),
        box("st-cell", [tag("TIME"), text("st-v", "{time}")]),
        box("st-cell", [tag("WAR FUNDS"), box("st-val", [text("st-v", "{funds}"), text("st-goth", "GOTH")])]),
    ])
    return [
        status,
        button("alert", [text("alert-t", "{alertText}")], [{"set": {"unit": "{alertIdx}"}}, {"navigate": "unit"}],
               visibleIf="$hasAlert"),
        box("win fill", [
            box("whead", [tag("MEMBER"), text("wh-v", "{count}")]),
            lst("ugrid", "$units", tile),
        ]),
    ]


def page_unit():
    gear = button("grow", [icon("$icon", "$hasIcon", "gico"), name("gname")],
                  [{"set": {"kind": "{kind}", "item": "{id}"}}, {"navigate": "items"}], classIf={"empty": "$empty"})
    skill = box("srow", [box("sdot", bindStyle={"background-color": "{color}"}), name("sname"), text("spow", "{pow}")],
                classIf={"empty": "$empty"})
    stat = lambda label, key: box("stat", [text("stat-l", label), text("stat-v", "{sel.%s}" % key)])
    vital = lambda label, cls, pct, a, b: box("vital", [
        box("vrow", [text("vl " + cls, label), text("vn", "{sel.%s}/{sel.%s}" % (a, b))]),
        bar("vbar " + cls, pct),
    ])
    return [
        box("win uhead", [
            button("step", [text("step-t", "<")], [{"set": {"unit": "{prevIdx}"}}]),
            box("uh-id", [text("uh-name", "{sel.name}"), text("uh-pos", "{place}")]),
            box("uh-job", [name("uh-cls", "job", "sel.")]),
            button("step", [text("step-t", ">")], [{"set": {"unit": "{nextIdx}"}}]),
        ]),
        box("win udata", [
            box("ud-col id", [
                box("ud-el", [box("eldot", bindStyle={"background-color": "{sel.elemColor}"}), text("ud-elt", "{sel.elem}"),
                              text("ud-al", "{sel.align}")]),
                box("ud-lv", [text("lab", "Lv."), text("big", "{sel.level}")]),
                box("ud-lv", [text("lab", "EXP"), text("big", "{sel.exp}")]),
            ]),
            box("ud-col stats", [stat("STR:", "str"), stat("INT:", "int"), stat("AGI:", "agi")]),
            box("ud-col vit", [
                vital("HP:", "hp", "$sel.hpPct", "hp", "maxHp"),
                box("vital", [
                    box("vrow", [text("vl mp", "{sel.mpLabel}:", classIf={"sp": "$sel.sp"}), text("vn", "{sel.mp}/{sel.maxMp}")]),
                    bar("vbar mp", "$sel.mpPct", ),
                ], classIf={"sp": "$sel.sp"}),
            ]),
        ]),
        box("ulow", [
            box("win half wide", [box("whead", [tag("EQUIP.")]), lst("glist", "$sel.gear", gear)]),
            box("win half narrow", [box("whead", [tag("TALENT"), box("grow-sp"), tag("POW")]), lst("slist", "$sel.skills", skill)]),
        ]),
    ]


def detail_rows(rows):
    return [box("drow", [text("dl", l), text("dv", v)]) for l, v in rows]


def page_items():
    chip = button("kchip", [image("kchip-i", "$icon")], [{"set": {"kind": "{k}", "item": ""}}], classIf={"on": "$on"})
    row = button("irow", [icon("$icon", "$hasIcon"), name("iname"), text("iphys", "{phys}"),
                          text("iown", "{eq}/{count}", classIf={"worn": "$worn"})],
                 [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    pane = box("win dpane", [
        box("whead", [tag("{kindLabel}")]),
        box("dtop", [icon("$item.icon", "$item.icon", "dico"), name("dname", "n", "item.")]),
        *detail_rows([("PHYSICAL", "{item.phys}"), ("MAGICAL", "{item.mag}"), ("STR", "{item.str}"),
                      ("INT", "{item.int}"), ("AGI", "{item.agi}")]),
        box("drow", [text("dl", "ELEMENT"), box("eldot", bindStyle={"background-color": "{item.elemColor}"}),
                     text("dv", "{item.elem}")]),
        box("drow", [text("dl", "EQP/ALL"), text("dv", "{item.owned}")]),
        tag("EQUIPPED BY", "sub"),
        text("dwho", "{item.who}"),
    ], visibleIf="$item.has")
    return [
        box("kchips", [lst("kchips-l", "$kinds", chip)]),
        box("split", [
            box("win list", [
                box("whead", [tag("{kindLabel}"), box("grow-sp"), tag("PHYSICAL"), tag("EQP./ALL")]),
                lst("ilist", "$items", row),
                box("empty", [text("empty-t", "Nothing of this kind")], visibleIf="$itemsEmpty"),
            ]),
            pane,
        ]),
    ]


def page_spells():
    row = button("irow", [box("sdot", bindStyle={"background-color": "{color}"}), name("iname"), text("iphys", "{pow}"),
                          text("iown", "{eq}/{count}", classIf={"worn": "$worn"})],
                 [{"set": {"spell": "{id}"}}], classIf={"on": "$on"})
    pane = box("win dpane", [
        box("whead", [tag("SPELLBOOK")]),
        box("dtop", [box("sdot big", bindStyle={"background-color": "{spell.color}"}), name("dname", "n", "spell.")]),
        *detail_rows([("POW", "{spell.pow}"), ("ELEMENT", "{spell.elem}"), ("EQP/ALL", "{spell.owned}")]),
        tag("KNOWN BY", "sub"),
        text("dwho", "{spell.who}"),
    ], visibleIf="$spell.has")
    return [
        box("split", [
            box("win list", [
                box("whead", [tag("SPELL"), text("wh-v", "{spellCount}"), box("grow-sp"), tag("POW"), tag("EQP./ALL")]),
                lst("ilist", "$spells", row),
            ]),
            pane,
        ]),
    ]


def page_supply():
    slot = button("pslot", [icon("$icon", "$hasIcon", "pico"), box("pbadge", [text("pbadge-t", "{count}")])],
                  [{"set": {"supply": "{id}"}}], classIf={"on": "$on"})
    return [
        box("win bar-top", [
            box("dtop grow", [icon("$sup.icon", "$sup.icon", "dico"), name("dname", "n", "sup.")]),
            box("st-cell", [tag("STOCK"), text("st-v", "{sup.count}")]),
        ], visibleIf="$sup.has"),
        box("win fill", [
            box("whead", [tag("SUPPLY"), text("wh-v", "{supplyKinds}")]),
            lst("pgrid", "$supplies", slot),
        ]),
    ]


def page_map():
    """MAP: the world map of Lodis as the game draws it (copied off the screen the last time it was up), every town and
    castle the army can go to, the army's place lit as in the game; tap a place for its name."""
    node = button("wnode", [image("wnode-i", "$img")], [{"set": {"node": "{node}"}}],
                  classIf={"on": "$on", "here": "$here"}, bindStyle={"left": "{x}%", "top": "{y}%"})
    return [
        box("win fill mapwin", [
            box("whead", [tag("WORLD MAP"), name("wm-sel", "n", "selName."), box("grow-sp"),
                          dict(tag("HERE", "wm-here"), visibleIf="$selHere")]),
            box("wm-zoom", [
                box("wm-stage", [image("wm-img", "$wmImg"), lst("wm-nodes", "$wmNodes", node)], visibleIf="$hasWm"),
                text("wm-note", "Open the world map once: the pack copies it from the screen.", visibleIf="$noWm"),
            ], zoom={"min": 1, "max": 3, "state": "mapZoom"}),
        ]),
    ]


PAGES = [("army", "ARMY", page_army), ("unit", "UNIT", page_unit), ("items", "ITEMS", page_items),
         ("spells", "SPELLS", page_spells), ("supply", "SUPPLY", page_supply), ("map", "MAP", page_map)]


def tabbar():
    """The game's selection by light: idle tabs are dimmed parchment, the open one is lit with a dark ink edge."""
    tabs = [button("ntab", [text("ntab-t", label)], [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("win wcard", [
        tag("OGRE BATTLE SAGA"),
        text("w1", "Tactics Ogre"),
        text("w2", "The Knight of Lodis"),
        text("w3", "Load a save to see your army"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
