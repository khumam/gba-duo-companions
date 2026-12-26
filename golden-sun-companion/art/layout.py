"""Writes layout.json for the Golden Sun companions (redesign 2026-12-13: the game's own menu windows).

    python3 art/layout.py        (from the pack folder; the same file is used by Golden Sun and The Lost Age)

Every window is a picture screens.lua draws with the frame and font of the player's ROM; this only places the
pictures, the icons and the tap areas. Positions are game pixels on a 248 x 216 screen; 1 game px = 2.168 css px
(5 device px on the Thor).
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.basename(os.path.dirname(HERE))
DJINN_PER_ELEMENT = 18 if "lost-age" in PACK else 7
AP = 2.168
NAV = (("party", 0, 72), ("djinn", 72, 64), ("maps", 136, 56), ("options", 192, 56))


def px(v):
    return (f"{v * AP:.3f}".rstrip("0").rstrip(".") + "px") if v else "0"


def at(x, y, w=None, h=None):
    style = {"position": "absolute", "left": px(x), "top": px(y)}
    if w is not None:
        style["width"] = px(w)
    if h is not None:
        style["height"] = px(h)
    return style


def box(x, y, w, h, *children, css=None, **extra):
    n = {"type": "box", "style": at(x, y, w, h), "children": list(children), **extra}
    if css:
        n["class"] = css
    return n


def image(src, x, y, w, h, **extra):
    return {"type": "image", "src": src, "style": at(x, y, w, h), **extra}


def tap(x, y, w, h, *actions, **extra):
    return {"type": "button", "class": "tap", "style": at(x, y, w, h), "onClick": list(actions), **extra}


def setv(**values):
    return {"set": values}


def layer(*children, **extra):
    return {"type": "box", "class": "layer", "children": list(children), **extra}


def scroll(x, y, w, h, sheet):
    return box(x, y, w, h, sheet, css="scroll")


def sheet(pictures, *overlays):
    """What scrolls: the list pictures one under the other (they give the height) with taps and icons on top."""
    return {"type": "box", "class": "sheet", "children": list(pictures) + list(overlays)}


def strip(src, height):
    """A list picture as wide as the window; its height comes from the script (an image needs both to be scaled)."""
    return {"type": "image", "src": src, "class": "strip", "bindStyle": {"height": "{%s}" % height}}


def cell(i):
    """Where the i-th entry of a two-column list sits (screens.lua draws the same)."""
    return 8 + (i % 2) * 112, (i // 2) * 16


def hand():
    return box(0, 0, 16, 16, image("$party.hand", 0, 0, 16, 16), visibleIf="$party.hasHand",
               bindStyle={"left": "{party.handX}", "top": "{party.handY}"}, css="hand")


# ---- PARTY ----------------------------------------------------------------------------------------------------------

def selector():
    nodes = [image("$party.sel", 0, 0, 248, 40)]
    for k in range(4):
        nodes.append(tap(8 + k * 56, 4, 54, 32, setv(member="{party.pick%d}" % k, item=0, spell=0),
                         visibleIf="$party.has%d" % k))
    nodes.append(tap(230, 4, 18, 32, setv(member="{party.otherFirst}", item=0, spell=0), visibleIf="$party.hasMore"))
    nodes.append(image("$party.tabs", 0, 40, 248, 24))
    for i, name in enumerate(("status", "items", "psy")):
        nodes.append(tap(8 + i * 78, 42, 76, 20, setv(ptab=name)))
    return nodes


def status_view():
    nodes = [image("$party.body", 0, 64, 248, 128),
             image("$party.portrait", 8, 72, 32, 32, visibleIf="$party.hasPortrait")]
    for i, x in enumerate((138, 166, 194, 222), 1):
        nodes.append(image("$party.orb%d" % i, x, 126, 8, 8))
    return layer(*nodes, visibleIf="$ptStatus")


def item_view():
    cells = []
    for i in range(16):
        x, y = cell(i)
        key = "party.it%d" % i
        cells.append(box(x, y, 112, 16,
                         tap(0, 0, 112, 16, setv(item=i)),
                         image("$%s.icon" % key, 0, 0, 16, 16, visibleIf="$%s.hasIcon" % key),
                         image("$%s.mark" % key, 9, 8, 8, 8, visibleIf="$%s.equipped" % key),
                         image("$%s.qty" % key, 0, 8, 16, 8, visibleIf="$%s.stacked" % key),
                         visibleIf="$%s.on" % key))
    return layer(image("$party.box", 0, 64, 248, 104),
                 scroll(8, 72, 232, 88, sheet([strip("$party.list", "party.listH")], *cells, hand())),
                 image("$party.desc", 0, 168, 248, 24), visibleIf="$ptItems")


def psy_view():
    cells = []
    for i in range(32):
        x, y = cell(i)
        key = "party.sp%d" % i
        cells.append(box(x, y, 112, 16,
                         tap(0, 0, 112, 16, setv(spell=i)),
                         image("$%s.icon" % key, 0, 0, 16, 16, visibleIf="$%s.hasIcon" % key),
                         visibleIf="$%s.on" % key))
    return layer(image("$party.box", 0, 64, 248, 104),
                 scroll(8, 72, 232, 88, sheet([strip("$party.list", "party.listH")], *cells, hand())),
                 image("$party.desc", 0, 168, 248, 24), visibleIf="$ptPsy")


def page_party():
    return layer(*selector(), status_view(), item_view(), psy_view())


# ---- DJINN ----------------------------------------------------------------------------------------------------------

def page_djinn():
    cells = []
    for e in range(4):
        for i in range(DJINN_PER_ELEMENT):
            cells.append(tap(e * 58, i * 16, 56, 16, setv(djinn=e * 32 + i + 1)))
    pictures = [strip("$djinn.list0", "djinn.list0H")]
    if DJINN_PER_ELEMENT > 9:
        pictures.append(strip("$djinn.list1", "djinn.list1H"))
    nodes = [image("$djinn.body", 0, 0, 248, 160)]
    for e in range(4):
        nodes.append(image("$djinn.orb%d" % (e + 1), 10 + e * 58, 9, 8, 8))
    nodes.append(scroll(8, 20, 232, 132, sheet(pictures, *cells)))
    nodes.append(image("$djinn.desc", 0, 160, 248, 32))
    return layer(*nodes)


# ---- MAP ------------------------------------------------------------------------------------------------------------

def page_map():
    frame = {"type": "box", "class": "map-frame", "visibleIf": "$map.on",
             "bindStyle": {"aspect-ratio": "{map.ratio}"}, "children": [
                 {"type": "image", "class": "map-img", "src": "$map.image"},
                 {"type": "box", "class": "map-me", "visibleIf": "$map.hasMe",
                  "bindStyle": {"left": "{map.mx}", "top": "{map.my}"}},
             ]}
    # takes pinch / drag and the - + keys (app 1.0.3+); the keys sit outside it so they keep their size
    stage = box(8, 8, 232, 176, frame, css="map-stage", zoom={"min": 1, "max": 4, "state": "mapZoom"})
    keys = []
    for name, x, way in (("zoomOut", 192, "out"), ("zoomIn", 216, "in")):
        keys.append(image("$maps.%s" % name, x, 164, 24, 24, visibleIf="$map.on"))
        keys.append(tap(x, 164, 24, 24, {"zoom": way, "state": "mapZoom"}, visibleIf="$map.on"))
    return layer(image("$maps.frame", 0, 0, 248, 192), stage, *keys)


# ---- OPTIONS --------------------------------------------------------------------------------------------------------

def page_options():
    def value(y, label):
        return {"type": "text", "class": "value", "style": at(168, y, 68, 14), "text": label}

    return layer(image("$options.frame", 0, 0, 248, 192),
                 value(36, "{_wideLabel}"), value(86, "{_ambientLabel}"),
                 tap(8, 28, 232, 46, {"call": "wideView", "args": ["toggle"]}),
                 tap(8, 78, 232, 46, {"call": "ambientView", "args": ["toggle"]}))


# ---- frame ----------------------------------------------------------------------------------------------------------

def waiting():
    nodes = [image("$boot.picture", 36, 64, 176, 64)]
    for i in range(4):
        nodes.append(image("$boot.orb%d" % (i + 1), 96 + i * 16, 98, 8, 8))
    return layer(*nodes, visibleIf="$waiting")


def build():
    pages = [{"name": "party", "child": page_party()}, {"name": "djinn", "child": page_djinn()},
             {"name": "maps", "child": page_map()}, {"name": "options", "child": page_options()}]
    nav = [image("$nav", 0, 192, 248, 24)]
    for name, x, w in NAV:
        nav.append(tap(x, 192, w, 24, setv(page=name)))
    main = {"type": "box", "class": "main", "children": [
        waiting(),
        layer({"type": "pages", "class": "stage", "state": "page", "initial": "party", "pages": pages}, *nav,
              visibleIf="$ready"),
    ]}
    return {"type": "box", "class": "shell", "children": [main]}


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("wrote", out)
