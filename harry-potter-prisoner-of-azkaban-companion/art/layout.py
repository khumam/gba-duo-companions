"""Writes layout.json from the approved mockup (2026-12-07): the game's parchment menus, four tabs and a gear.

    python3 art/layout.py        (from the pack folder)
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def node(kind, cls, **kw):
    n = {"type": kind, "class": cls}
    n.update({k: v for k, v in kw.items() if v is not None})
    return n


def box(cls, children=(), **kw):
    return node("box", cls, children=list(children), **kw)


def text(cls, t, **kw):
    return node("text", cls, text=t, **kw)


def image(cls, src, **kw):
    return node("image", cls, src=src, **kw)


def button(cls, children, on_click, **kw):
    return node("button", cls, children=list(children), onClick=on_click, **kw)


def lst(cls, items, template, **kw):
    return node("list", cls, items=items, template=template, **kw)


def rom(cls, key="", **kw):
    """A picture drawn from the ROM, at the size the script chose."""
    p = key + "." if key else ""
    return image(cls, "$" + p + "img", visibleIf="$" + p + "img",
                 bindStyle={"width": "{%siw}px" % p, "height": "{%sih}px" % p}, **kw)


def emblem(size, letters, off=None, **kw):
    kids = [image("hex-i", "asset:img/hex-on-%s.png" % size), text("hex-t", letters)]
    if off:
        kids = [image("hex-i", "asset:img/hex-on-%s.png" % size, visibleIf="$here"),
                image("hex-i", "asset:img/hex-off-%s.png" % size, visibleIf="$" + off),
                text("hex-t", letters, classIf={"dim": "$" + off})]
    return box("hex " + size, kids, **kw)


def head(title, right=None):
    kids = [box("head-side", [text("head-msg", "{msg}")]), text("ttl", title),
            box("head-side r", [text("head-r", right)] if right else [])]
    return box("head", kids)


def page(cls, kids, title, right=None):
    return box("page " + cls, [head(title, right), box("body " + cls, kids)])


def btn(cls, label, on_click, **kw):
    return button("btn " + cls, [text("btn-t", label)], on_click, **kw)


# ---- pages ----------------------------------------------------------------------------------------------------------

def page_status():
    member = button("member", [
        emblem("s", "{short}", "away"), text("member-n", "{name}"),
    ], [{"set": {"member": "{i}"}}], classIf={"on": "$on", "away": "$away"})

    def kv(k, v):
        return box("kv", [text("k", k), box("grow"), text("v", v)])

    def vital(label, cur, mx, cls=""):
        return box("vital", [box("kv", [text("k ink", label), box("grow"), text("v big", "{%s}/{%s}" % (cur, mx))]),
                             node("bar", "gauge " + cls, value="$" + cur, maxKey="$" + mx)])

    def stat(label, key):
        return box("stat " + key, [text("k", label), box("grow"), text("stat-v", "{%s}" % key)])

    slot = button("slot", [rom("slot-i"), text("slot-e", "{name}", visibleIf="$empty")],
                  [{"set": {"slot": "{i}", "pick": ""}}, {"navigate": "equip"}], classIf={"on": "$on"})
    spell = button("spell", [image("spell-i", "$img", visibleIf="$img"), text("spell-n", "{name}")],
                   [{"call": "field", "args": ["{k}"]}], classIf={"on": "$on"})
    return page("status", [
        box("members", [lst("memberl", "$members", member),
                        box("w sickles", [text("k", "Sickles"), box("grow"), text("v big", "{sickles}")])]),
        box("row sheet", [
            box("w hero", [
                box("face", [emblem("l", "{short}"), text("k", "Lv"), text("lv", "{lv}")]),
                box("facts", [kv("Experience", "{exp}"), kv("Next Level", "{nxt}"), box("hr"),
                              vital("Stamina", "sp", "msp"), vital("Magic", "mp", "mmp", "mp")]),
            ]),
            box("w stats", [stat("Defense", "def"), box("hr"), stat("Agility", "agi"), box("hr"),
                            stat("Magic Def", "mdef")]),
        ]),
        box("row lower", [
            box("w gearw", [text("tag", "Equipment"), lst("slots", "$slots", slot)]),
            box("w spellw", [box("kv", [text("tag", "Field spell"), box("grow"), text("tag", "{spellNote}")]),
                             lst("spells", "$spells", spell)]),
        ]),
        box("objective", [text("k", "OBJECTIVE"), text("obj-t", "{objective}"),
                          btn("hint", "{hintLabel}", [{"set": {"hint": "{hintKey}"}}])], visibleIf="$hasObjective"),
        button("alert", [text("alert-tag", "{alert.tag}"), text("alert-t", "{alert.text}"), box("grow"),
                         text("alert-v", "VIEW >")],
               [{"set": {"card": "{alert.value}", "dismiss": "{alert.id}"}}, {"navigate": "card"}],
               visibleIf="$alert.isCard"),
        button("alert", [text("alert-tag", "{alert.tag}"), text("alert-t", "{alert.text}"), box("grow"),
                         text("alert-v", "VIEW >")],
               [{"set": {"creature": "{alert.value}", "dismiss": "{alert.id}"}}, {"navigate": "creatures"}],
               visibleIf="$alert.isBeast"),
        button("alert", [text("alert-tag", "{alert.tag}"), text("alert-t", "{alert.text}"), box("grow"),
                         text("alert-v", "OK")],
               [{"set": {"member": "{alert.value}", "dismiss": "{alert.id}"}}], visibleIf="$alert.isLevel"),
    ], "Status/Equip")


def page_equip():
    tab = button("eslot", [rom("slot-i")], [{"set": {"slot": "{i}", "pick": ""}}], classIf={"on": "$on"})
    row = button("grow-row", [box("icon48", [rom("slot-i")]),
                              box("gcol", [text("gname", "{name}"), text("gcount", "{count}", classIf={"worn": "$worn"})])],
                 [{"set": {"pick": "{id}"}}], classIf={"on": "$on"})
    diff = box("diff", [text("k", "{label}"), box("grow"), text("da", "{a}"), text("k", ">"),
                        text("db", "{b}", classIf={"up": "$up", "down": "$down"})])
    return page("equip", [
        lst("eslots", "$slots", tab),
        box("w elist", [lst("gearl", "$gear", row), text("none", "Nothing to wear", visibleIf="$noGear")]),
        box("eside", [
            box("w edetail", [box("icon72", [rom("slot-i", "pick")]), text("pname", "{pick.name}"),
                              lst("diffs", "$diffs", diff)]),
            btn("equipb", "EQUIP", [{"call": "equip", "args": ["{member}", "{slot}", "{pickId}"]}],
                classIf={"on": "$canEquip", "dim": "$offEquip"}),
            box("row ebtns", [
                btn("half", "Remove", [{"call": "remove", "args": ["{member}", "{slot}"]}],
                    classIf={"dim": "$offRemove"}),
                btn("half", "Back", [{"navigate": "status"}]),
            ]),
        ]),
    ], "Change {slotName}", "{who}")


def page_items():
    def cat(label, i, cls, key):
        return btn("cat " + cls, label, [{"set": {"cat": i, "item": ""}}], classIf={"on": "$" + key})

    row = button("irow", [box("icon44", [rom("slot-i")]), text("iname", "{name}"), box("grow"), text("icount", "{count}")],
                 [{"set": {"item": "{id}"}}], classIf={"on": "$on"})
    who = button("user", [
        emblem("s", "{short}", "away"),
        box("ucol", [box("kv", [text("uname", "{name}"), box("grow"), text("uval", "{line}", visibleIf="$here")]),
                     node("bar", "gauge", value="$value", maxKey="$max", visibleIf="$here", classIf={"mp": "$blue"}),
                     text("uaway", "not in party", visibleIf="$away")]),
    ], [{"set": {"target": "{i}"}}], classIf={"on": "$on", "away": "$away"})
    return page("items", [
        box("ileft", [
            box("row cats", [cat("All", 0, "c1", "catAll"), cat("Potions", 1, "c2", "catPotions"),
                             cat("Miscellaneous", 2, "c3", "catMisc")]),
            box("w ilist", [lst("itemsl", "$items", row), text("none", "No items", visibleIf="$noItems")]),
        ]),
        box("iside", [
            box("w idetail", [box("icon72", [rom("slot-i", "item")]), text("pname", "{item.name}"),
                              text("inote", "{item.note}")]),
            box("w uses", [text("tag", "Use on"), lst("users", "$who3", who),
                           btn("useb", "{useLabel}", [{"call": "use", "args": ["{itemId}", "{targetId}"]}],
                               classIf={"on": "$canUse", "dim": "$offUse"})]),
        ]),
    ], "Items", "{catName}")


def page_cards():
    pip = button("pip", [image("pip-i", "$img")],
                 [{"set": {"card": "{i}"}}], classIf={"on": "$on", "gap": "$gap"})
    row = box("crow", [text("cname", "{name}"), lst("pips", "$pips", pip), box("grow"), text("ccount", "{count}")],
              classIf={"on": "$on"})
    cell = button("gcard", [box("hex c", [image("hex-i", "asset:img/hex-on-c.png", visibleIf="$have"),
                                          image("hex-i", "asset:img/hex-off-c.png", visibleIf="$no"),
                                          text("hex-t", "{letter}")]),
                            text("gx", "{count}"), text("gn", "{name}")],
                  [{"set": {"card": "{i}"}}], classIf={"on": "$on"})
    return page("cards", [
        box("w ctable", [lst("crows", "$cardRows", row)]),
        box("row cbottom", [
            box("w cinfo", [text("cbig", "{cardName}"), box("grow"), text("tag", "Combo"), text("combo", "{comboName}"),
                            btn("wide", "Card & Combo", [{"navigate": "card"}])]),
            box("w cgroup", [lst("group", "$group", cell)]),
        ]),
    ], "Folio Universitas", "{cardTotal}")


def page_card():
    cell = box("mini", [box("hex m", [image("hex-i", "asset:img/hex-on-m.png", visibleIf="$have"),
                                      image("hex-i", "asset:img/hex-off-m.png", visibleIf="$no"),
                                      text("hex-t", "{letter}")])])
    return page("card", [
        box("row cdet", [
            box("w cface", [box("hex xl", [image("hex-i", "asset:img/hex-on-xl.png", visibleIf="$cardHave"),
                                           image("hex-i", "asset:img/hex-off-xl.png", visibleIf="$cardNone"),
                                           text("hex-t", "{cardLetter}")]),
                            text("cx", "{cardCount}")]),
            box("w cbio", [text("bio", "{cardBio}")]),
        ]),
        box("w combow", [
            box("combo-l", [text("tag", "Card Combo"), lst("minis", "$group", cell)]),
            box("combo-c", [text("combo", "{comboName}"), text("combo-t", "{comboText}")]),
            btn("back", "Back", [{"navigate": "cards"}]),
        ]),
    ], "{cardName}", "{cardCat}")


def page_creatures():
    cell = button("beast", [rom("beast-i"),
                            box("hex m", [image("hex-i", "asset:img/hex-on-m.png"), text("hex-t", "{person}")],
                                visibleIf="$person"),
                            text("beast-q", "?", visibleIf="$unknown"),
                            image("beast-p", "$mark", visibleIf="$done")],
                  [{"set": {"creature": "{i}"}}], classIf={"on": "$on", "faint": "$seenOnly"})
    bar = box("eff", [image("eff-i", "$icon"), text("eff-n", "{spell}"),
                      node("bar", "gauge eff-b", value="$value", max=100, classIf={"low": "$low", "high": "$high"}),
                      text("eff-v", "{text}", classIf={"low": "$low", "high": "$high"})])
    return page("creatures", [
        box("w grid-w", [lst("beasts", "$creatures", cell)]),
        box("bside", [
            box("w bhead", [box("bpic", [rom("beast-i", "beast"),
                                         box("hex m", [image("hex-i", "asset:img/hex-on-m.png"),
                                                       text("hex-t", "{beast.person}")], visibleIf="$beast.person"),
                                         text("beast-q", "?", visibleIf="$beast.unknown")]),
                            text("bname", "{beast.name}"), text("bdesc", "{beast.desc}")]),
            box("w effs", [lst("effl", "$bars", bar)]),
        ]),
    ], "Folio Bruti", "{brutiTotal}")


def page_settings():
    def row(label, value, note, on_click):
        return button("set", [box("kv", [text("set-l", label), box("grow"), text("set-v", value)]),
                              text("set-n", note)], on_click)

    return page("settings", [
        box("w setw", [
            row("GAME CHANGES", "{_writePermLabel}", "Allow USE potion, EQUIP / Remove and Field spell",
                [{"call": "writePermission"}]),
            row("ALERTS", "{alertsLabel}", "New card, new creature scanned, level up",
                [{"set": {"alerts": "{alertsNext}"}}]),
            row("SPOILERS", "{spoilLabel}", "Names you have not earned yet stay as ?????????",
                [{"set": {"spoil": "{spoilNext}"}}]),
        ]),
    ], "Settings")


PAGES = [("status", page_status), ("equip", page_equip), ("items", page_items), ("cards", page_cards),
         ("card", page_card), ("creatures", page_creatures), ("settings", page_settings)]
NAV = [("status", "Status"), ("items", "Items"), ("cards", "Cards"), ("creatures", "Creatures")]


def tabbar():
    tabs = [button("ntab", [text("ntab-t", label)], [{"navigate": pid}], classIf={"on": "$nav_" + pid})
            for pid, label in NAV]
    tabs.append(button("ngear", [image("gear-i", "asset:img/gear.png", visibleIf="$gearIdle"),
                                 image("gear-i", "asset:img/gear-on.png", visibleIf="$nav_settings")],
                       [{"navigate": "settings"}]))
    return box("tabbar", tabs)


def waiting():
    return box("waiting", [
        text("w1", "HARRY POTTER AND THE"),
        text("w1", "PRISONER OF AZKABAN"),
        text("w2", "GBA Duo companion pack"),
        button("wait-open", [text("wait-open-t", "OPEN")], [{"set": {"openEarly": "1"}}]),
    ], visibleIf="$waiting")


def build():
    pages = [{"name": pid, "child": fn()} for pid, fn in PAGES]
    ready = box("ready", [{"type": "pages", "class": "stage", "pages": pages}, tabbar()], visibleIf="$ready")
    return box("main", [waiting(), ready], id="screen")


if __name__ == "__main__":
    out = os.path.join(HERE, "..", "layout.json")
    with open(out, "w") as f:
        json.dump(build(), f, indent=2, ensure_ascii=True)
        f.write("\n")
    print("wrote", out)
