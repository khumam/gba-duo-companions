"""Build the native GBADuo layout.

Everything sits on a 248 x 216 grid, one unit per game pixel (5 device px on the Thor). The window art in
assets/ui/ comes from art/ui.py and is drawn on the same grid; live values and ROM sprites are placed over it.

    python3 art/layout.py"""
import json
import struct
from pathlib import Path

UI = Path(__file__).resolve().parents[1] / "assets" / "ui"

AP = 2.168  # css px per game pixel, the same as packkit's css.py


def px(value):
    return f"{value * AP:.3f}".rstrip("0").rstrip(".") + "px"


def at(x, y, w=None, h=None):
    style = {"position": "absolute", "left": px(x), "top": px(y)}
    if w is not None:
        style["width"] = px(w)
    if h is not None:
        style["height"] = px(h)
    return style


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


def image(src, x, y, w, h, css=None, **props):
    """A static asset (a name in assets/ui/) or a snapshot key ($...)."""
    source = src if src.startswith("$") else f"asset:ui/{src}.png"
    return widget("image", css, src=source, style=at(x, y, w, h), **props)


def listing(key, template, x, y, w, h, css=None, **props):
    return widget("list", css, items=key, template=template, style=at(x, y, w, h), **props)


def page(name, *children):
    return box(f"page pg-{name}", *children)


def empty(title, hint, x, y, w, when):
    return box("empty", widget("text", "empty-title", text=title), widget("text", "body", text=hint),
               style=at(x, y, w), visibleIf=when)


def png_size(name):
    return struct.unpack(">II", (UI / f"{name}.png").read_bytes()[16:24])


def header_key(name, to, **click):
    """A small key at the right end of the title bar; its width comes from its own art."""
    w, h = png_size(name)
    x = 248 - w - 2
    return box("tap", image(name, 0, 1, w, h), style=at(x, 0, w, 15),
               onClick={"navigate": to, **({"set": click} if click else {})})


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def line_list(key, x, y, w, h):
    return listing(key, widget("text", "", text="{text}"), x, y, w, h, "lines")


# ---------------------------------------------------------------- Status
def stat(value, y):
    return text(value, 150, y, 91, "right")


def sleight_tab(key, x, w):
    return tap(x, 8, w, 20, {"set": {"sleightKind": key, "sleightPage": 1, "sleight": 0}},
               image(f"tabsleight-{key}-off", 0, 9, w, 11),
               image(f"tabsleight-{key}-on", 0, 9, w, 11, visibleIf=f"$tabs.k{key}"))


sleight_row = box(
    "tap sleight-row",
    box("ring", classIf={"selected": "$selected"}, style=at(0, 0, 87, 13)),
    image("$name", 1, -1.5, 80, 16),
    image("new", 0, 0, 15, 7, visibleIf="$fresh"),
    onClick={"set": {"sleight": "{toggle}", "sleightReq": 0}})


def friend(n, x):
    return tap(x - 1, 38, 19, 38, {"set": {"jcat": 5, "jentry": "{friend%d.entry}" % n, "jline": 1, "jpage": 1},
                                   "navigate": "journal"},
               image("$friend%d.art" % n, 1, 3, 16, 32), visibleIf="$friend%d" % n)


status = page(
    "status",
    header_key("btn-journal", "journal", jentry=0),
    sleight_tab("all", 2, 22), sleight_tab("1", 25, 18), sleight_tab("2", 43, 18), sleight_tab("3", 61, 18),
    listing("$sleights", sleight_row, 2, 28, 87, 156, "rows"),
    empty("No sleights", "None of this kind yet.", 4, 80, 84, "$noSleights"),
    box("track", image("thumb", 0, 0, 5, 14, bindStyle={"top": "{scrollTop}"}),
        style=at(90, 41, 5, 130), visibleIf="$hasPages"),
    tap(86, 28, 14, 66, {"set": {"sleightPage": "{prevPage}", "sleight": 0}},
        image("arrow-up", 2, 2, 10, 8), visibleIf="$hasPrevious"),
    tap(86, 118, 14, 66, {"set": {"sleightPage": "{nextPage}", "sleight": 0}},
        image("arrow-down", 2, 56, 10, 8), visibleIf="$hasNext"),
    image("$sora", 110, 20, 64, 76.8),
    friend(1, 189), friend(2, 208), friend(3, 227),
    stat("{level}", 100),
    stat("{stats.hp}/{stats.maxHp}", 110),
    stat("{stats.cp}", 120),
    stat("{exp}", 134),
    stat("{nextExp}", 144),
    stat("{stats.moogle}", 156),
    tap(104, 170, 144, 17,
        {"set": {"deck": "{equipped.index}", "cardSlot": 0, "cardPage": 1}, "navigate": "decks"},
        image("status-plate", 0, 1, 146, 15),
        text("{equipped.name}", 4, 3, 44, "one-line"),
        text("{equipped.count}/99", 48, 3, 32, "right"),
        text("{equipped.cp}/{stats.cp}", 82, 3, 60, "right"),
        visibleIf="$equipped"),
    box("sleight-window",
        image("$sleight.frame", 0, 0, 157, 58),
        image("$sleight.name", 14, 0.5, 80, 16),
        tap(0, 16, 156, 40, {"set": {"sleight": 0}}, line_list("$sleight.lines", 4, 3, 151, 34)),
        tap(132, 0, 24, 17, {"set": {"sleightReq": "{sleight.other}"}},
            image("$sleight.key", 7, 3, 13, 11)),
        style=at(90, 128, 157, 58), visibleIf="$sleight"))

deck_entry = box(
    "tap deck-entry",
    image("$frame", 0, 0, 148, 43),
    text("{name}", 8, 9, 104, classIf={"muted": "$dim"}),
    image("equip", 116, 5, 28, 14, visibleIf="$equipped"),
    text("{count}/99", 6, 28, 60, classIf={"muted": "$dim"}),
    text("{cp}/{stats.cp}", 78, 28, 60, classIf={"muted": "$dim"}),
    onClick={"set": {"deck": "{index}", "cardSlot": 0, "cardPage": 1}})

# ---------------------------------------------------------------- Review Decks / Map Cards
def filter_tabs(tray, kind_key, page_key, extra=None):
    """The tray's tabs; the chosen one is drawn over the idle one."""
    tabs = []
    for key, x, w in (("all", 2, 22), ("1", 25, 18), ("2", 43, 18), ("3", 61, 18), ("4", 79, 18)):
        tabs.append(box(
            "tap",
            image(f"tab{tray}-{key}-off", 0, 9, w, 11),
            image(f"tab{tray}-{key}-on", 0, 9, w, 11, visibleIf=f"$tabs.k{key}"),
            style=at(x, 8, w, 20),
            onClick={"set": {kind_key: key, page_key: 1, **(extra or {})}}))
    return tabs


def scrollbar(page_key, extra=None):
    """Arrows and thumb on the tray's right edge; a page at a time."""
    def key(arrow, y, arrow_y, when, target):
        return box("tap", image(arrow, 1, arrow_y, 10, 8), style=at(85, y, 14, 66), visibleIf=when,
                   onClick={"set": {page_key: target, **(extra or {})}})
    return [
        box("track", image("thumb", 0, 0, 5, 14, bindStyle={"top": "{scrollTop}"}),
            style=at(88, 41, 5, 111), visibleIf="$hasPages"),
        key("arrow-up", 30, 1, "$hasPrevious", "{prevPage}"),
        key("arrow-down", 98, 56, "$hasNext", "{nextPage}"),
    ]


def card_cell(select_key, value, visible=None):
    return box(
        "cell",
        box("tap mini",
            box("ring", classIf={"selected": "$selected"}, style=at(4, 0, 18, 34)),
            image("$art", 5, 1, 16, 32),
            *([text("{value}", 14, 23, 11, "right value")] if value else []),
            style=at(0, 0, 26, 34), onClick={"set": {select_key: "{%s}" % ("slot" if value else "id")}},
            **({"visibleIf": visible} if visible else {})))


decks = page(
    "decks",
    *filter_tabs("decks", "deckKind", "cardPage", {"cardSlot": 0}),
    listing("$deckCards", card_cell("cardSlot", True, "$filled"), 4, 29, 80, 136, "mini-grid", visibleIf="$hasCard"),
    empty("No cards", "Add cards in the game.", 4, 70, 84, "$emptyDeck"),
    *scrollbar("cardPage", {"cardSlot": 0}),
    image("in-use", 172, 0, 74, 17),
    text("{inUse}", 176, 8, 66, "right"),
    text("{kinds.attack}", 14, 167, 30),
    text("{kinds.magic}", 58, 167, 30),
    text("{kinds.item}", 14, 175, 30),
    text("{kinds.enemy}", 58, 175, 30),
    listing("$decks", deck_entry, 101, 17, 148, 129, "deck-list"),
    box("detail",
        image("$card.frame", 0, 0, 147, 42),
        image("$card.art", 4, 4, 32, 32),
        text("{card.name}", 43, 4, 99, "one-line"),
        text("{card.category}", 43, 19, 66),
        text("{card.value}", 108, 16, 31, "right big"),
        style=at(101, 145, 147, 42), visibleIf="$hasCard"))

# ---------------------------------------------------------------- Map Cards
stock_row = box(
    "stock-row",
    image("stock", 0, 0, 42, 11),
    text("{value}", 0, 0, 10, "center"),
    text("× {qty}", 14, 0, 27),
    classIf={"faded": "$empty"})

map_cards = page(
    "cards",
    *filter_tabs("cards", "roomKind", "roomPage"),
    listing("$mapCards", card_cell("mapCard", False), 4, 29, 80, 136, "mini-grid", visibleIf="$hasMapCard"),
    empty("No map cards", "Win battles to find room cards.", 4, 70, 84, "$emptyMap"),
    *scrollbar("roomPage"),
    text("{kinds.red}", 14, 167, 30),
    text("{kinds.green}", 58, 167, 30),
    text("{kinds.blue}", 14, 175, 30),
    text("{kinds.total}", 58, 175, 30),
    image("total-tag", 184, 15, 64, 20),
    text("{mapTotal}", 188, 23, 55, "right"),
    box("map-detail",
        image("$mapCard.art", 108, 30, 32, 64),
        listing("$mapLow", stock_row, 149, 39, 42, 60, "stock-list"),
        listing("$mapHigh", stock_row, 197, 39, 42, 60, "stock-list"),
        image("$mapCard.frame", 102, 100, 143, 86),
        text("{mapCard.name}", 108, 103, 131, "one-line"),
        text("{mapCard.description}", 109, 118, 130, "wrap"),
        style=at(0, 0, 248, 190), visibleIf="$hasMapCard"))

# ---------------------------------------------------------------- World Map
world = page(
    "map",
    header_key("btn-floors", "floors", floorOpen=0),
    box("world-frame",
        box("world-zoom",
            widget("image", "world-art", src="$worldArt"),
            widget("image", "world-marker", src="$sora", visibleIf="$worldHasMarker",
                   bindStyle={"left": "{worldX}", "top": "{worldY}"}),
            id="worldMap", bindStyle={"aspect-ratio": "{worldRatio}"},
            zoom={"min": 1, "max": 3, "state": "worldZoom"}, visibleIf="$worldHasArt"),
        style=at(4, 34, 240, 150)),
    box("empty",
        widget("image", "world-empty-sprite", src="$sora"),
        widget("text", "body", text="Waiting for room data…"),
        style=at(4, 50, 240), visibleIf="$worldEmpty"),
    box("tag-room",
        image("room-tag", 0, 0, 124, 16),
        text("{worldRoom}", 10, 3, 109, "right one-line"),
        style=at(124, 16, 124, 16), visibleIf="$worldHasRoom"),
    box("tag-floor",
        image("floor-chip", 0, 0, 30, 13),
        text("{worldFloorShort}", 3, 2, 24, "center"),
        style=at(0, 171, 30, 13), visibleIf="$worldFloorShort"),
    box("tap", image("zoom-out", 0, 0, 22, 20), style=at(196, 165, 22, 20), visibleIf="$worldHasArt",
        onClick={"zoom": "out", "state": "worldZoom"}),
    box("tap", image("zoom-in", 0, 0, 22, 20), style=at(222, 165, 22, 20), visibleIf="$worldHasArt",
        onClick={"zoom": "in", "state": "worldZoom"}))

# ---------------------------------------------------------------- World Cards
floor_cell = box(
    "floor-cell",
    tap(0, 0, 60, 46, {"set": {"floor": "{floor}", "floorOpen": "{open}"}},
        image("$art", 0, -1, 48, 48),
        image("$chip", 30, 17, 30, 13),
        text("{label}", 31, 19, 26, "center"),
        visibleIf="$filled"))

def floor_links():
    """Drawn under the cells. 1F-4F run right to left along the bottom, 5F-8F back, 9F-12F left again."""
    cell = {}
    for index, floor in enumerate((12, 11, 10, 9, 5, 6, 7, 8, 4, 3, 2, 1)):
        cell[floor] = (4 + 60 * (index % 4), 49 + 46 * (index // 4))
    out = []
    for floor in range(1, 12):
        (x1, y1), (x2, y2) = cell[floor], cell[floor + 1]
        key = f"$link{floor}"
        if y1 == y2:
            out.append(image("link-h", min(x1, x2) + 30, y1 + 22, 60, 3, visibleIf=key))
        elif floor == 4:
            out.append(image("link-left", 1, y2 + 22, 28, 49, visibleIf=key))
        else:
            out.append(image("link-right", 235, y2 + 22, 12, 49, visibleIf=key))
    return out


floors = page(
    "floors",
    *floor_links(),
    header_key("btn-map", "world", floorOpen=0),
    box("floor-pick",
        tap(46, 15, 200, 31, {"set": {"floorOpen": 1}},
            image("world-bar", 38, 2, 168, 27),
            image("$pick.art", 0, -1, 48, 48),
            text("{pick.label}", 42, 4, 28, "center"),
            text("{pick.name}", 52, 16, 144, "one-line")),
        style=at(0, 0, 248, 46), visibleIf="$pick"),
    listing("$floorCells", floor_cell, 4, 49, 240, 138, "floor-grid"),
    empty("No world cards", "Open a door with a world card.", 40, 90, 168, "$noFloors"),
    box("floor-detail",
        tap(0, 0, 248, 142, {"set": {"floorOpen": 0}},
            image("world-plate", 6, 8, 108, 124),
            image("$big.art", 8, 11, 104, 118),
            image("world-desc", 112, 50, 134, 34),
            line_list("$big.lines", 117, 55, 128, 24)),
        style=at(0, 45, 248, 142), visibleIf="$big"))

# ---------------------------------------------------------------- Journal
category = box(
    "tap cat",
    image("$frame", 0, 0, 83, 14),
    text("{label}", 2, 2, 50, classIf={"dark": "$selected"}),
    text("{count}", 42, 2, 40, "right", classIf={"dark": "$selected"}),
    onClick={"set": {"jcat": "{index}", "jpage": 1, "jentry": 0}})

journal_row = box(
    "tap jrow",
    text("{title}", 0, 0, 128, "ink one-line", classIf={"locked": "$locked"}),
    image("new", 130, 2, 15, 7, visibleIf="$fresh"),
    onClick={"set": {"jentry": "{open}", "jline": 1}})


def turn(x, y, key, previous, following, label, lx, lw):
    """Page keys: previous, "n/m", next."""
    return [
        tap(x, y, 18, 16, {"set": {key: "{%s.to}" % previous}}, image("arrow-left", 5, 3, 8, 10),
            visibleIf="$%s" % previous),
        text("{%s}" % label, x + lx, y + 3, lw, "center ink"),
        tap(x + lx + lw, y, 18, 16, {"set": {key: "{%s.to}" % following}}, image("arrow-right", 5, 3, 8, 10),
            visibleIf="$%s" % following),
    ]


journal = page(
    "journal",
    box("jlist",
        image("journal", 0, 0, 248, 216),
        header_key("btn-back", "status"),
        listing("$cats", category, 1, 18, 83, 165, "rows"),
        text("{catTitle}", 98, 20, 100, "ink bold"),
        text("{catCount}", 196, 20, 46, "right ink"),
        listing("$jrows", journal_row, 98, 33, 146, 132, "rows"),
        *turn(136, 169, "jpage", "jPrev", "jNext", "jPages", 18, 40),
        style=at(0, 0, 248, 216), visibleIf="$jList"),
    box("jpage",
        image("journal-entry", 0, 0, 248, 216),
        image("$entryHead", 0, 0, *png_size("title-cards")),
        image("page-plate", 155, 0, 92, 20),
        image("$prevKey", 162, 8, 11, 10),
        image("$nextKey", 232, 8, 11, 10),
        text("{entry.number}", 174, 7, 58, "center dark"),
        tap(155, 0, 36, 24, {"set": {"jentry": "{entryPrev.to}", "jline": 1}}, visibleIf="$entryPrev"),
        tap(212, 0, 36, 24, {"set": {"jentry": "{entryNext.to}", "jline": 1}}, visibleIf="$entryNext"),
        tap(208, 168, 38, 18, {"set": {"jentry": 0}},
            image("btn-back", 36 - png_size("btn-back")[0], 3, *png_size("btn-back"))),
        image("name-plate", 2, 18, 128, 14),
        text("{entry.title}", 6, 20, 120, "dark one-line"),
        listing("$entry.lines", widget("text", "ink", text="{text}"), 4, 37, 130, 132, "lines"),
        image("$entry.art", 142, 44, 104, 118),
        image("$entry.card", 180, 78, 29, 40, visibleIf="$entry.card"),
        *turn(30, 169, "jline", "linePrev", "lineNext", "linePages", 18, 40),
        style=at(0, 0, 248, 216), visibleIf="$jEntry"))

# ---------------------------------------------------------------- Battle
battle = page(
    "battle",
    image("$sora", 10, 18, 40, 48),
    text("{battle.hp}/{battle.maxHp}", 100, 23, 136, "right bold"),
    image("hp-track", 56, 45, 180, 9),
    box("gauge", box("gauge-fill", bindStyle={"width": "{battleHpWidth}"}), style=at(58, 47, 176, 5)),
    image("$battle.cards", 29, 70, 96, 112, visibleIf="$hasBattleCards"),
    box("empty", widget("text", "body", text="Waiting for the card stack."), style=at(14, 112, 126),
        visibleIf="$waitBattleCards"),
    box("current",
        image("value-circle", 0, 0, 28, 28),
        text("{battle.current}", 0, 4, 28, "center big"),
        style=at(186, 89, 28, 28), visibleIf="$hasCurrent"),
    box("next",
        image("value-circle", 0, 0, 28, 28),
        text("{battle.upcoming}", 0, 4, 28, "center big"),
        style=at(186, 147, 28, 28), visibleIf="$hasUpcoming"))


def tab(name, css, state, classes=None):
    return box(f"tab tab-{css}", classIf={"selected": state, **(classes or {})}, onClick={"navigate": name})


navigation = widget(
    "row", "navigation",
    tab("status", "status", "$statusTab"),
    tab("decks", "decks", "$decksPage"),
    tab("map", "cards", "$mapPage"),
    tab("world", "map", "$worldTab"),
    tab("battle", "battle", "$battlePage", {"inactive": "$battleInactive"}),
    style=at(2, 193, 244, 18))

root = box(
    "shell",
    box("main",
        widget("pages", "stage", initial="status",
               pages=[{"name": name, "child": child} for name, child in (
                   ("status", status), ("decks", decks), ("map", map_cards), ("world", world),
                   ("battle", battle), ("floors", floors), ("journal", journal))]),
        navigation, visibleIf="$ready"),
    box("waiting",
        box("wt",
            widget("text", "wt-title", text="KINGDOM HEARTS: CHAIN OF MEMORIES"),
            widget("text", "wt-sub", text="GBA Duo companion pack")),
        visibleIf="$waiting"))

Path(__file__).resolve().parents[1].joinpath("layout.json").write_text(json.dumps(root, indent=2) + "\n")
