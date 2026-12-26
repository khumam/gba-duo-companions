#!/usr/bin/env python3
"""Apply the Emerald redesign to a sibling Pokemon pack: Emerald layout.json, the recoloured style.css + UI textures, the three
main.lua additions (hasParty/lead/rest, bag.slotsPct) and the new preview keys. The pack keeps its own sprites, items, badges, map.
    python3 pokemon-mockups/apply.py ruby [sapphire ...]        (from gbaduo-companions; git is the backup)"""
import json, os, re, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import recolor as R

ROOT = R.ROOT; EM = R.SRC
UI_COPY = ["dusk.png", "px-bg.png", "scan-party.png", "scanlt.png", "stripe.png", "gear-w.png", "sea.png", "scan.png"]

def sub1(src, old, new, what):
    assert src.count(old) == 1, "%s: anchor found %d times" % (what, src.count(old))
    return src.replace(old, new)

def patch_lua(p):
    s = open(p).read()
    if "restOf(party)" not in s:
        anchor = "local function readTeam(party)" if "local function readTeam(party)" in s else "local function readParty()"
        s = sub1(s, anchor, '''-- The Pokemon page: the lead in its big window, the others in two columns; an odd one out fills the last row.
local function restOf(party)
  local rest = {}
  for i = 2, #party do party[i].wide = false; rest[#rest + 1] = party[i] end
  if #rest % 2 == 1 then rest[#rest].wide = true end
  return rest
end

''' + anchor, "readTeam")
        if "    party = party,\n    team = readTeam(party)," in s:
            s = sub1(s, "    party = party,\n    team = readTeam(party),", "    party = party,\n    hasParty = #party > 0,\n    lead = party[1],\n    rest = restOf(party),\n    team = readTeam(party),", "navBase party")
        else:
            s = sub1(s, "party = party, team = teamSummary(party),", "party = party, hasParty = #party > 0, lead = party[1], rest = restOf(party), team = teamSummary(party),", "navBase party")
    if "slotsPct" not in s:
        m = re.search(r'(  bag\.total, bag\.used, bag\.capacity = [^\n]*, ([^,\n]+)\n)', s)
        assert m, "bag capacity line"
        cap = m.group(2).strip()
        cap = cap[len("tostring("):-1] if cap.startswith("tostring(") else cap.strip('"')
        s = s.replace(m.group(1), m.group(1) + "  bag.slotsPct = used / math.max(1, tonumber(%s) or 1)\n" % cap, 1)
    open(p, "w").write(s)

def patch_preview(p):
    d = json.load(open(p))
    party = d.get("party") or []
    if party:
        rest = [dict(m, wide=False) for m in party[1:]]
        if len(rest) % 2 == 1: rest[-1]["wide"] = True
        d.update(hasParty=True, lead=party[0], rest=rest)
    b = d.get("bag") or {}
    try: b["slotsPct"] = float(b.get("used", 0)) / float(b.get("capacity", 186))
    except Exception: b["slotsPct"] = 0.05
    d["bag"] = b
    mp = d.get("map") or {}
    if "hasWild" not in mp:
        mp.update(hasWild=True, noWild=False, wildMethod="GRASS", wild=[
            dict(name="ZIGZAGOON", level="Lv2-3", chance="45%", sprite="asset:pokemon/263.png"),
            dict(name="POOCHYENA", level="Lv2-3", chance="45%", sprite="asset:pokemon/261.png"),
            dict(name="WURMPLE", level="Lv2-3", chance="10%", sprite="asset:pokemon/265.png")])
    d["map"] = mp
    d.update(_ambientLabel="ON", _writePermLabel="OFF", nav_bag=True)
    json.dump(d, open(p, "w"), indent=1)

def apply(game):
    pack = os.path.join(ROOT, "pokemon-%s-companion" % game)
    d = R.build(game)                                   # recoloured copy of Emerald in /tmp/pm/<game>
    shutil.copy(os.path.join(EM, "layout.json"), os.path.join(pack, "layout.json"))
    shutil.copy(d + "/style.css", pack + "/style.css")
    for f in UI_COPY:
        src = os.path.join(d, "assets/ui", f)
        if os.path.exists(src): shutil.copy(src, os.path.join(pack, "assets/ui", f))
    patch_lua(os.path.join(pack, "main.lua"))
    patch_preview(os.path.join(pack, "preview-data.json"))
    print("applied", game)

if __name__ == "__main__":
    for g in sys.argv[1:]: apply(g)
