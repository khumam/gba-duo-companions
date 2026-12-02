#!/usr/bin/env python3
"""Writes layout.json: every page of the FFVI pause menu (Party, Items, Abilities, Equip, Relics, Status, Formation, Config)
for the second screen, joined by one tab bar (5 word tabs, More, the Config gear; ui-principle 2026-11-30). Edit here, not by hand:
    python3 art/layout.py"""
import json, os

def _add_open_button(root):
    """The waiting screen's OPEN button (ui.openEarly = "1"; main.lua's update() wrapper opens the pages)."""
    def find(n):
        if isinstance(n, dict):
            if n.get("visibleIf") == "$waiting" and n.get("type") == "box" and n.get("children"): return n
            for v in n.values():
                r = find(v)
                if r: return r
        elif isinstance(n, list):
            for v in n:
                r = find(v)
                if r: return r
    def holder(n):
        # the box holding the first text (the card with the title), so OPEN sits with it
        for c in n.get("children") or []:
            if isinstance(c, dict) and c.get("type") == "text" and c.get("class"): return n
        for c in n.get("children") or []:
            if isinstance(c, dict):
                r = holder(c)
                if r: return r
        if isinstance(n.get("child"), dict): return holder(n["child"])
    box = find(root)
    box = box and (holder(box) or box)
    if box is not None and not any(isinstance(c, dict) and c.get("class") == "wait-open" for c in box["children"]):
        box["children"].append({"type": "button", "class": "wait-open", "onClick": [{"set": {"openEarly": "1"}}],
                                "children": [{"type": "text", "class": "wt-1 wait-open-t", "text": "OPEN"}]})

def box(cls, ch=(), **kw):   return {"type": "box", "class": cls, "children": list(ch), **kw}
def text(cls, t, **kw):      return {"type": "text", "class": cls, "text": t, **kw}
def img(cls, src, **kw):     return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, on, ch, **kw): return {"type": "button", "class": cls, "onClick": on, "children": list(ch), **kw}
def lst(cls, items, tpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tpl, **kw}
win = lambda w, h, cls: img(f"win {cls}", f"asset:ui/win-{w}x{h}.png")

# the loop the left / right buttons cycle through; Status is not in it (it opens from Party only)
PAGES = [("party", "Party"), ("items", "Items"), ("abilities", "Abilities"), ("skills", "Skills"), ("equip", "Equip"),
         ("relics", "Relics"), ("formation", "Formation"), ("config", "Config")]
def nav(i, title=None, prev=None, nxt=None):
    return []   # the pages' own cycle bar is replaced by the shared tab bar (tabbar() below)

# The tab bar (ui-principle 2026-11-30): five word tabs, More (Relics, Formation) and the gear (Config). The open one
# is marked in amber; main.lua sets nav_<tab>.
TABS = [("party", "PARTY"), ("items", "ITEMS"), ("abilities", "MAGIC"), ("skills", "SKILLS"), ("equip", "EQUIP")]
def tabbar():
    return box("tabbar", [button("ntab", [{"navigate": pid}], [text("ntab-t", label)], classIf={"on": "$nav_" + pid})
                          for pid, label in TABS] + [
        button("ntabi", [{"navigate": "more"}], [img("ntab-img", "asset:ui/more.png")], classIf={"on": "$nav_more"}),
        button("ntabi", [{"navigate": "config"}], [img("ntab-img", "asset:ui/gear.png")], classIf={"on": "$nav_config"})])

# ---- more: the pages not on the bar, as launcher tiles (icon-less words are fine on launchers) ------------------
more = box("page page-more", [
    win(240, 20, "w-head"), text("head-title", "More"),
    box("tiles", [
        button("tile", [{"navigate": "relics"}], [text("tile-t", "RELICS"), text("tile-s", "Two relics per character")]),
        button("tile", [{"navigate": "formation"}], [text("tile-t", "FORMATION"), text("tile-s", "Swap who stands where")]),
        button("tile", [{"navigate": "status"}], [text("tile-t", "STATUS"), text("tile-s", "Stats and combat numbers")]),
        button("tile", [{"navigate": "map"}], [text("tile-t", "MAP"), text("tile-s", "The world, and where you are")]),
    ])])

# the party tabs on the character pages (tap a name to look at that character)
def tabs():
    return [win(240, 20, "w-head"),
            lst("tabs", "$tabs", button("tab", [{"set": {"who": "{actor}"}}], [text("tab-t", "{name}")], classIf={"sel": "$sel"}))]

def head(title):
    return [win(240, 20, "w-head"), text("head-title", title)]

# ---- party ----------------------------------------------------------------------------------
def member_row(on):
    return button("mem", on, [
        img("mface", "$face"), text("mname", "{name}"), text("mclass", "{class}"),
        text("lab mlv-l", "LV"), text("num mlv", "{level}"),
        text("lab mhp-l", "HP"), text("num mhp", "{hp}/{maxHp}"),
        text("lab mmp-l", "MP"), text("num mmp", "{mp}/{maxMp}")], classIf={"marked": "$marked"})

party = box("page page-party", [
    win(240, 156, "w-party"),
    lst("members", "$party", member_row([{"set": {"who": "{actor}"}}, {"navigate": "status"}])),
    win(240, 22, "w-info"),
    text("lab i-time-l", "Time"), text("num i-time", "{time}"),
    text("lab i-steps-l", "Steps"), text("num i-steps", "{steps}"),
    text("lab i-gil-l", "Gil"), text("num i-gil", "{gil}"),
    *nav(0)])

# ---- items ----------------------------------------------------------------------------------
items = box("page page-items", [
    *head("Items"), win(240, 134, "w-list"),
    lst("itemlist", "$items", button("icell", [{"set": {"item": "{slot}", "popup": True}}], [
        text("iname", "{name}"), text("iqty", ": {qty}")], classIf={"sel": "$sel"})),
    text("empty", "No items", visibleIf="$noItems"),
    win(240, 22, "w-info"),
    text("sel-name", "{selItem.name}"), text("lab sel-qty", "x {selItem.qty}", visibleIf="$items"),
    *nav(1),
    box("poplayer", [
        button("dim", [{"set": {"popup": False}}], []),
        win(200, 86, "w-pop"),
        text("pop-q", "{detail.prompt}"), text("lab pop-sub", "{detail.sub}"),
        lst("targets", "$tabs", button("tgt", [{"call": "useItem", "args": ["{detail.slot}", "{actor}"], "set": {"popup": False}}],
                                       [text("tgt-t", "{name}")]), visibleIf="$detail.single"),
        button("pbtn pbtn-yes", [{"call": "useItem", "args": ["{detail.slot}", -1], "set": {"popup": False}}], [text("pbtn-t", "Yes")], visibleIf="$detail.party"),
        button("pbtn pbtn-no", [{"set": {"popup": False}}], [text("pbtn-t", "No")], visibleIf="$detail.party"),
        button("pbtn pbtn-cancel", [{"set": {"popup": False}}], [text("pbtn-t", "Cancel")], visibleIf="$detail.single"),
        button("pbtn pbtn-ok", [{"set": {"popup": False}}], [text("pbtn-t", "OK")], visibleIf="$detail.none"),
    ], visibleIf="$ui.popup")])

# ---- abilities ------------------------------------------------------------------------------
abilities = box("page page-abilities", [
    *tabs(), win(240, 68, "w-esper"),
    text("lab esper-l", "Esper"), text("esper-n", "{sel.esper}"),
    lst("espers", "$espers", text("cell", "{name}", classIf={"mine": "$mine", "taken": "$taken"})),
    win(240, 88, "w-magic"),
    text("lab magic-l", "Magic"), text("magic-n", "{sel.spellCount} learned"),
    lst("spells", "$spells", text("cell", "{name}")),
    *nav(2)])

# ---- skills: Bushido, Blitz, Lore, Rage and Dance ------------------------------------------------
skills = box("page page-skills", [
    *tabs(), win(240, 22, "w-kind"),
    lst("kinds", "$kinds", button("kind", [{"set": {"sk": "{k}"}}], [text("kind-t", "{name}")], classIf={"sel": "$on", "off": "$off"})),
    win(240, 134, "w-slist"),
    lst("sklist", "$techs", text("scell", "{name}")),
    text("sk-empty", "Nothing learned yet", visibleIf="$noTechs"),
    *nav(3)])

# ---- equip / relics / status (shared stat window) --------------------------------------------
def stats(vis=None):
    v = {"visibleIf": vis} if vis else {}
    items = [win(240, 86, "w-stats"),
        text("lab st-ex-l", "EXP"), text("num st-ex", "{sel.exp}"),
        text("lab st-lv-l", "LV"), text("num st-lv", "{sel.level}"),
        text("lab st-hp-l", "HP"), text("num st-hp", "{sel.hp}/{sel.maxHp}"),
        text("lab st-mp-l", "MP"), text("num st-mp", "{sel.mp}/{sel.maxMp}"),
        text("lab st-str-l", "Strength"), text("num st-str", "{sel.vigor}"),
        text("lab st-spd-l", "Speed"), text("num st-spd", "{sel.speed}"),
        text("lab st-sta-l", "Stamina"), text("num st-sta", "{sel.stamina}"),
        text("lab st-mag-l", "Magic"), text("num st-mag", "{sel.magic}"),
        text("lab st-cmd-l", "Commands"), text("cmds", "{sel.commands}")]
    if not vis: return items
    # the window itself stays; the rows on top are shown or hidden
    return items[:1] + [dict(x, **v) for x in items[1:]]

def stats_combat():
    # the second view of the Status page: what the gear and the character add up to in a fight
    v = {"visibleIf": "$combat"}
    return [text("lab sc-a-l", "Attack", **v), text("num sc-a", "{sel.attackText}", **v),
            text("lab sc-d-l", "Defense", **v), text("num sc-d", "{sel.defense}", **v),
            text("lab sc-e-l", "Evasion", **v), text("num sc-e", "{sel.evasion}%", **v),
            text("lab sc-md-l", "Mag Defense", **v), text("num sc-md", "{sel.mdefense}", **v),
            text("lab sc-me-l", "Mag Evasion", **v), text("num sc-me", "{sel.mevasion}%", **v),
            text("lab sc-n-l", "Next LV", **v), text("num sc-n", "{sel.expNext}", **v)]

equip = box("page page-equip", [
    *tabs(), win(240, 70, "w-top"),
    lst("slots", "$equip", box("slot", [text("lab slot-l", "{label}"), text("slot-n", "{item}")])),
    img("eface", "$face"), *stats(), *nav(4)])

relics = box("page page-relics", [
    *tabs(), win(240, 70, "w-top"),
    lst("slots", "$relics", box("slot", [text("lab slot-l", "{label}"), text("slot-n", "{item}")])),
    img("eface", "$face"), *stats(), *nav(5)])

status = box("page page-status", [
    *tabs(), win(240, 70, "w-top"),
    img("sface", "$face"), text("sname", "{sel.name}"), text("sclass", "{sel.class}"),
    text("lab sa-l", "Esper"), text("sa-n", "{sel.esper}"),
    text("lab sb-l", "Spells"), text("sb-n", "{sel.spellCount} learned"),
    *stats("$notCombat"), *stats_combat(),
    button("combat-btn", [{"set": {"sp": 1}}], [text("combat-t", "Combat >")], visibleIf="$notCombat"),
    button("combat-btn", [{"set": {"sp": 0}}], [text("combat-t", "< Stats")], visibleIf="$combat"),
    *nav(0, title="Status", prev=("party", "Party"), nxt=("equip", "Equip"))])

# ---- formation ------------------------------------------------------------------------------
formation = box("page page-formation", [
    win(240, 20, "w-head"), text("lab form-hint", "{formationHint}"),
    win(240, 158, "w-form"),
    lst("fmembers", "$party", member_row([{"call": "pick", "args": ["{actor}"]}])),
    *nav(6)])

# ---- config ---------------------------------------------------------------------------------
config = box("page page-config", [
    *head("Config"), win(240, 158, "w-conf"),
    lst("crows", "$config", box("crow", [
        text("lab clab", "{label}"),
        lst("copts", "$opts", button("copt", [{"call": "setConfig", "args": ["{row}", "{val}"]}], [text("copt-t", "{text}")],
                                       classIf={"sel": "$sel"}), classIf={})], classIf={"six": "$six"})),
    button("cperm", {"call": "writePermission", "args": ["toggle"]}, [text("lab clab", "Game changes"), text("cperm-v", "{_writePermLabel}")]),
    *nav(7)])

# ---- map: the overworld drawn from the game's RAM (worldmap.lua), pinch / + - to zoom, a dot for the party -------
def zoomkey(label, how):
    return button("zkey", {"zoom": how, "state": "mapZoom"}, [text("zkey-t", label)])
map_page = box("page page-map", [
    win(240, 20, "w-head"), text("head-title", "World map"),
    win(156, 158, "w-map"), win(80, 158, "w-mapinfo"),
    box("mapwin", [
        img("mapimg", "$mapImg", visibleIf="$mapReady"),
        box("mdot", [], bindStyle={"left": "{dotLeft}", "top": "{dotTop}"}, visibleIf="$mapDot")],
        zoom={"min": 1, "max": 6, "state": "mapZoom"}),
    text("map-note", "{mapNote}", visibleIf="$mapWait"),
    text("lab mi-w-l", "World"), text("mi-w", "{mapWorld}"),
    text("lab mi-p-l", "Position"), text("mi-p", "{mapPos}"),
    text("mi-live", "On the map", visibleIf="$mapLive"), text("mi-stale", "Last seen", visibleIf="$mapStale"),
    text("mi-hint", "Pinch or tap + / - to zoom, drag to look around"),
    box("zoom-ctl", [zoomkey("-", "out"), zoomkey("+", "in")])])

waiting = box("page page-waiting", [
    win(240, 208, "w-wait"),
    text("wt-1", "FINAL FANTASY VI"), text("wt-2", "ADVANCE"), text("wt-3", "Load a game to see your party")])
body = [("party", party), ("items", items), ("abilities", abilities), ("skills", skills), ("equip", equip),
        ("relics", relics), ("status", status), ("formation", formation), ("config", config), ("more", more), ("map", map_page)]
root = box("main", [
    box("waiting", [waiting], visibleIf="$waiting"),
    box("ready", [{"type": "pages", "class": "stage", "initial": "party",
                   "pages": [{"name": n, "child": c} for n, c in body]}, tabbar()], visibleIf="$ready")], id="screen")
here = os.path.dirname(os.path.abspath(__file__))
_add_open_button(root)
json.dump(root, open(os.path.join(here, "..", "layout.json"), "w"), indent=1)
print("ok", len(json.dumps(root)))
