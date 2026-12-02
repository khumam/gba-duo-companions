"""Writes layout.json: the companion built from Battle Network 2's PET screens (art/ref/, 2026-12-01).

    python3 art/layout.py        (from the pack folder)

The PET's look: a dark slate backdrop with a fine grid, a slate title bar with cream lettering centred
("Folder1", "Library", "MegaMan.exe"), cream list windows with alternate rows a shade darker, the green arrow
cursor on the chosen row, chip rows as icon + name + element + code + MB, an orange tag on the title bar
(the Library's "PA.Memo"), and a cream note window under the list. Pages follow the PET menu: Folder, Library,
MegaMan, Mail, Key Items (Subchips sit with Key Items). Read-only, so no gear.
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


CURSOR = "asset:ui/cursor.png"


def title(t, tag=None):
    right = [box("otag", [text("otag-t", tag)])] if tag else []
    return box("titlebar", [box("tb-side"), text("tb-t", t), box("tb-side r", right)])


def cur():
    return box("cur", [image("cur-i", CURSOR, visibleIf="$on")])


def card(prefix):
    """The chip card left of the list: name, the chip's picture, element + code / number + attack, then its text."""
    p = prefix
    return box("ccard", [
        box("cwin", [
            text("c-name", "{%s.name}" % p),
            box("c-pic", [image("c-pic-i", "$%s.picture" % p)]),
            box("c-row", [
                box("c-el", [text("c-el-t", "{%s.elem}" % p)], bindStyle={"background-color": "{%s.elemColor}" % p}),
                text("c-code", "{%s.code}" % p, visibleIf="$%s.code" % p),
                text("c-no", "No.{%s.no}" % p, visibleIf="$%s.no" % p),
                box("grow"),
                text("c-atk", "{%s.atkText}" % p),
            ]),
        ]),
        box("note c-desc", [text("note-t", "{%s.desc}" % p)]),
        box("c-meta", [text("c-stars", "{%s.stars}" % p), box("grow"), text("c-mb", "{%s.mb}MB" % p),
                       text("c-pack", "Pack x{%s.packN}" % p)]),
    ])


def page_folder():
    row = button("crow", [
        cur(),
        box("ico", [image("ico-i", "$icon", visibleIf="$icon")]),
        text("r-name", "{name}"),
        box("r-el", bindStyle={"background-color": "{elemColor}"}),
        text("r-code", "{code}"),
        text("r-mb", "{mb}"),
    ], [{"set": {"slot": "{slot}"}}], classIf={"on": "$on", "odd": "$odd"})
    return [
        title("Folder{folderNo}", tag="{zenny}"),
        box("split", [
            box("lcol", [
                box("fpick", [
                    button("fbtn", [text("fbtn-t", "Fldr1"), box("emark", [text("emark-t", "E")], visibleIf="$f1eq")],
                           [{"set": {"folder": 0, "slot": 0}}], classIf={"on": "$f1on"}),
                    button("fbtn", [text("fbtn-t", "Fldr2"), box("emark", [text("emark-t", "E")], visibleIf="$f2eq")],
                           [{"set": {"folder": 1, "slot": 0}}], classIf={"on": "$f2on"}),
                ]),
                card("chip"),
            ]),
            box("win list", [lst("rows", "$folder", row)]),
        ]),
    ]


def page_library():
    row = button("crow", [
        cur(),
        text("r-no", "{no}"),
        box("ico", [image("ico-i", "$icon", visibleIf="$hasIcon")]),
        text("r-name", "{name}"),
        text("r-stars", "{stars}"),
        text("r-cnt", "{count}"),
    ], [{"set": {"lib": "{id}"}}], classIf={"on": "$on", "odd": "$odd", "unseen": "$unseen"})
    return [
        title("Library", tag="{libSeen}/{libTotal}"),
        box("split", [
            box("lcol", [card("lchip")], visibleIf="$hasLchip"),
            box("win list", [lst("rows", "$library", row)]),
        ]),
    ]


def page_megaman():
    pip = box("pip", classIf={"on": "$on"})
    stat = box("pw", [box("pw-dot"), text("pw-l", "{label}"), lst("pips", "$pips", pip)])
    style = box("st-row", [cur(), text("st-n", "{name}"), text("st-v", "{v}")], classIf={"on": "$on"})
    return [
        title("MegaMan.exe", tag="HP {hp}"),
        box("mm", [
            box("mm-l", [
                box("hpwin", [text("hp-t", "{hp}/ {hpMax}")]),
                box("win stylewin", [
                    box("wh", [text("wh-t", "STYLE")]),
                    box("st-cur", [text("st-name", "{style}"), text("st-ver", "{styleV}")]),
                    box("st-el", [box("r-el", bindStyle={"background-color": "{styleColor}"}), text("st-elt", "{styleElem}")]),
                    box("wh sub", [text("wh-t", "LEARNED")]),
                    lst("st-list", "$styles", style),
                ]),
            ]),
            box("mm-r", [
                box("pwwin", [lst("pws", "$power", stat)]),
                box("win netwin", [
                    box("wh", [text("wh-t", "NETWORK")]),
                    box("kv", [text("k", "Chips:"), text("v", "{packTotal}")]),
                    box("kv", [text("k", "Zenny:"), text("v", "{zenny}")]),
                ]),
            ]),
        ]),
    ]


def page_mail():
    row = button("mrow", [cur(), text("m-from", "{sender}"), text("m-subj", "{subject}")], [{"set": {"mail": "{id}"}}],
                 classIf={"odd": "$odd", "on": "$on"})
    return [
        title("Mail", tag="{mailCount}"),
        box("win fill", [lst("mrows", "$mails", row),
                         box("empty", [text("note-t", "No mail yet.")], visibleIf="$noMail")]),
        box("note mhead", [box("mh-row", [text("mh-l", "FROM"), text("mh-v", "{mail.sender}"), box("grow"), text("mh-n", "No.{mail.no}")]),
                           box("mh-row", [text("mh-l", "SUBJ."), text("mh-s", "{mail.subject}")])], visibleIf="$mail.subject"),
    ]


def page_items():
    item = button("irow", [cur(), text("i-name", "{name}")], [{"set": {"item": "{id}"}}],
                  classIf={"on": "$on"})
    sub = button("irow sub", [cur(), text("i-name", "{name}"), box("grow"), text("i-cnt", "{count}")],
                 [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    return [
        title("Key Items", tag="{itemCount}"),
        box("win fill", [
            box("wh", [text("wh-t", "SUBCHIPS")], visibleIf="$hasSubs"),
            lst("subgrid", "$subchips", sub, visibleIf="$hasSubs"),
            box("wh", [text("wh-t", "KEY ITEMS")]),
            lst("igrid", "$items", item),
        ]),
        box("note desc", [
            text("note-t grow", "{sel.desc}"),
            button("usebtn", [text("usebtn-t", "USE")], [{"call": "useSub", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
            text("id-full", "HP is full!", visibleIf="$sel.full"),
        ]),
    ]


def page_map():
    """MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (main.lua, NOTES.md "Map")."""
    return [title("Map"), bnmap.map_body()]


def page_settings():
    return [
        title("Settings"),
        box("win fill setwin", [
            button("setrow", [box("set-text", [text("set-l", "GAME CHANGES"),
                                               text("set-c", "Lets this pack use MiniEnrg and FullEnrg from the Items page, as the Subchips menu does.")]),
                              text("set-v", "{_writePermLabel}")], {"call": "writePermission", "args": ["toggle"]}),
        ]),
    ]


PAGES = [("folder", "Folder", page_folder), ("library", "Library", page_library), ("megaman", "MegaMan", page_megaman),
         ("mail", "Mail", page_mail), ("items", "Items", page_items), ("map", "Map", page_map)]


def tabbar():
    """Battle Network 1's tab bar, kept for the series (user, 2026-12-01): the slate menu panel with an orange top edge,
    cream words, the open page in yellow behind the green cursor (the cursor's space is kept on every tab)."""
    tabs = [button("ntab", [image("ncur", "asset:ui/cursor-green.png", classIf={"on": "$nav_" + pid}), text("ntab-t", label)],
                   [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("wcard", [
        box("titlebar", [box("tb-side"), text("tb-t", "PET"), box("tb-side r")]),
        box("wbody", [
            text("w1", "MEGA MAN"),
            text("w2", "Battle Network 2"),
            text("note-t", "Load a save to see your PET."),
            button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
        ]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    pages.append({"name": "settings", "child": box("page settings", page_settings())})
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
