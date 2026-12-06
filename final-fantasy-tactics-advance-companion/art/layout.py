"""Writes layout.json: the companion built from the game's own screens (redesign 2026-11-30).

    python3 art/layout.py        (from the pack folder)

The game's look: the Party / Status floor (teal diamonds), olive "MENU" header bars, slate-blue menu panels, a tan
L / R bar, cream text with a dark outline, and one accent, the gold selection (the ellipse under the chosen unit).
Every page is one job; the bottom bar pages L / R like the game's own Party screen.
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


BOX_TRIM = {
    "hdr": "olive", "menu": "slate", "pane": "slate", "jpane": "slate",
    "chead": "slate", "wcard": "slate",
}
BUTTON_TRIM = {
    "step": "sand", "go": "sand", "ntab": "sand", "wait-open": "sand", "chip sort": "sand",
    "chip": "teal", "tile": "teal", "rtile": "teal", "job": "teal", "mtile": "slate",
}


def frame(cls, children, variants):
    first = cls.split()[0]
    kind = variants.get(cls) or variants.get(first)
    if kind is None:
        return cls, list(children)
    # The neutral rails stretch with the view; only the four 4×4 corners sample the atlas.
    chrome = {"type": "box", "class": "px-chrome", "children": [
        {"type": "box", "class": "px-horizontal"},
        {"type": "box", "class": "px-vertical"},
        *({"type": "box", "class": f"px-corner {corner}"} for corner in ("nw", "ne", "sw", "se")),
    ]}
    return f"{cls} pixel-surface px-{kind}", [chrome, *children]


def box(cls, children=(), **kw):
    cls, children = frame(cls, children, BOX_TRIM)
    n = {"type": "box", "class": cls, "children": children}
    n.update(kw)
    return n


def text(cls, t, **kw):
    n = {"type": "text", "class": cls, "text": t}
    n.update(kw)
    return n


def button(cls, children, on_click, **kw):
    cls, children = frame(cls, children, BUTTON_TRIM)
    n = {"type": "button", "class": cls, "onClick": on_click, "children": children}
    n.update(kw)
    return n


def lst(cls, items, template, **kw):
    n = {"type": "list", "class": cls, "items": items, "template": template}
    n.update(kw)
    return n


def bar(cls, value):
    return {"type": "bar", "class": cls, "value": value}


GONE = {"gone": "$prologue"}

# page id, header title, pager label
PAGES = [
    ("clan", "PARTY", "PARTY"),
    ("unit", "STATUS", "STATUS"),
    ("skills", "ABILITIES", "ABILITY"),
    ("jobs", "JOBS", "JOBS"),
    ("top", "RANKS", "RANKS"),
    ("compare", "COMPARE", "VS"),
    ("stats", "CLAN", "CLAN"),
    ("battle", "BATTLE", "BATTLE"),
    ("more", "MORE", "MORE"),
]


def noclan():
    return box("note", [
        text("note-t", "No clan yet"),
        text("note-s", "Your clan forms after the prologue. BATTLE shows this fight."),
    ], visibleIf="$prologue")


def header(title, right=None):
    kids = [text("ttl", title)]
    if right:
        kids.append(text("sum", right, classIf=GONE))
    return box("hdr", kids)


def unit_header():
    """Status / Abilities: the unit's name, with < > to step through the clan (the game's L / R in its menus)."""
    return box("hdr", [
        button("step", [text("step-t", "<")], [{"set": {"unit": "{prevIdx}"}}], classIf=GONE),
        text("ttl grow", "{sel.name}"),
        text("sum", "{place}", classIf=GONE),
        button("step", [text("step-t", ">")], [{"set": {"unit": "{nextIdx}"}}], classIf=GONE),
    ])


def panel(title, body, cls="", **kw):
    """The game's menu window: an olive title bar over a slate-blue body."""
    return box(("menu " + cls).strip(), [box("mhd", [text("mhd-t", title)]), box("mbody", body)], **kw)


def vital(label, cls, value, num):
    return box("vrow", [text("vl " + cls, label), bar("vbar " + cls, value), text("vn", num)])


# ---- pages -----------------------------------------------------------------------------------------------------------

def page_party():
    tile = button("tile", [
        box("tl1", [text("tname", "{name}"), text("tlv", "{level}")]),
        text("tjob", "{job}"),
        bar("tbar hp", "$hpPct"),
    ], [{"set": {"unit": "{idx}"}}], classIf={"on": "$on"})
    pane = box("pane", [
        box("pl", [text("pname", "{sel.name}"), text("pjob", "{sel.job}  {sel.race}"),
                   text("plv", "Lv {sel.level}   Exp {sel.exp}   JP {sel.jpText}")]),
        box("pm", [vital("HP", "hp", "$sel.hpPct", "{sel.hp}/{sel.maxHp}"),
                   vital("MP", "mp", "$sel.mpPct", "{sel.mp}/{sel.maxMp}")]),
        button("go", [text("go-t", "STATUS")], [{"navigate": "unit"}]),
    ], classIf=GONE)
    return [
        header("PARTY", "{total} members   avg Lv {avgLevel}"),
        noclan(),
        box("filters", [
            lst("chips", "$tabs", button("chip", [text("chip-t", "{short}")], [{"set": {"race": "{r}"}}],
                                         classIf={"on": "$on"})),
            button("chip sort", [text("chip-t", "{sortLabel}")], [{"call": "cycleSort"}]),
        ], classIf=GONE),
        lst("grid", "$units", tile, classIf=GONE),
        pane,
    ]


def page_status():
    stat = lambda label, key, cls="": box("st", [text("stl " + cls, label), text("stv", "{sel.%s}" % key)])
    return [
        unit_header(),
        noclan(),
        box("stop", [
            box("sid", [text("sjob", "{sel.job}"), text("srace", "{sel.race}"),
                        text("slv", "Lv {sel.level}   Exp {sel.exp}")]),
            box("svit", [vital("HP", "hp", "$sel.hpPct", "{sel.hp}/{sel.maxHp}"),
                         vital("MP", "mp", "$sel.mpPct", "{sel.mp}/{sel.maxMp}"),
                         box("vrow", [text("vl jp", "JP"), text("vn", "{sel.jpText}")])]),
        ], classIf=GONE),
        box("rule", classIf=GONE),
        box("sbot", [
            box("stats", [
                box("scol", [stat("Move", "move", "gold"), stat("Jump", "jump", "gold"),
                             stat("Evade", "evade", "gold"), stat("Speed", "speed", "gold")]),
                box("scol", [stat("Weapon Atk", "atk"), stat("Def", "def", "pink"),
                             stat("Magic Pow", "pow"), stat("Res", "res", "pink")]),
            ]),
            panel("EQUIP", [lst("gear", "$sel.gear", text("gname", "{name}"))], "equip"),
        ], classIf=GONE),
    ]


def page_abilities():
    row = box("abrow", [text("abk", "{kind}"), text("abn", "{name}"), text("abap", "{ap}")])
    return [
        unit_header(),
        noclan(),
        panel("{sel.job}", [lst("ablist", "$sel.abil", row)], "fill", classIf=GONE),
    ]


def page_jobs():
    job = button("job", [text("jn", "{name}"), text("jc", "{n}", visibleIf="$has")],
                 [{"set": {"job": "{id}"}}], classIf={"on": "$on", "has": "$has"})
    return [
        header("JOBS"),
        noclan(),
        box("jpane", [box("jl", [text("jname", "{jsel.name}"), text("jrace", "{jsel.race}")]),
                      text("jwho", "{jsel.who}")], classIf=GONE),
        lst("jgrid", "$jobs", job, classIf=GONE),
    ]


def page_ranks():
    row = button("rtile", [
        box("rt1", [text("rk", "{rank}"), text("rv", "{value}")]),
        text("rn", "{name}"),
        text("rj", "{job}"),
        bar("rbar", "$pct"),
    ], [{"set": {"unit": "{idx}"}}, {"navigate": "unit"}], classIf={"first": "$first"})
    return [
        header("RANKS", "{topName}"),
        noclan(),
        box("filters", [lst("chips", "$statTabs", button("chip", [text("chip-t", "{name}")], [{"set": {"stat": "{k}"}}],
                                                         classIf={"on": "$on"}))], classIf=GONE),
        lst("rgrid", "$top", row, classIf=GONE),
    ]


def page_compare():
    def head(side, prev_key, next_key):
        return box("chead", [
            button("step", [text("step-t", "<")], [{"set": {side: "{%s}" % prev_key}}]),
            box("cname", [text("cn", "{%s.name}" % side[-1]), text("cj", "{%s.job}" % side[-1])]),
            button("step", [text("step-t", ">")], [{"set": {side: "{%s}" % next_key}}]),
        ])
    row = box("xrow", [text("xa", "{a}", classIf={"win": "$aWin"}),
                       box("xmid", [text("xl", "{label}"), text("xd", "{diff}")]),
                       text("xb", "{b}", classIf={"win": "$bWin"})])
    return [
        header("COMPARE"),
        noclan(),
        box("cheads", [head("cmpA", "prevA", "nextA"), head("cmpB", "prevB", "nextB")], classIf=GONE),
        lst("xlist", "$cmp", row, classIf=GONE),
    ]


def page_stats():
    brow = box("brow", [text("bn", "{name}"), bar("bbar", "$pct"), text("bv", "{n}")])
    arow = box("arow", [text("al", "{name}"), text("av", "{v}")])
    return [
        header("CLAN", "{total} members"),
        noclan(),
        box("scols", [
            panel("RACES", [lst("blist", "$raceBars", brow), box("mhd sub", [text("mhd-t", "AVERAGE")]),
                            lst("alist", "$avg", arow)], "half"),
            panel("LEVELS", [lst("blist", "$levelBars", brow)], "half"),
        ], classIf=GONE),
    ]


def page_battle():
    law = box("lawrow", [text("lawf", "{forbid}"), text("lawr", "{rec}")])
    unit = box("frow", [
        box("fl1", [text("fname", "{name}"), text("fjob", "{job}  {race}"),
                    text("fside", "{side}", visibleIf="$side"), text("flv", "Lv {level}")]),
        box("fl2", [text("fhp", "HP {hpText}"), text("fmp", "MP {mpText}"), text("fmv", "{moveLine}")]),
        text("fstat", "{statLine}"),
    ], classIf={"ally": "$isAlly", "foe": "$isFoe"})
    return [
        header("BATTLE", "{battleNote}"),
        box("laws", [box("lawhd", [text("lhf", "FORBIDDEN"), text("lhr", "RECOMMEND")]),
                     lst("lawlist", "$laws", law)], visibleIf="$hasLaws"),
        lst("flist", "$foes", unit, visibleIf="$inBattle"),
        box("note", [text("note-t", "No battle running"), text("note-s", "Laws and units show here in battle.")],
            visibleIf="$noBattle"),
    ]


BUILD = {"clan": page_party, "unit": page_status, "skills": page_abilities, "jobs": page_jobs,
         "top": page_ranks, "compare": page_compare, "stats": page_stats, "battle": page_battle,
         "more": lambda: page_more()}


# The tab bar (ui-principle 2026-12-01): five of the game's tan plates and More. The open page's plate is gold. Battle fills in
# while a fight runs. Ranks, VS and Clan sit on More.
TABS = [("clan", "PARTY"), ("unit", "STATUS"), ("skills", "ABILITY"), ("jobs", "JOBS"), ("battle", "BATTLE")]
MORE = [("top", "RANKS", "Who leads each stat"), ("compare", "VS", "Two units side by side"), ("stats", "CLAN", "Races, levels, averages")]


def tabbar():
    tabs = [button("ntab", [text("ntab-t", label)], [{"navigate": pid}], classIf={"on": "$nav_" + pid}) for pid, label in TABS]
    tabs.append(button("ntab nmore", [{"type": "image", "class": "ntab-i lite", "src": "asset:ui/more.png"},
                                     {"type": "image", "class": "ntab-i dark", "src": "asset:ui/more-ink.png", "visibleIf": "$nav_more"}], [{"navigate": "more"}],
                       classIf={"on": "$nav_more"}))
    return box("tabbar", tabs)


def page_more():
    tile = lambda pid, t, sub: button("mtile", [text("mtile-t", t), text("mtile-s", sub)], [{"navigate": pid}])
    return [header("MORE"), box("mtiles", [tile(*m) for m in MORE])]


def waiting():
    return box("waiting", [box("wait", [
        box("wcard", [
            box("mhd", [text("mhd-t", "FINAL FANTASY")]),
            text("w2", "TACTICS ADVANCE"),
            text("w3", "GBA Duo companion pack"),
            button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
        ]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page", BUILD[pid]())} for pid, _, _ in PAGES]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
