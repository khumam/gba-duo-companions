"""Build the native GBADuo layout."""
import json
from pathlib import Path


def widget(kind, css, *children, **props):
    if css:
        props["class"] = css
    if children:
        props["children"] = children
    return {"type": kind, **props}


def text(value, css=None, **props):
    return widget("text", css, text=value, **props)


def image(key, css, **props):
    return widget("image", css, src=key, **props)


def col(css, *children, **props):
    return widget("column", css, *children, **props)


def row(css, *children, **props):
    return widget("row", css, *children, **props)


def box(css, *children, **props):
    return widget("box", css, *children, **props)


def listing(key, template, css=None, **props):
    return widget("list", css, items=key, template=template, **props)


def button(value, css, action=None, **props):
    if action:
        props["onClick"] = action
    return widget("button", css, text=value, **props)


def fact(label, value, css="fact"):
    return row(css, text(label, "fact-label"), text(value, "fact-value"))


def meter(width):
    return box("health-track", box("health-fill", bindStyle={"width": width}))


def plate(label):
    return row("heading", text(label, "plate"))


def empty(title, hint, when):
    return col("empty", text(title, "empty-title"), text(hint, "body"), visibleIf=when)


status = col("page status",
    plate("STATUS"),
    row("status-stage",
        col("vitals",
            fact("SORA", "LV {stats.level}", "fact status-title"),
            col("status-health",
                fact("HP", "{stats.hp} / {stats.maxHp}", "fact hp-fact"),
                meter("{hpWidth}")),
            fact("MAX CP", "{stats.cp}"),
            fact("EXP", "{stats.exp}"),
            fact("NEXT LEVEL", "{stats.nextExp}"),
            fact("MOOGLE PTS", "{stats.moogle}"),
            col("deck-link",
                row("fact", text("EQUIPPED", "fact-label"), text("›", "deck-link-arrow")),
                text("{equipped.name}", "equipped-name"),
                text("{equipped.count} cards  /  {equipped.cp} CP", "caption"),
                onClick={"set": {"deck": "{equipped.index}", "cardSlot": 0, "cardPage": 1},
                         "navigate": "decks"})),
        col("portrait", image("$sora", "sora"))))

deck_choice = col("deck-choice",
    row("deck-flag", text("{name}", "slot-name"), text("EQUIP", "deck-equipped", visibleIf="$equipped")),
    row("deck-flag", text("{count} cards", "caption"), text("{cp} CP", "caption")),
    onClick={"set": {"deck": "{index}", "cardSlot": 0, "cardPage": 1}},
    classIf={"selected": "$selected"})

deck_tile = box("deck-slot",
    box("deck-tile", image("$art", "thumb"), text("{value}", "badge"),
        onClick={"set": {"cardSlot": "{slot}"}}, classIf={"selected": "$selected"},
        visibleIf="$filled"))

decks = col("page library",
    plate("REVIEW DECKS"),
    row("library-content",
        col("tray",
            listing("$deckCards", deck_tile, "card-grid deck-grid", visibleIf="$hasCard"),
            empty("Empty deck", "Add cards in the game.", "$emptyDeck"),
            row("pagination",
                box("arrow-slot", button("<", "key arrow", {"set": {"cardPage": "{prevCardPage}", "cardSlot": 0}}, visibleIf="$hasPrevious")),
                text("{cardPage}", "caption"),
                box("arrow-slot", button(">", "key arrow", {"set": {"cardPage": "{nextCardPage}", "cardSlot": 0}}, visibleIf="$hasNext")),
                visibleIf="$hasMultiplePages")),
        col("deck-sidebar",
            listing("$decks", deck_choice, "deck-choices"),
            box("deck-preview",
                col("deck-detail", image("$card.art", "deck-art"),
                    text("{card.name}", "detail-title"), text("{card.category}  /  {card.value}", "caption")),
                visibleIf="$hasCard"),
            classIf={"empty-deck": "$emptyDeck"})))

map_tile = box("map-tile", image("$art", "map-thumb"), text("{stock}", "badge"),
    onClick={"set": {"mapCard": "{id}"}}, classIf={"selected": "$selected"})
quantity_row = row("quantity-row", text("{value}", "map-value"), text("×{qty}", "map-stock"),
    classIf={"faded": "$empty"})
map_cards = col("page map-cards",
    plate("MAP CARDS"),
    row("library-content",
        col("tray",
            box("tray-scroll", listing("$mapCards", map_tile, "card-grid map-grid"), visibleIf="$hasMapCard"),
            row("map-stock-strip", text("ROOM CARDS", "fact-label"), text("{mapTotal}", "caption"),
                visibleIf="$hasMapCard"),
            empty("No map cards", "Win battles to find room cards.", "$emptyMap")),
        col("map-detail",
            image("$mapCard.art", "map-art"),
            row("map-preview", listing("$mapLow", quantity_row), listing("$mapHigh", quantity_row)),
            text("{mapCard.name}", "detail-title map-title"),
            box("map-description", text("{mapCard.description}", "body map-copy")),
            visibleIf="$hasMapCard")))

world = col("page world",
    plate("WORLD MAP"),
    box("world-frame",
        box("world-zoom",
            image("$worldArt", "world-art"),
            widget("image", "world-marker", src="$sora", visibleIf="$worldHasMarker",
                   bindStyle={"left": "{worldX}", "top": "{worldY}"}),
            id="worldMap", bindStyle={"aspect-ratio": "{worldRatio}"}, zoom={"min": 1, "max": 3, "state": "worldZoom"}, visibleIf="$worldHasArt"),
        col("world-empty", image("$sora", "world-empty-sprite"),
            text("Waiting for room data…", "body"), visibleIf="$worldEmpty")),
    row("world-controls",
        col("world-location", text("{worldRoom}", "body", visibleIf="$worldHasRoom"),
            text("{worldCaption}", "caption")),
        row("zoom-keys",
            button("−", "key zoom-key", {"zoom": "out", "state": "worldZoom"}),
            button("+", "key zoom-key", {"zoom": "in", "state": "worldZoom"}), visibleIf="$worldHasArt")))

battle = col("page battle",
    plate("BATTLE"),
    row("battle-hud",
        image("$sora", "battle-sora"),
        col("battle-vitals", fact("SORA  HP", "{battle.hp} / {battle.maxHp}", "fact hp-fact"),
            meter("{battleHpWidth}"))),
    row("live-cards",
        box("battle-stack", image("$battle.cards", "battle-art"),
            visibleIf="$hasBattleCards"),
        col("battle-note",
            text("CARD STACK", "section-title"),
            row("fact battle-current", text("CURRENT", "fact-label"), text("{battle.current}", "fact-value"), visibleIf="$hasCurrent"),
            row("fact", text("NEXT", "fact-label"), text("{battle.upcoming}", "fact-value"), visibleIf="$hasUpcoming"),
            row("fact", text("LEFT", "fact-label"), text("{battle.remaining}", "fact-value"), visibleIf="$hasRemaining"),
            text("Waiting for the card stack.", "body", visibleIf="$waitBattleCards"),
            classIf={"waiting-stack": "$waitBattleCards"})))

navigation = row("navigation",
    button("STATUS", "tab", {"navigate": "status"}, classIf={"selected": "$statusPage"}),
    button("DECKS", "tab", {"navigate": "decks"}, classIf={"selected": "$decksPage"}),
    button("CARDS", "tab", {"navigate": "map"}, classIf={"selected": "$mapPage"}),
    button("MAP", "tab", {"navigate": "world"}, classIf={"selected": "$worldPage"}),
    button("BATTLE", "tab", {"navigate": "battle"},
           classIf={"selected": "$battlePage", "inactive": "$battleInactive"}))

root = col("shell",
    col("main",
        widget("pages", "stage", initial="status",
               pages=[{"name": name, "child": child} for name, child in (
                   ("status", status), ("decks", decks), ("map", map_cards), ("world", world), ("battle", battle))]),
        navigation, visibleIf="$ready"),
    col("waiting", plate("CHAIN OF MEMORIES"), text("GBA Duo companion pack", "body"), visibleIf="$waiting"))

Path(__file__).resolve().parents[1].joinpath("layout.json").write_text(json.dumps(root, indent=2) + "\n")
