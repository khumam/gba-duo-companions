"""Builds layout.json: the redesigned Status / Pilot / Team / Items / More / Settings pages and the new nav on top of
art/layout.base.json (the earlier data-driven pages Zi Data, Commands, Database stay as they were)."""
import json, copy, os
HERE = os.path.dirname(os.path.abspath(__file__))
base = json.load(open(os.path.join(HERE, "layout.base.json")))

def box(cls, children=(), **kw): return {"type": "box", "class": cls, "children": list(children), **kw}
def text(cls, t, **kw): return {"type": "text", "class": cls, "text": t, **kw}
def image(cls, src, **kw): return {"type": "image", "class": cls, "src": src, **kw}
def button(cls, children, on, **kw): return {"type": "button", "class": cls, "children": list(children), "onClick": on, **kw}
def lst(cls, items, tmpl, **kw): return {"type": "list", "class": cls, "items": items, "template": tmpl, **kw}

def waiting():
    return box("waiting body", [box("wt", [text("wt-title", "ZOIDS LEGACY"), text("wt-sub", "GBA Duo companion pack")])], visibleIf="$waiting")

def strip(left, right_children):
    return box("window strip", [text("strip-title", left), box("strip-right", right_children)])

def pager(prev, nxt, pos, key):
    return [button("pg-btn", [text("chip-acc", "<")], {"set": {key: "{%s}" % prev}}),
            text("strip-pos", "{%s}" % pos),
            button("pg-btn", [text("chip-acc", ">")], {"set": {key: "{%s}" % nxt}})]

def stat(label, key, cls=""):
    return box("kv " + cls, [text("kv-l", label), text("kv-v", "{%s}" % key)])

def zoids_page():
    hero = box("window zhero", [
        box("hrow", [text("tag", "ZOIDS"), text("zbadge", "{zSize}")]),
        image("zsprite", "$zSprite", visibleIf="$zSprite"),
        text("zpilot", "Pilot {zPilot}")])
    hp = box("window zhp", [text("tag", "HP"), text("focal", "{zHp}"), text("sub", "{zHpMax}")])
    ep = box("window zep", [text("tag", "EP / CP"),
                            box("two", [text("two-v", "{zEp}"), text("two-v", "{zCp}")]),
                            text("sub", "GEP {zGep}   TP {zTp}")])
    battle = box("window zbat", [text("tag", "BATTLE"),
                                 box("kvrow", [stat("SP", "zSp"), stat("MM", "zMm"), stat("IV", "zIv")])])
    defence = box("window zdef", [text("tag", "DEFENCE"),
                                  box("kvrow", [stat("DF", "zDf"), stat("AM", "zAm"), stat("DCP", "zDcp"), stat("SR", "zSr")])])
    chips = box("window zchips", [text("chip", "CLV {zClv}"), text("chip", "SIZE {zSize}"), box("grow"),
                                  button("chip-btn", [text("chip-acc", "WEAPONS >")], {"set": {"zoidView": "weapons", "zoidSlot": "{zSlot}"}})])
    return box("body", [
        strip("{zName}", pager("zPrev", "zNext", "zPos", "zoidSlot")),
        box("zrow", [hero, box("zside", [hp, ep])]),
        box("zrow2", [battle, defence]),
        chips], visibleIf="$showZoids")

def weapons_page():
    # the earlier weapon list + inspector (catalog w32), with its own header and a way back
    old = {p["name"]: p["child"] for p in base["children"][0]["pages"]}["status"]
    body = [c for c in old["children"] if c.get("class") == "body"][0]
    cat = [c for c in body["children"] if "weapon-panel" in c.get("class", "")][0]
    head = box("window strip", [text("strip-title", "Weapons"),
                                button("chip-btn", [text("chip-acc", "< STATS")], {"set": {"zoidView": "stats"}})])
    return box("body", [head, cat], visibleIf="$showWeapons")

def pilot_page():
    portrait = box("window pface", [text("tag", "PILOT"), image("psprite", "$pSprite", visibleIf="$pSprite"),
                                    text("zpilot", "{pMount}")])
    growth = box("window pgrow", [text("tag", "GROWTH"),
                                  lst("g2", "$pGrowth", box("g2row", [text("g2l", "{label}"), text("g2v", "{value}")]))])
    level = box("window plvl", [text("tag", "LEVEL"), box("lvlrow", [text("lvl", "{pLvl}"),
                                box("lvlcol", [text("sub", "EXP {pExp}"), text("sub", "NEXT {pNextExp}")])])])
    skills = box("window pskill", [text("tag", "SKILLS  ·  {pType}"),
                                   lst("skills", "$pSkills", box("skrow", [text("skl", "{label}"), text("skv", "{value}")]))])
    return box("body", [
        strip("{pName}", pager("pPrev", "pNext", "pPos", "pilotSlot")),
        box("prow", [portrait, box("pside", [growth, level])]),
        skills], visibleIf="$showPilot")

def status_page():
    return box("page", [waiting(), zoids_page(), weapons_page(), pilot_page()])

def team_page():
    tile = button("ped", [
        text("ped-num", "{position}"),
        image("ped-art", "$sprite", visibleIf="$sprite"),
        text("ped-hp", "HP {hp}", visibleIf="$occupied"),
        text("ped-empty", "EMPTY", visibleIf="$vacant")],
        {"call": "openTeamZoid", "args": ["{slot}"]}, classIf={"selected": "$selected", "vacant": "$vacant"})
    peek = box("window tpeek", [
        image("tface", "$tPortrait", visibleIf="$tPortrait"),
        box("tcol", [text("tag", "PILOT"), text("tname", "{tPilot}"), text("sub", "{tName}"), text("sub", "{tLine}")])])
    hpw = box("window thp", [text("tag", "HP"), text("tfocal", "{tHp}")])
    return box("page", [waiting(), box("body", [
        strip("Party List", [text("strip-pos", "{teamCount}")]),
        lst("pedgrid", "$positions", tile),
        box("trow", [peek, hpw])], visibleIf="$ready")])

def items_page():
    old = {p["name"]: p["child"] for p in base["children"][0]["pages"]}["items"]
    body = copy.deepcopy([c for c in old["children"] if c.get("class") == "body"][0])
    ch = body["children"]
    ch[0] = strip("Item-List", [text("strip-pos", "{pageLabel}", visibleIf="$pagination")])
    # list window: drop its own caption (strip carries it) and keep rows + pager
    for c in ch:
        if "status-pair" in c.get("class", ""):
            c["children"][0]["children"] = [x for x in c["children"][0]["children"] if x.get("text") != "Item-List"]
    for c in ch:
        if "item-footer" in c.get("class", ""):
            for w in c["children"]:
                if "formation" in w.get("class", ""):
                    w["children"][0]["text"] = "Use on"
    return box("page", [waiting_items(), body])

def waiting_items():
    return box("waiting body", [box("wt", [text("wt-title", "ZOIDS LEGACY"), text("wt-sub", "GBA Duo companion pack")])], visibleIf="$waiting")

def more_page():
    def tile(label, icon, on, sel=False):
        return button("tile", [image("tile-ic", "asset:ui/" + icon), text("tile-l", label)], on)
    nav = lambda page, **s: [{"set": s}, {"navigate": page}] if s else [{"navigate": page}]
    tiles = [
        tile("ZI DATA", "i-zi.png", nav("zi", ziTab="data")),
        tile("WEAPONS", "i-weapons.png", nav("status", statusTab="zoids", zoidView="weapons")),
        tile("COMMANDS", "i-commands.png", nav("commands", commandTab="deck")),
        tile("DATABASE", "i-database.png", nav("database", databaseTab="models")),
        tile("PARTS", "i-parts.png", nav("zi", ziTab="parts")),
        tile("PILOTS", "i-pilots.png", nav("database", databaseTab="characters")),
    ]
    return box("page", [waiting(), box("body", [
        strip("More", []), box("tiles", tiles)], visibleIf="$ready")])

def settings_page():
    old = {p["name"]: p["child"] for p in base["children"][0]["pages"]}["settings"]
    body = copy.deepcopy(old["children"][0])
    body["children"][0] = strip("Settings", [text("strip-pos", "ZOIDS LEGACY")])
    return box("page", [body])

def seg(label, flag, on):
    return button("seg-b", [text("seg-l", label)], on, classIf={"selected": flag})

def catalog(setkey, tabflag, weights, art_cls="rart"):
    lst_win = box("window clist", [
        text("tag centry", "{entryHeading}"),
        lst("crows", "$entries", button("crow", [text("crow-n", "{name}"), text("crow-t", "{tag}", visibleIf="$tag")],
                                        {"set": {setkey: "{id}"}}, classIf={"selected": "$selected"}), visibleIf="$hasEntry"),
        text("sub", "No entries yet", visibleIf="$entryEmpty")])
    hero = box("window rhero", [
        image(art_cls, "$entrySprite", visibleIf="$entrySprite"),
        box("rcol", [text("rtitle", "{entryTitle}"), text("sub rnote", "{entryNote}", visibleIf="$entryNote")])])
    facts = box("window rfacts", [lst("rf", "$entryFacts", box("rfrow", [text("rf-l", "{label}"), text("rf-v", "{value}")]))],
                visibleIf="$hasFacts")
    desc = box("window rdesc", [
        text("rdesc-t", "{entryDescription}", visibleIf="$entryDescription"),
        text("tag", "{entryExtra}", visibleIf="$entryExtra"),
        lst("rf", "$extraFacts", box("rfrow", [text("rf-l", "{label}"), text("rf-v", "{value}")]), visibleIf="$hasExtra")],
        visibleIf="$entryDescription")
    insp = box("rside", [hero, facts, desc], visibleIf="$hasEntry")
    return box("crow2 " + weights, [lst_win, insp], visibleIf=tabflag)

def catalog_page(title, right, segs, panels):
    right_nodes = [text("strip-pos", right)] if right else []
    return box("page", [waiting(), box("body", [strip(title, right_nodes), box("segs", segs)] + panels, visibleIf="$ready")])

def zi_page():
    return catalog_page("ZI DATA", "{gold}", [
        seg("DATA", "$tabData", {"set": {"ziTab": "data"}}), seg("PARTS", "$tabParts", {"set": {"ziTab": "parts"}})],
        [catalog("recipeId", "$tabData", "w23"), catalog("partId", "$tabParts", "w32")])

def commands_page():
    return catalog_page("COMMANDS", "", [
        seg("DECK", "$tabDeck", {"set": {"commandTab": "deck"}}), seg("LIST", "$tabCommands", {"set": {"commandTab": "list"}})],
        [catalog("deckSlot", "$tabDeck", "w32"), catalog("commandId", "$tabCommands", "w23")])

def database_page():
    return catalog_page("DATABASE", "", [
        seg("ZOIDS", "$tabModels", {"set": {"databaseTab": "zoids"}}), seg("PILOTS", "$tabCharacters", {"set": {"databaseTab": "characters"}})],
        [catalog("databaseId", "$tabModels", "w23", "rart zoid-art"), catalog("characterId", "$tabCharacters", "w12")])

def nav():
    def tab(label, on, flag, cls="tab"):
        return button(cls, [text("control-label", label)], on, classIf={"selected": flag})
    st = [{"set": {"statusTab": "zoids", "zoidView": "stats"}}, {"navigate": "status"}]
    pl = [{"set": {"statusTab": "pilot"}}, {"navigate": "status"}]
    return box("window nav", [
        tab("STATUS", st, "$navStatus"), tab("TEAM", [{"navigate": "team"}], "$navTeam"),
        tab("ITEMS", [{"navigate": "items"}], "$navItems"), tab("PILOT", pl, "$navPilot"),
        tab("MORE", [{"navigate": "more"}], "$navMore"),
        button("tab gear-tab", [image("settings-gear", "$settingsIcon", visibleIf="$settingsIcon")],
               [{"navigate": "settings"}], classIf={"selected": "$navSettings"})], visibleIf="$navReady")

old_pages = {p["name"]: p["child"] for p in base["children"][0]["pages"]}
def fix_waiting(page):
    # every kept page gets the same two-line waiting layout, no box
    for i, c in enumerate(page["children"]):
        if "waiting" in c.get("class", ""):
            page["children"][i] = waiting()
    return page
pages = [
    {"name": "status", "child": status_page()},
    {"name": "items", "child": items_page()},
    {"name": "team", "child": team_page()},
    {"name": "more", "child": more_page()},
    {"name": "zi", "child": zi_page()},
    {"name": "commands", "child": commands_page()},
    {"name": "database", "child": database_page()},
    {"name": "settings", "child": settings_page()},
]
out = copy.deepcopy(base)
out["children"][0]["pages"] = pages
out["children"][1] = nav()
json.dump(out, open(os.path.join(HERE, "..", "layout.json"), "w"), ensure_ascii=False, indent=1)
print("layout.json written,", len(pages), "pages")
