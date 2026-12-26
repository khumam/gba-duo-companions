"""Builds layout.json on the 248 x 216 grid art/ui.py draws on (one unit per game pixel).
    python3 art/layout.py"""
import json
from pathlib import Path

from PIL import Image

PACK = Path(__file__).resolve().parents[1]
AP = 2.168


def px(v):
    return f"{v * AP:.3f}".rstrip("0").rstrip(".") + "px" if v else "0"


def at(x, y, w=None, h=None):
    s = {"position": "absolute", "left": px(x), "top": px(y)}
    if w is not None:
        s["width"] = px(w)
    if h is not None:
        s["height"] = px(h)
    return s


def box(css, *children, **props):
    n = {"type": "box", **props}
    if css:
        n["class"] = css
    if children:
        n["children"] = list(children)
    return n


def size(name):
    return Image.open(PACK / f"assets/ui/{name}.png").size


def image(name, x, y, **props):
    w, h = size(name)
    return {"type": "image", "src": f"asset:ui/{name}.png", "style": at(x, y, w, h), **props}


def mid(name, cx, cy, **props):
    w, h = size(name)
    return image(name, cx - w // 2, cy - h // 2, **props)


def text(value, x, y, w=None, css="", align="left", **props):
    """One line of the game's 8 px font with its top at y."""
    w = w or 100
    if align == "center":
        x -= w / 2
    elif align == "right":
        x -= w
    s = at(x, y, w, 9)
    s["text-align"] = align
    return {"type": "text", "text": value, "style": s, "class": css, **props}


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def lst(items, template, x, y, w, h, css):
    return {"type": "list", "items": items, "template": template, "class": css, "style": at(x, y, w, h)}


def layer(flag, *kids, **props):
    return box("layer", *kids, style=at(0, 0, 248, 216), visibleIf=flag, **props)


def title(name):
    return {"type": "image", "src": f"asset:ui/{name}.png", "style": at(4, 5, 240, 28)}


TABS = [("status", "KONG STATUS"), ("levels", "LEVEL STATS"), ("island", "CROCODILE ISLE"),
        ("scrap", "SCRAPBOOK"), ("set", "OPTIONS")]


def nav(here):
    kids = [text(dict(TABS)[here], 124, 160, 180, "", "center")]
    for i, (name, _) in enumerate(TABS):
        cx = 40 + i * 42
        kids.append(image(f"nav-{name}" + ("-on" if name == here else ""), cx - 18, 174))
        kids.append(tap(cx - 21, 171, 42, 42, {"navigate": name}))
    return kids


# ---------------------------------------------------------------- status
status = [image("bg", 0, 0),
          {"type": "image", "src": "$titleSrc", "style": at(4, 5, 240, 28), "visibleIf": "$hasTitle"},
          text("{worldName}", 124, 14, 200, "", "center", visibleIf="$noTitle"),
          text("{place}", 124, 35, 220, "gold", "center"),
          mid("diddy", 40, 62), mid("dixie", 66, 66),
          text("Lives {lives}", 52, 86, 90, "", "center"),
          text("{time}", 52, 102, 90, "", "center"),
          text("{who}", 52, 118, 90, "gold", "center")]
for key, x, y in (("dk", 130, 66), ("banana", 196, 66), ("krem", 130, 112), ("feather", 196, 112)):
    status += [mid(f"coin-{key}", x, y), text("{%s}" % key, x + 18, y - 4, 40, "gold")]
status += [text("Levels {cleared}", 124, 142, 200, "", "center"),
           tap(20, 30, 208, 22, call("openCurrent")),
           tap(106, 46, 138, 92, {"navigate": "island"})]

# ---------------------------------------------------------------- level stats
tone = {"gold": "$here", "green": "$perfect"}
row = box("row",
          image("star", 0, -2, visibleIf="$here"),
          text("{name}", 16, 2, 134, "", classIf=tone),
          text("{bonus}", 150, 2, 28, "", "center", classIf=tone),
          text("{dk}", 180, 2, 28, "", "center", classIf=tone),
          text("{feather}", 208, 2, 28, "", "center", classIf=tone),
          onClick=call("pickLevel", "{id}"))
levels = [image("bg", 0, 0),
          {"type": "image", "src": "$titleSrc", "style": at(4, 5, 240, 28), "visibleIf": "$hasTitle"},
          text("{worldName}", 124, 14, 200, "", "center", visibleIf="$noTitle"),
          text("Level", 24, 36), text("Bonus", 172, 36, 40, "", "center"), mid("coin-dk-s", 202, 40),
          mid("coin-feather-s", 229, 40),
          lst("$rows", row, 8, 47, 232, 100, "rows"),
          layer("$canTurn",
                image("btn-l", 6, 150), tap(0, 144, 46, 26, call("world", -1)),
                image("btn-r", 242 - size("btn-r")[0], 150), tap(202, 144, 46, 26, call("world", 1)))]

# ---------------------------------------------------------------- island
wrow = box("wrow",
           image("star", 4, -2, visibleIf="$here"),
           text("{name}", 26, 2, 150, "", classIf={"gold": "$here"}),
           text("{done}", 214, 2, 50, "", "right", classIf={"gold": "$here"}),
           onClick=call("openWorld", "{w}"))
island = [image("bg", 0, 0), title("title-gyro"),
          lst("$worlds", wrow, 8, 35, 232, 96, "wrows")]
for label, key, x in (("DK Coins", "totalDk", 46), ("Kremkoins", "totalKrem", 124), ("Feathers", "totalFeather", 204)):
    island += [text(label, x, 135, 76, "", "center"), text("{%s}" % key, x, 147, 76, "gold", "center")]

# ---------------------------------------------------------------- scrapbook
photo = box("photo",
            {"type": "image", "src": "$src", "class": "fill-img"},
            bindStyle={"left": "{x}", "top": "{y}", "width": "{w}", "height": "{h}"},
            onClick=call("openPhoto", "{n}"))
scrap = [image("bg-scrap", 0, 0), title("title-scrap"),
         {"type": "image", "src": "$pageSrc", "style": at(34, 29, 180, 130)},
         lst("$photos", photo, 34, 29, 180, 130, "stage"),
         image("btn-l", 1, 82), tap(0, 60, 31, 70, call("turn", -1)),
         image("btn-r", 247 - size("btn-r")[0], 82), tap(217, 60, 31, 70, call("turn", 1)),
         text("{found}", 14, 160, 50), text("{pageText}", 234, 160, 50, "", "right")]
scrap_pop = layer("$popPhoto",
                  tap(0, 0, 248, 216, call("closePop"), box("shade", style=at(0, 0, 248, 216))),
                  box("card", {"type": "image", "src": "$popPhoto", "class": "fill-img"},
                      bindStyle={"left": "{popX}", "top": "{popY}", "width": "{popW}", "height": "{popH}"},
                      onClick=call("closePop")))


# ---------------------------------------------------------------- options
def option(y, label, value, on_click):
    return [image("star", 26, y + 6), text(label, 48, y + 10, 120), text(value, 214, y + 10, 80, "gold", "right"),
            tap(20, y, 208, 29, on_click)]


options = [image("bg-set", 0, 0),
           text("Options", 124, 18, 120, "", "center"),
           *option(40, "Game Changes", "{_writePermLabel}", call("writePermission")),
           *option(76, "Lives to 99", "x{lives}", call("maxLives")),
           text("{note}", 124, 122, 220, "", "center")]

# ---------------------------------------------------------------- popup of a level
level_pop = layer("$popOn",
                  tap(0, 0, 248, 216, call("closePop"), box("shade", style=at(0, 0, 248, 216))),
                  image("pop", 0, 0),
                  text("{popName}", 124, 52, 190, "gold", "center"), text("{popWorld}", 124, 66, 190, "", "center"),
                  mid("coin-krem-s", 52, 86), text("Bonus Rooms", 74, 82, 120), text("{popBonus}", 208, 82, 50, "gold", "right"),
                  mid("coin-dk-s", 52, 104), text("DK Coin", 74, 100, 90), text("{popDk}", 208, 100, 60, "gold", "right"),
                  mid("coin-feather-s", 52, 122), text("Golden Feather", 74, 118, 124),
                  text("{popFeather}", 208, 118, 40, "gold", "right"),
                  text("{popState}", 124, 136, 190, "", "center"))

PAGES = [("status", status, []), ("levels", levels, [level_pop]), ("island", island, []),
         ("scrap", scrap, [scrap_pop]), ("set", options, [])]
pages = {"type": "pages", "state": "page", "initial": "status",
         "pages": [{"name": n, "child": box("page", *kids, *nav(n), *over)} for n, kids, over in PAGES]}
layout = box("shell",
             layer("$waiting", image("bg-wait", 0, 0),
                   {"type": "text", "text": "DONKEY KONG COUNTRY 2", "class": "waitTitle", "style": at(24, 80, 200, 36)},
                   {"type": "text", "text": "GBA Duo companion pack", "class": "waitSub", "style": at(24, 124, 200, 12)}),
             box("main", pages, visibleIf="$ready"))
(PACK / "layout.json").write_text(json.dumps(layout, indent=1) + "\n")
