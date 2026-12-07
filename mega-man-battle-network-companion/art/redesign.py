#!/usr/bin/env python3
"""Redesign 2026-12-06 (art/mockup-v2.png): rebuilds layout.json from art/layout.base.json (the layout as it was before).
Keeps the waiting screen, the map and settings page bodies, the tab bar; replaces the six main pages with the bento windows
of the mockup (cream windows with the orange frame, dark slate windows with the grey frame, game sprites on every page).
    python3 art/redesign.py        (from the pack folder)
"""
import copy, json, os

here = os.path.dirname(os.path.abspath(__file__))
base = json.load(open(os.path.join(here, "layout.base.json")))

def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}

AL, AR = "asset:ui/arr-l-fff7ce-292929.png", "asset:ui/arr-r-fff7ce-292929.png"
FACE = "asset:ui/mm-face.png"

pages = {p["name"]: p["child"] for p in base["children"][1]["pages"]}

def tabbar_of(page):
    return [c for c in page["children"] if c.get("class") == "tabbar"][0]

def head(title, pill=None, right="{zenny}", go=None):
    p = None
    if pill:
        p = (button("pill", [{"navigate": go}], [text("pill-t", pill)]) if go else box("pill", [text("pill-t", pill)]))
    return box("head", [text("head-title", title)] + ([p] if p else []) + [text("head-right", right)])

def page(name, kids, nav_from):
    return box("page page-" + name, kids + [copy.deepcopy(tabbar_of(pages[nav_from]))])

def tag(t, cls=""): return text("tag " + cls, t)

# ---- chip card ---------------------------------------------------------------------------------------------------------
def card(p, bottom):
    return box("cwin card", [
        box("artbox", [img("art", "$%s.art" % p)]),
        text("card-name", "{%s.name}" % p),
        box("card-bar", [box("card-badge", [text("card-badge-t", "{%s.code}" % p)]), text("card-atk", "{%s.atkText}" % p)]),
        text("card-desc", "{%s.desc}" % p),
        bottom])

# ---- folder ------------------------------------------------------------------------------------------------------------
folder_row = button("row frow", [{"set": {"slot": "{slot}"}}], [
    img("row-icon", "$icon"), text("row-name", "{name}"), text("row-code", "{code}"), text("row-atk", "{atkText}")],
    classIf={"sel": "$sel"})
folder = page("folder", [
    head("Folder 30", "sack", go="library"),
    box("body", [
        card("selChip", lst("codes-list", "$selCodes", button("cpill", [{"call": "setCode", "args": ["{slot}", "{code}"]}],
                                                              [text("cpill-t", "{ch}")], classIf={"on": "$on"}))),
        box("cwin listw", [lst("rows", "$folder", folder_row)])])], "folder")

# ---- library -----------------------------------------------------------------------------------------------------------
lib_row = button("row lrow", [{"set": {"lib": "{id}"}}], [
    text("lrow-no", "{no}"), img("row-icon", "$icon"), text("row-name", "{name}"), text("lrow-own", "{ownedText}")],
    classIf={"sel": "$sel"})
library = page("library", [
    head("Library {libCount}", "seen", go="folder"),
    box("body", [
        card("libChip", lst("codes-list", "$libCodeList", box("cpill", [text("cpill-t", "{ch}")]))),
        box("cwin listw", [lst("rows", "$library", lib_row)])])], "folder")

# ---- megaman -----------------------------------------------------------------------------------------------------------
def stat_row():
    return box("stat", [text("stat-name", "{name}"),
                        lst("pips", "$pips", button("pip", [{"call": "setStat", "args": ["{stat}", "{level}"]}], [],
                                                    classIf={"on": "$on"}))])
megaman = page("megaman", [
    head("MegaMan.exe", "LV. {level}", right=""),
    box("body", [
        box("col-l", [
            box("dwin hpw", [img("mm-face", FACE), box("hpt", [tag("HP"), text("hpv", "{hp}")])]),
            box("dwin zenw", [
                box("kv", [text("kv-k", "ZENNY"), text("kv-v", "{zenny}")]),
                box("kv", [text("kv-k", "CHIPS"), text("kv-v", "{chips}")]),
                text("hint-t", "Tap a pip to boost a feature, tap an armor to wear it.")])]),
        box("col-r", [
            box("dwin armw", [tag("ARMOR"),
                              lst("armors", "$armors", button("armor", [{"call": "setArmor", "args": ["{id}"]}],
                                                              [text("armor-t", "{name}")], classIf={"on": "$on"}))]),
            box("dwin statw", [lst("stats", "$stats", stat_row())])])])], "folder")

# ---- email -------------------------------------------------------------------------------------------------------------
mail_row = button("row mrow", [{"set": {"mail": "{id}", "mpage": "0"}}], [
    text("mrow-from", "{sender}"), text("mrow-sub", "{subject}")], classIf={"sel": "$sel"})
email = page("email", [
    head("Email {mailCount}", None),
    box("body", [
        box("cwin listw wide", [lst("rows", "$mails", mail_row)]),
        box("cwin reader", [
            tag("FROM"), text("rd-from", "{mail.sender}"), tag("SUBJECT", "t2"), text("rd-sub", "{mail.subject}"),
            text("rd-body", "{mail.l1} {mail.l2} {mail.l3} {mail.l4}"),
            box("fill", []),
            box("rd-pager", [
                button("rd-btn", [{"call": "mailStep", "args": [-1]}], [img("rd-arr", AL)], classIf={"off": "$mailFirst"}),
                text("rd-page", "{mail.pageText}"),
                button("rd-btn", [{"call": "mailStep", "args": [1]}], [img("rd-arr", AR)], classIf={"off": "$mailLast"})]),
            img("rd-face", FACE)])])], "folder")

# ---- items -------------------------------------------------------------------------------------------------------------
item_row = button("row irow", [{"set": {"item": "{id}"}}], [
    text("row-name", "{name}"), text("irow-n", "{countText}")], classIf={"sel": "$sel"})
items = page("items", [
    head("Items {itemCount}", "key"),
    box("body", [
        box("cwin listw wide", [lst("rows", "$items", item_row)]),
        box("cwin reader", [tag("{item.kind}"), text("it-name", "{item.name}"), text("it-count", "{item.countText}"),
                            text("it-desc", "{item.desc}")])])], "folder")

# ---- network -----------------------------------------------------------------------------------------------------------
net_row = button("row nrow", [{"set": {"net": "{i}"}}], [text("nrow-t", "{name}")], classIf={"sel": "$sel"})
network = page("network", [
    head("Network", None),
    box("net-body", [
        box("net-top", [
            box("cwin listw wide", [lst("net-rows", "$netRows", net_row)]),
            box("cwin reader", [tag("CHIPS"), text("ns-v", "{chips}"), tag("BATTLES", "t2"),
                                box("ns-wl", [text("ns-w", "{wins}"), text("ns-sep", "W /"), text("ns-w", "{losses}")])])]),
        box("cwin net-note", [img("net-face", FACE), text("net-note-t", "{netNote}")])])], "folder")

# ---- map + settings keep their body, take the new head -----------------------------------------------------------------
def rehead(name, title):
    pg = copy.deepcopy(pages[name])
    pg["children"][0] = head(title, None)
    return pg
map_p, settings_p = rehead("map", "Map"), rehead("settings", "Settings")

new = copy.deepcopy(base)
order = [("folder", folder), ("library", library), ("megaman", megaman), ("email", email), ("items", items),
         ("network", network), ("map", map_p), ("settings", settings_p)]
new["children"][1]["pages"] = [{"name": n, "child": c} for n, c in order]
json.dump(new, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok")
