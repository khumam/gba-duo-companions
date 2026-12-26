"""Writes layout.json: Apotris's own menu window on the second screen, 1 game pixel = 1 ap (the screen is 248 x 216 ap).

    python3 art/layout.py        (from the pack folder)

The backdrop's eight bands, the window frame (the game's, pixel for pixel) and the panel are plain boxes coloured by
main.lua from the player's settings. Inside: the grey title top left, the open page, and the pages as words along the
bottom like the title menu."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
AP = 2.168  # CSS px in one ap


def rect(x, y, w, h):
    return {"left": "%.3fpx" % (x * AP), "top": "%.3fpx" % (y * AP),
            "width": "%.3fpx" % (w * AP), "height": "%.3fpx" % (h * AP)}


def node(kind, cls, at=None, **kw):
    n = {"type": kind, "class": cls}
    if at:
        n["style"] = rect(*at)
        n["class"] = "abs " + cls
    n.update(kw)
    return n


def box(cls, children=(), at=None, **kw):
    return node("box", cls, at, children=list(children), **kw)


def text(cls, t, at=None, **kw):
    return node("text", cls, at, text=t, **kw)


def image(cls, src, at=None, **kw):
    return node("image", cls, at, src=src, **kw)


def button(cls, children, on_click, at=None, **kw):
    return node("button", "hit " + cls, at, children=list(children), onClick=on_click, **kw)


def items(cls, path, template, at=None, **kw):
    return node("list", cls, at, items=path, template=template, **kw)


def fill(x, y, w, h, key):
    """A box in one of the player's colours."""
    return box("", at=(x, y, w, h), bindStyle={"background-color": "{t.%s}" % key})


# ---- backdrop, frame, panel ------------------------------------------------------------------------------------------

def window():
    kids = [fill(0, 27 * i, 248, 27, "b%d" % i) for i in range(8)]
    for i in range(8):
        top, bottom = max(8, 27 * i), min(208, 27 * (i + 1))
        kids.append(fill(8, top, 232, bottom - top, "p%d" % i))
    # the frame, read off the game's screen pixel by pixel: fm / fl / fd are its three colours
    for key, parts in (
        ("fm", [(6, 4, 236, 1), (5, 5, 1, 1), (242, 5, 1, 1), (4, 6, 1, 2), (243, 6, 1, 2), (7, 8, 1, 200),
                (240, 8, 1, 200), (4, 208, 1, 2), (243, 208, 1, 2), (5, 210, 1, 1), (242, 210, 1, 1),
                (6, 211, 236, 1)]),
        ("fl", [(6, 5, 236, 2), (5, 6, 1, 2), (242, 6, 1, 2), (6, 7, 1, 1), (241, 7, 1, 1), (5, 8, 2, 200),
                (241, 8, 2, 200), (5, 208, 2, 1), (241, 208, 2, 1), (5, 209, 238, 1), (6, 210, 236, 1)]),
        ("fd", [(7, 7, 234, 1), (4, 8, 1, 200), (243, 8, 1, 200), (7, 208, 234, 1)]),
    ):
        kids += [fill(*p, key) for p in parts]
    return kids


# ---- STATS: the pause screen's sheet, the HUD's numbers, hold and next ------------------------------------------------

def hud(label, value, x, w):
    return [text("lbl", label, at=(x, 0, w, 10)), text("big", value, at=(x, 11, w, 12))]


def stat_row():
    return button("srow", [
        text("s cur", ">", at=(0, 3, 4, 7), visibleIf="$on"),
        text("s slbl", "{label}:", at=(6, 3, 66, 7)),
        text("s sval", "{value}", at=(48, 3, 36, 7)),
    ], {"set": {"stat": "{key}"}})


def slot_box(x, y, w, h, height=None, **kw):
    style = {"border-color": "{t.fl}"}
    if height:
        style["height"] = height
    return box("slot", at=(x, y, w, h), bindStyle=style, **kw)


def page_stats():
    kids = hud("{s.scoreLabel}", "{s.score}", 2, 82) + hud("Level", "{s.level}", 86, 40) + hud("{s.linesLabel}", "{s.lines}", 128, 46)
    kids += [
        box("track", [image("ticks", "asset:ui/ticks.png", at=(0, 0, 112, 8))], at=(6, 27, 112, 8), visibleIf="$s.bar"),
        box("blk", [
            box("b0", at=(0, 0, 8, 8), bindStyle={"background-color": "{t.fm}"}),
            box("b1", at=(0, 0, 6, 6), bindStyle={"background-color": "{t.fl}"}),
            box("b2", at=(2, 2, 2, 2), bindStyle={"background-color": "{t.fm}"}),
            box("b3", at=(4, 2, 2, 2), bindStyle={"background-color": "{t.fd}"}),
            box("b4", at=(2, 4, 4, 2), bindStyle={"background-color": "{t.fd}"}),
        ], at=(6, 27, 8, 8), visibleIf="$s.bar", bindStyle={"transform": "translate({s.block}, 0)"}),
        text("goal", "{s.goal}", at=(120, 27, 56, 9), visibleIf="$s.bar"),
        items("col", "$s.left", stat_row(), at=(2, 37, 84, 110)),
        items("col", "$s.right", stat_row(), at=(90, 37, 86, 110)),
        text("s tip", "{s.tip}", at=(2, 151, 174, 7)),
        # the right side of the HUD: hold, then the queue
        text("lbl", "Hold", at=(180, 0, 50, 10), visibleIf="$s.holdBox"),
        slot_box(183, 11, 44, 24, visibleIf="$s.holdBox"),
        image("piece", "$s.hold", at=(189, 15, 32, 16), visibleIf="$s.hasHold"),
        text("lbl", "Next", at=(180, 40, 50, 10)),
        slot_box(183, 51, 44, 108, "{s.nextHeight}"),
        items("queue", "$s.next", box("qrow", [image("qpiece", "$img", visibleIf="$has")]), at=(189, 55, 32, 100)),
    ]
    return kids


# ---- RECORDS: each mode's option window --------------------------------------------------------------------------------

def choice():
    """One option of a selector row: white in [ ] when chosen, grey when not. All fields come from the item."""
    return button("opt", [
        text("m on", "[{name}]", visibleIf="$on"),
        text("m off", "{name}", visibleIf="$off"),
    ], {"set": {"mode": "{mode}", "ra": "{ra}", "rb": "{rb}", "rank": 0}})


def type_choice():
    c = choice()
    c["onClick"] = {"set": {"mode": "{mode}", "ra": "{id}", "rb": "{rb}", "rank": 0}}
    return c


def goal_choice():
    c = choice()
    c["onClick"] = {"set": {"mode": "{mode}", "ra": "{ra}", "rb": "{id}", "rank": 0}}
    return c


def page_records():
    mode_row = button("mrow", [
        text("m cur", ">", at=(2, 4, 7, 9), visibleIf="$on"),
        text("m mname", "{name}", at=(12, 4, 66, 9)),
    ], {"set": {"mode": "{id}", "ra": 0, "rb": 0, "rank": 0}}, classIf={"on": "$on"})
    record = button("rrow", [
        text("m rank", "{rank}", at=(0, 3, 14, 9)),
        text("m rname", "{name}", at=(16, 3, 48, 9)),
        text("m rval", "{value}", at=(56, 3, 82, 9)),
        text("m cur", "<", at=(141, 3, 7, 9), visibleIf="$on"),
    ], {"set": {"mode": "{mode}", "ra": "{ra}", "rb": "{rb}", "rank": "{id}"}})
    return [
        items("col", "$r.modes", mode_row, at=(0, 2, 82, 160)),
        text("m head", "{r.typeLabel}", at=(84, 0, 148, 9), visibleIf="$r.hasTypes"),
        items("opts", "$r.types", type_choice(), at=(84, 11, 148, 11), visibleIf="$r.hasTypes"),
        text("m head", "{r.goalLabel}", at=(84, 25, 148, 9), visibleIf="$r.hasGoals"),
        items("opts", "$r.goals", goal_choice(), at=(84, 36, 148, 11), visibleIf="$r.hasGoals"),
        image("piece", "$r.piece", at=(200, 145, 32, 16), visibleIf="$r.withRows"),
        image("piece", "$r.piece", at=(126, 12, 64, 32), visibleIf="$r.bare"),  # no option rows: the piece gets the room
        items("col", "$r.rows", record, at=(84, 56, 148, 90)),
        text("s tip", "{r.detail}", at=(84, 151, 148, 7)),
    ]


# ---- PROFILE: the save's totals and the best of each mode -------------------------------------------------------------

def page_profile():
    total = box("trow", [
        text("m tlbl", "{label}", at=(0, 2, 66, 9)),
        text("m rval", "{value}", at=(44, 2, 40, 9)),
    ])
    best = button("brow", [
        text("m blbl", "{name}", at=(0, 3, 80, 9)),
        text("m rval", "{value}", at=(62, 3, 70, 9)),
    ], {"set": {"mode": "{id}", "ra": "{ra}", "rb": "{rb}", "rank": 0}, "navigate": "records"})
    pieces = items("pieces", "$p.pieces", box("pcell", [image("qpiece", "$img")]), at=(4, 84, 80, 76))
    return [
        text("m center", "{p.playtime}", at=(0, 0, 232, 9)),
        items("col", "$p.totals", total, at=(4, 18, 84, 42)),
        text("m tlbl", "Name", at=(4, 62, 40, 9)),
        text("m rval", "{p.name}", at=(30, 62, 58, 9)),
        pieces,
        text("m off head", "Best", at=(96, 14, 136, 9)),
        items("col", "$p.best", best, at=(96, 26, 132, 135)),
    ]


# ---- SETTINGS: the game's Graphics and Audio rows ---------------------------------------------------------------------

def page_settings():
    row = box("orow", [
        button("oname", [text("m tlbl", "{name}", at=(0, 2, 140, 9))], {"call": "option", "args": ["{key}", 1]},
               at=(0, 0, 148, 13)),
        button("arrow", [text("m ar", "<", at=(8, 2, 7, 9))], {"call": "option", "args": ["{key}", -1]},
               at=(150, 0, 22, 13)),
        text("m oval", "{value}", at=(172, 2, 34, 9)),
        button("arrow", [text("m ar", ">", at=(7, 2, 7, 9))], {"call": "option", "args": ["{key}", 1]},
               at=(206, 0, 22, 13)),
    ])
    allow = button("allow", [
        text("m tlbl", "Game Changes", at=(0, 3, 130, 9)),
        text("m oval wide", "{_writePermLabel}", at=(130, 3, 93, 9), classIf={"on": "$_writePerm"}),
    ], {"call": "writePermission"}, at=(4, 0, 228, 15))
    return [
        allow,
        box("rule", at=(4, 17, 224, 1), bindStyle={"background-color": "{t.fd}"}),
        items("col", "$o.rows", row, at=(4, 20, 228, 130)),
        text("s tip", "{o.note}", at=(4, 152, 224, 7)),
    ]


# ---- frame of the pages -----------------------------------------------------------------------------------------------

def tab(page, label, x, w):
    on = "$tab." + page
    return button("tab", [
        text("m cur", ">", at=(2, 7, 7, 9), visibleIf=on),
        text("m tlabel", label, at=(10, 7, w - 12, 9)),
    ], {"navigate": page}, at=(x, 0, w, 22), classIf={"on": on})


def nav():
    return box("nav", [
        tab("stats", "Stats", 2, 58),
        tab("records", "Records", 62, 72),
        tab("profile", "Profile", 136, 70),
        button("tab cog", [image("cog-i", "asset:img/gear.png", at=(6, 4, 15, 15), visibleIf="$dark"),
                           image("cog-i", "asset:img/gear-light.png", at=(6, 4, 15, 15), visibleIf="$light")],
               {"navigate": "settings"},
               at=(204, 0, 28, 22), classIf={"on": "$tab.settings"}),
    ], at=(8, 186, 232, 22))


def waiting():
    return box("waiting", [
        text("boot-title", "APOTRIS"),
        text("boot-sub", "GBA Duo companion pack"),
        button("boot-open", [text("m", "> OPEN")], {"set": {"openEarly": "1"}}),
    ], at=(8, 8, 232, 200), visibleIf="$waiting")


pages = [("stats", page_stats()), ("records", page_records()), ("profile", page_profile()),
         ("settings", page_settings())]
layout = box("", window() + [
    waiting(),
    box("ready", [
        text("title", "{title}", at=(9, 8, 150, 11)),
        text("m alert", "{alert}", at=(120, 9, 118, 9)),
        {"type": "pages", "class": "abs stage", "style": rect(8, 22, 232, 162), "state": "page", "initial": "stats",
         "pages": [{"name": n, "child": box("page", kids)} for n, kids in pages]},
        nav(),
    ], at=(0, 0, 248, 216), visibleIf="$ready"),
])
layout["id"] = "screen"
layout["classIf"] = {"light": "$light"}
del layout["class"]


def tidy(n):
    if isinstance(n, dict):
        if isinstance(n.get("class"), str):
            n["class"] = " ".join(dict.fromkeys(n["class"].split()))
        for v in n.values():
            tidy(v)
    elif isinstance(n, list):
        for v in n:
            tidy(v)


tidy(layout)
with open(os.path.join(HERE, "..", "layout.json"), "w") as f:
    json.dump(layout, f, separators=(",", ":"))
    f.write("\n")
print("ok layout.json")
