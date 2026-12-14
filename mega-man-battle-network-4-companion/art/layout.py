"""Writes layout.json from the approved mockup (2026-12-07): Battle Network 4's PET colours (Red Sun's red; Blue Moon
gets its own purple through the root class "bm"), the game's menu pages in the series' tab bar.

    python3 art/layout.py        (from the pack folder)

Left out: Comm. and Save (the game's own business) and the map (its field layers are 8bpp, which the app can't draw).
Slots where the game shows a character carry the pack's own emblem (art/ui.py).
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


EMBLEM = "$emblem"   # the version's own mark, from main.lua


def head(title, pill=None, right="{zenny}"):
    kids = [text("head-title", title)]
    if pill:
        kids.append(box("pill", [text("pill-t", pill)]))
    if right:
        kids.append(text("head-right", right))
    return box("head", kids)


def tag(t):
    return text("tag", t)


def empty(t, show):
    return box("empty", [text("empty-t", t)], visibleIf=show)


def act(label, on_click, **kw):
    return button("act", [text("act-t", label)], on_click, **kw)


def card(p, mid, extra=()):
    """Chip card: picture, name, code + attack, a line, the game's description, then any buttons."""
    return box("panel card", [
        box("artbox", [image("art", "$%s.picture" % p, visibleIf="$%s.picture" % p)]),
        text("card-name", "{%s.name}" % p),
        box("card-bar", mid),
        text("card-line", "{%s.line}" % p) if p != "lchip" else text("card-line", "{lchip.codes}"),
        text("card-desc", "{%s.desc}" % p),
        box("grow", []),
        *extra])


def codebar(p):
    return [text("card-code", "{%s.code}" % p), text("card-atk", "{%s.atkText}" % p)]


def tab(label, set_, on, sub=None, mark=None, **kw):
    kids = [text("ft-t", label)]
    if sub:
        kids.append(text("ft-s", sub))
    row = box("ft-in", kids + ([mark] if mark else []))
    return button("ft" + (" two" if sub else ""), [box("ft-col", kids)] if sub else [row], [{"set": set_}],
                  classIf={"on": "$" + on}, **kw)


def page_folder():
    row = button("row", [
        image("row-icon", "$icon", visibleIf="$icon"),
        text("row-name", "{name}"),
        box("regm", [text("regm-t", "REG")], visibleIf="$reg"),
        text("row-code", "{code}"),
        text("row-num", "{mbText}"),
    ], [{"set": {"slot": "{slot}"}}], classIf={"sel": "$on"})
    tabs = []
    for label, n, vis in (("Fldr1", 1, None), ("Fldr2", 2, "$hasF2"), ("Xfolder", 3, "$hasF3")):
        kw = {"visibleIf": vis} if vis else {}
        tabs.append(tab(label, {"folder": n, "slot": 0}, "f%don" % n,
                        mark=box("emark", [text("emark-t", "E")], visibleIf="$f%deq" % n), **kw))
    tabs.append(button("ft", [text("ft-t", "PACK >")], [{"navigate": "pack"}]))
    acts = [act("SET REG", [{"call": "setReg", "args": ["{fno}", "{slotNo}"]}], visibleIf="$canReg"),
            act("USE FOLDER", [{"call": "equipFolder", "args": ["{fno}"]}], visibleIf="$canEquip"),
            text("card-hint", "Close the game's menu to change.", visibleIf="$menuOpen")]
    return [
        head("Chip Folder", "{folderCount}"),
        box("body", [
            box("col-card", [card("chip", codebar("chip"), acts)]),
            box("col-r", [
                box("ftabs", tabs),
                box("panel listw", [lst("rows", "$folder", row),
                                    box("limits", [text("lim", "Reg.Mem {regMem}MB"), text("lim", "MegaChip {megaMax}"),
                                                   text("lim", "GigaChip {gigaMax}")])]),
            ]),
        ]),
    ]


def page_pack():
    row = button("row", [
        image("row-icon", "$icon", visibleIf="$icon"),
        text("row-name", "{name}"),
        text("row-code", "{code}"),
        text("row-num", "{count}"),
    ], [{"set": {"pack": "{key}"}}], classIf={"sel": "$on"})
    tabs = [tab(label, {"sort": key, "pack": -1}, "so_" + key)
            for label, key in (("ID", "id"), ("ABC", "abc"), ("Code", "code"), ("Atk", "atk"), ("MB", "mb"), ("Qty", "qty"))]
    return [
        head("Chip Pack", "{packTotal} chips"),
        box("body", [
            box("col-card", [card("pchip", codebar("pchip"), [act("< FOLDER", [{"navigate": "folder"}])])]),
            box("col-r", [
                box("ftabs", tabs),
                box("panel listw", [lst("rows", "$pack", row), empty("The pack is empty.", "$noPack"),
                                    text("more-t", "{packMore}", visibleIf="$packMore")]),
            ]),
        ]),
    ]


def page_library():
    row = button("row", [
        text("row-no", "{no}", visibleIf="$no"),
        image("row-icon", "$icon", visibleIf="$hasIcon"),
        text("row-name", "{name}"),
        text("row-stars", "{stars}"),
    ], [{"set": {"lib": "{id}"}}], classIf={"sel": "$on", "unseen": "$unseen"})
    tabs = [tab(label, {"libTab": n, "lib": 0}, "lt%d" % n, sub="{lc%d}" % n)
            for n, label in enumerate(("Standard", "Mega", "Giga", "Secret"), 1)]
    mid = [text("card-code", "No.{lchip.no}", visibleIf="$lchip.no"), text("card-atk", "{lchip.atkText}")]
    return [
        head("Library", "{libCount}"),
        box("body", [
            box("col-card", [card("lchip", mid)], visibleIf="$hasLchip"),
            box("col-card", [box("panel card nocard", [image("emblem", EMBLEM), text("empty-t", "No chip data")])],
                visibleIf="$noLchip"),
            box("col-r", [box("ftabs tall", tabs),
                          box("panel listw", [lst("rows", "$library", row), empty("Nothing found yet.", "$noLib")])]),
        ]),
    ]


def kv(k, v):
    return box("kv", [text("kv-k", k), text("kv-v", v)])


def page_megaman():
    prog = box("prog", [box("sw", [], bindStyle={"background-color": "{color}"}), text("prog-t", "{name}")])
    return [
        head("MegaMan"),
        box("body stack", [
            box("mm-top", [
                box("dark navi", [image("emblem", EMBLEM), text("hpv", "{hp} / {hpMax}"), text("navi-n", "MegaMan")]),
                box("grow col", [
                    box("panel buster", [tag("MEGA BUSTER"), kv("Attack", "LV {atkLv}"), kv("Speed", "LV {spdLv}"),
                                         kv("Charge", "LV {chgLv}"), kv("Charge shot", "{chargeShot}")]),
                    box("panel limitw", [tag("FOLDER LIMITS"), box("pw-row", [
                        box("pw", [text("pw-v", v), text("pw-k", n)])
                        for v, n in (("{regMem}MB", "Reg.Mem"), ("{megaMax}", "Mega"), ("{gigaMax}", "Giga"))])]),
                ]),
            ]),
            box("mm-bot", [
                box("panel progw", [tag("PROGRAMS {ncCount}"), lst("progs", "$partsTop", prog), empty("None installed.", "$noPart")]),
                button("big go", [text("big-t", "NAVI CUST >")], [{"navigate": "navicust"}]),
                button("big red", [text("big-w", "RECORDS >")], [{"navigate": "records"}]),
            ]),
        ]),
    ]


def page_navicust():
    cell = box("nc-cell", [], bindStyle={"background-color": "{color}"}, classIf={"on": "$on"})
    part = button("row slim", [box("sw", [], bindStyle={"background-color": "{color}"}), text("row-name", "{name}")],
                  [{"set": {"ncp": "{n}"}}], classIf={"sel": "$on"})
    return [
        head("Navi Cust", "{ncCount}"),
        box("body", [
            box("dark ncw", [box("nc-board", [lst("nc-grid", "$cells", cell), box("nc-line", [])]),
                             text("nc-note", "The black bar is the command line.")]),
            box("col-r", [
                box("panel listw", [lst("rows", "$parts", part), empty("No programs installed.", "$noPart")]),
                box("panel ncinfo", [tag("INFORMATION"), text("nc-desc", "{part.desc}", visibleIf="$hasPart"),
                                     text("nc-sub", "{part.info}", visibleIf="$hasPart"), box("grow", []),
                                     act("< MEGAMAN", [{"navigate": "megaman"}])]),
            ]),
        ]),
    ]


def page_records():
    row = box("rec", [text("rec-n", "{name}"), text("rec-my", "{mine}"), text("rec-rs", "{rs}"), text("rec-atk", "{atk}")])
    heads = box("rec hdr", [text("rec-n", "NAVI"), text("rec-my", "MY RECORD"), text("rec-rs", "{recHead}"),
                            text("rec-atk", "ATK")])
    return [
        head("Delete Time", "{recCount}"),
        box("body stack", [
            box("panel listw", [heads, lst("rows", "$records", row), empty("No records yet.", "$noRecords"),
                                act("< MEGAMAN", [{"navigate": "megaman"}])]),
        ]),
    ]


def page_mail():
    row = button("row mail", [
        image("mail-face", EMBLEM),
        box("mail-two", [text("mail-from", "{no}  {sender}"), text("mail-sub", "{subject}")]),
    ], [{"set": {"mail": "{id}"}}], classIf={"sel": "$on"})
    return [
        head("E-mail", "{mailCount}"),
        box("body", [
            box("panel listw mlist", [lst("rows", "$mails", row), empty("No mail yet.", "$noMail")]),
            box("col-r", [
                box("panel mhead", [tag("HEADER"), text("mh-v", "FROM  {mail.sender}"), text("mh-v", "TO  {mail.to}"),
                                    text("mh-s", "{mail.subject}")]),
                box("panel mbody", [tag("MESSAGE"), box("mscroll", [text("mb-t", "{mail.body}")])]),
            ], visibleIf="$hasMail"),
        ]),
    ]


def page_items():
    sub = button("sub", [
        box("sub-top", [text("sub-n", "{name}"), text("sub-c", "{count}")]),
        text("sub-d", "{desc}"),
    ], [{"set": {"item": "{id}"}}], classIf={"sel": "$on"})
    key = button("key", [text("key-n", "{name}")], [{"set": {"item": "{id}"}}], classIf={"sel": "$on"})
    tabs = [tab("SubChip", {"itemTab": "sub", "item": -1}, "subTab"),
            tab("Key Item", {"itemTab": "key", "item": -1}, "keyTab")]
    return [
        head("Items", "{subMem}"),
        box("ibar", [box("ftabs itabs", tabs), text("ihp", "HP {hp} / {hpMax}")]),
        box("body", [
            box("panel listw", [lst("rows", "$subs", sub), empty("No SubChips.", "$noSubs")]),
            box("panel side", [
                image("emblem", EMBLEM), text("side-n", "{sel.name}"), text("side-d", "{sel.desc}"), box("grow", []),
                button("use", [text("use-t", "USE")], [{"call": "useSub", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
                text("card-hint", "HP is full!", visibleIf="$sel.full"),
                text("card-hint", "Close the game's menu to use.", visibleIf="$sel.busy"),
            ], visibleIf="$hasSel"),
        ], visibleIf="$subTab"),
        box("body stack", [
            box("panel listw", [lst("keys", "$keys", key), empty("No key items.", "$noKeys")]),
            box("panel keyinfo", [tag("{sel.name}"), box("mscroll", [text("mb-t", "{sel.desc}")])], visibleIf="$hasSel"),
        ], visibleIf="$keyTab"),
    ]


def page_more():
    cell = box("mini-cell", [], bindStyle={"background-color": "{color}"})

    def wal(k, v):
        return box("wal", [text("wal-k", k), text("wal-v", v)])

    return [
        head("More", None, None),
        box("body stack", [
            box("mm-top", [
                button("tile wide", [lst("mini-grid", "$cells", cell), text("tile-t", "NAVI CUST")], [{"navigate": "navicust"}]),
                button("tile narrow", [image("tile-map", "$map.img", visibleIf="$hasMap"),
                                       text("tile-t", "MAP")], [{"navigate": "map"}]),
            ]),
            box("mm-bot more-bot", [
                button("tile rec", [tag("DELETE TIME"), text("tile-v", "{recTime}"), text("tile-n", "{recName}"),
                                    text("tile-s", "ALL RECORDS >")], [{"navigate": "records"}]),
                box("panel wallet", [wal("Zenny", "{zenny}"), wal("BugFrag", "{bugfrag}"), wal("Place", "{place}")]),
            ]),
        ]),
    ]


def page_map():
    """MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (main.lua, NOTES.md "Map")."""
    return [head("Map", None, None), map_body()]


def map_body():
    """The area as one picture: the GBA screen's frame off, a marker where Lan / MegaMan is, - / + zoom."""
    stage = box("map-stage", [
        image("map-img", "$map.img", classIf={"smooth": "$map.smooth"}),
        box("map-me", [], bindStyle={"left": "{map.meX}%", "top": "{map.meY}%"}),
    ], visibleIf="$hasMap", bindStyle={"width": "{map.boxW}px", "height": "{map.boxH}px", "background-color": "{map.backdrop}"})
    return box("map-win", [
        box("map-zoom", [stage,
                         text("map-note", "Walk around the field: the area you're in is drawn here.", visibleIf="$noMap"),
                         text("map-note", "Update GBA Duo (1.0.7 or newer) to see the map.", visibleIf="$mapFailed")],
            zoom={"min": 1, "max": 4, "state": "mapZoom"}),
        box("map-paused", [text("map-paused-t", "PET open: last map")], visibleIf="$mapPaused"),
        box("map-keys", [
            button("map-key", [text("map-key-t", "-")], {"zoom": "out", "state": "mapZoom"}),
            button("map-key", [text("map-key-t", "+")], {"zoom": "in", "state": "mapZoom"}),
        ]),
    ])


def setrow(label, caption, value, on_click):
    return button("setrow", [box("set-text", [text("set-l", label), text("set-c", caption)]), text("set-v", value)], on_click)


def page_settings():
    return [
        head("Settings", None, None),
        box("panel setwin", [
            setrow("GAME CHANGES", "Allow USE, USE FOLDER and SET REG.", "{_writePermLabel}",
                   [{"call": "writePermission", "args": ["toggle"]}]),
            setrow("ALERTS", "New mail and new chip data.", "{alertsLabel}", [{"set": {"alerts": "{alertsNext}"}}]),
        ]),
    ]


PAGES = [("folder", "Folder", page_folder), ("library", "Library", page_library), ("megaman", "MegaMan", page_megaman),
         ("mail", "E-mail", page_mail), ("items", "Items", page_items), ("more", "More", page_more)]
SUBPAGES = [("pack", page_pack), ("navicust", page_navicust), ("records", page_records), ("map", page_map), ("settings", page_settings)]


def tabbar():
    """The series' tab bar (Battle Network 1's): the open page in yellow behind the green cursor."""
    tabs = [button("ntab", [image("ncur", "asset:ui/cursor-green.png", classIf={"on": "$nav_" + pid}), text("ntab-t", label)],
                   [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("wt", [
        text("wt-title", "{title}"),
        text("wt-sub", "GBA Duo companion pack"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    pages += [{"name": pid, "child": box("page " + pid, fn())} for pid, fn in SUBPAGES]
    alerts = [button("alert", [text("alert-t", "{alertText}")], [{"navigate": "mail"}], visibleIf="$alertMail"),
              button("alert", [text("alert-t", "{alertText}")], [{"navigate": "library"}], visibleIf="$alertLib")]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, *alerts, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen", classIf={"bm": "$bm"})


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
