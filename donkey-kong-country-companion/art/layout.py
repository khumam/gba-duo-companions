"""Builds layout.json on the 248 x 216 grid art/ui.py draws on (one unit per game pixel).
    python3 art/layout.py"""
import json
from pathlib import Path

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


def image(src, x, y, w, h, **props):
    if not src.startswith("$"):
        src = f"asset:ui/{src}.png"
    return {"type": "image", "src": src, "style": at(x, y, w, h), **props}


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


def title(value):
    return text(value, 124, 8, 180, "", "center")


def arrows(flag, name):
    return [layer(flag, tap(0, 0, 30, 22, call(name, -1), text("<", 9, 8, 12, "big", "center")),
                  tap(218, 0, 30, 22, call(name, 1), text(">", 21, 8, 12, "big", "center")))]


TABS = [("status", "KONG STATUS"), ("levels", "LEVEL STATS"), ("island", "DK ISLAND"),
        ("scrap", "SCRAPBOOK"), ("set", "OPTIONS")]


def nav(here):
    kids = []
    for i, (name, word) in enumerate(TABS):
        x = 20 + i * 44
        kids.append(image(f"nav-{name}" + ("-on" if name == here else ""), x, 169, 32, 32))
        kids.append(tap(x - 6, 163, 44, 44, {"navigate": name}))
    kids.append(text(dict(TABS)[here], 124, 159, 180, "", "center"))
    kids.append(text("{footer}", 124, 205, 180, "", "center"))
    return kids


# ---------------------------------------------------------------- status
status = [image("bg-status", 0, 0, 248, 216), title("{banner}"),
          image("donkey", 8, 30, 88, 80), image("diddy", 58, 74, 34, 36),
          text("{lives}", 49, 120, 84, "gold", "center")]
# sizes of the two sprites come from the drawn files
from PIL import Image  # noqa: E402

for node, name, scale in ((status[2], "donkey", 2), (status[3], "diddy", 1)):
    w, h = Image.open(PACK / f"assets/ui/{name}.png").size
    s = node["style"]
    s["width"], s["height"] = px(w * scale), px(h * scale)
for i in range(4):
    status.append(image(f"kong{i}", 108 + i * 33, 31, 14, 20, visibleIf=f"$k{i}"))
    status.append(image(f"kong{i}-off", 108 + i * 33, 31, 14, 20, visibleIf=f"$n{i}"))
status += [text("{kongText}", 168, 51, 140, "", "center"),
           image("banana", 102, 68, 24, 38), text("Bananas", 134, 74), text("{bananas}", 134, 90, 60, "gold"),
           box("gauge", box("fill", bindStyle={"width": "{bananaW}"}), style=at(196, 90, 39, 7)),
           image("barrel", 101, 110, 22, 32), text("{bonusLabel}", 128, 122, 70), text("{bonus}", 234, 122, 40, "gold", "right"),
           tap(96, 26, 146, 115, call("openCurrent"))]
w, h = Image.open(PACK / "assets/ui/banana.png").size
next(n for n in status if n.get("src") == "asset:ui/banana.png")["style"].update({"width": px(w), "height": px(h)})

# ---------------------------------------------------------------- level stats
row = box("row",
          text("{name}", 6, 4, 150, "", classIf={"gold": "$here", "green": "$perfect"}),
          text("{bonus}", 163, 4, 32, "", "center", classIf={"gold": "$here", "green": "$perfect"}),
          text("{kong}", 204, 4, 36, "", "center", classIf={"gold": "$here", "green": "$perfect"}),
          classIf={"on": "$here"}, onClick=call("pickLevel", "{id}"))
levels = [image("bg-levels", 0, 0, 248, 216), title("{worldName}"), *arrows("$canTurn", "world"),
          text("Level Name", 14, 31), image("barrel-s", 164, 27, 11, 16),
          *[image(f"kong{i}-s", 189 + i * 11, 29, 11, 13) for i in range(4)],
          lst("$rows", row, 8, 47, 231, 93, "rows")]

# ---------------------------------------------------------------- island
wrow = box("wrow",
           text("{name}", 6, 2, 160, "", classIf={"gold": "$here"}),
           text("{done}", 224, 2, 50, "", "right"),
           onClick=call("openWorld", "{w}"))
island = [image("bg-island", 0, 0, 248, 216), title("Donkey Kong Island"),
          lst("$worlds", wrow, 8, 29, 231, 78, "wrows"),
          text("Levels", 48, 112, 70, "", "center"), text("{totalLevels}", 48, 124, 70, "gold", "center"),
          text("Bonus", 124, 112, 70, "", "center"), text("{totalBonus}", 124, 124, 70, "gold", "center"),
          text("KONG", 200, 112, 70, "", "center"), text("{totalKong}", 200, 124, 70, "gold", "center")]

# ---------------------------------------------------------------- scrapbook
def covers(flag, cols, rows):
    """Black boxes over the puzzle pieces not found yet; cols / rows are (start, size) in percent."""
    return [box("cover", visibleIf=f"${flag}{r * 3 + c}",
                style={"position": "absolute", "left": f"{x}%", "top": f"{y}%", "width": f"{w}%", "height": f"{h}%"})
            for r, (y, h) in enumerate(rows) for c, (x, w) in enumerate(cols)]


# a wide puzzle: 200 x 139 screen px cut at 72 / 136 and 72, inside a 212 x 151 frame crop
IN_FRAME = ([(2.83, 33.96), (36.79, 30.19), (66.98, 30.19)], [(3.97, 47.68), (51.65, 44.37)])
IN_PHOTO = ([(0, 36), (36, 32), (68, 32)], [(0, 51.8), (51.8, 48.2)])
photo = box("photo",
            {"type": "image", "src": "$src", "class": "fill-img"},
            *covers("m", *IN_FRAME),
            bindStyle={"left": "{x}", "top": "{y}", "width": "{w}", "height": "{h}"},
            onClick=call("openPhoto", "{n}"))
scrap = [image("bg-scrap", 0, 0, 248, 216), title("Scrapbook"), *arrows("$canTurn", "turn"),
         lst("$photos", photo, 36, 23, 175, 117, "stage"),
         text("{found}", 8, 132, 40), text("{pageText}", 240, 132, 40, "", "right"),
         layer("$popPhoto",
               tap(0, 0, 248, 216, call("closePop"), box("shade", style=at(0, 0, 248, 216))),
               box("photo", {"type": "image", "src": "$popPhoto", "class": "fill-img"},
                   *covers("pm", *IN_PHOTO),
                   bindStyle={"left": "{popX}", "top": "{popY}", "width": "{popW}", "height": "{popH}"},
                   onClick=call("closePop")))]


# ---------------------------------------------------------------- options
def option(y, label, value, on_click):
    return [text(label, 28, y + 12, 120), text(value, 220, y + 12, 80, "gold", "right"),
            tap(16, y, 216, 32, on_click)]


options = [image("bg-set", 0, 0, 248, 216), title("Options"),
           *option(30, "Game Changes", "{_writePermLabel}", call("writePermission")),
           *option(70, "Lives to 9", "{livesNow}", call("maxLives")),
           text("{note}", 124, 122, 200, "", "center")]

# ---------------------------------------------------------------- popup of a level
levels.append(layer("$popOn",
                    tap(0, 0, 248, 216, call("closePop"), box("shade", style=at(0, 0, 248, 216))),
                    image("pop", 0, 0, 248, 216),
                    text("{popName}", 124, 52, 190, "gold", "center"), text("{popWorld}", 124, 66, 190, "", "center"),
                    image("barrel", 40, 82, 22, 32), text("Bonus Rooms", 68, 94, 100), text("{popBonus}", 208, 94, 40, "gold", "right"),
                    text("KONG Letters", 68, 118, 100), text("{popKong}", 208, 118, 40, "gold", "right"),
                    text("{popState}", 124, 135, 190, "", "center")))

PAGES = [("status", status), ("levels", levels), ("island", island), ("scrap", scrap), ("set", options)]
pages = {"type": "pages", "state": "page", "initial": "status",
         "pages": [{"name": n, "child": box("page", *kids[:1], *kids[1:], *nav(n)) if n not in ("levels", "scrap")
                    else box("page", *kids[:-1], *nav(n), kids[-1])} for n, kids in PAGES]}
layout = box("shell",
             layer("$waiting", image("bg-wait", 0, 0, 248, 216),
                   {"type": "text", "text": "DONKEY KONG COUNTRY", "class": "waitTitle", "style": at(24, 84, 200, 30)},
                   {"type": "text", "text": "GBA Duo companion pack", "class": "waitSub", "style": at(24, 122, 200, 12)}),
             box("main", pages, visibleIf="$ready"))
(PACK / "layout.json").write_text(json.dumps(layout, indent=1) + "\n")
