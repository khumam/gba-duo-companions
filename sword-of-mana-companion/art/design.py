"""Generate the companion UI. All values and game sprites bind to the Lua snapshot."""
import json
from pathlib import Path

pack = Path(__file__).resolve().parents[1]


def node(kind, cls, **fields):
    return {"type": kind, "class": cls, **fields}


def box(cls, *children):
    return node("box", cls, children=list(children))


def text(value, cls):
    return node("text", cls, text=value)


def image(src, cls):
    return node("image", cls, src=src)


def bind(key):
    return "{" + key + "}"


def art(key, cls):
    return image("$" + key, cls)


def frame(kind):
    return box(f"pixel-frame trim-{kind}", box("frame-vertical"), box("frame-horizontal"),
               *(image(f"asset:ui/trim-{kind}-{corner}.png", f"frame-corner {corner}")
                 for corner in ("nw", "ne", "se", "sw")))


def panel(cls, trim, *children):
    return box(f"{cls} pixel-surface", frame(trim), *children)


def button(cls, action, *children, trim=None, **fields):
    if trim:
        cls += " pixel-surface"
        children = (frame(trim), *children)
    return node("button", cls, onClick=action, children=list(children), **fields)


def pages(cls, state, entries):
    return node("pages", cls, state=state, initial=entries[0][0], pages=[
        {"name": key, "child": child} for key, child in entries
    ])


tabs = {
    "status": "Status", "arms": "Weapons", "armour": "Armour", "spirits": "Spirits",
    "bag": "Items", "map": "Map", "settings": "Settings",
}


NAV = [("status", "Status", "status"), ("arms", "Arms", "arms"), ("spirits", "Spirits", "spirits"),
       ("bag", "Items", "bag"), ("map", "Map", "map"), ("settings", "Settings", "settings")]


def nav(active):
    lit = "arms" if active == "armour" else active
    children = []
    for key, name, target in NAV:
        cls = "tab settings-tab" if key == "settings" else "tab"
        label = image("asset:ui/cog.png", "cog") if key == "settings" else text(name, "tab-label")
        children.append(button(cls + (" selected" if lit == key else ""), {"navigate": target},
                               label, trim="active" if lit == key else "ink"))
    return box("nav", *children)


def seg(active):
    def one(key, label):
        return button("seg-b" + (" selected" if active == key else ""), {"navigate": key},
                      text(label, "seg-label"), trim="active" if active == key else "ink")
    return box("seg", one("arms", "Weapons"), one("armour", "Armour"))


def page(key, content):
    suffix = box("brand", image("asset:ui/menu-clasp.png", "clasp"), text("Sword of Mana", "brand-label"))
    title = "{heroName}" if key == "status" else tabs[key]
    heading = box("header", text(title, "heading"), suffix)
    head = [heading, seg(key)] if key in ("arms", "armour") else [heading]
    return key, box("page", *head, content, nav(key))


def stat(label, value):
    return box("stat", text(label, "stat-label"), text(value, "number"))


def vital(label):
    key = label.lower()
    return box("vital", box("vital-line", text(label, f"vital-label {key}"), text(bind(key), "vital-number")),
               node("bar", f"vital-bar {key}", value=f"${key}Ratio", max=1))


weapons = [
    (f"statusWeapon{i}", name, f"weaponLevel{i}", ("Attack trait", trait))
    for i, (name, trait) in enumerate([
        ("Sword", "Slash"), ("Staff", "Bash"), ("Knucks", "Bash"), ("Flail", "Jab"),
        ("Sickle", "Slash"), ("Bow", "Jab"), ("Lance", "Jab"), ("Axe", "Slash"), ("Mace", "Bash"),
    ], 1)
]
spirits = [
    (f"statusSpirit{i}", name, f"spiritLevel{i}", (f"spiritCount{i}", spell))
    for i, (name, spell) in enumerate([
        ("Wisp", "Healing Light"), ("Shade", "Silhouette"), ("Luna", "Mooglemorphosis"),
        ("Salamander", "Power Up"), ("Undine", "Bubble Boat"), ("Dryad", "Psychic Shield"),
        ("Jinn", "Speed Up"), ("Gnome", "D-Fence"),
    ], 1)
]
items = [
    (f"item{i}", name, f"itemCount{i}", effect)
    for i, (name, effect) in enumerate([
        ("Chocolump", "Restores 80 HP."), ("Honey Elixir", "Restores all HP."),
        ("Magic Walnut", "Restores 80 MP."), ("Prestoveggie", "Cures status effects and poison."),
        ("Stardust Herb", "Clears physical conditions."), ("Angel Grail", "Revives an ally."),
    ], 1)
]


def levels(title, records, field):
    return box(f"levels {field}-levels", text(title, "levels-title"), *[
        node("box", "level-row", classIf={"muted-level": f"${field}Zero{i}"}, children=[
            art(glyph, "level-icon"),
            text(name, "level-name" + (" long-name" if len(name) > 8 else "")),
            text(bind(value), "level-number"),
        ])
        for i, (glyph, name, value, _) in enumerate(records, 1)
    ])


def cell(glyph, value, zero):
    return node("box", "cell", classIf={"muted-level": "$" + zero}, children=[
        art(glyph, "cell-icon"), text(bind(value), "cell-number")])


status = box("status-body",
    box("status-top",
        panel("hero", "wood",
            node("text", "rank", text="{rank}", visibleIf="$showRank"),
            box("vitals",
                art("statusPortrait", "portrait"),
                box("vital-stats",
                    box("level-big", text("Lv", "level-tag"), text("{level}", "level-num")),
                    vital("HP"), vital("MP")))),
        panel("attr-panel", "ledger",
            *[stat(k, v) for k, v in [("POW", "{pow}"), ("DEF", "{def}"), ("INT", "{int}"),
                                      ("MND", "{mnd}"), ("AGL", "{agl}")]])),
    box("status-mid",
        panel("grid-panel weapon-grid", "ledger", box("cells five", *[cell(g, v, f"weaponZero{i}") for i, (g, _, v, _) in enumerate(weapons, 1)])),
        panel("grid-panel spirit-grid", "ledger", box("cells four", *[cell(g, v, f"spiritZero{i}") for i, (g, _, v, _) in enumerate(spirits, 1)]))),
    panel("economy-strip", "wood", box("economy", stat("NEXT EXP", "{nextExp}"), stat("LUCRE", "{lucreLabel}"))),
)


def detail_image(glyph):
    return box("detail-art", image("asset:ui/detail-ring.png", "detail-ring"), art(glyph, "detail-sprite"))


def equipment_view(category, labels, count):
    weapon = category == "arms"
    rows = []
    for index in range(1, count + 1):
        entry = f"{category}.entries.entry{index}"
        marker = art(entry + ".icon", "entry-icon") if weapon else text(bind(entry + ".slot"), "gear-slot")
        rows.append(button("entry gear-entry", {"set": {category + "Gear": index}},
                           marker, text(bind(entry + ".name"), "entry-name"),
                           visibleIf="$" + entry + ".name",
                           classIf={"current": "$" + entry + ".current"}))

    def stats(*fields):
        return [stat(label, bind(f"{category}.detail.{key}")) for label, key in fields]

    standard = stats(("Material", "material"), ("Extra effect", "effect"), ("Element", "element"))
    standard += stats(*zip(labels, ("stat1", "stat2", "stat3", "elementPower")))
    standard += stats(("Temper limit", "limit"))
    details = [
        node("box", "gear-stats", visibleIf=f"${category}.standard", children=standard),
        node("box", "gear-stats", visibleIf=f"${category}.accessory",
             children=stats(*zip(("POW", "DEF", "INT", "MND", "AGL"), ("pow", "def", "int", "mnd", "agl")))),
    ]
    if weapon:
        details.insert(0, box("gear-meta", art(category + ".detail.icon", "entry-icon"),
                              text("Lv {arms.detail.level} · {arms.detail.trait}", "detail-copy")))
    return box("selection-body",
        panel("entry-panel gear-list", "ink", box("entry-scroll gear-scroll", *rows),
              node("text", "empty-copy", text="No equipment available.", visibleIf=f"${category}.empty")),
        panel("detail-panel gear-panel", "wood",
              node("box", "gear-detail", visibleIf=f"${category}.hasGear", children=[
                  text(bind(f"{category}.detail.name"), "selection-name"), *details,
              ])))


def spirit_detail(index, record):
    glyph, name, value, (stock, spell) = record
    return box("detail spirit-detail", text(name, "selection-name"), detail_image(glyph),
               stat("Level", bind(value)), stat("Spirits found", bind(stock)), stat("Support", spell),
               stat("Support cost", "3 MP"), stat("Attack cost", "6+ MP"))


def item_detail(index, record):
    glyph, name, count, description = record
    controls = [
        button("item-use", {"call": "useItem", "args": [index]}, text("Use", "use-label"), trim="active"),
        node("text", "item-feedback", text="{ui.useNotice}", visibleIf="$ui.useNotice"),
    ] if index <= 3 else [text("Use from the in-game menu.", "item-feedback")]
    return box("detail", text(name, "selection-name"), text(description, "detail-copy"), detail_image(glyph),
               stat("In bag", bind(count)), stat("HP", "{hp}"), stat("MP", "{mp}"), *controls)


def bag_view():
    rows = []
    details = []
    for index, record in enumerate(items, 1):
        glyph, name, count, _ = record
        selected = f"$itemSelected{index}"
        rows.append(button("entry", {"set": {"bagItem": index, "useNotice": ""}},
                           art(glyph, "entry-icon"), text(name, "entry-name"),
                           text("×" + bind(count), "entry-value"), visibleIf=f"$itemOwned{index}",
                           classIf={"current": selected}))
        details.append(node("box", "detail-stage", visibleIf=selected, children=[item_detail(index, record)]))
    return box("selection-body",
        panel("entry-panel", "ink", box("entry-scroll bag-scroll", *rows),
              node("text", "empty-copy", text="No recovery items.", visibleIf="$bagEmpty")),
        panel("detail-panel", "wood", *details,
              node("text", "item-feedback bag-empty-feedback", text="{ui.useNotice}", visibleIf="$bagEmpty")))


def spirit_view():
    state = "spiritsChoice"
    rows = []
    details = []
    for index, record in enumerate(spirits, 1):
        glyph, name, level, _ = record
        entry = f"entry{index}"
        rows.append(button("entry", {"navigate": entry, "state": state}, art(glyph, "entry-icon"),
                           text(name, "entry-name"), text(bind(level), "entry-value"),
                           classIf={"current": f"$selection.spirits.{entry}"}))
        details.append((entry, spirit_detail(index, record)))
    return box("selection-body spirits-body",
        panel("detail-panel", "wood", pages("detail-stage", state, details)),
        panel("entry-panel", "ink", box("entry-scroll", *rows)))


def map_landmark(index):
    key = f"landmarks.point{index}"
    return node("image", "map-pin", src=f"${key}.image", visibleIf=f"${key}.image",
                bindStyle={"left": f"{{{key}.x}}%", "top": f"{{{key}.y}}%"})


def zoom_button(direction):
    return button("map-zoom-key", {"zoom": direction, "state": "mapZoom"},
                  image(f"asset:ui/zoom-{direction}.png", "map-zoom-icon"), trim="ink")


map_view = node("box", "world-map", zoom={"min": 1, "max": 4, "state": "mapZoom"}, children=[
    art("worldMap", "map-landscape"),
    *(map_landmark(index) for index in range(32)),
    node("image", "map-pin player-pin", src="$mapPin", visibleIf="$showMapPin",
         bindStyle={"left": "{mapX}%", "top": "{mapY}%"}),
])
world_map = panel("map-body", "parchment", box("map-viewport", map_view),
                  panel("map-label", "ink", text("{mapCaption}", "map-location")),
                  box("map-zoom-controls", zoom_button("out"), zoom_button("in")))


def option(title, caption, label, action, args=None):
    handler = {"call": action}
    if args:
        handler["args"] = args
    return button("settings-option", handler,
                  box("option-copy", text(title, "option-title"), text(caption, "option-caption")),
                  text(label, "option-value"))


settings = panel("settings-list", "wood",
    option("Wide View", "See more of the area around the camera.", "{_wideLabel}", "wideView", ["toggle"]),
    option("Color Ambient", "Add warmth and lighting during gameplay.", "{_ambientLabel}", "ambientView", ["toggle"]),
    option("Game Changes", "Allow the companion to use recovery items.", "{_writePermLabel}", "writePermission"),
)

stage = pages("stage", "page", [
    page("status", status),
    page("arms", equipment_view("arms", ("Power", "Dodge", "Hit", "Elemental power"), 9)),
    page("armour", equipment_view("armour", ("Slash def.", "Bash def.", "Jab def.", "Elemental def."), 5)),
    page("spirits", spirit_view()),
    page("bag", bag_view()),
    page("map", world_map),
    page("settings", box("settings-body", settings)),
])
stage["visibleIf"] = "$ready"

layout = node("box", "shell", children=[
    node("box", "page waiting", visibleIf="$waiting", children=[
        text("Sword of Mana", "heading"), text("GBA Duo companion pack", "context"),
    ]),
    stage,
])
(pack / "layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n")
