#!/usr/bin/env python3
"""Redesign 2026-12-07 (art/mockup-v2.png): writes layout.json. Every picture is a game sprite cut from the ROM
(art/rom-sprites.py: item icons, badges; Pokemon and type pictures come from the ROM too); the only non-game picture is
the gear on the Settings tab, which the player asked for. Text tabs, windows in the game's frame, bento sizes.
    python3 art/redesign.py        (from the pack folder)
"""
import json, os

here = os.path.dirname(os.path.abspath(__file__))

def box(cls, ch=(), **kw):      return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):         return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):        return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw):  return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}
def bar(cls, value, **kw):      return {"type": "bar", "class": cls, "value": value, "max": 1, **kw}
grow = lambda: box("grow", [])
BALL = "asset:items/4.png"       # the POKé BALL's own bag icon

# ---- chrome ----------------------------------------------------------------------------------------------------------
gems = lst("gems", "$badges", img("gem", "$src", classIf={"off": "$locked"}))

def head(title, back=False, battle=False, tail=None):
    t = [text("hdr-back", "<")] if back else []
    t.append(text("hdr-name", title))
    left = button("hdr-title", "back", t) if back else box("hdr-title" + (" bt" if battle else ""), t)
    if battle and back: left["class"] = "hdr-title bt"
    tail = tail or box("hdr-tail", [text("hs", "{time}"), text("hs money", "{money}"), gems])
    return box("hdr" + (" hdr-battle" if battle else ""), [left, tail])

NAV = [("BAG", "bag"), ("MAP", "map"), ("POKéMON", "party"), ("POKéDEX", "dex"), ("TRAINER", "options")]
def nav():
    tabs = [button("nt", [{"navigate": k}], [text("nt-t", t)], classIf={"on": "$nav_" + k}) for t, k in NAV]
    gear = button("gearb", [{"navigate": "settings"}], [img("gear-i", "asset:ui/gear-w.png")], classIf={"on": "$nav_settings"})
    return box("nav", tabs + [gear])

def page(name, body, foot=None, head_=None):
    return {"name": name, "child": box("page page-" + name, [head_ or head(name.upper()), body, foot or nav()])}

# ---- windows and parts -----------------------------------------------------------------------------------------------
def win(cls, title, body, right=None, pad=True):
    top = box("wtop", [box("wtab", [text("wtab-t", title)]), grow()] + ([right] if right else []))
    return box("win " + cls, [top, box("pad" if pad else "pad0", body)])

def chip(t, cls=""): return box("chip " + cls, [text("chip-t", t)])

def hp(p, cls=""):
    return box("hp-row " + cls, [box("hp-tag", [text("hp-tag-t", "HP")]),
        bar("hp", f"${p}hpPct", classIf={"mid": f"${p}hpMid", "low": f"${p}hpLow"})])

def sprite(p, cls): return box("spr " + cls, [img("spr-i", f"${p}sprite")])
def types(p, cls=""): return lst("types " + cls, f"${p}types", img("type-img", "$src"))
def gender(p): return [text("gen gm", "M", visibleIf=f"${p}male"), text("gen gf", "F", visibleIf=f"${p}female")]
def status(p): return chip("{" + p + "status}", "teal st") if False else box("chip teal st", [text("chip-t", "{" + p + "status}")], visibleIf=f"${p}hasStatus")

DETAIL_KEYS = ["name", "level", "dex", "sprite", "types", "hp", "maxHp", "hpPct", "hpHigh", "hpMid", "hpLow", "male", "female",
    "ot", "id", "ability", "abilityText", "nature", "metLevel", "metPlace", "toNext", "expPct", "item", "ribbon",
    "heldIcon", "hasHeld", "friendPct", "status", "hasStatus", "statRows", "exp", "friendship", "moves", "moveDesc",
    "contestDesc", "condition", "sheen", "sheenPct"]
def open_from(p): return [{"set": {k: "{" + p + k + "}" for k in DETAIL_KEYS}}, {"navigate": "detail"}]

# ---- 1. bag ----------------------------------------------------------------------------------------------------------
select_item = [{"set": {"selName": "{name}", "selDesc": "{desc}", "selIcon": "{icon}", "selHasIcon": "{hasIcon}",
                        "selQty": "{count}", "selPrice": "{price}"}}]
def pocket(title, path):
    return {"title": title, "child": lst("item-list", f"$bag.{path}", button("row irow", select_item, [
        box("item-ico", [img("item-img", "$icon", visibleIf="$hasIcon")]), text("nm", "{name}"), text("ct", "{count}")]),
        empty="NOTHING HERE")}
bag = box("body", [
    box("win list-win", [{"type": "tabs", "class": "pockets", "tabs": [
        pocket("ITEMS", "items"), pocket("BALLS", "balls"), pocket("TM/HM", "tmHm"), pocket("BERRIES", "berries"), pocket("KEY", "keyItems")]}]),
    box("col insp-col", [
        win("insp-win", "ITEM", [
            box("insp-empty", [text("ie-t", "YOUR BAG IS EMPTY"), text("ie-s", "ITEMS SHOW UP HERE AS YOU FIND THEM")], visibleIf="$bag.isEmpty"),
            box("itile", [img("itile-i", "$ui.selIcon", visibleIf="$ui.selHasIcon")], visibleIf="$bag.hasAny"),
            text("in", "{ui.selName}", visibleIf="$bag.hasAny"),
            box("chips", [chip("{ui.selQty}", "teal"), chip("¥{ui.selPrice}", "peach")], visibleIf="$bag.hasAny"),
            box("idesc", [text("idesc-t", "{ui.selDesc}")], visibleIf="$bag.hasAny")]),
        box("win slots-win", [box("kv", [text("kv-k", "BAG SLOTS"), grow(), text("kv-v", "{bag.used}/{bag.capacity}")]),
                              bar("bar ex", "$bag.slotsPct")])])])

# ---- 2. map ----------------------------------------------------------------------------------------------------------
def mode_btn(label, mode, on):
    return button("tg", [{"set": {"mapView": mode}}], [text("tg-t", label)], classIf={"on": on})
def pin(vis, left, top):
    return box("pin", [box("pin-ring", []), box("pin-dot", [])], visibleIf=vis, bindStyle={"left": left, "top": top})
map_ = box("body", [
    win("map-win", "MAP", [
        box("mapbox", [
            box("town-pic", [img("map-img", "$map.image"), pin("$map.hasMe", "{map.mx}", "{map.my}")], visibleIf="$map.live"),
            box("map-off", [text("map-off-t", "THE MAP DRAWS WHEN YOU ARE OUT IN THE GAME")], visibleIf="$map.off"),
            box("world-pic", [img("world-img", "asset:ui/hoenn.png"), pin("$map.hasWorldMe", "{map.wx}", "{map.wy}")], visibleIf="$map.showWorld")]),
        box("loc", [text("ln", "{map.route}"), chip("{map.kind}", "teal")])],
        right=box("tgs", [mode_btn("TOWN", "town", "$map.showTown"), mode_btn("WORLD", "world", "$map.showWorld")])),
    win("wild-win", "WILD HERE", [
        box("wild", [
            button("wild-method", {"call": "nextWild"}, [text("wm-k", "METHOD"), text("wm-v", "{map.wildMethod}")]),
            lst("wrows", "$map.wild", box("wrow", [img("wrow-i", "$sprite"), box("wi", [text("wnm", "{name}"), text("wl", "{level}")]),
                                                   box("wc", [text("wc-t", "{chance}")])]))], visibleIf="$map.hasWild"),
        box("wild-none", [text("wn-t", "NO WILD POKéMON HERE")], visibleIf="$map.noWild")])])

# ---- 3. pokemon ------------------------------------------------------------------------------------------------------
def mcard(p, extra):
    """a small card of the Pokemon list; the odd one out of the last row is `wide`"""
    return box("mc", [
        box("mspr", [img("mspr-i", "$sprite")]),
        box("mi", [
            box("mt", [text("mn", "{name}")] + gender("")),
            box("mty", [types(""), status("")]),
            box("mh", [box("hp-tag", [text("hp-tag-t", "HP")]), bar("hp", "$hpPct", classIf={"mid": "$hpMid", "low": "$hpLow"})]),
            box("mline", [text("ml", "Lv{level}"), text("mv", "{hp}/{maxHp}")])])],
        classIf={"faint": "$fainted", "wide": "$wide"}, onClick=[{"set": {k: "{" + k + "}" for k in DETAIL_KEYS}}, {"navigate": "detail"}])
lead_win = box("win lead-win", [
    box("lbadge", [chip("LEAD", "red"), grow(), text("dno", "No.{lead.dex}")]),
    box("lspr", [img("lspr-i", "$lead.sprite")]),
    box("ln2", [text("ln2-t", "{lead.name}")] + gender("lead.")),
    text("lv2", "Lv{lead.level}"),
    types("lead."),
    hp("lead."),
    text("mv r", "{lead.hp}/{lead.maxHp}"),
    box("mh", [box("hp-tag xp", [text("hp-tag-t", "EXP")]), bar("xpb", "$lead.expPct")]),
    text("mv sm", "{lead.toNext} TO NEXT LV")],
    onClick=open_from("lead."), visibleIf="$hasParty")
party = box("body", [
    lead_win,
    box("col party-col", [
        box("win team-win", [box("tstrip", [box("tball", [img("tball-i", BALL)]), box("tt", [text("tl", "TEAM HP"), text("tv", "{team.hp}/{team.maxHp}")]),
            bar("hp tbar", "$team.hpPct", classIf={"mid": "$team.hpMid", "low": "$team.hpLow"}), chip("{partyCount}/6", "teal")])]),
        lst("pgrid", "$rest", mcard("", ""))])])

# ---- 3.1 detail ------------------------------------------------------------------------------------------------------
def line(l, r=""): return box("line", [text("line-l", l)] + ([text("line-r", r)] if r else []))
def dtab(title, body): return {"title": title, "child": box("win dark", body)}
stat_row = box("srow", [text("sl", "{label}"), text("sa up", "+", visibleIf="$up"), text("sa dn", "-", visibleIf="$down"),
                        bar("sb", "$pct", classIf={"up": "$up", "down": "$down"}), text("sv", "{value}"), text("se", "{ev}")])
info = dtab("INFO", [
    box("pill", [text("pill-t", "PROFILE")]), line("OT/{ui.ot}", "ID No.{ui.id}"),
    box("pill", [text("pill-t", "ABILITY")]), line("{ui.ability}"), box("txt", [text("txt-t", "{ui.abilityText}")]),
    box("held", [img("held-i", "$ui.heldIcon", visibleIf="$ui.hasHeld"), box("held-b", [text("lab", "HELD ITEM"), text("hv", "{ui.item}")])]),
    box("pill", [text("pill-t", "TRAINER MEMO")]), box("txt", [text("txt-t", "{ui.nature} nature, met at Lv{ui.metLevel}, {ui.metPlace}.")])])
skills = dtab("SKILLS", [
    lst("srows", "$ui.statRows", stat_row),
    box("exr", [text("sl", "EXP"), bar("xpb", "$ui.expPct"), text("ex-t", "{ui.exp}  NEXT {ui.toNext}")]),
    box("exr", [text("sl", "FRIEND"), bar("fr", "$ui.friendPct"), text("ex-t", "{ui.friendship}")])])
def move_row(set_key, desc_key):
    return button("mrow", [{"set": {set_key: "{" + desc_key + "}"}}], [
        img("type-img", "$type", visibleIf="$has"),
        box("mm", [text("mnm", "{name}"), bar("pp", "$ppPct", classIf={"low": "$ppLow"})]),
        box("mst", [text("mst-t", "PWR {power}"), text("mst-t", "ACC {acc}")]),
        text("pps", "{pp}")], visibleIf="$has")
moves = dtab("MOVES", [lst("mlist", "$ui.moves", move_row("moveDesc", "desc")), box("txt tall", [text("txt-t", "{ui.moveDesc}")])])
cond_row = box("crow", [text("cl", "{label}"), bar("cb", "$pct", bindStyle={"--c": "{color}"}), text("cv", "{value}")])
cmove = button("cmv", [{"set": {"contestDesc": "{cdesc}"}}], [box("dotc", [], bindStyle={"background-color": "{contestColor}"}),
        text("cmv-n", "{name}"), box("chip peach", [text("chip-t", "{contest}")])], visibleIf="$has")
contest = dtab("CONTEST", [lst("clist", "$ui.condition", cond_row),
    box("exr", [text("sl", "SHEEN"), bar("sb", "$ui.sheenPct"), text("ex-t", "{ui.sheen}")]),
    lst("cmoves", "$ui.moves", cmove), box("txt", [text("txt-t", "{ui.contestDesc}")])])
detail = box("body", [
    box("win sum-win", [
        text("dno", "No.{ui.dex}"),
        box("sframe", [sprite("ui.", "sprite-xl")]),
        box("ln2", [text("ln2-t", "{ui.name}")] + gender("ui.")),
        box("lvr", [img("lvr-ball", BALL), text("lvr-t", "Lv{ui.level}"), types("ui.")]),
        hp("ui."), text("mv r", "{ui.hp}/{ui.maxHp}")]),
    {"type": "tabs", "class": "dtabs", "tabs": [info, skills, moves, contest]}])

# ---- 4. pokedex ------------------------------------------------------------------------------------------------------
search = box("search-row", [
    {"type": "input", "class": "search-input", "state": "dexQuery", "placeholder": "NAME OR No.", "maxLength": 14},
    button("search-clear", {"set": {"dexQuery": ""}}, [text("search-clear-x", "X")], visibleIf="$ui.dexQuery")])
dex_row = button("row drow", [{"call": "dexSelect", "args": ["{num}"]}], [
    box("dthumb", [img("dthumb-i", "$sprite", visibleIf="$seen"), text("dq", "?", visibleIf="$unseen")]),
    box("dinfo", [text("dn", "No.{no}"), text("dnm", "{name}")]),
    img("dball", BALL, visibleIf="$own")], classIf={"sel": "$sel", "unseen": "$unseen"})
def pg(delta, label): return button("pg-b", [{"call": "dexPage", "args": [delta]}], [text("pg-b-t", label)])
ds = box("ds", [text("ds-l", "{label}"), bar("sb", "$pct"), text("ds-v", "{value}")])
dex = box("body", [
    win("dlist-win", "POKéDEX", [
        search,
        box("pgr", [pg(-1, "<"), box("pgr-m", [text("pr", "{dex.range}"), text("pr-s", "PAGE {dex.page}")]), pg(1, ">")], visibleIf="$dex.notSearching"),
        box("pgr-found", [text("pgr-found-t", "{dex.found}")], visibleIf="$dex.searching"),
        lst("drows", "$dex.entries", dex_row, empty="NO MATCH")],
        right=chip("{dexCaught} OWN", "teal")),
    win("entry-win", "ENTRY", [
        box("ehead", [
            box("sframe sm", [img("dbig", "$dex.sel.sprite", visibleIf="$dex.sel.seen"), text("dbig-q", "?", visibleIf="$dex.sel.unseen")]),
            box("ei", [text("dno", "No.{dex.sel.no}"), text("en", "{dex.sel.name}"), text("ec", "{dex.sel.category}"), types("dex.sel.")])]),
        box("chips3", [chip("HT {dex.sel.height}", "sage"), chip("WT {dex.sel.weight}", "sage"), chip("{dex.sel.abilities}", "sage")]),
        box("dtext", [text("dtext-t", "{dex.sel.desc}")]),
        lst("dstats", "$dex.sel.stats", ds)],
        right=chip("{dex.sel.state}", "sage"))])

# ---- 5. trainer ------------------------------------------------------------------------------------------------------
def trow(k, v): return box("trow", [text("trow-k", k), grow(), text("trow-v", v)])
badge = box("bd", [img("bd-i", "$src"), text("bd-n", "{name}")], classIf={"off": "$locked"})
options = box("body", [
    win("card-win", "TRAINER CARD", [
        box("nband", [text("nband-n", "{trainer.name}"), grow(), text("nband-i", "ID No.{trainer.id}")]),
        trow("MONEY", "{money}"), trow("TIME", "{time}"), trow("POKéDEX", "{dexCaught} OWN"), trow("BADGES", "{badgeCount}/8")]),
    box("col card-col", [
        win("badges-win", "BADGES", [lst("bgrid", "$badges", badge)], right=chip("{badgeCount}/8", "teal")),
        win("dexp-win", "POKéDEX", [
            box("dp", [text("dp-k", "SEEN"), bar("sb", "$dexSeenPct"), text("dp-v", "{dexSeen}")]),
            box("dp", [text("dp-k", "OWN"), bar("hp", "$dexCaughtPct"), text("dp-v", "{dexCaught}")])])])])

# ---- 6. settings -----------------------------------------------------------------------------------------------------
def srow(title, cap, call, state):
    return button("srw", {"call": call, "args": ["toggle"]}, [
        box("srt", [text("srt-t", title), text("srt-c", cap)]), text("sw", state)])
settings = box("body", [win("set-win", "SETTINGS", [
    srow("WIDE VIEW", "Paints the world beyond the game's frame. Tap again for extra wide.", "wideView", "{_wideLabel}"),
    srow("AMBIENT", "Tints the screen with the colours of the game's picture.", "ambientView", "{_ambientLabel}"),
    srow("GAME CHANGES", "Lets this pack use items and change values in your game.", "writePermission", "{_writePermLabel}")])])

# ---- 7. battle -------------------------------------------------------------------------------------------------------
def side(p, mon, foe):
    st = lst("bsg", f"${mon}statRows", box("bs", [text("bs-l", "{label}"), text("bs-a up", "+", visibleIf="$up"), text("bs-a dn", "-", visibleIf="$down"),
                                                  text("bs-v", "{value}")], classIf={"up": "$up", "down": "$down"}))
    return box("win bc " + ("foe" if foe else "you"), [
        box("bt1", [sprite(p, "sprite-m"), box("bi", [
            box("mt", [text("mn big", f"{{{p}name}}")] + gender(p)),
            box("bl", [chip("FOE" if foe else "YOU", "red" if foe else "teal"), text("ml0", f"Lv{{{p}level}}"), status(p)]),
            types(p)])]),
        hp(p, "bhp"), text("mv r", f"{{{p}hp}}/{{{p}maxHp}}"), st], onClick=open_from(mon))
def act(cls, label, sub, idx, on):
    return button("ab " + cls, [{"call": "setAction", "args": [idx]}], [box("abx", [text("ab-l", label), text("ab-s", sub)])], classIf={"on": on})
battle_foot = box("acts", [
    act("fightb", "FIGHT", "{battle.bestName}", 0, "$battle.actFight"), act("peach", "BAG", "{battle.bagText}", 1, "$battle.actBag"),
    act("sage", "POKéMON", "{partyCount} IN TEAM", 2, "$battle.actMon"), act("aqua", "RUN", "{battle.runText}", 3, "$battle.actRun")])
battle_tail = box("hdr-tail", [text("hw", "{map.route}"), grow(), text("hs money", "{money}")])
battle = box("body col", [box("row2", [side("battle.you.", "battle.youMon.", False), side("battle.foe.", "battle.foeMon.", True)])])

def mini(p, mon, foe):
    st = lst("bsg3", f"${mon}statRows", box("bs", [text("bs-l", "{label}"), text("bs-v", "{value}")], classIf={"up": "$up", "down": "$down"}))
    return box("win w-mini " + ("foe" if foe else "you"), [
        box("bt1", [sprite(p, "sprite-s"), box("bi", [text("mn", f"{{{p}name}}"), box("bl", [chip("FOE" if foe else "YOU", "red" if foe else "teal"), text("ml0", f"Lv{{{p}level}}")])])]),
        hp(p, "bhp"), text("mv r", f"{{{p}hp}}/{{{p}maxHp}}"), st], onClick=open_from(mon))
move_panel = button("bm", [{"call": "setMove", "args": ["{@index}"]}], [box("bmc", [
    img("type-img", "$type", visibleIf="$has"), text("bmn", "{name}"),
    box("bmi", [text("bmi-t", "PWR {power}"), text("bmi-t", "PP {pp}")]),
    box("chip eff", [text("chip-t", "{eff}")], classIf={"se": "$se", "nve": "$nve", "imm": "$imm"})])],
    classIf={"best": "$best", "se": "$se", "nve": "$nve", "imm": "$imm", "on": "$sel"}, visibleIf="$has")
battle_detail = box("body col", [
    box("row2 r1", [mini("battle.you.", "battle.youMon.", False), mini("battle.foe.", "battle.foeMon.", True)]),
    lst("mrow4", "$battle.moves", move_panel)])
battle_back = box("nav one", [button("bk-b", [{"navigate": "battle"}], [text("bk-t", "BATTLE")])])

# ---- waiting + root ----------------------------------------------------------------------------------------------------
waiting = box("waiting", [box("wt", [
    text("wt-title", "POKéMON EMERALD"), text("wt-sub", "GBA Duo companion pack"),
    button("wait-open", [{"set": {"openEarly": "1"}}], [text("wait-open-t", "OPEN")])])], classIf={"gone": "$ready"})

pages = [
    page("bag", bag, head_=head("BAG")),
    page("map", map_, head_=head("MAP")),
    page("party", party, head_=head("POKéMON")),
    page("detail", detail, head_=head("POKéMON INFO", back=True)),
    page("dex", dex, head_=head("POKéDEX")),
    page("options", options, head_=head("TRAINER")),
    page("settings", settings, head_=head("SETTINGS")),
    page("battle", battle, battle_foot, head("BATTLE", battle=True, tail=battle_tail)),
    page("battle-detail", battle_detail, battle_back, head("BATTLE", battle=True, tail=box("hdr-tail", [text("hw", "YOUR MOVES")]))),
]
layout = box("screen-root", [waiting, box("shell", [{"type": "pages", "initial": "bag", "pages": pages}], classIf={"on": "$ready"})], id="screen")
json.dump(layout, open(os.path.join(here, "..", "layout.json"), "w"), indent=2, ensure_ascii=False)
print("ok")
