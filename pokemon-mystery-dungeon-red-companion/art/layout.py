"""Writes layout.json: the companion built from Red Rescue Team's own menus (art/ref/, 2026-12-01).

    python3 art/layout.py        (from the pack folder)

The game's look: navy windows (#214a6b) with a rounded pink frame (green for the Toolbox), small title tabs sitting on
top of a window ("Leoni", "Mosse di Giallo"), white text, cyan numbers ("16025 pt."), yellow type names, green move
names, a white cursor triangle and a message window along the bottom. Pages follow the base menu: Team (Squadra),
Friends, Items (Strumenti), Base. Words come from Lua in the game's language. TEAM and BASE are game-window bentos
(ui-principle 7): no two neighbours the same size.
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


def tab(t, right=None):
    """The small title window that sits on a window's top edge ("Leoni", "Portastrumenti A")."""
    kids = [box("ttab", [text("ttab-t", t)]), box("grow")]
    if right:
        kids.append(right)
    return box("top", kids)


def msg(children, **kw):
    return box("win msg", children, **kw)


def kv(k, v, cls=""):
    return box(("kv " + cls).strip(), [text("k", k), text("v", v)])


# ---- pages -----------------------------------------------------------------------------------------------------------

def page_team():
    chip = button("chip", [image("chip-cur", "asset:ui/cursor.png", visibleIf="$on"), text("chip-t", "{name}")],
                  [{"set": {"member": "{slot}", "move": ""}}], classIf={"on": "$on"})
    typ = box("type", [text("type-t", "{name}")], bindStyle={"--c": "{col}"})
    mv = button("mv", [image("mv-cur", "asset:ui/cursor.png", visibleIf="$on"), text("mv-t", "{name}")],
                [{"set": {"move": "{i}"}}], classIf={"on": "$on", "linked": "$linked"})
    return [
        tab("{teamName}", lst("chips", "$members", chip)),
        box("tbento", [
            box("win hero", [
                box("face", [image("face-i", "$sel.face", visibleIf="$sel.hasFace"),
                             image("body-i", "$sel.body", visibleIf="$sel.hasBody")]),
                box("htext", [
                    box("hname", [text("nick", "{sel.name}"), box("grow"), text("lv", "{L.lv} {sel.level}")]),
                    text("species", "{sel.species}"),
                    lst("types", "$sel.types", typ),
                    box("held", [text("k", "{L.item}"), text("held-v", "{sel.item}", classIf={"has": "$sel.hasItem"})]),
                ]),
            ]),
            box("win stats", [
                kv("{L.hp}", "{sel.hp}"),
                kv("{L.atk} / {L.def}", "{sel.atk} / {sel.def}"),
                kv("{L.spa} / {L.spd}", "{sel.spa} / {sel.spd}"),
                kv("{L.iq}", "{sel.iq}"),
                kv("{L.exp}", "{sel.exp}"),
            ]),
        ]),
        # moves beside their text, 2 : 3 (ui-principle 7c: no two full-width boxes stacked)
        box("trow", [
            box("win moves", [lst("mvgrid", "$moves", mv)]),
            msg([text("msg-t", "{mvDesc}")]),
        ]),
    ]


def page_friends():
    """A friend area: every recruit as its dungeon sprite, name and level; tap one to open it on TEAM."""
    tile = button("ftile", [
        box("f-spr", [image("f-img", "$icon", visibleIf="$hasIcon")]),
        box("f-line", [image("f-cur", "asset:ui/cursor.png", visibleIf="$on"), text("f-name", "{name}")]),
        box("f-line", [text("f-sp", "{species}"), box("grow"), text("f-lv", "{level}")]),
        box("f-team", [text("f-team-t", "T")], visibleIf="$team"),
    ], [{"set": {"member": "{slot}", "move": ""}}, {"navigate": "team"}], classIf={"on": "$on", "team": "$team"})
    return [
        tab("{L.friends}", text("count", "{nFriends}")),
        box("win flist", [box("fscroll", [lst("fgrid", "$friends", tile)])]),
    ]


def page_items():
    def irow(cls):
        return button("irow " + cls, [image("i-cur", "asset:ui/cursor.png", visibleIf="$on"), text("i-name", "{name}"),
                                      box("grow"), text("i-q", "{qty}")],
                      [{"set": {"item": "{key}"}}], classIf={"on": "$on"})
    return [
        box("isplit", [
            box("icol narrow", [
                tab("{L.toolbox}"),
                box("win tool", [box("iscroll", [lst("irows", "$toolbox", irow("t")),
                                                 text("empty", "-", visibleIf="$toolEmpty")]),
                                 text("foot", "{nTool}/20")]),
            ]),
            box("icol wide", [
                tab("{L.storage}", text("count", "{nStore}")),
                box("win store", [box("keeper", [image("keeper-i", "$keeper"), text("keeper-t", "Kangaskhan")], visibleIf="$hasKeeper"),
                                  box("iscroll", [lst("irows", "$storage", irow("s")),
                                                  text("empty", "-", visibleIf="$storeEmpty")])]),
            ]),
        ]),
        msg([
            box("ihead", [text("iname", "{isel.name}"), box("grow"),
                          button("ibtn", [text("ibtn-t", "{L.take}")], [{"call": "take", "args": ["{isel.key}"]}, {"set": {"item": ""}}],
                                 visibleIf="$isel.canTake"),
                          button("ibtn", [text("ibtn-t", "{L.store}")], [{"call": "store", "args": ["{isel.key}"]}, {"set": {"item": ""}}],
                                 visibleIf="$isel.canStore")]),
            text("msg-t small", "{isel.desc}"),
            text("note", "{isel.note}"),
        ], visibleIf="$hasIsel"),
    ]


def page_base():
    seg = box("rseg", classIf={"on": "$on"})
    return [
        tab("{teamName}"),
        box("bento", [
            box("bcol wide", [
                box("win rank", [
                    box("crew-row", [
                        lst("crew", "$crew", image("crew-i", "$img"), visibleIf="$hasCrew"),
                        box("crew-t", [text("k", "{L.leader}"), text("cname", "{leaderName}"),
                                       text("sub", "{L.members} {teamSize}")]),
                    ]),
                    text("rname", "{rankName}"),
                    box("rpts", [text("big cyan", "{points}"), text("unit", "{L.points}")]),
                    lst("rsegs", "$rankSegs", seg),
                    text("rnext", "{toNext}"),
                ]),
                box("brow", [
                    box("win jobs", [text("k", "{L.jobs}"), text("v cyan big", "{jobs}"), text("sub", "{L.rescues}")]),
                    box("win ptime", [text("k", "{L.time}"), text("v big", "{time}")]),
                ]),
            ]),
            box("bcol narrow", [
                box("win money", [text("k", "{L.money}"), text("v cyan big", "{money}")]),
                box("win bank", [
                    box("banker", [image("banker-i", "$banker")], visibleIf="$hasBanker"),
                    text("k", "{L.bank}"), text("v cyan huge", "{bank}"),
                    text("sub", "{L.total} {total}"),
                ]),
                button("win recs", [
                    box("recs-top", [text("k", "{L.recruits}"), box("grow"), text("v big", "{nFriends}")]),
                    text("sub", "{L.best} {bestName} {L.lv} {bestLv}"),
                ], [{"navigate": "friends"}]),
            ]),
        ]),
    ]


def page_map():
    """MAP: one window, two pictures. World = the game's world map (from the ROM) with a dot on every dungeon the team
    can go to; Dungeon = the floor being explored, drawn from RAM the way the game's map overlay draws it, with the
    leader's sprite, the team, foes in sight and items seen. The pills switch; the map pinches / zooms."""
    seg = box("mseg", [
        button("mpill", [text("mpill-t", "{M.world}")], [{"set": {"mapMode": "world"}}, {"zoom": "reset", "state": "mapZoom"}],
               classIf={"on": "$modeWorld"}),
        button("mpill", [text("mpill-t", "{M.dungeon}")], [{"set": {"mapMode": "dungeon"}}, {"zoom": "reset", "state": "mapZoom"}],
               classIf={"on": "$modeDungeon"}),
    ])
    quarters = [box("wq q%d" % k, [image("wq-i", "$q%dland" % k, visibleIf="$q%dhasland" % k),
                                   image("wq-i", "$q%dover" % k, visibleIf="$q%dhasover" % k)]) for k in (1, 2, 3, 4)]
    dot = button("wdot", [box("wdot-i")], [{"set": {"wsel": "{id}"}}],
                 classIf={"cleared": "$cleared", "job": "$job", "on": "$on", "here": "$here"},
                 bindStyle={"left": "{x}%", "top": "{y}%"})
    me = box("me", [image("me-i", "$meImg", visibleIf="$hasMeImg"), box("me-dot", visibleIf="$noMeImg")],
             visibleIf="$hasMe", bindStyle={"left": "{meX}%", "top": "{meY}%"})
    mark = box("fmark", classIf={"team": "$team", "foe": "$foe", "item": "$item", "trap": "$trap"}, bindStyle={"left": "{x}%", "top": "{y}%"})
    wstage = box("wstage", quarters + [lst("wdots", "$dots", dot), me], visibleIf="$worldReady")
    dstage = box("dstage", [image("floor-i", "$floorImg", visibleIf="$hasFloorImg"), lst("fmarks", "$marks", mark), me],
                 visibleIf="$hasFloor")
    world = box("mview", [wstage, text("mnote", "{M.loading}", visibleIf="$worldLoading")], visibleIf="$modeWorld")
    dungeon = box("mview", [dstage, text("mnote wrap", "{M.outside}", visibleIf="$noFloor")], visibleIf="$modeDungeon")
    zoomkeys = box("zkeys", [
        button("zkey", [text("zkey-t", "-")], {"zoom": "out", "state": "mapZoom"}),
        button("zkey", [text("zkey-t", "+")], {"zoom": "in", "state": "mapZoom"}),
    ])
    title = box("ttab mtab", [text("ttab-t", "{mapTitle}"), text("mfloor", "{mapSub}", visibleIf="$hasMapSub")])
    return [
        box("top", [title, box("grow"), seg]),
        box("win mapwin", [
            box("mzoom", [world, dungeon], zoom={"min": 1, "max": 4, "state": "mapZoom"}),
            box("minfo", [
                text("minfo-t", "{mapInfo}", visibleIf="$hasMapInfo"),
                box("mkey", [box("mk-dot k1"), text("minfo-t", "{keyA}")], visibleIf="$hasKeys"),
                box("mkey", [box("mk-dot k2"), text("minfo-t", "{keyB}")], visibleIf="$hasKeys"),
                text("minfo-t stairs", "{keyC}", visibleIf="$hasKeys", classIf={"found": "$stairsFound"}),
            ], visibleIf="$hasChip", classIf={"dun": "$modeDungeon"}),
            zoomkeys,
        ]),
    ]


def page_settings():
    return [
        tab("Settings"),
        box("win setwin", [
            button("setrow", [box("set-text", [text("set-l", "GAME CHANGES"),
                                               text("set-c", "Lets Items take a thing from Kangaskhan Storage into the Toolbox, "
                                                             "or put one back, as the storage does.")]),
                              text("set-v", "{_writePermLabel}")],
                   {"call": "writePermission", "args": ["toggle"]}),
        ]),
    ]


PAGES = [("team", "{L.team}", page_team), ("friends", "{L.friends}", page_friends), ("items", "{L.items}", page_items),
         ("map", "{Lmap}", page_map), ("base", "{L.base}", page_base)]


def tabbar():
    """The base menu as a bar: a pink-framed navy window, the open word with the white cursor and cyan letters."""
    tabs = [button("ntab", [image("ntab-cur", "asset:ui/cursor.png"), text("ntab-t", lbl)],
                   [{"navigate": pid}], classIf={"on": "$nav_" + pid}) for pid, lbl, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("win wcard", [
        box("ttab", [text("ttab-t", "Rescue Team")]),
        text("w1", "POKéMON MYSTERY DUNGEON"),
        text("w2", "Continue your adventure to open the team's records."),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    pages.append({"name": "settings", "child": box("page settings", page_settings())})
    alerts = [button("alert", [text("alert-t", "{alertText}")], [{"navigate": pg}], visibleIf="$alert" + pg.capitalize())
              for pg in ("team", "friends", "base")]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, *alerts, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
