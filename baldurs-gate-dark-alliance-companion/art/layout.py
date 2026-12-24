"""Builds layout.json on the 248 x 216 grid of the mockup (one unit per game pixel).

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


def widget(kind, css, *children, **props):
    if css:
        props["class"] = css
    if children:
        props["children"] = list(children)
    return {"type": kind, **props}


def box(css, *children, **props):
    return widget("box", css, *children, **props)


def image(src, x, y, w, h, css=None, **props):
    if not src.startswith(("$", "{")):
        src = "$" + src                              # a picture main.lua builds from the ROM
    return widget("image", css, src=src, style=at(x, y, w, h), **props)


def strip(key, x, y, w, **props):                  # a line of text drawn by main.lua in the game's font
    return image(key, x, y, w, 8, **props)


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def layer(*children, **props):
    return box("layer", *children, style=at(0, 0, 248, 216), **props)


TABS = ["weapons", "armor", "potions", "char", "feats", "quest", "options"]

# ------------------------------------------------------------------ on every page
common = [
    image("bg", 0, 0, 248, 216),
    strip("$head", 6, 8, 128),
    strip("$weight", 155, 8, 40),
    strip("$gold", 208, 8, 40),
    image("pillar", 168, 28, 80, 120),
    image("$hero", 168, 28, 80, 120, visibleIf="$hero"),
    strip("$hpText", 205, 150, 40),
    strip("$enText", 205, 163, 40),
    box("hpbar", style=at(171, 159, 74, 2), bindStyle={"width": "{hpW}"}),
    box("enbar", style=at(171, 172, 74, 2), bindStyle={"width": "{enW}"}),
]
nav = []
for i, name in enumerate(TABS):
    x = 3 + i * 35
    nav.append(image(f"tab_{name}", x - 1, 174, 40, 48, visibleIf=f"$nav_{name}"))
    nav.append(tap(x - 1, 178, 35, 38, [call("closePop"), {"navigate": name}]))

# ------------------------------------------------------------------ bag pages
ROWS = 5


def bag_page():
    row = box(
        "brow",
        box("equipped", style=at(2, 1, 158, 27), visibleIf="$on"),
        image("brRow", 0, 0, 168, 32, visibleIf="$off"),
        image("brRowOn", 0, 0, 168, 32, visibleIf="$on"),
        image("$icon", 0, -2, 64, 32, visibleIf="$icon"),
        strip("$name", 62, 6, 96),
        strip("$name2", 62, 17, 96, visibleIf="$name2"),
        strip("$sub", 62, 18, 96, visibleIf="$sub"),
        onClick=call("pick", "{slot}"),
    )
    return [widget("list", "brows", items="$rows", template=row, style=at(3, 27, 162, 147)),
            image("tEmpty", 32, 90, 104, 8, visibleIf="$empty"),
            tap(130, 164, 36, 14, call("scroll", 1), image("down", 14, 4, 16, 8), visibleIf="$more"),
            tap(130, 25, 36, 12, call("scroll", -1), image("up", 14, 0, 16, 8), visibleIf="$less")]


# ------------------------------------------------------------------ character
char = [image("brLine", 3, 27, 168, 16), image("labels", 3, 27, 168, 152)]
y = 29
for i in range(13):
    if i == 7:
        y += 8
    char.append(strip(f"$c{i}", 102, y, 48))
    y += 11

# ------------------------------------------------------------------ feats
feat = box(
    "frow",
    image("brFeat", 0, 0, 168, 24, visibleIf="$on"),
    image("$icon", 8, 1, 16, 16, visibleIf="$icon"),
    strip("$name", 28, 5, 88),
    *[image(f"$p{k}", 111 + k * 10, 5, 8, 8, visibleIf=f"$p{k}") for k in range(5)],
    onClick=call("pickFeat", "{id}"),
)
feats = [widget("list", "frows", items="$feats", template=feat, style=at(3, 29, 162, 119)),
         tap(136, 24, 30, 10, call("featScroll", -1), image("up", 8, 1, 16, 8), visibleIf="$less"),
         tap(136, 148, 30, 14, call("featScroll", 1), image("down", 8, 1, 16, 8), visibleIf="$more"),
         strip("$cost", 14, 166, 80), image("gem", 100, 163, 16, 16), strip("$points", 114, 166, 24)]

# ------------------------------------------------------------------ quest
qrow = box(
    "brow",
    image("brRow", 0, 0, 168, 32),
    image("key", 9, 7, 32, 16),
    strip("$name", 40, 11, 120),
    onClick=call("pickQuest", "{id}"),
)
quest = [widget("list", "brows", items="$quests", template=qrow, style=at(3, 27, 162, 147)),
         image("tEmpty", 32, 90, 104, 8, visibleIf="$empty"),
         tap(130, 164, 36, 14, call("scroll", 1), image("down", 14, 4, 16, 8), visibleIf="$more"),
         tap(130, 25, 36, 12, call("scroll", -1), image("up", 14, 0, 16, 8), visibleIf="$less")]

# ------------------------------------------------------------------ options
def opt(y):
    return image("brOpt", 3, y, 168, 32)


options = [
    strip("$tOptions", 32, 32, 104),
    opt(48),
    box("equipped", style=at(5, 49, 158, 24), visibleIf="$_writePerm"), strip("$tChanges", 16, 57, 104),
    strip("$tOn", 130, 57, 24, visibleIf="$_writePerm"),
    tap(3, 48, 162, 26, call("writePermission")),
    opt(78), strip("$tRefill", 16, 87, 144), tap(3, 78, 162, 26, call("refill")),
    opt(108), strip("$tAlerts", 16, 117, 104),
    strip("$tOn", 130, 117, 24, visibleIf="$alertsOn"), strip("$tOff", 130, 117, 24, visibleIf="$alertsOff"),
    tap(3, 108, 162, 26, call("toggleAlerts")),
    strip("$note", 3, 146, 160),
]

# ------------------------------------------------------------------ popup and alert
popup = layer(
    tap(0, 24, 168, 153, call("closePop")),
    image("popup", 6, 45, 160, 112),
    tap(6, 45, 156, 112, call("keepPop")),
    image("$popIcon", 4, 51, 64, 32, visibleIf="$popIcon"),
    strip("$popName", 10, 76, 148),
    strip("$popKind", 62, 57, 96),
    *[strip(f"$pop{i}", 16, 92 + i * 11, 136) for i in range(4)],
    image("brBtn", 42, 135, 88, 24), strip("$tClose", 40, 140, 88),
    tap(42, 135, 84, 19, call("closePop")),
    visibleIf="$popOn")
alert = layer(tap(6, 146, 156, 29, [call("openQuest"), {"navigate": "quest"}], image("alert", 0, 0, 160, 32)),
              visibleIf="$alert")

PAGES = [("weapons", bag_page()), ("armor", bag_page()), ("potions", bag_page()), ("char", char),
         ("feats", feats), ("quest", quest), ("options", options)]
pages = {"type": "pages", "state": "page", "initial": "char",
         "pages": [{"name": n, "child": box(f"page pg-{n}", *kids)} for n, kids in PAGES]}
layout = box(
    "shell",
    box("waiting", image("$waitArt", 0, 0, 248, 216, visibleIf="$waitArt"),
        strip("$wait1", 40, 90, 168, visibleIf="$wait1"), strip("$wait2", 16, 108, 216, visibleIf="$wait2"),
        visibleIf="$waiting"),
    box("main", *common, pages, alert, popup, *nav, visibleIf="$ready"),
)
(PACK / "layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1) + "\n")
print("ok")
