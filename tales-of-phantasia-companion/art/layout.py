"""Builds layout.json. Everything sits on the 248 x 216 grid of art/ui.py (one unit per game pixel; the game's own
240 x 160 picture is 4 px in from the left), so a position here is a position in the game's menu.

    python3 art/layout.py"""
import json
from pathlib import Path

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
    src = name if name.startswith("$") or name.startswith("{") else f"asset:ui/{name}.png"
    return widget("image", css, src=src, style=at(x, y, w, h), **props)


def tap(x, y, w, h, on_click, *children, **props):
    return box("tap", *children, style=at(x, y, w, h), onClick=on_click, **props)


def call(name, *args):
    return {"call": name, "args": list(args)} if args else {"call": name}


def page(name, *children):
    return box(f"page pg-{name}", *children)


def lab(s, x, y, w=None):                 # a yellow label
    return text(s, X0 + x, y, w, "lab")


def val(v, x, y, w, css=""):               # a white value, right aligned in its box
    return text(v, X0 + x, y, w, ("val right " + css).strip())


# ---------------------------------------------------------------- PARTY (the field menu)
MENU = ["Skill", "Equip", "Items", "Strat", "Form", "Title", "Cooking", "Status", "Custom", "Save"]
GO = {"Skill": "skill", "Equip": "equip", "Items": "items", "Strat": "strat", "Form": "form", "Cooking": "cooking",
      "Status": "status", "Custom": "custom"}

menu_rows = []
for i, name in enumerate(MENU):
    y = 6 + 15 * i
    if name in GO:
        menu_rows.append(tap(X0 + 0, y - 3, 56, 15, {"navigate": GO[name]}, text(name, 4, 3, 50, "cmd")))
    else:
        menu_rows.append(text(name, X0 + 4, y, 50, "cmd dim"))

party_row = box(
    "pw",
    image("$sprite", 4, 1, 32, 32, "spr"),
    text("{name}", 37, 8, 56, "name"),
    text("LV", 37, 24, 20, "lab"), text("{lv}", 50, 24, 34, "val right"),
    text("HP", 94, 8, 20, "lab"), text("{hp}", 110, 8, 33, "val right"), text("{maxHp}", 140, 8, 40, "val right"),
    text("TP", 94, 16, 20, "lab"), text("{tp}", 110, 16, 33, "val right"), text("{maxTp}", 140, 16, 40, "val right"),
    text("NEXT", 94, 24, 36, "lab"), text("{next}", 130, 24, 50, "val right"),
    onClick=[call("pickChar", "{n}"), {"navigate": "status"}],
)

party_page = page(
    "party",
    image("bg-party", 0, 0, 248, 216),
    *menu_rows,
    widget("list", "party", items="$party", template=party_row, style=at(X0 + 56, 0, 184, 160)),
)

# ---------------------------------------------------------------- STATUS
STAT_ROWS = [("STR", "{sStr}"), ("SZE", "{sSze}"), ("AGI", "{sAgi}"), ("LCK", "{sLck}")]
status_children = [image("bg-status", 0, 0, 248, 216)]
status_children += [
    text("{sName}", X0 + 8, 4, 80, "name"),
    lab("LV", 70, 4), val("{sLv}", 86, 4, 34),
    lab("HP", 8, 15), val("{sHp}", 40, 15, 80),
    lab("TP", 8, 23), val("{sTp}", 40, 23, 80),
    lab("EXP", 8, 31), val("{sExp}", 40, 31, 80),
    lab("NEXT", 8, 39), val("{sNext}", 40, 39, 80),
]
for i, (label, key) in enumerate(STAT_ROWS):
    status_children += [lab(label, 8, 53 + 8 * i), val(key, 40, 53 + 8 * i, 40)]
status_children += [
    text("{sAtkLabel}", X0 + 94, 53, 28, "lab"), val("{sAtk}", 120, 53, 40),
    lab("DEF", 94, 61), val("{sDef}", 120, 61, 40),
    lab("ACC", 94, 69), val("{sAcc}", 120, 69, 40),
    lab("EVA", 94, 77), val("{sEva}", 120, 77, 40),
    text("THR", X0 + 94, 85, 28, "lab", visibleIf="$hasThr"), val("{sThr}", 120, 85, 40),
]
for k, slot in enumerate(("Wpn", "Body", "Shld", "Head", "Arm", "Acc1", "Acc2")):
    status_children += [lab(slot, 8, 100 + 8 * k, 36), text("{eq%d}" % (k + 1), X0 + 44, 100 + 8 * k, 148, "val one-line")]
status_children += [
    image("$sSprite", 176, 6, 64, 64, "spr3"),
    text("next >", X0 + 188, 74, 50, "perm right"),
    # tap the picture for the next character
    tap(X0 + 168, 0, 72, 84, call("nextChar")),
]
status_page = page("status", *status_children)

# ---------------------------------------------------------------- EQUIP
roster_row = box(
    "rr",
    text("{name}", 4, 0, 66, "val one-line", classIf={"on": "$sel"}),
    onClick=call("pickChar", "{n}"),
)
equip_row = box(
    "eqrow",
    text("{name}", 10, 3, 150, "val one-line", classIf={"rm": "$rm"}),
    text(":", 190, 3, 8, "val", visibleIf="$count"),
    text("{count}", 200, 3, 30, "val right"),
    onClick=call("equipPick", "{n}"),
)
equip_children = [
    image("bg-equip", 0, 0, 248, 216, visibleIf="$notPicking"),
    image("bg-equip-pick", 0, 0, 248, 216, visibleIf="$picking"),
    text("Equip", X0 + 8, 8, 64, "title"),
    text("{sName}", X0 + 92, 8, 100, "name"),
    widget("list", "roster", items="$roster", template=roster_row, style=at(X0 + 0, 30, 72, 124), visibleIf="$notPicking"),
    image("$sSprite", X0 + 76, 28, 32, 32, "spr"),
    tap(X0 + 76, 28, 32, 32, call("nextChar")),
    text("LV", X0 + 116, 30, 20, "lab"), val("{sLv}", 128, 30, 40),
    text("HP", X0 + 116, 40, 20, "lab"), val("{sHp}", 128, 40, 100),
]
for k, slot in enumerate(("Wpn", "Body", "Shld", "Head", "Arm", "Acc1", "Acc2")):
    y = 64 + 13 * k
    equip_children += [tap(X0 + 78, y - 2, 162, 13, call("pickSlot", k + 1),
                           text(slot, 2, 2, 36, "lab"), text("{eq%d}" % (k + 1), 40, 2, 120, "val one-line"),
                           visibleIf="$notPicking")]
equip_children += [
    # picking: the game's own list for this slot replaces the roster and the slot rows
    text("{eqTitle}", X0 + 4, 32, 70, "val", visibleIf="$picking"),
    tap(X0 + 2, 46, 60, 13, call("closePick"), text("< BACK", 2, 2, 56, "lab"), visibleIf="$picking"),
    widget("list", "eqrows", items="$eqRows", template=equip_row, style=at(X0 + 0, 62, 240, 94), visibleIf="$picking"),
    tap(X0 + 206, 54, 34, 12, call("scrollEq", -1), text("^", 0, 2, 34, "lab right"), visibleIf="$eqUp"),
    tap(X0 + 206, 150, 34, 12, call("scrollEq", 1), text("v", 0, 2, 34, "lab right"), visibleIf="$eqDown"),
]
equip_page = page("equip", *equip_children)

# ---------------------------------------------------------------- ITEMS
item_row = box(
    "irow",
    image("sel-row", 0, 0, 240, 16, visibleIf="$sel"),
    text("{name}", 14, 4, 150, "val one-line"),
    text(":", 190, 4, 8, "val"),
    text("{count}", 200, 4, 30, "val right"),
    onClick=call("pickItem", "{n}"),
)
items_page = page(
    "items",
    image("bg-items", 0, 0, 248, 216),
    text("Items", X0 + 8, 8, 64, "title"),
    text("{itemTotal}", X0 + 160, 8, 76, "val right"),
    widget("list", "irows", items="$itemRows", template=item_row, style=at(X0 + 0, 28, 240, 96)),
    tap(X0 + 0, 24, 240, 6, call("scrollItems", -1)),
    tap(X0 + 0, 118, 240, 6, call("scrollItems", 1)),
    text("{itemTitle}", X0 + 10, 130, 220, "val one-line"),
    text("{itemNote}", X0 + 10, 144, 220, "lab"),
)


# ---------------------------------------------------------------- sub-pages of the field menu (reached from PARTY)
def header(title, w=80):                       # the game's title window; tap it to go back to the menu
    return tap(X0, 0, w, 24, {"navigate": "party"}, text(title, 8, 8, w - 12, "title"))


# SKILL
skill_row = box(
    "skrow",
    image("sel-row", 0, 1, 240, 16, visibleIf="$sel"),
    text("{name}", 14, 5, 170, "val one-line"),
    text("{tag}", 196, 5, 36, "lab right"),
    onClick=call("pickSkill", "{n}"),
)
skill_page = page(
    "skill",
    image("bg-skill", 0, 0, 248, 216),
    header("Skill"),
    image("$sSprite", X0 + 6, 27, 32, 32, "spr"),
    text("{sName}", X0 + 48, 32, 100, "name"),
    lab("TP", 48, 44, 20), val("{sTp}", 66, 44, 80),
    text("{skCount}", X0 + 150, 32, 84, "perm right"),
    tap(X0 + 0, 26, 150, 36, call("nextChar")),
    widget("list", "skrows", items="$skRows", template=skill_row, style=at(X0 + 0, 62, 240, 90)),
    tap(X0 + 206, 52, 34, 12, call("scrollSkills", -1), text("^", 0, 2, 34, "lab right"), visibleIf="$skUp"),
    tap(X0 + 206, 146, 34, 12, call("scrollSkills", 1), text("v", 0, 2, 34, "lab right"), visibleIf="$skDown"),
)

# STRAT
strat_children = [
    image("bg-strat", 0, 0, 248, 216),
    header("Strat", 112),
    lab("LV", 8, 32, 20), val("{sLv}", 36, 32, 60),
    lab("HP", 8, 42, 20), val("{sHp}", 36, 42, 72),
    lab("TP", 8, 50, 20), val("{sTp}", 36, 50, 72),
]
for i in range(1, 6):
    y = 72 + 17 * (i - 1)
    strat_children += [
        text(">", X0 + 4, y, 10, "lab", visibleIf=f"$so{i}on"),
        text("{so%d}" % i, X0 + 14, y, 96, "opt one-line", classIf={"on": f"$so{i}on"}),
        tap(X0 + 0, y - 4, 112, 16, call("setStrat", i)),
    ]
for i in range(1, 5):
    y0 = 40 * (i - 1)
    strat_children.append(tap(
        X0 + 112, y0, 128, 40, call("pickChar", i),
        image("$st%dspr" % i, 6, 4, 32, 32, "spr"),
        text("{st%dname}" % i, 46, 10, 78, "name"),
        text("{st%dmode}" % i, 46, 24, 78, "val one-line"),
        visibleIf=f"$st{i}on"))
strat_page = page("strat", *strat_children)

# FORM
form_children = [image("bg-form", 0, 0, 248, 216), header("Form")]
for i in range(1, 5):
    form_children.append(box("fs", image("$f%dspr" % i, 0, 0, 32, 32, "spr"), style=at(0, 58, 32, 32),
                             bindStyle={"left": "{f%dx}" % i}, visibleIf=f"$f{i}on"))
for i in range(1, 5):
    x = 0 if i % 2 == 1 else 120
    y = 95 if i <= 2 else 127
    form_children.append(tap(
        X0 + x, y, 120, 32, [call("pickChar", i), {"navigate": "status"}],
        image("$f%dspr" % i, 3, 0, 32, 32, "spr"),
        text(str(i), 26, 22, 8, "badge"),
        text("LV", 40, 3, 20, "lab"), text("{f%dlv}" % i, 62, 3, 52, "val right"),
        text("HP", 40, 12, 20, "lab"), text("{f%dhp}" % i, 62, 12, 52, "val right"),
        text("TP", 40, 21, 20, "lab"), text("{f%dtp}" % i, 62, 21, 52, "val right"),
        visibleIf=f"$f{i}on"))
form_page = page("form", *form_children)

# COOKING
cook_row = box(
    "ckrow",
    image("sel-row", 0, 0, 240, 16, visibleIf="$sel"),
    text("{name}", 14, 4, 200, "val one-line"),
    onClick=call("pickDish", "{n}"),
)
cooking_page = page(
    "cooking",
    image("bg-cooking", 0, 0, 248, 216),
    header("Cooking"),
    text("{ckCount}", X0 + 14, 30, 80, "val"),
    text("{ckKnown}", X0 + 100, 30, 100, "perm"),
    widget("list", "ckrows", items="$ckRows", template=cook_row, style=at(X0 + 0, 44, 240, 112)),
    tap(X0 + 206, 28, 34, 12, call("scrollCook", -1), text("^", 0, 2, 34, "lab right"), visibleIf="$ckUp"),
    tap(X0 + 206, 146, 34, 12, call("scrollCook", 1), text("v", 0, 2, 34, "lab right"), visibleIf="$ckDown"),
)

# CUSTOM
custom_children = [image("bg-custom", 0, 0, 248, 216), header("Custom"), lab("Msg Speed", 8, 34, 96)]
for i in range(1, 6):
    custom_children.append(tap(X0 + 108 + 22 * (i - 1), 30, 20, 14, call("setMsgSpeed", i),
                               text(str(i), 0, 4, 20, "opt center", classIf={"on": f"$ms{i}"})))
custom_children += [
    lab("Win Frame", 8, 56, 96),
    tap(X0 + 108, 52, 40, 14, call("setFrame", 0), text("TypA", 0, 4, 40, "opt center", classIf={"on": "$frA"})),
    tap(X0 + 152, 52, 40, 14, call("setFrame", 1), text("TypB", 0, 4, 40, "opt center", classIf={"on": "$frB"})),
    lab("Win Color", 8, 78, 96),
    box("swatch", style=at(X0 + 108, 76, 84, 12), bindStyle={"background-color": "{wcHex}"}),
]
for ch, (letter, key) in enumerate((("R", "wcR"), ("G", "wcG"), ("B", "wcB"))):
    y = 98 + 14 * ch
    custom_children += [
        lab(letter, 16, y, 12),
        tap(X0 + 110, y - 3, 22, 14, call("winColor", ch, -2), text("<", 0, 3, 22, "val center")),
        text("{%s}" % key, X0 + 134, y, 28, "val right"),
        tap(X0 + 166, y - 3, 22, 14, call("winColor", ch, 2), text(">", 0, 3, 22, "val center")),
    ]
custom_children.append(text("GAME CHANGES must be on to edit.", X0 + 8, 144, 224, "perm"))
custom_page = page("custom", *custom_children)

# ---------------------------------------------------------------- OPTIONS
options_page = page(
    "options",
    image("bg-options", 0, 0, 248, 216),
    text("Options", X0 + 8, 8, 120, "title"),
    tap(X0 + 4, 24, 232, 36, call("writePermission"),
        text("GAME CHANGES", 8, 6, 130, "val"),
        box("pill", image("pill-off", 0, 0, 60, 16), image("pill-on", 0, 0, 60, 16, visibleIf="$_writePerm"),
            text("{_writePermLabel}", 0, 4, 60, "pilltext center"), style=at(166, 4, 60, 16)),
        text("Lets the pack heal the party.", 8, 22, 222, "perm")),
    tap(X0 + 4, 66, 232, 24, call("healParty"),
        text("HEAL PARTY", 8, 8, 130, "val"),
        text("HP and TP to full", 120, 8, 106, "perm right")),
    tap(X0 + 4, 94, 232, 24, call("allRecipes"),
        text("ALL RECIPES", 8, 8, 130, "val"),
        text("learn every dish", 120, 8, 106, "perm right")),
    lab("GAME", 12, 128, 60), text("{region}", X0 + 80, 128, 150, "val right"),
    text("Names and sprites come from your ROM.", X0 + 12, 146, 220, "perm"),
)

# ---------------------------------------------------------------- nav, message, waiting
NAVX, NAVY, NAVW, NAVH = 4, 175, 240, 26
SEGW, SEGH, GEARW = 52, 22, 26          # art/ui.py: one bar, a block slides under the open page
TABS = [("party", "PARTY", "onParty"), ("status", "STATUS", "onStatus"), ("equip", "EQUIP", "onEquip"), ("items", "ITEMS", "onItems")]
tabs = [image("nav-bar", NAVX, NAVY, NAVW, NAVH)]
for k, (key, label, flag) in enumerate(TABS):
    x = NAVX + 2 + k * SEGW
    tabs.append(tap(x, NAVY + 2, SEGW, SEGH, {"navigate": key},
                    text(label, 0, 7, SEGW, "navtext center"),
                    image("nav-seg-on", 0, 0, SEGW, SEGH, visibleIf=f"${flag}"),
                    text(label, 0, 7, SEGW, "navtext on center", visibleIf=f"${flag}")))
    tabs.append(image("nav-notch", x + (SEGW - 9) // 2, NAVY - 4, 9, 4, visibleIf=f"${flag}"))
gx = NAVX + 2 + 4 * SEGW + 4
tabs.append(tap(gx, NAVY + 2, GEARW, SEGH, {"navigate": "options"},
                image("nav-gear-off", 0, 0, GEARW, SEGH),
                image("nav-gear-seg-on", 0, 0, GEARW, SEGH, visibleIf="$onOptions"),
                image("nav-gear-on", 0, 0, GEARW, SEGH, visibleIf="$onOptions")))
tabs.append(image("nav-notch", gx + (GEARW - 9) // 2, NAVY - 4, 9, 4, visibleIf="$onOptions"))
nav = box("nav", *tabs, text("{msg}", 4, 202, 240, "msg center"), style=at(0, 0, 248, 216))

waiting = box(
    "waiting",
    text("TALES OF PHANTASIA", 0, 72, 248, "wtitle center"),
    text("GBA Duo companion pack", 0, 112, 248, "wsub center"),
    visibleIf="$waiting",
)

root = box(
    "shell",
    box("main",
        widget("pages", "stage", initial="party",
               pages=[{"name": n, "child": c} for n, c in (("party", party_page), ("status", status_page), ("equip", equip_page), ("items", items_page), ("options", options_page),
                                  ("skill", skill_page), ("strat", strat_page), ("form", form_page), ("cooking", cooking_page), ("custom", custom_page))]),
        nav, visibleIf="$ready"),
    waiting)

(PACK / "layout.json").write_text(json.dumps(root, indent=2) + "\n")
print("ok", PACK / "layout.json")
