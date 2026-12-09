"""Writes layout.json: the companion built from Battle Network 3's PET screens (art/ref/), redesigned 2026-12-06 to the
bento mockup (art/mockup-v2.png): cream windows with the orange frame, dark slate windows with the grey frame, game
sprites on every page, the series' tab bar.

    python3 art/layout.py        (from the pack folder)

2026-12-07: Blue and White in one pack; Navi Cust and More pages, folder EQUIP / SET REG, Library tabs.
The slots where the game shows a character carry the pack's own emblem (art/ui.py), no character art.
The layout before the redesign is kept in art/layout.base.py.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bnmap  # noqa: E402  the MAP page body, shared by the Battle Network packs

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


EMBLEM = "asset:ui/emblem.png"


def head(title, pill=None, right="{zenny}"):
    kids = [text("head-title", title)]
    if pill:
        kids.append(box("pill", [text("pill-t", pill)]))
    kids.append(text("head-right", right))
    return box("head", kids)


def tag(t, cls=""):
    return text("tag " + cls, t)


def cur():
    return box("cur", [])


def card(p, extra=()):
    """Chip card: picture, name, code + attack, text, then stars / MB, then any buttons."""
    bar = [box("card-badge", [text("card-badge-t", "{%s.code}" % p)], visibleIf="$%s.code" % p),
           text("card-no", "No.{%s.no}" % p, visibleIf="$%s.no" % p),
           text("card-atk", "{%s.atkText}" % p)]
    return box("cwin card", [
        box("artbox", [image("art", "$%s.picture" % p)]),
        text("card-name", "{%s.name}" % p),
        box("card-bar", bar),
        text("card-desc", "{%s.desc}" % p),
        text("card-meta", "{%s.stars}  {%s.mb}MB" % (p, p)),
        *extra])


def tabbtn(cls, label, set_, on, extra=(), **kw):
    return button(cls, [text("ft-t", label), *extra], [{"set": set_}], classIf={"on": "$" + on}, **kw)


def page_folder():
    row = button("r2 frow", [
        image("row-icon", "$icon", visibleIf="$icon"),
        text("row-name", "{name}"),
        box("regm", [text("regm-t", "REG")], visibleIf="$reg"),
        text("row-code", "{code}"),
        text("row-atk", "{atkText}"),
    ], [{"set": {"slot": "{slot}"}}], classIf={"sel": "$on"})
    tabs = []
    for label, n, vis in (("Fldr1", 1, None), ("Fldr2", 2, "$hasF2"), ("Extra", 3, "$hasF3")):
        kw = {"visibleIf": vis} if vis else {}
        mark = box("emark", [text("emark-t", "E")], visibleIf="$f%deq" % n)
        tabs.append(tabbtn("ft", label, {"folder": n, "slot": 0}, "f%don" % n, [mark], **kw))
    acts = box("cacts", [
        button("act", [text("act-t", "SET REG")], [{"call": "setReg", "args": ["{fno}", "{chip.slot}"]}], visibleIf="$canReg"),
        button("act", [text("act-t", "EQUIP")], [{"call": "equipFolder", "args": ["{fno}"]}], visibleIf="$canEquip"),
    ])
    return [
        head("Chip Folder", "{folderCount} / 30"),
        box("body", [
            box("col-card", [card("chip", [box("fill", []), acts])]),
            box("col-r", [box("ftabs", tabs), box("cwin listw", [lst("rows", "$folder", row)])]),
        ]),
    ]


def page_library():
    row = button("r2 lrow", [
        text("lrow-no", "{no}"),
        image("row-icon", "$icon", visibleIf="$hasIcon"),
        text("row-name", "{name}"),
        text("lrow-stars", "{stars}"),
    ], [{"set": {"lib": "{id}"}}], classIf={"sel": "$on", "unseen": "$unseen"})
    tabs = [tabbtn("ft", label, {"libTab": n, "lib": 0}, "lt%d" % n)
            for n, label in enumerate(("Standard", "Mega", "Giga", "P.A."), 1)]
    return [
        head("Library", "{libSeen}/{libTotal}"),
        box("body", [
            box("col-card", [card("lchip")], visibleIf="$hasLchip"),
            box("col-card", [box("cwin card nocard", [image("emblem", EMBLEM), text("empty-t", "No chip data")])],
                visibleIf="$noLchip"),
            box("col-r", [box("ftabs", tabs), box("cwin listw", [lst("rows", "$library", row)])]),
        ]),
    ]


def kv(k, v):
    return box("kv", [text("kv-k", k), text("kv-v", v)])


def element():
    return box("st-el", [box("r-el", [], bindStyle={"background-color": "{styleColor}"}), text("st-elt", "{styleElem}")])


def page_megaman():
    return [
        head("MegaMan", None),
        box("body mmbody", [
            box("mm-top", [
                box("dwin navi-card", [image("emblem", EMBLEM),
                                       box("hpline", [text("hpv", "{hp}"), text("hpm", "/ {hpMax}")]),
                                       text("navi-style", "{style}")]),
                box("col-r", [
                    box("cwin buster", [tag("MEGA BUSTER"), kv("Attack", "LV {atkLv}"), kv("Speed", "LV {spdLv}"),
                                        kv("Charge", "LV {chgLv}")]),
                    box("cwin powers", [tag("POWER-UPS"), box("pw-row", [
                        box("pw", [text("pw-v", "{%s}" % k), text("pw-k", n)])
                        for k, n in (("hpMem", "HPMem"), ("regUp", "RegUP"), ("subMax", "SubMax"))])]),
                ]),
            ]),
            box("mm-bot", [
                box("dwin stylew2", [tag("STYLE"), text("st-name", "{style}"), element()]),
                button("bigbtn", [text("bigbtn-t", "NAVI CUST >")], [{"navigate": "navicust"}]),
            ]),
        ]),
    ]


def page_navicust():
    cell = box("nc-cell", [], bindStyle={"background-color": "{color}"}, classIf={"on": "$on"})
    part = button("r2 ncrow", [box("nc-sw", [], bindStyle={"background-color": "{color}"}), text("row-name", "{name}")],
                  [{"set": {"ncp": "{n}"}}], classIf={"sel": "$on"})
    return [
        head("Navi Cust", "{ncCount}"),
        box("body", [
            box("dwin mapw", [tag("MEMORY MAP"),
                              box("nc-board", [lst("nc-grid", "$cells", cell), box("nc-line", [])]),
                              text("nc-note", "Colours here are not the game's.")]),
            box("col-r", [
                box("cwin listw", [lst("rows", "$parts", part),
                                   box("empty", [text("empty-t", "No programs installed.")], visibleIf="$noPart")]),
                box("cwin ncinfo", [text("it-name", "{part.name}", visibleIf="$hasPart"),
                                    text("nc-info", "{part.blocks} blocks", visibleIf="$hasPart"),
                                    text("nc-info", "{part.line}", visibleIf="$hasPart"),
                                    box("fill", []),
                                    button("act back", [text("act-t", "< MEGAMAN")], [{"navigate": "megaman"}])]),
            ]),
        ]),
    ]


def page_mail():
    row = button("r2 mrow2", [
        image("mail-face", EMBLEM),
        box("mail-two", [text("mrow-from", "{sender}"), text("mrow-sub", "{subject}")]),
    ], [{"set": {"mail": "{id}"}}], classIf={"sel": "$on"})
    return [
        head("E-mail", "{mailCount}"),
        box("body", [
            box("cwin listw", [lst("rows", "$mails", row), box("empty", [text("empty-t", "No mail yet.")], visibleIf="$noMail")]),
            box("cwin reader", [
                tag("HEADER"), image("emblem", EMBLEM),
                tag("FROM", "t2"), text("rd-from", "{mail.sender}"),
                tag("TO", "t2"), text("rd-to", "{mail.to}"),
                tag("SUBJECT", "t2"), text("rd-sub wrap", "{mail.subject}"),
                box("fill", []), text("rd-no", "No.{mail.no}"),
            ], visibleIf="$mail.subject"),
        ]),
    ]


def page_items():
    item = button("r2 ir2", [text("row-name", "{name}"), text("irow-n", "{count}")], [{"set": {"item": "{id}"}}],
                  classIf={"sel": "$on"})
    tabs = [tabbtn("ft", "SubChip", {"itemTab": "sub", "item": -1}, "subTab"),
            tabbtn("ft", "Key Item", {"itemTab": "key", "item": -1}, "keyTab")]
    return [
        head("Items", "Max {subMax} each"),
        box("ibar", [box("ftabs itabs", tabs), text("ihp", "HP {hp} / {hpMax}")]),
        box("body", [
            box("cwin listw", [lst("rows", "$items", item),
                               box("empty", [text("empty-t", "{noText}")], visibleIf="$noItems")]),
            box("cwin reader", [
                text("it-name", "{sel.name}"),
                text("it-big", "{sel.big}", visibleIf="$sel.big"),
                text("it-desc", "{sel.desc}"), box("fill", []),
                button("usebtn", [text("usebtn-t", "USE")], [{"call": "useSub", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
                text("id-full", "HP is full!", visibleIf="$sel.full"),
            ], visibleIf="$hasSel"),
        ]),
    ]


def page_more():
    cell = box("mini-cell", [], bindStyle={"background-color": "{color}"})
    return [
        head("More", None),
        box("body mmbody", [
            box("mm-top", [
                button("tile wide", [lst("mini-grid", "$cells", cell), text("tile-t", "NAVI CUST")], [{"navigate": "navicust"}]),
                button("tile narrow", [image("tile-map", "$map.img", visibleIf="$hasMap"), text("tile-t", "MAP")], [{"navigate": "map"}]),
            ]),
            box("mm-bot more-bot", [
                button("tile narrow", [text("tile-v", "{style}"), element(), text("tile-t", "STYLE")], [{"navigate": "megaman"}]),
                box("cwin wallet", [tag("WALLET"), box("wal", [text("wal-k", "Zenny"), text("wal-v", "{zenny}")]),
                                    box("wal", [text("wal-k", "BugFrag"), text("wal-v", "{bugfrag}")])]),
            ]),
        ]),
    ]


def page_map():
    """MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (main.lua, NOTES.md "Map")."""
    return [head("Map", None), bnmap.map_body()]


def setrow(label, caption, value, on_click):
    return button("setrow", [box("set-text", [text("set-l", label), text("set-c", caption)]), text("set-v", value)], on_click)


def page_settings():
    return [
        head("Settings", None),
        box("cwin setwin", [
            setrow("GAME CHANGES", "Lets this pack use SubChips, equip a folder and set the REG chip.",
                   "{_writePermLabel}", [{"call": "writePermission", "args": ["toggle"]}]),
            setrow("ALERTS", "A banner for new mail and new chip data.", "{alertsLabel}", [{"set": {"alerts": "{alertsNext}"}}]),
        ]),
    ]


PAGES = [("folder", "Folder", page_folder), ("library", "Library", page_library), ("megaman", "MegaMan", page_megaman),
         ("mail", "E-mail", page_mail), ("items", "Items", page_items), ("more", "More", page_more)]
SUBPAGES = [("navicust", page_navicust), ("map", page_map), ("settings", page_settings)]


def tabbar():
    """Battle Network 1's tab bar, kept for the series (user, 2026-12-01): the slate menu panel with an orange top edge,
    cream words, the open page in yellow behind the green cursor (the cursor's space is kept on every tab)."""
    tabs = [button("ntab", [image("ncur", "asset:ui/cursor-green.png", classIf={"on": "$nav_" + pid}), text("ntab-t", label)],
                   [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    """Two centred lines and OPEN, no box (ui-principle, waiting screen)."""
    return box("waiting", [box("wt", [
        text("wt-title", "MEGA MAN BATTLE NETWORK 3"),
        text("wt-sub", "GBA Duo companion pack"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    pages += [{"name": pid, "child": box("page " + pid, fn())} for pid, fn in SUBPAGES]
    alerts = [button("alert", [text("alert-t", "{alertText}")], [{"navigate": "mail"}], visibleIf="$alertMail"),
              button("alert", [text("alert-t", "{alertText}")], [{"navigate": "library"}], visibleIf="$alertLib")]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, *alerts, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
