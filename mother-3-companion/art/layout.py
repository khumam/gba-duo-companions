#!/usr/bin/env python3
"""Writes layout.json: four ring pages (Goods, Equip, PSI, Status), each = header (character tabs + page
name + DP) / windows / bottom bar (previous page | this page | next page), like the Pokemon packs.

  python3 art/layout.py
"""
import json, os

def _add_open_button(root):
    """The waiting screen's OPEN button (ui.openEarly = "1"; main.lua's update() wrapper opens the pages)."""
    def find(n):
        if isinstance(n, dict):
            if n.get("type") == "box" and n.get("children") and (n.get("visibleIf") == "$waiting" or (n.get("classIf") or {}).get("gone") == "$ready"): return n
            for v in n.values():
                r = find(v)
                if r: return r
        elif isinstance(n, list):
            for v in n:
                r = find(v)
                if r: return r
    def holder(n):
        # the box holding the first text (the card with the title), so OPEN sits with it
        for c in n.get("children") or []:
            if isinstance(c, dict) and c.get("type") == "text" and c.get("class"): return n
        for c in n.get("children") or []:
            if isinstance(c, dict):
                r = holder(c)
                if r: return r
        if isinstance(n.get("child"), dict): return holder(n["child"])
    box = find(root)
    box = box and (holder(box) or box)
    if box is not None and not any(isinstance(c, dict) and c.get("class") == "wait-open" for c in box["children"]):
        box["children"].append({"type": "button", "class": "wait-open", "onClick": [{"set": {"openEarly": "1"}}],
                                "children": [{"type": "text", "class": "boot-title wait-open-t", "text": "OPEN"}]})

HERE = os.path.dirname(os.path.abspath(__file__))


def box(cls, children=None, **kw):
    n = {"type": "box", "class": cls}
    if children is not None:
        n["children"] = children
    n.update(kw)
    return n


def text(cls, t, **kw):
    return {"type": "text", "class": cls, "text": t, **kw}


def img(cls, src, **kw):
    return {"type": "image", "class": cls, "src": src, **kw}


def lst(cls, items, template, **kw):
    return {"type": "list", "class": cls, "items": items, "template": template, **kw}


ui = lambda n: f"asset:ui/{n}.png"
grow = box("grow", [])
RING = [("goods", "Goods"), ("equip", "Equip"), ("psi", "PSI"), ("status", "Status")]

# ---- header ------------------------------------------------------------------------------------------
tab = {
    "type": "button", "class": "ctab", "classIf": {"on": "$on"},
    "onClick": [{"set": {"ch": "{idx}", "slot": 1, "eq": 0}}],
    "children": [
        img("ctab-img", "$portrait", visibleIf="$hasPortrait"),
        box("ctab-init", [text("ctab-init-t", "{initial}")], visibleIf="$noPortrait"),
    ],
}


def header(title):
    return box("hdr", [
        lst("ctabs", "$chars", tab),
        grow,
        box("hdr-right", [
            box("pill", [text("pill-t", title)]),
            box("dp", [text("dp-l", "DP"), text("dp-v", "{dp}")]),
        ]),
    ])


# ---- bottom bar ---------------------------------------------------------------------------------------
def nav(to, label, icon, side):
    return {
        "type": "button", "class": f"bar-btn bar-{side}", "onClick": [{"navigate": to}],
        "children": ([text("bar-chev", "<")] if side == "l" else []) + [
            img("bar-ico", ui("i-" + icon)), text("bar-label", label)
        ] + ([text("bar-chev", ">")] if side == "r" else []),
    }


def bar(i):
    """One tab bar on every page (ui-principle 2026-11-30): the four pages by name (the open one in coral) and the
    gear for Settings (the GAME CHANGES switch)."""
    tabs = [{"type": "button", "class": "ntab", "classIf": {"on": "$nav_" + pid}, "onClick": [{"navigate": pid}],
             "children": [text("ntab-t", label.upper())]} for pid, label in RING]
    tabs.append({"type": "button", "class": "ngear", "classIf": {"on": "$nav_settings"}, "onClick": [{"navigate": "settings"}],
                 "children": [img("ngear-i", ui("gear"))]})
    return box("tabbar", tabs)


def page(i, body):
    name, title = RING[i]
    return {"name": name, "child": box(f"page page-{name}", [header(title), body, bar(i)])}


# ---- shared window pieces -----------------------------------------------------------------------------
def win(cls, children, **kw):
    return box(f"win {cls}", children, **kw)


def desc_win(name_expr, desc_expr, extra=None, visible=None):
    kids = []
    if extra:
        kids.append(extra)
    kids.append(box("desc-text", [text("desc-name", name_expr), text("desc-body", desc_expr)]))
    w = win("desc", kids)
    if visible:
        w["visibleIf"] = visible
    return w


def boxed(expr, cls=""):
    return box(f"num {cls}".strip(), [text("num-t", expr)])


# ---- 1. goods -----------------------------------------------------------------------------------------
good_row = box("grow-row", [
    box("cur", [], classIf={"on": "$on"}),
    box("badge", [text("badge-t", "E")], visibleIf="$eq"),
    box("badge-gap", [], visibleIf="$noEq"),
    text("li-name", "{name}"),
], classIf={"on": "$on", "empty": "$empty"}, onClick=[{"set": {"slot": "{slot}"}}])

def act(label, mode, off_flag):
    return {"type": "button", "class": "act", "classIf": {"off": off_flag},
            "onClick": [{"set": {"mode": mode, "msg": ""}}],
            "children": [text("act-t", label)]}


goods_desc = win("desc", [
    box("desc-text", [
        text("desc-name", "{goods.name}"),
        text("desc-body", "{goods.desc}"),
        text("desc-note", "{goods.note}", visibleIf="$goods.hasNote"),
    ]),
    box("acts-col", [
        box("acts", [act("Use", "use", "$goods.noUse"), act("Give", "give", "$goods.noMove"), act("Drop", "drop", "$goods.noMove")]),
    ]),
], visibleIf="$goods.hasSel")


def target(call):
    return {
        "type": "button", "class": "target", "onClick": [{"call": call, "args": ["{idx}"]}],
        "children": [
            img("target-img", "$portrait", visibleIf="$hasPortrait"),
            box("ctab-init target-init", [text("ctab-init-t", "{initial}")], visibleIf="$noPortrait"),
            text("target-name", "{name}"),
            grow,
            text("target-hp", "{hp}/{maxhp}"),
        ],
    }


cancel = {"type": "button", "class": "dlg-btn", "onClick": [{"set": {"mode": ""}}], "children": [text("dlg-btn-t", "Cancel")]}
sheet = box("sheet", [
    box("dialog", onClick=[{"set": {"_keep": 1}}], children=[
        text("dlg-title", "{goods.sheetTitle}"),
        lst("targets", "$targets", target("doUse"), visibleIf="$goods.sheetUse"),
        lst("targets", "$giveTargets", target("doGive"), visibleIf="$goods.sheetGive"),
        box("dlg-row", [
            {"type": "button", "class": "dlg-btn", "onClick": [{"call": "doDrop"}], "children": [text("dlg-btn-t", "Yes")]},
            {"type": "button", "class": "dlg-btn", "onClick": [{"set": {"mode": ""}}], "children": [text("dlg-btn-t", "No")]},
        ], visibleIf="$goods.sheetDrop"),
        box("dlg-row", [cancel], visibleIf="$goods.sheetPick"),
    ]),
], visibleIf="$goods.sheet", onClick=[{"set": {"mode": ""}}])

goods_page = box("body", [
    win("list-win", [
        lst("grid-list", "$goods.rows", good_row, classIf={"locked": "$goods.sheet"}),
        box("empty-note", [text("empty-t", "No goods.")], visibleIf="$goods.isEmpty"),
    ]),
    goods_desc,
    sheet,
])

# ---- 2. equip -----------------------------------------------------------------------------------------
def srow(label, expr):
    return box("srow", [text("srow-l", label), grow, boxed(expr)])


equip_page = box("body", [
    box("equip-top", [
        win("stat-win", [
            text("name-line", "{c.name}"),
            srow("Level", "{c.level}"),
            srow("Max. HP", "{c.maxhp}"),
            srow("Max. PP", "{c.maxpp}"),
            srow("Offense", "{c.offense}"),
            srow("Defense", "{c.defense}"),
            srow("IQ", "{c.iq}"),
            srow("Speed", "{c.speed}"),
        ]),
        win("slot-win", [
            lst("slots", "$c.equip", box("slot", [
                box("cur", [], classIf={"on": "$on"}),
                box("slot-col", [text("slot-label", "{label}"), text("slot-item", "{name}", classIf={"none": "$none"})]),
            ], classIf={"on": "$on"}, onClick=[{"set": {"eq": "{slot}"}}])),
        ]),
    ]),
    desc_win("{eqName}", "{eqDesc}"),
])

# ---- 3. psi -------------------------------------------------------------------------------------------
psi_row = box("grow-row psi-row", [
    box("cur", [], classIf={"on": "$on"}),
    text("li-name", "{name}"),
    grow,
    boxed("{pp}"),
], classIf={"on": "$on"}, onClick=[{"set": {"psi": "{id}"}}])

psi_page = box("body", [
    win("list-win psi-win", [
        lst("grid-list", "$psi.rows", psi_row),
    ]),
    desc_win("{psi.name}", "{psi.desc}", extra=box("pp-chip", [
        text("pp-chip-l", "PP COST"), boxed("{psi.pp}"),
        text("pp-chip-l", "{c.name}"), boxed("{c.pp}/{c.maxpp}", "wide"),
    ])),
])

# ---- 4. status ----------------------------------------------------------------------------------------
def krow(label, expr, cls=""):
    return box("srow", [text("srow-l", label), grow, boxed(expr, cls)])


def trow(label, expr):
    return box("srow", [text("srow-l", label), box("trow-gap", []), text("trow-v", expr)])


status_page = box("body", [
    win("status-win", [
        text("name-line", "{c.name}"),
        box("status-cols", [
            box("scol", [
                krow("Level", "{c.level}"), krow("Offense", "{c.offense}"), krow("Defense", "{c.defense}"),
                krow("IQ", "{c.iq}"), krow("Speed", "{c.speed}"), krow("EXP", "{c.exp}", "wide"),
                krow("Next Level", "{c.next}", "wide"),
            ]),
            box("scol scol-r", [
                box("srow", [text("srow-l", "HP"), grow, boxed("{c.hp}/{c.maxhp}", "wide")]),
                box("srow", [text("srow-l", "PP"), grow, boxed("{c.pp}/{c.maxpp}", "wide")]),
                trow("Weapon", "{c.weapon}"), trow("Body", "{c.body}"), trow("Head", "{c.head}"),
                trow("Other", "{c.other}"), trow("Skills", "{c.skills}"),
            ]),
        ]),
    ]),
    win("desc gauges", [
        box("gauge", [text("gauge-l", "HP"), {"type": "bar", "class": "meter hp", "value": "$c.hpPct", "max": 1}, text("gauge-v", "{c.hp}")]),
        box("gauge", [text("gauge-l", "PP"), {"type": "bar", "class": "meter pp", "value": "$c.ppPct", "max": 1}, text("gauge-v", "{c.pp}")], visibleIf="$c.hasPP"),
    ]),
])

# ---- 5. settings (the gear) --------------------------------------------------------------------------------
settings_page = box("body", [
    win("set-win", [
        text("name-line", "Settings"),
        box("setrow", [box("set-text", [text("set-l", "GAME CHANGES"),
                                        text("set-c", "Lets this pack use, give and drop goods in your game.")]),
                       text("set-v", "{_writePermLabel}")], onClick={"call": "writePermission"}),
        grow,
    ]),
])
settings = {"name": "settings", "child": box("page page-settings", [header("Settings"), settings_page, bar(4)])}

layout = box("screen-root", [
    box("waiting", [box("boot", [
        text("boot-title", "MOTHER 3"),
        text("boot-sub", "Load a save to begin"),
        text("boot-pill", "GBA DUO COMPANION PACK"),
    ])], classIf={"gone": "$ready"}),
    box("shell", [{
        "type": "pages", "initial": "goods",
        "pages": [page(0, goods_page), page(1, equip_page), page(2, psi_page), page(3, status_page), settings],
    }], classIf={"on": "$ready"}),
], id="screen")

_add_open_button(layout)
json.dump(layout, open(os.path.join(HERE, "..", "layout.json"), "w"), indent=2)
print("ok")
