"""Builds layout.json. Everything sits on the 248 x 216 grid of art/ui.py (one unit per game pixel; the game's own
240 x 160 picture is 4 px in from the left), so a position here is a position in the game's menu.

    python3 art/layout.py"""
import json
from pathlib import Path

from geometry import (BOTTOM, GEAR_W, GEAR_X, HUD_DY, LEFT, NAV_H, NAV_PLATES, NAV_W, NAV_Y, RIGHT, TAP_H, TAP_Y,
                      WHEEL)

PACK = Path(__file__).resolve().parents[1]
AP = 2.168
X0 = 4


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


def text(value, x, y, w=None, css=None, **props):
    return widget("text", css, text=value, style=at(x, y, w), **props)


def image(name, x, y, w, h, css=None, **props):
    src = name if name.startswith("$") else f"asset:ui/{name}.png"
    return widget("image", css, src=src, style=at(x, y, w, h), **props)


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def page(name, *children):
    return box(f"page pg-{name}", *children)


# ---------------------------------------------------------------- the game's HUD, on ITEM and WEAPON
def hud():
    return [text("{clock}", 55, 111 + HUD_DY, 44, "clock center"),
            box("track", box("lifefill", bindStyle={"width": "{lifeW}"}), style=at(X0 + 16, 129 + HUD_DY, 41, 7)),
            box("track", box("energyfill", bindStyle={"width": "{energyW}"}), style=at(X0 + 17, 140 + HUD_DY, 63, 6))]


# Text is placed 5 px above its capitals' top row (the font's line box).
# ---------------------------------------------------------------- ITEM
item_row = box(
    "irow",
    image("sel-item", 0, 0, 134, 16, visibleIf="$sel"),
    image("$ico", 2, 0, 8, 16),
    text("{name}", 12, -3, 102, "menu one-line"),
    text("{count}", 100, -3, 31, "menu right", visibleIf="$hasCount"),
    onClick=call("pickItem", "{n}"),
)


def carried(value, y, h, cat):
    """A line of the equipped window: the part's name with the game's E tag; a tap opens its WEAPON list."""
    return tap(LEFT + 1, y, 100, h, [call("setCat", cat), {"navigate": "weapon"}],
               text(value, 1, 109 + (16 if cat == "frame" else 0) - y, 92, "menu one-line"),
               image("etag", 90, 113 + (15 if cat == "frame" else 0) - y, 9, 14))


item_page = page(
    "item",
    image("bg-item", 0, 0, 248, 216),
    image("$big", 39, 15, 32, 32, visibleIf="$hasItem"),
    *[text("{itemDesc%d}" % i, LEFT + 4, 45 + 14 * (i - 1), 97, "desc one-line") for i in (1, 2, 3, 4)],
    carried("{eqLens}", 112, 15, "lens"),
    carried("{eqFrame}", 127, 16, "frame"),
    *hud(),
    widget("list", "rows", items="$itemRows", template=item_row, style=at(RIGHT + 1, 16, 134, 160)),
    tap(RIGHT, 4, 136, 12, call("scrollItems", -1)),
    tap(RIGHT, 176, 136, 13, call("scrollItems", 1)),
)

# ---------------------------------------------------------------- WEAPON
weapon_row = box(
    "wrow",
    image("sel-weapon", 0, 0, 100, 16, visibleIf="$sel"),
    text("{name}", 1, -3, 92, "menu one-line"),
    image("etag", 90, 1, 9, 14, visibleIf="$eq"),
    onClick=call("pickWeapon", "{n}"),
)

weapon_page_children = [image("bg-weapon", 0, 0, 248, 216)]
for key, (x, y, w, h) in WHEEL.items():
    weapon_page_children.append(image(f"wheel-{key}-on", x, y, w, h, visibleIf=f"$cat.{key}"))
for key, (x, y, w, h) in WHEEL.items():
    weapon_page_children.append(tap(x, y, w, h, call("setCat", key)))
weapon_page_children += [
    widget("list", "rows", items="$wRows", template=weapon_row, style=at(LEFT + 1, 63, 100, 80)),
    tap(LEFT, 55, 102, 8, call("scrollWeapons", -1)),
    tap(LEFT, 143, 102, 9, call("scrollWeapons", 1)),
    image("$gun", RIGHT + 24, 16, 88, 96),
    *[text("{weaponDesc%d}" % i, RIGHT + 6, 129 + 16 * (i - 1), 128, "desc one-line") for i in (1, 2, 3)],
    *hud(),
    tap(RIGHT, 128, 136, BOTTOM - 127, call("equip"), box("equiphint", text("{equipHint}", 0, 0, 136, "hint")),
        visibleIf="$canEquip"),
]
weapon_page = page("weapon", *weapon_page_children)

# ---------------------------------------------------------------- nav, message, waiting
map_page = page(
    "map",
    image("bg-map", 0, 0, 248, 216),
    text("{areaNo}", LEFT, 51, 240, "clock center", visibleIf="$noMap"),
    text("{areaName}", LEFT, 68, 240, "menu center one-line big", visibleIf="$noMap"),
    text("{areaNote}", LEFT + 8, 114, 224, "desc center", visibleIf="$noMap"),
    box("mapwin", image("$map.img", 0, 0, 248, 176),
        *[box("mapspr", image(f"$map.s{i}.img", 0, 0, 32, 32),
              bindStyle={"left": "{map.s%d.x}%%" % i, "top": "{map.s%d.y}%%" % i}, visibleIf=f"$map.s{i}")
          for i in range(1, 7)],
        box("mapme", image("$meImg", 0, 0, 16, 16), bindStyle={"left": "{map.meX}%", "top": "{map.meY}%"}),
        style=at(0, 0, 248, 176), visibleIf="$hasMap"),
    image("map-title", 0, 0, 248, 24),
    image("map-foot", 0, 172, 248, 16),
    text("{areaFoot}", LEFT + 4, 171, 204, "foot one-line"),
    text("{areaFloor}", LEFT + 208, 171, 28, "foot right"),
)

# Options: the GAME CHANGES switch (reserved action) and what the pack found
options_page = page(
    "options",
    image("bg-options", 0, 0, 248, 216),
    tap(LEFT, 24, 240, 42, call("writePermission"),
        text("GAME CHANGES", 12, 3, 130, "menu"),
        box("pill", image("pill-off", 0, 0, 78, 18), image("pill-on", 0, 0, 78, 18, visibleIf="$_writePerm"),
            text("{_writePermLabel}", 0, -1, 78, "menu center"), style=at(150, 4, 78, 18)),
        text("Lets the pack equip weapons.", 12, 22, 210, "perm")),
    text("GAME", LEFT + 12, 69, 90, "menu"),
    text("{region}", RIGHT + 24, 69, 100, "menu right"),
    text("{areaCount}", LEFT + 12, 84, 216, "perm"),
)


def plate(key, x, w, flag):
    """A nav plate: tapped over TAP_H rows, drawn NAV_H high inside them."""
    pad, top = (4, NAV_Y - TAP_Y) if key == "options" else (0, NAV_Y - TAP_Y)
    art = "gear" if key == "options" else key
    return tap(x - pad, TAP_Y, w + pad, TAP_H, {"navigate": key},
               image(f"nav-{art}-off", pad, top, w, NAV_H),
               image(f"nav-{art}-on", pad, top, w, NAV_H, visibleIf=flag))


nav = box(
    "nav",
    *[plate(key, x, NAV_W, f"$on{key.title()}") for key, x in NAV_PLATES.items()],
    plate("options", GEAR_X, GEAR_W, "$onOptions"),
    box("msgbar", image("msg-bar", 0, 0, 218, NAV_H), text("{msg}", 0, -2, 218, "msg center"),
        style=at(LEFT, NAV_Y, 218, NAV_H), visibleIf="$hasMsg"),
    style=at(0, 0, 248, 216),
)

waiting = box("waiting", image("bg-waiting", 0, 0, 248, 216), visibleIf="$waiting")

root = box(
    "shell",
    box("main",
        widget("pages", "stage", initial="item",
               pages=[{"name": "item", "child": item_page}, {"name": "weapon", "child": weapon_page}, {"name": "map", "child": map_page}, {"name": "options", "child": options_page}]),
        nav, visibleIf="$ready"),
    waiting)

(PACK / "layout.json").write_text(json.dumps(root, indent=2) + "\n")
print("ok", PACK / "layout.json")
