"""Builds layout.json. Everything sits on the 248 x 216 grid of the mockup (one unit per game pixel); every window
position is the one art/ui.py drew.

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
        src = f"asset:ui/{src}.png"
    return widget("image", css, src=src, style=at(x, y, w, h), **props)


def text(value, x, y, w=None, css=None, **props):
    return widget("text", css, text=value, style=at(x, y, w), **props)


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def num(key, x, y, chars, css=None, **props):     # a number strip drawn by main.lua: 8 units a character
    return image(key, x, y - 3, 8 * chars, 16, css, **props)   # the glyphs sit low in their strip


def name(key, x, y, **props):                     # a name strip: eight 12-unit characters
    return image(key, x, y, 96, 16, **props)


def words(key, x, y, chars, **props):             # a line of the pack's words in the game's font
    return image(key, x, y, 12 * chars, 16, **props)


def quill(x, y, **props):
    return image("quill", x, y, 18, 18, **props)


RAIL = [("party", "rail-party", "Party"), ("items", "rail-bag", "Items"), ("spirits", "rail-memo", "Spirits"),
        ("form", "rail-form", "Form"), ("set", "rail-set", "Set")]


def rail():
    kids = [image("w-rail", 0, 0, 47, 216)]
    for i, (page, icon, key) in enumerate(RAIL):
        y = 14 + i * 39
        kids.append(image("sel-rail", 9, y - 3, 34, 38, visibleIf=f"$nav{key}"))
        kids.append(image(icon, 10, y, 32, 32))
        kids.append(quill(0, y - 4, visibleIf=f"$nav{key}"))
        kids.append(tap(5, y - 5, 40, 39, {"navigate": page}))
    return kids


# ------------------------------------------------------------------ party
cell = box(
    "cell",
    name("$name", 2, -1),
    image("$face", 2, 12, 32, 32),
    image("lv", 37, 11, 16, 12), num("$lvN", 54, 9, 3),
    image("hp", 37, 25, 17, 13), num("$hpN", 55, 23, 4),
    image("mp", 37, 38, 17, 15), num("$mpN", 55, 36, 4),
    onClick=[call("pickChar", "{n}"), {"navigate": "status"}],
)
party = [
    image("w-party", 48, 0, 200, 176),
    widget("list", "party", items="$party", template=cell, style=at(58, 9, 188, 162)),
    image("w-foot", 48, 177, 200, 39),
    num("$timeN", 66, 194, 6),
    num("$moneyN", 156, 194, 9),
]

# ------------------------------------------------------------------ status
strip = [image("w-strip", 48, 0, 200, 43)]
for i in range(6):
    x = 58 + i * 31
    strip += [image("sel-face", x - 1, 8, 31, 32, visibleIf=f"$sel{i}"),
              image(f"$face{i}", x, 10, 28, 28, visibleIf=f"$face{i}"),
              tap(x - 1, 8, 31, 32, call("pickChar", i), visibleIf=f"$face{i}")]

info = [
    image("$sFace", 57, 53, 32, 32),
    image("lv", 92, 54, 16, 12), num("$sLvN", 109, 52, 3),
    name("$sName", 140, 52),
    image("$sElem", 141, 70, 16, 16, visibleIf="$sElem"),
]
t_status = [
    image("hp", 57, 89, 17, 13), num("$sHpN", 80, 90, 9),
    image("mp", 57, 103, 17, 15), num("$sMpN", 80, 104, 9),
]
for i, (icon, key) in enumerate([("st-str", "sStr"), ("st-def", "sDef"), ("st-spd", "sSpd"),
                                 ("st-spi", "sSpi"), ("st-rec", "sRec")]):
    x = 58 + (i % 4) * 47
    y = 120 if i < 4 else 139
    t_status += [image(icon, x, y, 16, 17), num("$" + key, x + 17, y + 1, 3)]
t_armor = [name(f"$armor{i}", 74, 86 + i * 14) for i in range(5)]
t_magic = [name(f"$magic{i}", 54 + (i // 4) * 94, 90 + (i % 4) * 16) for i in range(8)]
t_level = []
for e in range(16):
    x, y = 58 + (e % 4) * 47, 88 + (e // 4) * 18
    t_level += [image(f"sp{e}", x, y, 16, 16), num(f"$ml{e}", x + 17, y, 3)]
TABS = [(0, t_status, "tStat"), (1, t_armor, "tArm"), (2, t_magic, "tMag"), (3, t_level, "tLv")]
detail = [image("w-detail", 48, 44, 200, 119)] + info
for _, kids, key in TABS:
    detail.append(box("layer", *kids, style=at(0, 0, 248, 216), visibleIf=f"${key}"))

tabs = [image("w-tabs", 48, 164, 200, 52)]
for i, (x, y) in enumerate([(72, 176), (152, 176), (72, 196), (152, 196)]):
    tabs += [image("sel-tab", x - 1, y - 2, 62, 16, visibleIf=f"${TABS[i][2]}"),
             image(f"tab{i}", x, y, 61, 12),
             tap(x - 1, y - 2, 62, 16, call("pickTab", i))]
status = strip + detail + tabs

# ------------------------------------------------------------------ items
items = [image("w-cats", 48, 0, 200, 46)]
for i in range(4):
    x = 58 + i * 47
    items += [image("sel-cat", x, 8, 40, 34, visibleIf=f"$cat{i}"), image(f"cat{i}", x + 4, 9, 32, 32),
              tap(x, 8, 40, 34, call("pickCat", i))]
items += [image("w-list", 48, 47, 200, 169), words("$catName", 68, 56, 10)]
row = box(
    "irow",
    image("sel-row", 0, 0, 168, 16, visibleIf="$on"),
    image("quill", -12, -4, 18, 18, visibleIf="$on"),
    name("$name", 4, 0),
    num("$countN", 140, 0, 3),
    onClick=call("pickItem", "{id}"),
)
items += [widget("list", "irows", items="$items", template=row, style=at(68, 74, 168, 112)),
          tap(70, 196, 50, 16, call("scrollItems", -1), image("tri-up", 17, 4, 12, 8)),
          tap(170, 196, 50, 16, call("scrollItems", 1), image("tri-down", 17, 4, 12, 8)),
          num("$pageN", 124, 198, 5),
          words("$noText", 80, 100, 10, visibleIf="$noItems")]

# the popup over the list, like the game's: what to do, then on whom / how many
def only(flag, *kids):
    return box("layer", *kids, style=at(0, 0, 248, 216), visibleIf=f"${flag}")


def button(word, x, y, action):
    return [image("sel-btn", x, y, 60, 20), words(word, x + 6, y + 2, 4), tap(x, y, 60, 20, action)]


faces = []
for i in range(6):
    x = 67 + i * 28
    faces += [image(f"$uFace{i}", x, 112, 24, 24, visibleIf=f"$uFace{i}"),
              num(f"$uVal{i}", x, 141, 3),
              tap(x - 2, 110, 28, 46, call("useOn", i), visibleIf=f"$uFace{i}")]
items.append(only(
    "popOn",
    tap(48, 47, 200, 169, call("closePop")),
    image("w-pop", 58, 78, 184, 100),
    tap(58, 78, 184, 100, call("keepPop")),            # taps inside the window stay inside
    only("popMenu",
         name("$popName", 100, 94),
         only("canUse", *button("$wUse", 80, 126, call("popUse"))),
         *button("$wDrop", 162, 126, call("popDrop"))),
    only("popUse", words("$wWho", 70, 91, 8), image("$wUnit", 216, 92, 16, 12), *faces),
    only("popDrop",
         name("$popName", 100, 92),
         image("tri-down", 90, 122, 12, 8), tap(76, 114, 40, 24, call("qtyStep", -1)),
         num("$qtyN", 122, 121, 7),
         image("tri-up", 196, 122, 12, 8), tap(182, 114, 40, 24, call("qtyStep", 1)),
         *button("$wDrop", 120, 146, call("drop"))),
    only("popInfo", name("$popName", 100, 100), words("$wInfo", 90, 128, 10)),
    words("$popNote", 92, 157, 10)))

# ------------------------------------------------------------------ spirits
spirits = [image("w-spirits", 48, 0, 200, 100)]
for n in range(16):
    r, c = divmod(n, 4)
    x, y = 62 + c * 46, 10 + r * 22
    spirits += [image("sel-spirit", x - 1, y, 38, 18, visibleIf=f"$spSel{n}"),
                image(f"sp{n}", x + 1, y + 1, 16, 16),
                num(f"$spN{n}", x + 17, y + 1, 2),
                image("star", x + 33, y + 4, 8, 8, visibleIf=f"$spStar{n}"),
                tap(x - 1, y - 2, 40, 21, call("pickSpirit", n))]
spirits += [image("w-spirit", 48, 101, 200, 115),
            image("$spBig", 58, 111, 32, 32),
            name("$spName", 96, 110),
            image("$spVs", 58, 167, 168, 44)]
for i in range(6):
    x = 94 + i * 24
    spirits += [image(f"$uFace{i}", x, 127, 24, 24, visibleIf=f"$uFace{i}"),
                num(f"$uLv{i}", x, 150, 3, visibleIf=f"$uFace{i}")]

# ------------------------------------------------------------------ formation
CELL = [(160, 87), (128, 103), (96, 119), (192, 103), (160, 119), (128, 135)]
form = [image("w-finfo", 48, 0, 200, 58),
        image("$fFace", 57, 12, 32, 32), image("lv", 94, 11, 16, 12), num("$fLvN", 111, 9, 3),
        name("$fName", 142, 9),
        image("hp", 94, 23, 17, 13), num("$fHpN", 112, 22, 9),
        image("mp", 94, 36, 17, 15), num("$fMpN", 112, 35, 9),
        image("w-board", 48, 59, 200, 113),
        image("board", 62, 79, 164, 87)]
for i in (0, 1, 3, 2, 4, 5):                       # back to front
    x, y = CELL[i]
    form += [image("sel-slot", x - 18, y - 18, 36, 36, visibleIf=f"$fSel{i}"),
             image(f"$spr{i}", x - 16, y - 16, 32, 32, visibleIf=f"$spr{i}")]
for i in range(6):
    x, y = CELL[i]
    form.append(tap(x - 16, y - 12, 32, 26, call("pickCell", i)))
form += [words("$fMsg", 57, 68, 10),
         image("w-fbar", 48, 173, 200, 43)]
for i in range(6):
    x = 59 + i * 31
    form += [image("sel-face", x - 1, 182, 31, 32, visibleIf=f"$sel{i}"),
             image(f"$face{i}", x, 184, 28, 28, visibleIf=f"$face{i}"),
             tap(x - 1, 182, 31, 32, call("pickFace", i), visibleIf=f"$face{i}")]

# ------------------------------------------------------------------ settings
settings = [image("w-set", 48, 0, 200, 216),
            words("$set1", 62, 24, 12),
            tap(60, 42, 128, 24, call("writePermission"),
                image("sel-tab", 0, 4, 124, 18, visibleIf="$_writePerm"),
                words("$set2", 4, 5, 10)),
            words("$set3", 58, 76, 16), words("$set4", 58, 94, 6),
            text("Magical Vacation Companion 0.1.0", 62, 196, 180, "en")]

PAGES = [("party", party), ("status", status), ("items", items), ("spirits", spirits), ("form", form),
         ("set", settings)]
pages = {"type": "pages", "state": "page", "initial": "party",
         "pages": [{"name": n, "child": box(f"page pg-{n}", *kids, *rail())} for n, kids in PAGES]}
layout = box(
    "shell",
    box("waiting", image("w-party", 24, 20, 200, 176), image("rail-party", 108, 56, 32, 32),
        words("$w1", 28, 104, 16), words("$w2", 64, 128, 10), visibleIf="$waiting"),
    box("main", pages, visibleIf="$ready"),
)
(PACK / "layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1) + "\n")
print("ok")
