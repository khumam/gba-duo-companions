"""Writes layout.json for the Golden Sun companions (redesign 2026-11-30, ui-principle.md + PokeDaisy patterns).

    python3 art/layout.py        (from the pack folder; the same file is used by Golden Sun and The Lost Age)

The look is the game's own: black ground, steel-blue windows with a white frame, white text on a black shadow, the
pink selection bar. One accent (the pink): the selected member / tab / heading / value. Coins stay gold, as in the
game. Pages: PARTY (roster + the member's STATUS / ITEMS / PSYNERGY), DJINN, MAP, and Settings on the gear.
"""
import json
import os

from pixel_frames import decorate

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.basename(os.path.dirname(HERE))
SUBTITLE = "THE LOST AGE" if "lost-age" in PACK else "PARTY LINK"


def box(cls, children=(), **kw):
    n = {"type": "box", "class": cls, "children": list(children)}
    n.update(kw)
    return n


def text(cls, t, **kw):
    n = {"type": "text", "class": cls, "text": t}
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


def image(cls, src, **kw):
    n = {"type": "image", "class": cls, "src": src}
    n.update(kw)
    return n


def bar(cls, value, **kw):
    n = {"type": "bar", "class": cls, "value": value}
    n.update(kw)
    return n


def head(title, right=None):
    """A window's header line: the title, and a short value at the right."""
    kids = [text("wh-t", title), box("fill")]
    if right:
        kids.append(text("wh-v", right))
    return box("wh", kids)


# ---- PARTY --------------------------------------------------------------------------------------------------------

def page_party():
    member = button("mrow", [
        box("mr1", [text("mname", "{name}"), text("mlv", "L{level}")]),
        bar("hp mini", "$hp", classIf={"low": "$low"}),
        text("mhp", "{hp}/{maxHp}"),
    ], [{"set": {"member": "{@index}", "item": 0}}],
        classIf={"on": "$active", "down": "$down"})
    roster = box("win roster", [head("PARTY"), lst("mlist", "$members", member)])

    gauge = lambda key, cls, value, num: box("gauge", [
        text("gk", key), bar(cls, value, classIf={"low": "$m.low"} if cls == "hp" else {}), text("gv", num)])
    hero = box("hero", [
        box("portrait", [image("portrait-img", "$m.portrait", visibleIf="$m.hasPortrait"),
                         text("portrait-letter", "{m.initial}", visibleIf="$m.noPortrait")]),
        box("hero-main", [
            box("hero-top", [text("hname", "{m.name}"), text("hlv", "L{m.level}")]),
            text("hsub", "{m.sub}"),
            gauge("HP", "hp", "$m.hp", "{m.hp}/{m.maxHp}"),
            gauge("PP", "pp", "$m.pp", "{m.pp}/{m.maxPp}"),
        ]),
    ])
    tabs = box("subtabs", [
        button("st", [text("st-t", "STATUS")], [{"set": {"ptab": "status"}}], classIf={"on": "$ptStatus"}),
        button("st", [text("st-t", "ITEMS")], [{"set": {"ptab": "items"}}], classIf={"on": "$ptItems"}),
        button("st", [text("st-t", "PSYNERGY")], [{"set": {"ptab": "psy"}}], classIf={"on": "$ptPsy"}),
    ])
    row = lambda k, v, cls="": box("row", [text("rk", k), text("rv " + cls, v)])
    status = box("rows", [
        row("Attack", "{m.atk}"), row("Defense", "{m.def}"), row("Agility", "{m.agi}"),
        row("Luck", "{m.lck}"), row("Exp", "{m.exp}"), row("Coins", "{coins}", "gold"),
    ], visibleIf="$ptStatus")
    item = button("irow", [
        image("icon", "$icon", visibleIf="$hasIcon"),
        text("iname", "{name}"), text("iqty", "{qty}"), text("ieq", "E", visibleIf="$equipped"),
    ], [{"set": {"item": "{@index}"}}], classIf={"sel": "$selected", "broken": "$broken"})
    items = box("rows", [lst("ilist", "$m.items", item),
                         text("empty", "Nothing carried", visibleIf="$m.noItems")], visibleIf="$ptItems")
    spell = box("irow", [image("icon", "$icon"), text("iname", "{name}"), text("iqty", "{pp}")],
                classIf={"noicon": "$noIcon"})
    spells = box("rows", [lst("ilist", "$m.spells", spell),
                          text("empty", "No field Psynergy yet", visibleIf="$m.noSpells")], visibleIf="$ptPsy")
    detail = box("win detail", [hero, tabs, status, items, spells])
    return box("page two", [roster, detail])


# ---- DJINN --------------------------------------------------------------------------------------------------------

def page_djinn():
    djinn = box("drow", [box("ddot"), text("dname", "{name}"), text("dtag", "{holder}")],
                classIf={"locked": "$locked", "standby": "$standby"})
    col = box("dcol", [
        text("dhead", "{element}"),
        lst("dlist", "$djinn", djinn),
        box("fill"),
        box("dfoot", [text("dfk", "FOUND"), text("dfv", "{count}")]),
        box("dfoot", [text("dfset", "SET {setN}"), text("dfsb", "STBY {standbyN}")]),
    ], bindStyle={"--c": "{color}"})
    return box("page", [box("win full", [head("DJINN", "{djinnNote}"), lst("dcols", "$djinnCols", col)])])


# ---- MAP ----------------------------------------------------------------------------------------------------------

def page_map():
    frame = box("map-frame", [image("map-img", "$map.image"),
                              box("map-me", visibleIf="$map.hasMe", bindStyle={"left": "{map.mx}", "top": "{map.my}"})],
                visibleIf="$map.on", bindStyle={"aspect-ratio": "{map.ratio}"})
    off = box("note", [text("note-t", "No map here"),
                       text("note-s", "The area map shows in towns, dungeons and on the world map, not in menus or battles.")],
              visibleIf="$map.off")
    zoom = box("zoom", [
        button("zkey", [image("zoom-symbol", "asset:ui/zoom-out.png")], {"zoom": "out", "state": "mapZoom"}),
        button("zkey", [image("zoom-symbol", "asset:ui/zoom-in.png")], {"zoom": "in", "state": "mapZoom"}),
    ], visibleIf="$map.on")
    # map-stage takes pinch / drag and the - + keys (app 1.0.3+); the keys sit outside it so they keep their size
    stage = box("map-stage", [frame, off], zoom={"min": 1, "max": 4, "state": "mapZoom"})
    return box("page", [box("win full mapwin", [box("map-zw", [stage]), zoom])])


# ---- SETTINGS (the gear) --------------------------------------------------------------------------------------------

def page_settings():
    def setting(label, caption, value, call):
        return button("srow", [box("stext", [text("sl", label), text("sc", caption)]), text("sv", value)],
                      {"call": call, "args": ["toggle"]})
    return box("page", [box("win full", [
        head("SETTINGS"),
        text("sgroup", "DISPLAY"),
        setting("WIDE VIEW", "Paints the world beyond the frame. Tap again for extra wide.", "{_wideLabel}", "wideView"),
        setting("COLOR AMBIENT", "Richer colour: soft shadows, sunlit edges, drifting clouds.", "{_ambientLabel}", "ambientView"),
        box("fill"),
    ])])


# ---- frame ----------------------------------------------------------------------------------------------------------

def nav():
    tab = lambda label, page, flag: button("tab", [text("tab-t", label)], [{"set": {"page": page}}],
                                           classIf={"on": flag})
    return box("nav", [
        tab("PARTY", "party", "$navParty"),
        tab("DJINN", "djinn", "$navDjinn"),
        tab("MAP", "maps", "$navMaps"),
        button("tab gear", [image("gear-i", "asset:img/gear.png")], [{"set": {"page": "options"}}],
               classIf={"on": "$navOptions"}),
    ])


def waiting():
    return box("waiting", [box("boot win", [
        text("boot-title", "GOLDEN SUN"),
        text("boot-sub", SUBTITLE),
        box("boot-dots", [box("boot-dot venus"), box("boot-dot mercury"), box("boot-dot mars"), box("boot-dot jupiter")]),
        text("boot-pill", "GBA Duo companion pack"),
    ])], visibleIf="$waiting")


def build():
    pages = [
        {"name": "party", "child": page_party()},
        {"name": "djinn", "child": page_djinn()},
        {"name": "maps", "child": page_map()},
        {"name": "options", "child": page_settings()},
    ]
    stage = {"type": "pages", "class": "stage", "state": "page", "initial": "party", "pages": pages}
    return box("", [waiting(), box("main", [stage, nav()], visibleIf="$ready")], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    root = build()
    del root["class"]
    decorate(root)
    with open(out, "w") as f:
        json.dump(root, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("wrote", out)
