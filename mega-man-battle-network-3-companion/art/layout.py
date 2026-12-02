"""Writes layout.json: the companion built from Battle Network 3's PET screens (art/ref/, 2026-12-01).

    python3 art/layout.py        (from the pack folder)

The PET's look: a grey title strip with white capitals at the left ("CHIP FOLDER", "LIBRARY"), silver-grey panels with
white lettering outlined in near-black, the green arrow cursor on the chosen row, yellow MB figures, the orange
"EQUIPPED" tag, white "NAVIGATOR" message windows, and the MegaMan screen's dark grid with teal lines behind it all.
Pages follow the PET menu: Chip Folder, Library, MegaMan, E-mail, Key Item (SubChip sits with Key Item). The tab bar
is Battle Network 1's (user, 2026-12-01). Read-only, so no gear.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bnmap  # noqa: E402  the MAP page body, shared by the Battle Network packs

HERE = os.path.dirname(os.path.abspath(__file__))
CURSOR = "asset:ui/cursor.png"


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


def title(t, tag=None):
    right = [box("otag", [text("otag-t", tag)])] if tag else []
    return box("titlebar", [text("tb-t", t), box("grow"), *right])


def head(t):
    """The small dark label strip on a window: "NAVIGATOR", "HEADER", "MEGA BUSTER"."""
    return box("wh", [text("wh-t", t)])


def cur():
    return box("cur", [image("cur-i", CURSOR, visibleIf="$on")])


def card(p):
    return box("ccard", [
        box("cwin", [
            box("c-pic", [image("c-pic-i", "$%s.picture" % p)]),
            box("c-row", [
                text("c-code", "{%s.code}" % p, visibleIf="$%s.code" % p),
                text("c-no", "{%s.no}" % p, visibleIf="$%s.no" % p),
                box("c-el", bindStyle={"background-color": "{%s.elemColor}" % p}),
                box("grow"),
                text("c-atk", "{%s.atkText}" % p),
            ]),
        ]),
        box("navi c-desc", [head("{%s.name}" % p), text("navi-t", "{%s.desc}" % p)]),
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
    fbtn = lambda n, label: button("fbtn", [text("fbtn-t", label)], [{"set": {"folder": n, "slot": 0}}],
                                   classIf={"on": "$f%don" % n})
    return [
        title("CHIP FOLDER", tag="{zenny}"),
        box("fpick", [fbtn(1, "Fldr1"), fbtn(2, "Fldr2"), fbtn(3, "ApprFldr")]),
        box("split", [
            box("lcol", [card("chip")]),
            box("panel list", [box("ph", [text("ph-t", "{folderName}"), box("grow"), text("ph-mb", "{folderMb}MB")]),
                               lst("rows", "$folder", row)]),
        ]),
    ]


def page_library():
    row = button("crow", [
        cur(),
        text("r-no", "{no}"),
        box("ico", [image("ico-i", "$icon", visibleIf="$hasIcon")]),
        text("r-name", "{name}"),
        text("r-stars", "{stars}"),
    ], [{"set": {"lib": "{id}"}}], classIf={"on": "$on", "odd": "$odd", "unseen": "$unseen"})
    return [
        title("LIBRARY", tag="{libSeen}/{libTotal}"),
        box("split", [
            box("lcol", [card("lchip")], visibleIf="$hasLchip"),
            box("panel list", [lst("rows", "$library", row)]),
        ]),
    ]


def page_megaman():
    kv = lambda k, v: box("kv", [text("k", k), text("v", v)])
    return [
        title("MEGAMAN", tag="{zenny}"),
        box("mm", [
            box("mm-l", [
                box("hpwin", [text("hp-t", "{hp}/{hpMax}")]),
                box("panel stylewin", [
                    head("STYLE"),
                    text("st-name", "{style}"),
                    box("st-el", [box("r-el", bindStyle={"background-color": "{styleColor}"}), text("st-elt", "{styleElem}")]),
                ]),
            ]),
            box("mm-r", [
                box("panel", [
                    head("POWER-UPS"),
                    kv("HPMemory", "{hpMem}"),
                    kv("RegUP", "{regUp}"),
                    kv("SubMem", "{subMax}"),
                ]),
                box("panel", [
                    head("WALLET"),
                    kv("Zenny", "{zenny}"),
                    kv("BugFrag", "{bugfrag}"),
                ]),
            ]),
        ]),
    ]


def page_mail():
    row = button("mrow", [cur(), text("m-no", "{no}"), text("m-from", "{sender}"), text("m-subj", "{subject}")],
                 [{"set": {"mail": "{id}"}}], classIf={"odd": "$odd", "on": "$on"})
    hdr = box("navi mhead", [
        head("HEADER"),
        box("mh-row", [text("mh-l", "FROM"), text("mh-v", "{mail.sender}"), text("mh-l", "TO"), text("mh-v", "{mail.to}")]),
        box("mh-row", [text("mh-l", "SUBJECT"), text("mh-s", "{mail.subject}")]),
    ], visibleIf="$mail.subject")
    return [
        title("E-MAIL", tag="{mailCount}"),
        box("panel fill", [lst("mrows", "$mails", row),
                           box("empty", [text("navi-t", "No mail yet.")], visibleIf="$noMail")]),
        hdr,
    ]


def page_items():
    item = button("irow", [cur(), text("i-name", "{name}")], [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    sub = button("irow", [cur(), text("i-name", "{name}"), box("grow"), text("i-cnt", "{count}")],
                 [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    return [
        title("KEY ITEM", tag="{itemCount}"),
        box("panel fill", [
            head("SUB CHIP"),
            lst("subgrid", "$subchips", sub, visibleIf="$hasSubs"),
            head("KEY ITEM"),
            lst("igrid", "$items", item),
        ]),
        box("navi idesc", [
            head("{sel.name}"),
            box("id-row", [
                text("navi-t grow", "{sel.desc}"),
                button("usebtn", [text("usebtn-t", "USE")], [{"call": "useSub", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
                text("id-full", "HP is maxed out!", visibleIf="$sel.full"),
            ]),
        ]),
    ]


def page_map():
    """MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (main.lua, NOTES.md "Map")."""
    return [title("Map"), bnmap.map_body()]


def page_settings():
    return [
        title("SETTINGS"),
        box("panel fill setwin", [
            button("setrow", [box("set-text", [text("set-l", "GAME CHANGES"),
                                               text("set-c", "Lets this pack use MiniEnrg and FullEnrg from the Key Item page, as the SubChip menu does.")]),
                              text("set-v", "{_writePermLabel}")], {"call": "writePermission", "args": ["toggle"]}),
        ]),
    ]


PAGES = [("folder", "Folder", page_folder), ("library", "Library", page_library), ("megaman", "MegaMan", page_megaman),
         ("mail", "E-mail", page_mail), ("items", "Items", page_items), ("map", "Map", page_map)]


def tabbar():
    """Battle Network 1's tab bar (user, 2026-12-01): slate panel with an orange top edge, cream words, the open page
    in yellow behind the green cursor (its space kept on every tab)."""
    tabs = [button("ntab", [image("ncur", "asset:ui/cursor-green.png", classIf={"on": "$nav_" + pid}), text("ntab-t", label)],
                   [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("wcard", [
        box("titlebar", [text("tb-t", "PET")]),
        box("wbody", [
            text("w1", "MEGA MAN"),
            text("w2", "Battle Network 3 Blue"),
            text("navi-t", "Load a save to see your PET."),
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
