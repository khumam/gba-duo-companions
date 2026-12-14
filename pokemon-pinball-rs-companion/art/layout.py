#!/usr/bin/env python3
"""Writes layout.json. Positions are game pixels on a 240 x 216 canvas (it sits 4 px inside the pack's 248 wide
one); 1 game px = 2.168 css px (5 device px on the Thor). screens.lua draws everything; here are only the places
the pictures go and the taps.

    python3 art/layout.py"""
import json
from pathlib import Path

PACK = Path(__file__).resolve().parents[1]
AP = 2.168


def px(v):
    return (f"{v * AP:.3f}".rstrip("0").rstrip(".") + "px") if v else "0"


def at(x, y, w, h):
    return {"position": "absolute", "left": px(x + 4), "top": px(y), "width": px(w), "height": px(h)}


def image(src, x, y, w, h, **extra):
    return {"type": "image", "src": src, "style": at(x, y, w, h), **extra}


def tap(x, y, w, h, *actions, **extra):
    return {"type": "button", "class": "tap", "style": at(x, y, w, h), "onClick": list(actions), **extra}


def nav(to):
    return {"navigate": to}


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def box(*children, **extra):
    return {"type": "box", "class": "layer", "children": list(children), **extra}


def full(page, field):
    return image(f"$v.{page}.{field}", 0, 0, 240, 216)


def tabs(p):
    return [
        image(f"$v.{p}.tabs", 0, 192, 240, 24),
        image(f"$v.{p}.flippers", 0, 192, 240, 24),
        image(f"$v.{p}.gear", 216, 196, 16, 16, **{"class": "gear"}),
        tap(0, 192, 67, 24, nav("table")),
        tap(67, 192, 68, 24, nav("dex")),
        tap(135, 192, 75, 24, nav("hiscore")),
        tap(210, 192, 30, 24, nav("options")),
    ]


def page(name, *children):
    return {"name": name, "child": {"type": "box", "class": "page", "children": list(children)}}


def table_page():
    p = "table"
    mons = []
    for i in range(8):
        x, y = (16, 128 + i * 16) if i < 4 else (124, 128 + (i - 4) * 16)
        mons.append(tap(x, y, 104, 16, call("mon", i + 1), nav("dex"), visibleIf=f"$v.{p}.has{i + 1}"))
    return page(p, full(p, "bg"), image(f"$v.{p}.por", 36, 36, 48, 32), full(p, "ink"),
                tap(56, 0, 128, 16, call("board")),
                tap(24, 28, 72, 58, call("portrait"), nav("dex")),
                tap(8, 108, 28, 20, call("area", -1)),
                tap(36, 108, 92, 20, call("area", 1)),
                tap(128, 108, 28, 20, call("area", 1)),
                tap(180, 108, 52, 20, call("tier")),
                *mons, *tabs(p))


def dex_page():
    p = "dex"
    rows = [tap(16, 112 + i * 16, 160, 16, call("pick", i + 1)) for i in range(5)]
    return page(p, full(p, "bg"), image(f"$v.{p}.por", 36, 36, 48, 32), full(p, "ink"), full(p, "cursor"),
                tap(8, 12, 96, 70, call("desc")),
                tap(104, 12, 128, 64, call("desc")),
                box(*rows,
                    tap(178, 108, 20, 24, call("page", -5)), tap(198, 108, 28, 24, call("page", -50)),
                    tap(178, 170, 20, 22, call("page", 5)), tap(198, 170, 28, 22, call("page", 50)),
                    visibleIf=f"$v.{p}.list"),
                box(tap(8, 80, 224, 104, call("desc")), visibleIf=f"$v.{p}.text"),
                *tabs(p))


def hiscore_page():
    p = "hiscore"
    return page(p, full(p, "bg"), full(p, "ink"),
                tap(16, 160, 104, 32, call("scores", 0)),
                tap(120, 160, 104, 32, call("scores", 1)),
                *tabs(p))


def options_page():
    p = "options"
    wide_marker = image(f"$v.{p}.marker", 182, 35, 8, 8)
    wide_marker["bindStyle"] = {"top": f"calc({px(35)} + {{_wideMode}} * {px(12)})"}
    perm_marker = image(f"$v.{p}.marker", 64, 51, 8, 8)
    perm_marker["bindStyle"] = {"top": f"calc({px(51)} - {{_writePerm}} * {px(14)})"}
    wide = [tap(124, 31 + i * 12, 68, 12, call("wideView", v)) for i, v in enumerate(("off", "on", "extra"))]
    types = [tap(36, 98 + t * 12, 60, 12, call("setType", t)) for t in range(4)]
    return page(p, full(p, "bg"), full(p, "ink"), full(p, "spr"), wide_marker, perm_marker,
                *wide, tap(12, 14, 100, 52, call("writePermission")), *types, *tabs(p))


def waiting():
    return box(image("$v.waiting.bg", 0, 0, 240, 216), image("$v.waiting.ink", 0, 0, 240, 216),
               image("$v.waiting.mon1", 40, 72, 48, 32), image("$v.waiting.mon2", 96, 72, 48, 32),
               image("$v.waiting.mon3", 152, 72, 48, 32),
               tap(88, 140, 64, 24, {"set": {"openEarly": "1"}}),
               visibleIf="$waiting")


layout = {"type": "box", "class": "shell", "id": "screen", "children": [{"type": "box", "class": "main", "children": [
    waiting(),
    box({"type": "pages", "class": "stage", "initial": "table",
         "pages": [table_page(), dex_page(), hiscore_page(), options_page()]},
        image("$alertImage", 0, 0, 240, 24, visibleIf="$alert"),
        tap(0, 0, 240, 24, call("alertOpen"), nav("dex"), visibleIf="$alert"),
        visibleIf="$ready"),
    {"type": "text", "class": "error", "visibleIf": "$drawError", "text": "{drawError}"},
]}]}

out = PACK / "layout.json"
old = json.loads(out.read_text()) if out.exists() else {}
if "root" in old:
    old["root"] = layout
    layout = old
out.write_text(json.dumps(layout, indent=1) + "\n")
print("ok", out)
