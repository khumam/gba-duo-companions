"""Writes layout.json: the companion rebuilt from scratch from Mega Man Zero's pause screen (art/ref/, 2026-12-01).

    python3 art/layout.py        (from the pack folder)

The pause screen's look: a dark brown floor with a fine grid, gold-edged plates with light-gold capitals ("MAIN",
"SUB", "ELEMENT"), silver name plates ("ZERO x8", "LEVEL S"), the black slots that hold icons, a dark message bar along
the bottom ("Your main weapon."), and the chosen item lit green. Pages: STATUS, ARSENAL, MISSION, plus the gear
(Wide view, GAME CHANGES). STATUS and MISSION are game-window bentos (ui-principle 7): no two neighbours the same size.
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


def label(t, cls=""):
    """The pause screen's gold-edged capital plate: MAIN, SUB, CODE NAME."""
    return box(("glabel " + cls).strip(), [text("glabel-t", t)])


def msgbar(t):
    return box("msgbar", [text("msgbar-t", t)])


def slot(src, cls=""):
    return box(("slot " + cls).strip(), [image("slot-i", src)])


# ---- pages -----------------------------------------------------------------------------------------------------------

def page_status():
    return [
        box("bento", [
            box("col-l", [
                box("win hero", [image("portrait", "$portrait"),
                                 box("plates", [box("plate", [text("plate-k", "ZERO"), text("plate-v", "x{lives}")]),
                                                box("plate rank", [text("plate-k", "LEVEL"), text("plate-v big", "{rank}")])])]),
                box("win equip", [
                    box("erow", [slot("$mainIcon", "eq"), box("etext", [box("eline", [label("MAIN"), lst("stars", "$mainStars", box("star", classIf={"on": "$on"}))]), text("ename", "{mainName}")])]),
                    box("erow", [slot("$subIcon", "eq"), box("etext", [box("eline", [label("SUB"), lst("stars", "$subStars", box("star", classIf={"on": "$on"}))]), text("ename", "{subName}")])]),
                ]),
            ]),
            box("col-r", [
                box("win code", [text("k", "CODE NAME"), text("codename", "{codeName}"), text("sub", "{codeNo}")]),
                box("win timebox", [text("k", "PLAY TIME"), text("v huge", "{time}"), text("sub", "{arsenalLine}")]),
                box("win crystal", [image("cicon", "asset:ui/crystal.png"), box("ctext", [text("k", "CRYSTAL"), text("v big", "{crystals}")])]),
            ]),
        ]),
        msgbar("Zero x{lives}  -  Level {rank}  -  {codeName}"),
    ]


def page_arsenal():
    star = box("star", classIf={"on": "$on"})
    row = button("wrow", [
        slot("$icon"),
        box("wtext", [text("wname", "{name}"), box("wline", [lst("stars", "$stars", star),
                      box("badge main", [text("badge-t", "MAIN")], visibleIf="$isMain"),
                      box("badge sub", [text("badge-t", "SUB")], visibleIf="$isSub")])]),
    ], [{"set": {"weapon": "{id}"}}], classIf={"on": "$on", "locked": "$locked"})
    return [
        box("split", [
            box("win wlist", [lst("wrows", "$weapons", row)]),
            box("win wdetail", [
                slot("$wsel.icon", "big"),
                text("dname", "{wsel.name}"),
                text("dkind", "{wsel.kind}"),
                lst("stars big", "$wsel.starList", box("star", classIf={"on": "$on"})),
                text("drole", "{wsel.role}"),
                button("ebtn", [text("ebtn-t", "SET MAIN")], [{"call": "setMain", "args": ["{wsel.id}"]}], visibleIf="$wsel.canMain"),
                button("ebtn", [text("ebtn-t", "SET SUB")], [{"call": "setSub", "args": ["{wsel.id}"]}], visibleIf="$wsel.canSub"),
            ]),
        ]),
        msgbar("Main: {mainName}   Sub: {subName}"),
    ]


def page_mission():
    seg = box("seg", classIf={"on": "$on", "low": "$low"})
    stat = lambda k, v: box("mstat", [text("k", k), text("v", v)])
    return [
        box("bento", [
            box("win lifebar", [text("k", "LIFE"), lst("segs", "$hpSegs", seg), text("v", "{hp}")]),
            box("col-r wide", [
                box("win stagebox", [box("sttext", [text("k", "IN A STAGE", visibleIf="$inStage"), text("k", "AT THE BASE", visibleIf="$atBase"),
                                                    text("sub", "{stageWord}"), text("sub", "LIFE {hpText}")]),
                                     box("lives", [text("k", "ZERO"), text("v huge", "x{lives}")])]),
                box("mgrid", [
                    box("win m3", [stat("THIS RUN", "{runTime}")]),
                    box("win m2", [stat("HITS", "{hits}")]),
                ]),
                box("mgrid", [
                    box("win m2", [stat("LOWEST", "{lowest}")]),
                    button("win m3 reset", [text("rbtn", "RESET RUN"), text("sub", "Count this run again")], [{"call": "resetRun"}]),
                ]),
            ]),
        ]),
        msgbar("Counted live while you play a stage."),
    ]


def page_settings():
    row = lambda t, cap, v, act: button("setrow", [box("set-text", [text("set-l", t), text("set-c", cap)]), text("set-v", v)], act)
    return [
        box("win setwin", [
            row("WIDE VIEW", "Shows more of the stage at the sides of the game picture.", "{_wideLabel}",
                {"call": "wideView", "args": ["toggle"]}),
            row("GAME CHANGES", "Lets ARSENAL equip a weapon as MAIN or SUB, as the pause screen does.", "{_writePermLabel}",
                {"call": "writePermission", "args": ["toggle"]}),
        ]),
        msgbar("Settings"),
    ]


PAGES = [("status", "STATUS", page_status), ("arsenal", "ARSENAL", page_arsenal), ("mission", "MISSION", page_mission)]


def tabbar():
    """The pause screen's angled gold tabs along the bottom; the open one lit green like the chosen MAIN plate."""
    tabs = [button("ntab", [text("ntab-t", lbl)], [{"navigate": pid}], classIf={"on": "$nav_" + pid}) for pid, lbl, _ in PAGES]
    tabs.append(button("ngear", [image("ngear-i", "asset:ui/gear.png")], [{"navigate": "settings"}], classIf={"on": "$nav_settings"}))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [box("win wcard", [
        label("MEGA MAN ZERO"),
        text("w1", "Load a file to see Zero's status."),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ])], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": box("page " + pid, fn())} for pid, _, fn in PAGES]
    pages.append({"name": "settings", "child": box("page settings", page_settings())})
    alert = button("alert", [text("alert-t", "{alertText}")], [{"navigate": "status"}], visibleIf="$hasAlert")
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, alert, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
