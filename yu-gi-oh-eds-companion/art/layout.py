#!/usr/bin/env python3
"""Writes layout.json. Positions are game pixels on the pack's 248 x 216 canvas (the game's 240 wide screen sits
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


def box(x, y, w, h, *children, css="slot", **extra):
    return {"type": "box", "class": css, "style": at(x, y, w, h), "children": list(children), **extra}


def image(src, x, y, w, h, **extra):
    return {"type": "image", "src": src, "style": at(x, y, w, h), **extra}


def tap(x, y, w, h, *actions, css="tap", **extra):
    return {"type": "button", "class": css, "style": at(x, y, w, h), "onClick": list(actions), **extra}


def setv(**values):
    return {"set": values}


def page(name, *children):
    return {"name": name, "child": {"type": "box", "class": "page", "children": list(children)}}


def cards_page():
    p = "$v.cards"
    row = {
        "type": "row", "class": "card-row", "onClick": setv(card="{id}"), "classIf": {"chosen": "{selected}"},
        "children": [{"type": "image", "src": "$mini", "class": "mini"},
                     {"type": "image", "src": "$img", "class": "row-name"}],
    }
    scopes = [tap(x, 152, w, 48, setv(scope=k, cardPage=1, card=0))
              for k, (x, w) in enumerate(((0, 63), (63, 64), (127, 63), (192, 48)), 1)]
    return page(
        "cards",
        image(f"{p}.wall", 0, 0, 240, 200),
        {"type": "input", "class": "search", "style": at(1, 1, 138, 14), "state": "query",
         "placeholder": "Search cards", "maxLength": 40, "onSubmit": setv(cardPage=1, card=0)},
        image(f"{p}.prev", 142, 0, 24, 16),
        image(f"{p}.page", 166, 0, 48, 16),
        image(f"{p}.next", 215, 0, 24, 16),
        tap(142, 0, 24, 16, setv(cardPage="{prevCardPage}", cardPageQuery="{cardQuery}", card=0)),
        tap(215, 0, 24, 16, setv(cardPage="{nextCardPage}", cardPageQuery="{cardQuery}", card=0)),
        box(0, 16, 144, 136, {"type": "list", "class": "card-list", "items": "$cards", "template": row},
            css="list-box scroll"),
        # as in the game: the art sits under the stone frame, which covers its edges
        image(f"{p}.art", 152, 24, 72, 80, visibleIf="$hasCard"),
        image(f"{p}.frame", 144, 16, 88, 96, visibleIf="$hasCard"),
        image(f"{p}.info", 147, 118, 96, 32, visibleIf="$hasCard"),
        image(f"{p}.empty", 152, 40, 80, 48, visibleIf="$emptyCards"),
        tap(144, 16, 96, 136, setv(view="card"), visibleIf="$hasCard"),
        image(f"{p}.strip", 0, 152, 240, 48),
        image(f"{p}.fusion", 196, 168, 40, 8),
        *scopes,
    )


def battle_page():
    p = "$v.duel"
    hand = []
    for i in range(1, 17):
        x, y = (i - 1) % 8 * 29 + 4, 40 + (i - 1) // 8 * 32
        hand.append(tap(x, y, 29, 32, setv(handSlot=i), visibleIf=f"$slots.s{i}"))
    return page(
        "battle",
        box(0, 0, 240, 200,
            *[{**node, "style": {**node["style"], "left": px(x)}} for node, x in (
                (image(f"{p}.wall", 0, 0, 240, 200), 0),
                (image(f"{p}.lp", 0, 0, 240, 40), 0),
                (image(f"{p}.mine", 0, 24, 56, 8), 44),
                (image(f"{p}.theirs", 0, 16, 56, 8), 148),
                (image(f"{p}.hand", 0, 40, 240, 64), 0),
                (image(f"{p}.art", 0, 104, 72, 80, visibleIf="$showHand"), 4),
                (image(f"{p}.name", 0, 104, 152, 32, visibleIf="$showHand"), 80),
                (image(f"{p}.info", 0, 136, 96, 32, visibleIf="$showHand"), 80),
                (image(f"{p}.kind", 0, 168, 152, 16, visibleIf="$showHand"), 80),
                (image(f"{p}.none", 0, 80, 160, 16, visibleIf="$noHand"), 40),
                (image(f"{p}.bar", 0, 184, 240, 16), 0),
            )],
            visibleIf="$activeBattle"),
        tap(0, 104, 240, 80, setv(view="card"), visibleIf="$showHand"),
        *hand,
        {"type": "text", "class": "notice", "style": at(16, 80, 208, 32), "visibleIf": "$battleInactive",
         "text": "No duel in progress."},
    )


def record_page():
    row = {"type": "image", "src": "$img", "class": "score-row"}
    return page(
        "record",
        image("$v.record.board", 0, 0, 240, 200),
        box(24, 32, 208, 156, {"type": "list", "class": "score-list", "items": "$records", "template": row},
            css="list-box scroll"),
    )


def calendar_page():
    p = "$v.calendar"
    days = []
    for slot in range(1, 43):
        x, y = 13 + (slot - 1) % 7 * 32, 37 + (slot - 1) // 7 * 22
        field = f"calendar.days.day{slot}"
        days.append(tap(x, y, 32, 22, setv(calendarDay="{" + field + ".number}"), css="day",
                        visibleIf=f"${field}.number", classIf={"today": f"${field}.todayMark"}))
    return page(
        "calendar",
        image(f"{p}.board", 0, 0, 240, 200),
        image(f"{p}.head", 0, 0, 240, 40),
        image(f"{p}.cursor", 0, 0, 240, 200),
        image(f"{p}.days", 0, 0, 240, 200),
        image(f"{p}.days2", 0, 0, 240, 200),
        image(f"{p}.marks", 0, 0, 240, 200),
        image(f"{p}.marks2", 0, 0, 240, 200),
        *days,
        image(f"{p}.prev", 128, 7, 24, 16),
        image(f"{p}.next", 158, 7, 24, 16),
        tap(124, 0, 30, 30, setv(calendarMonth="{calendar.previous}", calendarDay=0)),
        tap(156, 0, 30, 30, setv(calendarMonth="{calendar.next}", calendarDay=0)),
        tap(12, 0, 100, 25, setv(calendarMonth=0, calendarDay=0)),
        image(f"{p}.event", 8, 175, 224, 24),
    )


def card_view():
    p = "$v.view"
    close = setv(view="")
    return {"type": "box", "class": "layer", "visibleIf": "$viewCard", "children": [
        box(-4, 0, 248, 200, css="shade"),
        image(f"{p}.head", 0, 0, 240, 16),
        image(f"{p}.frame", 0, 16, 104, 144),
        image(f"{p}.art", 16, 48, 72, 80),
        image(f"{p}.over", 0, 16, 104, 144),
        image(f"{p}.kind", 104, 16, 136, 16),
        box(104, 32, 136, 136,
            {"type": "image", "src": f"{p}.text", "class": "desc", "bindStyle": {"height": "{v.view.textCss}"}},
            css="list-box scroll"),
        image(f"{p}.copies", 0, 168, 240, 32),
        tap(0, 0, 104, 168, close),
        tap(104, 0, 136, 16, close),
        tap(0, 168, 240, 32, close),
    ]}


def nav_bar():
    out = [image("$v.nav", 0, 200, 240, 16)]
    for i, name in enumerate(("cards", "battle", "record", "calendar")):
        out.append(tap(i * 60, 196, 60, 20, setv(view=""), {"navigate": name}))
    return out


def waiting():
    return {"type": "box", "class": "layer", "classIf": {"hidden": "$ready"}, "children": [
        image("$v.wait.wall", 0, 0, 240, 200),
        image("$v.wait.box", 16, 48, 208, 64),
        {"type": "text", "class": "notice", "style": at(16, 130, 208, 40), "visibleIf": "$unsupported",
         "text": "Use the USA release of The Eternal Duelist Soul."},
    ]}


layout = {"type": "box", "class": "shell", "children": [{"type": "box", "class": "main", "children": [
    waiting(),
    {"type": "box", "class": "layer", "visibleIf": "$ready", "children": [
        {"type": "pages", "class": "stage", "initial": "cards",
         "pages": [cards_page(), battle_page(), record_page(), calendar_page()]},
        card_view(),
        *nav_bar(),
    ]},
]}]}

(PACK / "layout.json").write_text(json.dumps(layout, indent=1) + "\n")
print("ok", PACK / "layout.json")
