"""Generate the Harvest Moon companion layout, using live save data."""
import json
from pathlib import Path

from pixel_frames import decorate

pack = Path(__file__).resolve().parents[1]


def node(kind, cls, **fields):
    return {"type": kind, "class": cls, **fields}


def box(cls, *children, **fields):
    return node("box", cls, children=list(children), **fields)


def row(cls, *children, **fields):
    return node("row", cls, children=list(children), **fields)


def text(cls, value, **fields):
    return node("text", cls, text=value, **fields)


def image(cls, src, **fields):
    return node("image", cls, src=src, **fields)


def listing(cls, items, template, **fields):
    return node("list", cls, items=items, template=template, **fields)


def button(cls, action, *children, **fields):
    return node("button", cls, onClick=action, children=list(children), **fields)


def key(label, action, cls="key"):
    return button(cls, action, text("key-label", label))


def header(title, detail=None):
    detail = detail or text("brand", "Mineral Town")
    return row("header", text("heading", title), detail)


def page(title, *children, requires_save=True):
    if requires_save:
        for child in children:
            child.setdefault("visibleIf", "$hasSave")
        children += (text("secondary", "Farm data appears once the game starts.", visibleIf="$noSave"),)
    return box("page", header(title), *children)


def pills(state, options):
    return row("pills", *[
        button("key pill", {"set": {state: value}}, text("key-label", name), classIf={"on": flag})
        for name, value, flag in options
    ])


def hearts(src="$heartRow", cls="hearts", **fields):
    return listing(cls, src, image("heart", "$src"), **fields)


def goto_stat(icon, name, value, target, **fields):
    return button("paper-panel farm-stat", {"navigate": target},
        image("row-icon", f"asset:ui/{icon}.png"), text("row-name", name), text("value", value), **fields)


family = listing("family", "$family", box("paper-panel family-cell",
    image("family-icon", "$icon"),
    row("family-heading", text("row-name", "{name}"),
        image("crown", "asset:ui/crown.png", visibleIf="$crown")),
    text("secondary", "{role}"),
    hearts(visibleIf="$hasHearts"),
    listing("hearts", "$berryRow", image("heart", "$src"), visibleIf="$hasBerries")))

farm = page("Farm", box("farm-body",
    row("farm-top",
        box("paper-panel farm-wallet",
            text("tag", "{farm} · {player}"),
            row("money", image("coin", "$coinIcon"), text("balance", "{gold}G"))),
        box("paper-panel farm-clock",
            text("tag", "{season} {day} · {weekday}", visibleIf="$hasClock"),
            text("clock", "{clock}", visibleIf="$hasClock"),
            text("secondary", "{weather}", visibleIf="$hasClock"))),
    family,
    row("farm-strip",
        goto_stat("barn", "Animals", "{chickenCount} + {barnCount}", "barn"),
        goto_stat("crate", "Shipped", "{shipKinds}", "memo"),
        goto_stat("chicken", "Sick", "{sickCount}", "barn", visibleIf="$hasSick"))))


def slot_grid(name, tools=False):
    return listing("inventory-grid", name,
        button("slot", {"set": {"toolSlot": "{slot}", "toolNote": ""}} if tools else {"set": {"tool": "{name}"}}, image("slot-icon", "$icon"),
               classIf={"empty": "$empty"}))


ruck = page("Rucksack", box("ruck-body",
    row("inventory",
        box("paper-panel tool-panel", text("tag", "TOOLS"), slot_grid("$tools", tools=True)),
        box("paper-panel item-panel", text("tag", "ITEMS"),
            dict(slot_grid("$itemGrid"), visibleIf="$hasItems"),
            text("secondary pack-empty", "No items", visibleIf="$noItems"))),
    row("paper-panel equipped-strip", image("equipped-icon", "$equipped.icon"),
        box("row-copy", text("equipped-name", "{equippedName}"), text("secondary", "Equipped")))))


def animal_card(kind):
    return button("animal-row", {"set": {"animal": "{idx}", "kind": kind, "note": ""}},
        image("animal-icon", "$icon"),
        box("row-copy", text("row-name", "{name}"), hearts()),
        text("health", "{health}", classIf={"sick": "$sick"}))


def animal_list(src, kind, visible):
    return listing("animal-list", src, animal_card(kind), visibleIf=visible)


sprites = listing("animal-list", "$sprites",
    row("animal-row sprite-row", image("animal-icon", "$icon"),
        box("row-copy", text("row-name", "{name}"), hearts(),
            row("work", text("secondary", "{job}"),
                *(node("bar", "meter", value=f"$b{i}", max=1) for i in range(1, 4)))),
        text("health", "{state}")), visibleIf="$tbSprites")

def barn_side(label, count, flag):
    return box("barn-side",
        box("paper-panel side-top", text("tag", label), text("focal", count)),
        box("paper-panel side-bottom", text("tag", "SICK"), text("focal ok", "{sickCount}")), visibleIf=flag)


barn = page("Livestock",
    pills("barnTab", [("Chickens", "chickens", "$tbChickens"), ("Cattle", "cattle", "$tbCattle"),
                      ("Sheep", "sheep", "$tbSheep"), ("Sprites", "sprites", "$tbSprites")]),
    row("barn-body",
        box("paper-panel ledger",
            box("ledger-scroll",
                animal_list("$chickens", "coop", "$tbChickens"),
                animal_list("$cattle", "barn", "$tbCattle"),
                animal_list("$sheep", "barn", "$tbSheep"), sprites)),
        *[barn_side(label, count, flag) for label, count, flag in
          (("COOP", "{chickenCount}", "$tbChickens"), ("BARN", "{barnCount}", "$tbCattle"), ("BARN", "{barnCount}", "$tbSheep"))]))


def marker(key, farm=False):
    prefix = key + ("Farm" if farm else "")
    visible = f"${key}On" + ("Farm" if farm else "Town")
    return image("marker", f"$mk{key.title()}", visibleIf=visible,
                 bindStyle={"left": f"{{{prefix}X}}%", "top": f"{{{prefix}Y}}%"})


def map_view(area, *markers):
    farm = area == "farm"
    state = "farmZoom" if farm else "mapZoom"
    view = box("map-view farm-view" if farm else "map-view town-view",
        image("map-image", "$farmMap" if farm else "asset:ui/map-world.png"),
        *markers, zoom={"min": 1, "max": 4, "state": state})
    zoom = row("zoom-controls", *[
        button("key zoom-key", {"zoom": direction, "state": state},
            image("zoom-symbol", f"asset:ui/zoom-{direction}.png"))
        for direction in ("out", "in")
    ])
    return box("paper-panel map-frame" + (" farm-frame" if farm else " town-frame"),
        box("map-viewport", view),
        box("key location", text("location-label", "Farm" if farm else "{where}")),
        zoom)


maps = page("Maps",
    pills("mapTab", [("Town", "town", "$mpTown"), ("Farm", "farm", "$mpFarm")]),
    box("map-content",
        map_view("town", marker("dog"), marker("horse"), marker("player")),
        row("paper-panel legend",
            row("legend-entry", image("legend-icon", "$mkPlayer"), text("secondary", "You")),
            row("legend-entry", image("legend-icon", "$mkDog"), text("secondary", "{dogName}")),
            row("legend-entry", image("legend-icon", "$mkHorse"), text("secondary", "{horseName}"),
                visibleIf="$hasHorse")
        ), visibleIf="$mpTown"),
    box("map-content", map_view("farm", marker("dog", farm=True), marker("horse", farm=True),
                 marker("player", farm=True)), visibleIf="$mpFarm"))


def memo_row(icon, description, value):
    return row("memo-row", image("row-icon", icon),
        box("row-copy", text("row-name", "{name}"), text("secondary", description)),
        text("value", value))


def record_row():
    return row("record-row", text("row-name", "{name}"), text("value", "{value}"))


memo = page("Memo",
    pills("memoTab", [("Shipped", "ship", "$tmShip"), ("Fishing", "fish", "$tmFish"), ("Records", "rec", "$tmRec")]),
    row("memo-body",
        box("paper-panel memo-sum", text("tag", "KINDS"), text("focal", "{shipKinds}"),
            text("tag sum-gap", "TOTAL"), text("focal mid", "{shipTotal}"),
            text("secondary", "Seen {shipSeen} / {shipAll}"), visibleIf="$tmShip"),
        box("paper-panel ledger",
        box("ledger-scroll",
            box("records",

                text("secondary", "Nothing shipped yet.", visibleIf="$noShipped"),
                listing("memo-list", "$shipped", memo_row("$icon", "{group}", "{count}")), visibleIf="$tmShip"),
            box("records", text("secondary", "No fishing catches yet.", visibleIf="$noFishing"),
                listing("memo-list", "$fishing", memo_row("asset:ui/fish.png", "{description}", "{count}")),
                visibleIf="$tmFish"),
            box("records", text("section-title", "Mini-game records"), listing("memo-list", "$records", record_row()),
                text("section-title records-heading", "Income / expenses"),
                listing("memo-list", "$income", record_row()), visibleIf="$tmRec")))))


settings = page("Settings", box("paper-panel settings-panel",
    button("settings-option", {"call": "writePermission", "args": ["toggle"]},
        box("row-copy", text("section-title", "Game Changes"),
            text("secondary setting-copy", "Allow tool changes, animal cures and max hearts.")),
        text("value", "{_writePermLabel}"))), requires_save=False)


animal_sheet = box("sheet", box("paper-panel detail-sheet",
    text("detail-title", "{dName}"),
    row("detail-status", text("health", "{dHealth}", classIf={"sick": "$dSick"}),
        text("value", "{dHearts} hearts")),
    hearts("$dRow", "hearts detail-hearts"),
    row("detail-actions", key("Cure", {"call": "heal", "args": ["{ui.kind}", "{ui.animal}"]}),
        key("Max Hearts", {"call": "maxHearts", "args": ["{ui.kind}", "{ui.animal}"]}),
        key("Close", {"set": {"animal": False}})),
    text("secondary", "{ui.note}", visibleIf="$ui.note")), visibleIf="$dName")
equip_sheet = box("sheet", box("paper-panel detail-sheet",
    text("detail-title", "{toolChoice.name}"),
    row("detail-actions", key("Equip", {"call": "equipTool", "args": ["{toolChoice.slot}", "{toolChoice.stack}"]}),
        key("Close", {"set": {"toolSlot": False, "toolNote": ""}})),
    text("secondary", "{ui.toolNote}", visibleIf="$ui.toolNote")), visibleIf="$hasToolChoice")
tool_sheet = box("sheet", box("paper-panel detail-sheet",
    text("detail-title", "{ui.tool}"),
    row("detail-actions", key("Close", {"set": {"tool": False}}))), visibleIf="$ui.tool")


def nav():
    entries = (("Farm", "farm", "Farm"), ("Pack", "ruck", "Ruck"), ("Barn", "barn", "Barn"),
               ("Maps", "maps", "Maps"), ("Memo", "memo", "Memo"))
    return row("nav",
        *(button("key nav-btn", {"navigate": key}, text("key-label", name),
                 classIf={"on": f"$nav{flag}"}) for name, key, flag in entries),
        button("key nav-gear", {"navigate": "settings"}, image("gear", "asset:ui/gear.png"),
               classIf={"on": "$navSettings"}))


root = box("screen",
    box("waiting",
        box("wt", text("wt-title", "HARVEST MOON: FRIENDS OF MINERAL TOWN"), text("wt-sub", "GBA Duo companion pack")),
        key("Open", {"set": {"openEarly": True}}, ), visibleIf="$waiting"),
    box("main",
        node("pages", "stage", state="page", initial="farm", pages=[
            {"name": name, "child": content} for name, content in (
                ("farm", farm), ("ruck", ruck), ("barn", barn), ("maps", maps), ("memo", memo), ("settings", settings))
        ]),
        nav(), animal_sheet, equip_sheet, tool_sheet, visibleIf="$ready"),
)
decorate(root)
(pack / "layout.json").write_text(json.dumps(root, ensure_ascii=False, indent=2) + "\n")
