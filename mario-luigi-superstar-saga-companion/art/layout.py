#!/usr/bin/env python3
"""Writes layout.json. Positions are game pixels on the pack's 248 x 216 canvas (the game's 240 wide picture sits
4 px in); 1 game px = 2.168 css px (5 device px on the Thor).

    python3 art/layout.py"""
import json
from pathlib import Path

PACK = Path(__file__).resolve().parents[1]
AP = 2.168


def px(v):
    return (f"{v * AP:.3f}".rstrip("0").rstrip(".") + "px") if v else "0"


def at(x, y, w, h):
    return {"position": "absolute", "left": px(x + 4), "top": px(y), "width": px(w), "height": px(h)}


def image(src, x, y, w, h=16, **extra):
    return {"type": "image", "src": src, "style": at(x, y, w, h), **extra}


def tap(x, y, w, h, *actions):
    return {"type": "button", "class": "tap", "style": at(x, y, w, h), "onClick": list(actions)}


def canvas(page, *fields):
    return [image(f"$v.{page}.{f}", 0, 0, 240, 216) for f in fields]


def nav(to):
    return {"navigate": to}


def setv(**values):
    return {"set": values}


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


TABS = ["pass", "info", "items", "battle", "settings"]


def tabs(page):
    out = []
    for i, name in enumerate(TABS):
        out.append(image(f"$v.{page}.tab{i + 1}", i * 48, 199, 48))
    for i, name in enumerate(TABS):
        out.append(tap(i * 48, 192, 48, 24, nav(name)))
    return out


def page(name, *children):
    return {"name": name, "child": {"type": "box", "class": "page", "children": list(children)}}


def pass_page():
    p = "pass"
    return page(p, *canvas(p, "bg", "back1", "win", "s1", "s2", "n1", "n2"),
                image(f"$v.{p}.desc", 16, 175, 224),
                tap(40, 56, 90, 112, setv(bro="luigi", eq=0), nav("info")),
                tap(136, 56, 92, 112, setv(bro="mario", eq=0), nav("info")),
                tap(8, 52, 30, 28, setv(tab="items"), nav("items")),
                tap(8, 80, 30, 24, nav("info")),
                tap(8, 104, 30, 24, nav("info")),
                tap(8, 128, 30, 32, nav("info")),
                *tabs(p))


def info_page():
    p = "info"
    eq = [image(f"$v.{p}.eq{i}", 24, 96 + 11 * (i - 1), 104) for i in (1, 2, 3)]
    taps = [tap(12, 95 + 11 * (i - 1), 116, 11, setv(eq=i)) for i in (1, 2, 3)]
    other = [{"type": "box", "class": "layer", "visibleIf": f"$is{a}", "children": [
        tap(8, 12, 72, 80, setv(bro=b, eq=0))]} for a, b in (("Mario", "luigi"), ("Luigi", "mario"))]
    return page(p, *canvas(p, "bg", "win", "s1", "s2", "n1", "n2"), *eq,
                image(f"$v.{p}.desc", 16, 167, 224), *other, *taps,
                tap(84, 0, 76, 92, nav("pass")),
                *tabs(p))


def list_layers(p):
    rows = []
    for i in range(1, 9):
        rows.append(image(f"$v.{p}.r{i}", 80, 9 + 11 * (i - 1), 112))
        rows.append(image(f"$v.{p}.q{i}", 127, 9 + 11 * (i - 1), 64))
    return [*canvas(p, "bg", "back1", "win", "s1", "s2", "n1", "n2"), *rows, image(f"$v.{p}.desc", 16, 167, 224)]


def row_taps(fn):
    return [tap(56, 8 + 11 * (i - 1), 140, 11, call(fn, i)) for i in range(1, 9)]


def items_page():
    p = "items"
    return page(p, *list_layers(p), *row_taps("pickRow"),
                tap(0, 40, 26, 36, setv(tab="items")),
                tap(26, 40, 30, 36, setv(tab="beans")),
                tap(96, 0, 64, 8, call("scrollList", -4)),          # the game's two scroll arrows
                tap(96, 96, 64, 16, call("scrollList", 4)),
                tap(198, 0, 42, 46, call("scrollList", -4)),        # and the straps beside them, a bigger target
                tap(198, 56, 42, 46, call("scrollList", 4)),
                tap(0, 112, 120, 56, call("useItem", "luigi")),
                tap(120, 112, 120, 56, call("useItem", "mario")),
                *tabs(p))


def battle_page():
    p = "battle"
    return page(p, *list_layers(p), *row_taps("pickFoe"),
                tap(0, 112, 120, 56, setv(bro="luigi", eq=0), nav("info")),
                tap(120, 112, 120, 56, setv(bro="mario", eq=0), nav("info")),
                *tabs(p))


def settings_page():
    p = "settings"
    return page(p, *list_layers(p),
                image(f"$v.{p}.off", 159, 9, 32, classIf={"hide": "$_writePerm"}),
                image(f"$v.{p}.on", 159, 9, 32, class_="show-on", classIf={"show": "$_writePerm"}),
                tap(56, 2, 140, 24, call("writePermission")),
                *tabs(p))


def waiting():
    p = "waiting"
    return {"type": "box", "class": "layer", "visibleIf": "$waiting", "children": [
        *canvas(p, "bg", "back1", "win", "s1", "s2"),
        image(f"$v.{p}.desc", 16, 175, 224),
        image(f"$v.{p}.open", 96, 199, 48),
        tap(96, 192, 48, 24, setv(openEarly="1")),
    ]}


def fix(node):
    """class_ -> class (a Python keyword)."""
    if isinstance(node, dict):
        return {("class" if k == "class_" else k): fix(v) for k, v in node.items()}
    if isinstance(node, list):
        return [fix(v) for v in node]
    return node


layout = {"type": "box", "class": "shell", "id": "screen", "children": [{"type": "box", "class": "main", "children": [
    waiting(),
    {"type": "box", "class": "layer", "visibleIf": "$ready", "children": [
        {"type": "pages", "class": "stage", "initial": "pass",
         "pages": [pass_page(), info_page(), items_page(), battle_page(), settings_page()]}]},
    {"type": "text", "class": "error", "visibleIf": "$drawError", "text": "{drawError}"},
]}]}

old = json.loads((PACK / "layout.json").read_text())
root = old.get("root") if isinstance(old, dict) else None
if root is not None:
    old["root"] = fix(layout)
    out = old
else:
    out = fix(layout)
(PACK / "layout.json").write_text(json.dumps(out, indent=1) + "\n")
print("ok", PACK / "layout.json")
