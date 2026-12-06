"""Build the GBADuo companion widget tree."""
import json
from pathlib import Path


def widget(kind, css=None, *children, **props):
    if css:
        props["class"] = css
    if children:
        props["children"] = children
    return {"type": kind, **props}


def label(text, css=None, **props):
    text = "{" + text[1:] + "}" if text.startswith("$") else text
    return widget("text", css, text=text, **props)


def button(text, css, action, **props):
    return widget("button", css, text=text, onClick=action, **props)


def set_state(**state):
    return {"set": state}


def box(css, *children, **props):
    return widget("box", css, *children, **props)


def column(css, *children, **props):
    return widget("column", css, *children, **props)


def row(css, *children, **props):
    return widget("row", css, *children, **props)


def image(src, css):
    return widget("image", css, src=src)


def list_of(items, template, css):
    return widget("list", css, items=items, template=template)


def card_detail(binding, visible, include_stock=False):
    stats = row("card-stats",
                label("ATK {" + binding + ".atk}", "card-stat"),
                label("DEF {" + binding + ".def}", "card-stat"),
                visibleIf=f"${binding}.monster")
    body = [
        label(f"${binding}.name", "card-name"),
        row("card-facts",
            label("{" + binding + ".kind}  {" + binding + ".attribute}", "card-type"),
            label("{" + binding + ".level}", "card-level", visibleIf=f"${binding}.monster")),
        box("art-slot", image(f"${binding}.art", "card-art")),
        stats,
    ]
    if include_stock:
        body.append(row("stock-strip",
                        label("Trunk {card.trunk}  ·  Main {card.main}", "stock-line"),
                        label("Side {card.side}  ·  Fusion {card.fusion}", "stock-line")))
    body.append(box("card-copy", label(f"${binding}.description", "body")))
    return column("detail", *body, visibleIf=visible)

def scope(key, title, value, state):
    return column("scope", label(title, "scope-label"), label(f"${value}", "scope-value"),
                  onClick=set_state(scope=key, cardPage=1, card=0),
                  classIf={"chosen": f"${state}"})


def table_column(text, css="score"):
    return box(css, label(text))


scopes = row("scopes", scope(1, "Trunk", "trunk", "scopeTrunk"), scope(2, "Main", "main", "scopeMain"),
             scope(3, "Side", "side", "scopeSide"), scope(4, "Fusion", "fusion", "scopeFusion"))
card_row = row("catalogue-row",
               label("{name}", "row-title"), label("{qty}", "quantity"),
               onClick=set_state(card="{id}"), classIf={"chosen": "{selected}"})
card_scroll = box("catalogue-scroll scroll", list_of("$cards", card_row, "catalogue-list"),
                  label("$cardMessage", "empty-line", visibleIf="$emptyCards"))
catalogue = column("page catalogue", scopes,
                   row("catalogue-panes",
                       column("picker",
                              widget("input", "search", state="query", placeholder="Search cards", maxLength=40,
                                     onSubmit=set_state(cardPage=1, card=0)),
                              card_scroll,
                              row("pager",
                                  button("Prev", "page-key", set_state(cardPage="{prevCardPage}", cardPageQuery="{cardQuery}", card=0),
                                         classIf={"available": "$hasPrevious"}),
                                  column("results", label("$cardPage", "caption"), label("$result", "caption")),
                                  button("Next", "page-key", set_state(cardPage="{nextCardPage}", cardPageQuery="{cardQuery}", card=0),
                                         classIf={"available": "$hasNext"}))),
                       box("card-display",
                           card_detail("card", "$hasCard", include_stock=True),
                           column("empty-selection", label("Choose a card", "section-title"),
                                  label("Card art, stats and effects appear here.", "empty-detail"), visibleIf="$emptyCards"))))

hand_row = row("catalogue-row",
               label("{slot}", "hand-index"), label("{name}", "row-title"),
               onClick=set_state(handSlot="{slot}"), classIf={"chosen": "{selected}"})


def vitals(title, lp, hand, deck, low, css):
    return column("vitals " + css,
                  row("vitals-line", label(title, "vitals-label"),
                      row("lp-line", label(lp, "lp"), label("LP", "lp-unit"), classIf={"low": low})),
                  label(hand + " in hand   ·   " + deck + " in deck", "duel-count"))


battle = column("page duel",
                column("active-duel",
                       row("duel-score",
                           vitals("YOU", "$duel.lp", "{duel.handSize}", "{duel.deck}", "$lowLp", "player"),
                           vitals("OPPONENT", "$duel.opponentLp", "{duel.opponentHand}", "{duel.opponentDeck}", "$lowOpponentLp", "opponent")),
                       row("duel-detail",
                           column("hand-list", label("Your hand", "section-title"),
                                  box("hand-scroll scroll", list_of("$handCards", hand_row, "catalogue-list"),
                                      label("No cards in hand.", "empty-line", visibleIf="$noHand"))),
                           box("hand-display", card_detail("handCard", "$showHand"),
                               label("Card details appear when you draw a card.", "empty-detail", visibleIf="$noHand")))))

record_row = row("record-row",
                 row("duelist", image("$portrait", "portrait"), label("{name}", "record-name")),
                 table_column("{wins}", "score wins"),
                 table_column("{draws}"),
                 table_column("{losses}"))
record = column("page record",
                row("record-head", label("DUELIST", "duelist-label"),
                    table_column("WIN"), table_column("DRAW"), table_column("LOSS")),
                box("record-scroll scroll", list_of("$records", record_row, "record-list")))

def calendar_day(slot):
    day = f"calendar.days.day{slot}"
    return box("calendar-cell",
               column("calendar-day", label("$" + day + ".number", "day-number"),
                      box("day-marker", classIf={"event-marker": "$" + day + ".marked",
                                                "duel-marker": "$" + day + ".duel"}),
                      onClick=set_state(calendarDay="{" + day + ".number}"),
                      visibleIf="$" + day + ".number",
                      classIf={"today": "$" + day + ".today", "chosen-day": "$" + day + ".selected"}))


calendar = column("page calendar",
    row("calendar-controls",
        button("Prev", "calendar-key", set_state(calendarMonth="{calendar.previous}", calendarDay=0),
               classIf={"inactive": "$calendar.noPrevious"}),
        label("$calendar.month", "calendar-month"),
        button("Next", "calendar-key", set_state(calendarMonth="{calendar.next}", calendarDay=0),
               classIf={"inactive": "$calendar.noNext"}),
        button("Today", "calendar-key today-key", set_state(calendarMonth=0, calendarDay=0))),
    label("$calendar.current", "calendar-date"),
    column("calendar-grid",
        row("calendar-weekdays", *(label(day, "calendar-weekday") for day in ("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"))),
        *(row("calendar-week", *(calendar_day(slot) for slot in range(first, first + 7)),
               **({"visibleIf": "$calendar.sixWeeks"} if first == 36 else {}))
          for first in range(1, 43, 7))),
    column("calendar-details", label("$calendar.selected", "calendar-selected"), label("$calendar.event", "calendar-event")),
)

navigation = row("navigation",
                 button("Deck", "nav-key", {"navigate": "cards"}, classIf={"chosen": "$cardsPage"}),
                 button("Battle", "nav-key", {"navigate": "battle"}, classIf={"chosen": "$battlePage", "inactive": "$battleInactive"}),
                 button("Record", "nav-key", {"navigate": "record"}, classIf={"chosen": "$recordPage"}),
                 button("Calendar", "nav-key", {"navigate": "calendar"}, classIf={"chosen": "$calendarPage"}))

layout = column("shell",
                column("masthead", label("YU-GI-OH!", "eyebrow"),
                       label("The Eternal Duelist Soul", "title")),
                column("running",
                       widget("pages", "page-frame", initial="cards", pages=[
                           {"name": "cards", "child": catalogue},
                           {"name": "battle", "child": battle},
                           {"name": "record", "child": record},
                           {"name": "calendar", "child": calendar},
                       ]),
                       navigation, visibleIf="$ready"),
                column("waiting", label("Deck companion", "empty-title"),
                       label("GBA Duo companion pack", "body",
                             classIf={"hidden": "$unsupported"}),
                       label("Use the USA release of The Eternal Duelist Soul.", "body",
                             visibleIf="$unsupported"),
                       classIf={"hidden": "$ready"}))

Path(__file__).resolve().parent.parent.joinpath("layout.json").write_text(json.dumps(layout, indent=2) + "\n")
