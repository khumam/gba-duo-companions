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


def text(value, x, base, size, w=None, css="", align="left", **props):
    """A line whose baseline is `base`; size is in device px of the mockup (5 per unit)."""
    u = size / 5
    if align == "right":
        x, w = x - (w or 60), w or 60
    elif align == "center":
        x, w = x - (w or 60) / 2, w or 60
    s = at(x, base - 0.77 * u, w, u)
    s.update({"font-size": px(u), "line-height": px(u), "text-align": align})
    return {"type": "text", "text": value, "style": s, "class": css, **props}


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def lst(items, template, x, y, w, h, css, **props):
    return {"type": "list", "items": items, "template": template, "class": css, "style": at(x, y, w, h), **props}


def full(flag, *kids):
    return box("layer", *kids, style=at(0, 0, 248, 216), visibleIf=flag)


def gauge(x, y, w, key, css):
    return box("gauge", box("fill " + css, bindStyle={"width": "{%s}" % key}), style=at(x, y, w, 4))


TABS = [("party", "PARTY"), ("items", "ITEMS"), ("skills", "SKILLS"), ("status", "STATUS"), ("book", "BOOK")]
# half the drawn width of each tab word at size 46, for the gem pointer
HALF = {"PARTY": 10, "ITEMS": 10, "SKILLS": 11, "STATUS": 12, "BOOK": 9}


def nav():
    kids = []
    for i, (name, word) in enumerate(TABS):
        cx = 10 + 208 * (2 * i + 1) / 10 + 4
        flag = "$nav_" + name
        kids.append(text(word, cx, 205, 46, 44, "nav", "center", classIf={"on": flag}))
        kids.append(image("gem", cx - HALF[word] - 16, 193, 16, 16, visibleIf=flag))
        kids.append(tap(3 + i * 43.4, 190, 43.4, 23, {"navigate": name}))
    kids.append(tap(222, 190, 23, 23, {"navigate": "set"}))
    return kids


def title(word):
    return text(word, 28, 17, 62, 48, "title", "center")


def picker(on_tap):
    cell = box("member",
               image("$chibi", 1, 6, 16, 24),
               text("{name}", 19, 13, 42, 38),
               text("{hp}", 19, 22.5, 40, 38, "hp", classIf={"ko": "$ko"}),
               text("{ap}", 19, 31.5, 40, 38, "ap"),
               classIf={"on": "$on"}, onClick=call(on_tap, "{i}"))
    return lst("$members", cell, 8, 147, 232, 35, "members")


def pager(x, y):
    return [full("$canPage", tap(x - 50, y - 9, 40, 13, call("page", -1), text("<", 16, 9, 46, 8, "gold")),
                 tap(x + 10, y - 9, 40, 13, call("page", 1), text(">", 16, 9, 46, 8, "gold")),
                 text("{pageText}", x, y, 36, 24, "dim", "center"))]


# ---------------------------------------------------------------- party
col = box("col",
          image("$face", 8, 5, 40, 40),
          text("{name}", 28, 56, 50, 56, "", "center", classIf={"ko": "$ko"}),
          text("{lv}", 28, 66, 40, 56, "", "center", classIf={"ko": "$ko"}),
          text("HP", 4, 78, 42, 20, "hp"), text("{hp}", 52, 78, 46, 34, "", "right", classIf={"low": "$low"}),
          gauge(4, 80, 49, "hpW", "fhp"),
          text("AP", 4, 98, 42, 20, "ap"), text("{ap}", 52, 98, 46, 34, "", "right"),
          gauge(4, 100, 49, "apW", "fap"),
          text("IP", 4, 119, 40, 12), gauge(17, 115, 36, "ipW", "fip"),
          onClick=[call("pickMember", "{i}"), {"navigate": "status"}])
party = [image("bg-party", 0, 0, 248, 216), title("Party"),
         lst("$party", col, 8, 26, 234, 126, "cols"),
         text("TIME", 11, 176, 42, 30), text("{time}", 79, 177, 50, 44, "", "right"),
         text("GOLD", 99, 176, 42, 30), text("{gold}", 236, 177, 56, 90, "gold", "right")]

# ---------------------------------------------------------------- items
irow = box("row",
           text("{name}", 6, 10, 50, 88, "", classIf={"dim": "$dim"}),
           text("{n}", 108, 10, 50, 24, "", "right", classIf={"dim": "$dim"}),
           classIf={"on": "$on"}, onClick=call("pickItem", "{id}"))
items = [image("bg-items", 0, 0, 248, 216), title("Items"),
         text("Items", 164, 14, 48, 40, "", "center", classIf={"gold": "$tabItems"}),
         text("Discs", 216, 14, 48, 40, "", "center", classIf={"gold": "$tabDiscs"}),
         image("gem", 133, 2, 16, 16, visibleIf="$tabItems"), image("gem", 184, 2, 16, 16, visibleIf="$tabDiscs"),
         tap(134, 3, 56, 16, call("itemTab", 0)), tap(190, 3, 54, 16, call("itemTab", 1)),
         lst("$items", irow, 8, 31, 232, 84, "rows2"),
         text("{noItems}", 124, 70, 48, 120, "dim", "center"),
         text("{desc}", 12, 124, 40, 228, "desc"),
         text("{note}", 124, 134, 36, 180, "gold", "center"),
         *pager(204, 134), picker("useOn")]

# ---------------------------------------------------------------- skills
srow = box("row",
           text("{name}", 6, 10, 50, 88),
           text("{cost}", 108, 10, 50, 24, "ap", "right"),
           classIf={"on": "$on"}, onClick=call("pickSkill", "{id}"))
skills = [image("bg-skills", 0, 0, 248, 216), title("Skills"),
          text("{who}", 137, 14, 48, 50), text("{whoAp}", 237, 14, 46, 60, "ap", "right"),
          lst("$skills", srow, 8, 31, 232, 84, "rows2"),
          text("{noSkills}", 124, 70, 48, 120, "dim", "center"),
          text("{desc}", 12, 124, 40, 228, "desc"),
          *pager(204, 134), picker("pickMember")]

# ---------------------------------------------------------------- status
head = box("pick", image("$chibi", 2, 0, 16, 24), classIf={"on": "$on"}, onClick=call("pickMember", "{i}"))
erow = box("erow",
           text("{tag}", 9, 10, 42, 22, "dim"), text("{name}", 34, 10, 50, 110),
           text(">", 156, 10, 42, 8, "gold", "right"),
           onClick=call("openEquip", "{slot}"))
stat = []
for i, (k, key) in enumerate([("ATK", "atk"), ("DEF", "def"), ("AGL", "agl"), ("INT", "int"), ("MGR", "mgr")]):
    stat += [text(k, 12, 96 + i * 14, 42, 24, "dim"), text("{%s}" % key, 68, 96 + i * 14, 50, 30, "", "right")]
status = [image("bg-status", 0, 0, 248, 216), title("Status"),
          lst("$heads", head, 148, 0, 96, 24, "heads"),
          image("$face", 10, 32, 40, 40),
          text("{name}", 55, 39, 52, 62), text("{lvText}", 55, 49, 42, 62),
          text("HP", 55, 60, 40, 14, "hp"), text("{hpFull}", 112, 60, 42, 42, "", "right"),
          text("AP", 55, 70, 40, 14, "ap"), text("{apFull}", 112, 70, 42, 42, "", "right"),
          text("EXP", 124, 42, 40, 24), text("{exp}", 235, 42, 48, 70, "", "right"),
          text("NEXT", 124, 56, 40, 24), text("{next}", 235, 56, 48, 70, "", "right"),
          text("IP", 124, 70, 40, 12), gauge(140, 66, 95, "ipW", "fip"),
          *stat,
          lst("$equip", erow, 80, 86, 162, 70, "erows"),
          text("B BUTTON", 11, 178, 40, 44, "dim"), text("{bbtn}", 87, 179, 48, 40, "", "right"),
          text("{statNote}", 106, 178, 40, 132, "dim")]
prow = box("prow",
           image("gem", 0, -2, 16, 16, visibleIf="$on"),
           text("{name}", 20, 10, 48, 130), text("{n}", 182, 10, 48, 20, "", "right"),
           onClick=call("pickEquip", "{id}"))
status.append(full("$popOn",
    tap(0, 0, 248, 216, call("closePop"), box("shade", style=at(0, 0, 248, 216))),
    image("pop", 20, 30, 208, 154),
    tap(20, 30, 208, 154, call("keepPop")),
    text("{popTitle}", 34, 48, 46, 100), text("{popWorn}", 214, 48, 46, 90, "gold", "right"),
    lst("$pop", prow, 26, 56, 196, 96, "prows"),
    text("{popEmpty}", 124, 100, 48, 170, "dim", "center"),
    full("$popPage", tap(88, 162, 24, 15, call("page", -1), text("<", 8, 11, 46, 8, "gold")),
         tap(136, 162, 24, 15, call("page", 1), text(">", 8, 11, 46, 8, "gold")),
         text("{popPageText}", 124, 173, 36, 24, "dim", "center")),
    text("EQUIP", 51, 173, 42, 40, "gold", "center", classIf={"dim": "$noEquip"}),
    text("CLOSE", 197, 173, 42, 40, "", "center"),
    tap(28, 163, 46, 13, call("equip")), tap(174, 163, 46, 13, call("closePop")),
    text("{note}", 124, 182, 34, 180, "gold", "center")))

# ---------------------------------------------------------------- book
cats = []
for i, b in enumerate([0, 3, 1, 4, 2, 5]):
    y = 33 + i * 25
    cats += [box("sel", style=at(11, y - 1, 26, 23), visibleIf=f"$cat{i}"),
             image(f"book{b}", 16, y + 2, 16, 16), tap(8, y - 2, 32, 25, call("pickCat", i))]
brow = box("brow", text("{no}", 0, 10, 36, 24, "dim"), text("{name}", 27, 10, 48, 66, "", classIf={"dim": "$dim"}))
book = [image("bg-book", 0, 0, 248, 216), title("Book"),
        text("{catName}", 137, 14, 48, 60), text("{found}", 237, 14, 44, 44, "gold", "right"),
        *cats,
        lst("$book", brow, 56, 33, 186, 133, "rows2b"),
        *pager(146, 180)]

# ---------------------------------------------------------------- settings
settings = [image("bg-set", 0, 0, 248, 216), title("Options"),
            text("GAME CHANGES", 16, 48, 50, 100),
            text("{permText}", 232, 48, 50, 40, "gold", "right"),
            text("Lets taps use healing items and change equipment.", 16, 62, 40, 220, "dim"),
            tap(10, 36, 228, 30, call("writePermission")),
            text("Changing equipment: stats refresh when you", 16, 90, 40, 220, "dim"),
            text("open the game's Status or Equip screen.", 16, 101, 40, 220, "dim"),
            text("Lufia: The Ruins of Lore Companion 0.1.0", 124, 176, 40, 220, "dim", "center")]

PAGES = [("party", party), ("items", items), ("skills", skills), ("status", status), ("book", book), ("set", settings)]
pages = {"type": "pages", "state": "page", "initial": "party",
         "pages": [{"name": n, "child": box("page", *kids, *nav())} for n, kids in PAGES]}
layout = box("shell",
             full("$waiting", image("bg-wait", 0, 0, 248, 216),
                  {"type": "text", "text": "LUFIA: THE RUINS OF LORE", "class": "waitTitle", "style": at(20, 92, 208, 16)},
                  {"type": "text", "text": "GBA Duo companion pack", "class": "waitSub", "style": at(20, 114, 208, 12)}),
             box("main", pages, visibleIf="$ready"))
(PACK / "layout.json").write_text(json.dumps(layout, indent=1) + "\n")
print("ok")
