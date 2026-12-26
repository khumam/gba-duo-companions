"""Writes layout.json: the companion built from Battle Network 2/3's PET screens (art/ref/), redesigned 2026-12-06 to the
bento mockup (art/mockup-v2.png): cream windows with the orange frame, dark slate windows with the grey frame, game
sprites on every page, the series' tab bar.

    python3 art/layout.py        (from the pack folder; PACK below picks BN2 or BN3 wording and data)

The layout before the redesign is kept in art/layout.base.py.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bnmap  # noqa: E402  the MAP page body, shared by the Battle Network packs

PACK = 2          # 2 = Battle Network 2, 3 = Battle Network 3 Blue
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


FACE = "asset:ui/mm-face.png"
AL, AR = None, None
TITLES = {2: dict(folder="Folder{folderNo}", folder_pill="{folderMb}MB", mail="Mail", items="Key Items", mega="MegaMan.exe",
                  mega_pill="HP {hp}", game="Battle Network 2", open_title="MEGA MAN BATTLE NETWORK 2"),
          3: dict(folder="Chip Folder", folder_pill="{folderMb}MB", mail="E-mail", items="Key Item", mega="MegaMan",
                  mega_pill=None, game="Battle Network 3 Blue", open_title="MEGA MAN BATTLE NETWORK 3")}[PACK]
TABS = {2: [("Fldr1", 0, "f1on", "f1eq"), ("Fldr2", 1, "f2on", "f2eq")],
        3: [("Fldr1", 1, "f1on", None), ("Fldr2", 2, "f2on", None), ("AprFldr", 3, "f3on", None)]}[PACK]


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


def card(p):
    """Chip card: picture, name, code + attack, text, then stars / MB / pack count."""
    bar = [box("card-badge", [text("card-badge-t", "{%s.code}" % p)], visibleIf="$%s.code" % p),
           text("card-no", "No.{%s.no}" % p, visibleIf="$%s.no" % p),
           text("card-atk", "{%s.atkText}" % p)]
    meta = ("{%s.stars}  {%s.mb}MB  Pack x{%s.packN}" if PACK == 2 else "{%s.stars}  {%s.mb}MB") % ((p, p, p) if PACK == 2 else (p, p))
    return box("cwin card", [
        box("artbox", [image("art", "$%s.picture" % p)]),
        text("card-name", "{%s.name}" % p),
        box("card-bar", bar),
        text("card-desc", "{%s.desc}" % p),
        text("card-meta", meta)])


def page_folder():
    row = button("r2 frow", [
        image("row-icon", "$icon", visibleIf="$icon"),
        text("row-name", "{name}"),
        text("row-code", "{code}"),
        text("row-atk", "{atkText}"),
    ], [{"set": {"slot": "{slot}"}}], classIf={"sel": "$on"})
    tabs = []
    for label, n, on, eq in TABS:
        kids = [text("ft-t", label)]
        if eq:
            kids.append(box("emark", [text("emark-t", "E")], visibleIf="$" + eq))
        tabs.append(button("ft", kids, [{"set": {"folder": n, "slot": 0}}], classIf={"on": "$" + on}))
    return [
        head(TITLES["folder"], TITLES["folder_pill"]),
        box("body", [
            card("chip"),
            box("col-r", [box("ftabs", tabs), box("cwin listw", [lst("rows", "$folder", row)])]),
        ]),
    ]


def page_library():
    row = button("r2 lrow", [
        text("lrow-no", "{no}"),
        image("row-icon", "$icon", visibleIf="$hasIcon"),
        text("row-name", "{name}"),
        text("lrow-stars", "{stars}"),
        text("lrow-own", "{count}"),
    ], [{"set": {"lib": "{id}"}}], classIf={"sel": "$on", "unseen": "$unseen"})
    return [
        head("Library", "{libSeen}/{libTotal}"),
        box("body", [
            box("col-card", [card("lchip")], visibleIf="$hasLchip"),
            box("cwin listw", [lst("rows", "$library", row)]),
        ]),
    ]


def page_megaman():
    pip = box("pip", classIf={"on": "$on"})
    stat = box("stat", [text("stat-name", "{label}"), lst("pips", "$pips", pip)])
    hp = box("dwin hpw", [image("mm-face", FACE), box("hpt", [tag("HP"), text("hpv", "{hp}"), text("hpm", "/ {hpMax}")])])
    kv = lambda k, v: box("kv", [text("kv-k", k), text("kv-v", v)])
    if PACK == 2:
        style = box("st-row", [text("st-n", "{name}"), text("st-v", "{v}")], classIf={"on": "$on"})
        left = box("dwin stylew", [
            tag("STYLE"),
            box("st-cur", [text("st-name", "{style}"), text("st-ver", "{styleV}")]),
            box("st-el", [box("r-el", [], bindStyle={"background-color": "{styleColor}"}), text("st-elt", "{styleElem}")]),
            tag("LEARNED", "t2"),
            lst("st-list", "$styles", style)])
        right = [box("dwin statw", [lst("stats", "$power", stat)]),
                 box("dwin netw", [tag("NETWORK"), kv("CHIPS", "{packTotal}"), kv("ZENNY", "{zenny}")])]
    else:
        left = box("dwin stylew", [
            tag("STYLE"),
            text("st-name", "{style}"),
            box("kv", [text("kv-k", "ELEMENT"), box("st-el", [box("r-el", [], bindStyle={"background-color": "{styleColor}"}),
                                                              text("st-elt", "{styleElem}")])])])
        right = [box("dwin netw", [tag("POWER-UPS"), kv("HPMemory", "{hpMem}"), kv("RegUP", "{regUp}"), kv("SubMem", "{subMax}")]),
                 box("dwin netw", [tag("WALLET"), kv("ZENNY", "{zenny}"), kv("BugFrag", "{bugfrag}")])]
    return [
        head(TITLES["mega"], TITLES["mega_pill"]),
        box("body", [box("col-l", [hp, left]), box("col-r", right)]),
    ]


def page_mail():
    row = button("r2 mr2", [
        text("mrow-from", "{sender}"), text("mrow-sub", "{subject}")], [{"set": {"mail": "{id}"}}],
        classIf={"sel": "$on"})
    reader = [tag("FROM"), text("rd-from", "{mail.sender}")]
    if PACK == 3:
        reader += [tag("TO", "t2"), text("rd-to", "{mail.to}")]
    reader += [tag("SUBJECT", "t2"), text("rd-sub", "{mail.subject}"), tag("No.{mail.no}", "t2"), box("fill", []),
               image("rd-face", FACE)]
    return [
        head(TITLES["mail"], "{mailCount}"),
        box("body", [
            box("cwin listw", [lst("rows", "$mails", row), box("empty", [text("empty-t", "No mail yet.")], visibleIf="$noMail")]),
            box("cwin reader", reader, visibleIf="$mail.subject"),
        ]),
    ]


def page_items():
    item = button("r2 ir2", [text("row-name", "{name}")], [{"set": {"item": "{id}"}}], classIf={"sel": "$on"})
    sub = button("ctr", [text("ctr-n", "{name}"), text("ctr-c", "{count}")], [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    detail = [tag("KEY ITEM"), text("it-name", "{sel.name}"), text("it-desc", "{sel.desc}"), box("fill", []),
              button("usebtn", [text("usebtn-t", "USE")], [{"call": "useSub", "args": ["{sel.id}"]}], visibleIf="$sel.canUse"),
              text("id-full", "HP is full!", visibleIf="$sel.full")]
    return [
        head(TITLES["items"], "{itemCount}"),
        lst("ctrs", "$subchips", sub, visibleIf="$hasSubs"),
        box("body", [
            box("cwin listw", [lst("rows", "$items", item)]),
            box("cwin reader", detail),
        ]),
    ]


def page_map():
    """MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (main.lua, NOTES.md "Map")."""
    return [head("Map", None), bnmap.map_body()]


def page_settings():
    return [
        head("Settings", None),
        box("cwin setwin", [
            button("setrow", [box("set-text", [text("set-l", "GAME CHANGES"),
                                               text("set-c", "Lets this pack use MiniEnrg and FullEnrg from the Items page, as the %s menu does." % ("Subchips" if PACK == 2 else "SubChip"))]),
                              text("set-v", "{_writePermLabel}")], {"call": "writePermission", "args": ["toggle"]}),
        ]),
    ]


PAGES = [("folder", "Folder", page_folder), ("library", "Library", page_library), ("megaman", "MegaMan", page_megaman),
         ("mail", "Mail" if PACK == 2 else "E-mail", page_mail), ("items", "Items", page_items), ("map", "Map", page_map)]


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
        text("wt-title", TITLES["open_title"]),
        text("wt-sub", "GBA Duo companion pack"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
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
