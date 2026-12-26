#!/usr/bin/env python3
"""Port the Emerald redesign's Lua data model (readMon with statRows / contest / ribbons / held item, bag descriptions
and prices, map shape, team, dex counts) into FireRed, LeafGreen and Unbound (older model), keeping each pack's own
addresses, tables and data. Then copies layout / style / UI textures like apply.py.
    python3 pokemon-mockups/port_frlg.py firered leafgreen unbound      (from gbaduo-companions)"""
import json, os, re, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import recolor as R
import apply as A

ROOT = R.ROOT; EM = R.SRC
CFG = {
  "firered":   dict(abil="REV1 and 0x0824FB78 or 0x0824FB08", items="REV1 and 0x083DB098 or 0x083DB028", mapname="KANTO"),
  "leafgreen": dict(abil="REV1 and 0x0824FB54 or 0x0824FAE4", items="REV1 and 0x083DAED4 or 0x083DAE64", mapname="KANTO"),
  "unbound":   dict(abil="0x0896DE04", items="0x08876200", mapname="UNBOUND"),
}

def sub1(s, old, new, what):
    assert s.count(old) == 1, "%s: anchor found %d times" % (what, s.count(old))
    return s.replace(old, new)

def span(s, header, what):
    i = s.index(header); j = s.index("\nend\n", i) + 5
    return i, j

def replace_fn(s, header, new, what):
    i, j = span(s, header, what)
    return s[:i] + new + s[j:]

HELPERS = r'''-- ---- Emerald redesign data model (ported from the Emerald pack; this pack keeps its own addresses and tables) -------
local ABILITY_DESCS = %(abil)s   -- pointer per ability (ROM)
local ITEMS_ADDR = %(items)s     -- gItems: 44 bytes per item: name[14], id, price (u16 @16), description ptr @20
local BATTLE_MOVES_ADDR           -- set where the pack's battle section declares it
local readString, rom, romPtr     -- defined with the text helpers below
local ICONS = {}
for id in ("%(icons)s"):gmatch("%%d+") do ICONS[tonumber(id)] = true end
local function hasItemIcon(id) return ICONS[id] == true or (id >= 289 and id <= 346) end
local CONTEST = { [0] = { "COOL", "#D85040" }, { "BEAUTY", "#5088C0" }, { "CUTE", "#D85868" },
  { "SMART", "#58A868" }, { "TOUGH", "#E8A050" } }
local STAT_FULL = { HP = "HP", ATK = "ATTACK", DEF = "DEFENSE", ["SP.A"] = "SP. ATK", ["SP.D"] = "SP. DEF", SPE = "SPEED" }
local function genderOf(personality, ratio)
  if ratio == 255 then return false, false end
  if ratio == 254 then return false, true end
  if ratio == 0 then return true, false end
  local female = (personality & 0xFF) < ratio
  return not female, female
end
-- Ribbons: five 3-bit contest ranks, then single-bit ribbons.
local function ribbonCount(bits)
  local n = 0
  for i = 0, 4 do if (bits >> (i * 3)) & 7 ~= 0 then n = n + 1 end end
  for i = 15, 26 do if (bits >> i) & 1 == 1 then n = n + 1 end end
  return n
end
local EMPTY_MOVE = { name = "-", type = "", power = "--", acc = "--", pp = "--", ppPct = 0, ppLow = false,
  has = false, desc = "", contest = "", contestColor = "#FFFFFF", cdesc = "", info = "" }
local MAP_KINDS = { [0] = "-", "TOWN", "CITY", "ROUTE", "UNDERGROUND", "UNDERWATER", "OCEAN", "-", "INDOORS", "SECRET BASE" }

'''

MON = r'''local function %(fn)s(base, isLead)
  local sub, personality, otId = substructs(base)
  local speciesId = lo16(sub.G[0])
  local info = speciesInfo(speciesId)
  local stats = BASE_STATS_ADDR + speciesId * BASE_STATS_SIZE
  local t1, t2 = mem.u8(stats + 6), mem.u8(stats + 7)
  local level = mem.u8(base + 0x54)
  local male, female = genderOf(personality, mem.u8(stats + 0x10))

  -- Growth: held item, EXP, PP Ups (2 bits per move), friendship
  local heldItem = hi16(sub.G[0])
  local exp = sub.G[1]
  local ppBonuses = byte(sub.G[2], 0)
  local friendship = byte(sub.G[2], 1)
  local rate = mem.u8(stats + 0x13)
  local floor, ceil = expAt(rate, level), expAt(rate, math.min(100, level + 1))
  local expPct = level >= 100 and 1 or math.max(0, math.min(1, (exp - floor) / math.max(1, ceil - floor)))

  -- Ability: the species' first or second, by bit 31 of Misc's IV word.
  local ability = mem.u8(stats + 0x16 + ((sub.M[1] >> 31) & 1))
  if ability == 0 then ability = mem.u8(stats + 0x16) end

  -- Misc: location caught at, level caught at, ribbons
  local metLocation = byte(sub.M[0], 1)
  local metLevel = (sub.M[0] >> 16) & 0x7F
  local metPlace = game.mapsecs[metLocation] or "A DISTANT PLACE"
  local ribbons = ribbonCount(sub.M[2])

  -- EVs and contest condition share a substruct.
  local ev = { byte(sub.E[0], 0), byte(sub.E[0], 1), byte(sub.E[0], 2), byte(sub.E[1], 0), byte(sub.E[1], 1), byte(sub.E[0], 3) }
  local cond = { byte(sub.E[1], 2), byte(sub.E[1], 3), byte(sub.E[2], 0), byte(sub.E[2], 1), byte(sub.E[2], 2) }
  local sheen = byte(sub.E[2], 3)

  -- Nature and stats
  local nature = personality %% 25
  local up, down = NATURE_STATS[nature // 5], NATURE_STATS[nature %% 5]
  if up == down then up, down = nil, nil end
  local hp, maxHp = mem.u16(base + 0x56), mem.u16(base + 0x58)
  local raw = {
    { "HP", maxHp }, { "ATK", mem.u16(base + 0x5A) }, { "DEF", mem.u16(base + 0x5C) },
    { "SP.A", mem.u16(base + 0x60) }, { "SP.D", mem.u16(base + 0x62) }, { "SPE", mem.u16(base + 0x5E) },
  }
  local top = 60
  for _, s in ipairs(raw) do top = math.max(top, s[2]) end
  local statRows = {}
  for i, s in ipairs(raw) do
    statRows[#statRows + 1] = {
      label = STAT_FULL[s[1]], value = tostring(s[2]), pct = s[2] / (top * 1.1), ev = "EV " .. ev[i],
      up = s[1] == up, down = s[1] == down,
    }
  end
  local condition = {}
  for i = 0, 4 do
    condition[#condition + 1] = { label = CONTEST[i][1], pct = cond[i + 1] / 255, value = tostring(cond[i + 1]), color = CONTEST[i][2] }
  end

  -- Attacks: moves and their PP (max = base PP + 20%% per PP Up). This game has no move texts or contest data.
  local moves = {}
  for m = 0, 3 do
    local id = m < 2 and (m == 0 and lo16(sub.A[0]) or hi16(sub.A[0])) or (m == 2 and lo16(sub.A[1]) or hi16(sub.A[1]))
    if id ~= 0 then
      local move = game.moves[id] or { name = "MOVE #" .. id, type = "unknown", pp = 0 }
      local data = BATTLE_MOVES_ADDR + id * 12
      local power, acc = mem.u8(data + 1), mem.u8(data + 3)
      local ppMax = move.pp + move.pp * ((ppBonuses >> (m * 2)) & 3) // 5
      local ppNow = byte(sub.A[2], m)
      moves[#moves + 1] = {
        name = move.name,
        type = "asset:types/" .. move.type .. ".png",
        power = power > 0 and tostring(power) or "--", acc = acc > 0 and tostring(acc) or "--",
        pp = ppNow .. "/" .. ppMax, ppPct = ppMax > 0 and ppNow / ppMax or 0, ppLow = ppMax > 0 and ppNow / ppMax <= 0.25,
        has = true, desc = "", contest = "", contestColor = "#FFFFFF", cdesc = "",
      }
    end
  end
  while #moves < 4 do moves[#moves + 1] = EMPTY_MOVE end

  local icon, hasIcon = "", false
  if heldItem ~= 0 then icon, hasIcon = itemIcon(heldItem), hasItemIcon(heldItem) end
  local nick = readName(base + 0x08, 10)
  return dress({
    name = nick ~= "" and nick or info.name,
    dex = string.format("%%03d", info.dex),
    sprite = sprite(info.dex),
    level = level,
    hp = hp,
    maxHp = maxHp,
    lead = isLead,
    male = male, female = female,
    types = typeList(t1, t2),
    ot = readName(base + 0x14, 7),
    id = string.format("%%05d", otId & 0xFFFF),
    ability = game.abilities[ability] or "-",
    abilityText = romPtr(ABILITY_DESCS, ability, 60),
    nature = string.upper(NATURES[nature]),
    metLevel = metLevel,
    metPlace = metPlace,
    item = heldItem ~= 0 and itemName(heldItem) or "NONE",
    hasHeld = hasIcon, heldIcon = icon,
    ribbon = ribbons == 0 and "NONE" or (ribbons .. (ribbons == 1 and " RIBBON" or " RIBBONS")),
    friendship = tostring(friendship), friendPct = friendship / 255,
    statRows = statRows,
    exp = tostring(exp),
    toNext = tostring(level >= 100 and 0 or math.max(0, ceil - exp)),
    expPct = expPct,
    moves = moves,
    moveDesc = "",
    contestDesc = "",
    condition = condition, sheen = tostring(sheen), sheenPct = sheen / 255,
  }, t1, mem.u32(base + 0x50))
end
'''

TEAM = r'''
-- The Pokemon page: the lead in its big window, the others in two columns; an odd one out fills the last row.
local function restOf(party)
  local rest = {}
  for i = 2, #party do party[i].wide = false; rest[#rest + 1] = party[i] end
  if #rest %% 2 == 1 then rest[#rest].wide = true end
  return rest
end

local function readTeam(party)
  local hp, maxHp, levels = 0, 0, 0
  for _, m in ipairs(party) do hp, maxHp, levels = hp + m.hp, maxHp + m.maxHp, levels + m.level end
  local pct, high, mid, low = hpBands(hp, maxHp)
  return { hp = tostring(hp), maxHp = tostring(maxHp), hpPct = pct, hpHigh = high, hpMid = mid, hpLow = low,
    avg = tostring(#party > 0 and levels // #party or 0) }
end
'''

POCKET_FR = r'''local function readPocket(sb1, pocket, showCount)
  local offset, slots = pocket[1], pocket[2]
  local key = mem.u32(mem.u32(SAVEBLOCK2_PTR_ADDR) + ENCRYPTION_KEY_OFFSET) & 0xFFFF
  local list, total = {}, 0
  for i = 0, slots - 1 do
    local addr = sb1 + offset + i * 4
    local id = mem.u16(addr)
    if id ~= 0 then
      -- Quantities are XOR-ed with the low half of the key (SetBagItemQuantity).
      local qty = mem.u16(addr + 2) ~ key
      list[#list + 1] = {
        name = itemName(id), count = showCount and ("x" .. qty) or "",
        icon = itemIcon(id), hasIcon = hasItemIcon(id),
        desc = romPtr(ITEMS_ADDR + id * 44 + 20, 0, 100),
        price = tostring(mem.u16(ITEMS_ADDR + id * 44 + 16)),
      }
      total = total + qty
    end
  end
  return list, total
end
'''

POCKET_UB = r'''local function readPocket(pocket, showCount)
  local base, slots = pocket[1], pocket[2]
  local list, total, stacks = {}, 0, 0
  for i = 0, slots - 1 do
    local addr = base + i * 4
    local id = mem.u16(addr)
    if id ~= 0 then
      local qty = mem.u16(addr + 2)
      stacks = stacks + 1
      total = total + qty
      if stacks <= POCKET_ROWS then
        list[#list + 1] = {
          name = itemName(id), count = showCount and ("x" .. qty) or "",
          icon = itemIcon(id), hasIcon = hasItemIcon(id),
          desc = romPtr(ITEMS_ADDR + id * 44 + 20, 0, 100),
          price = tostring(mem.u16(ITEMS_ADDR + id * 44 + 16)),
        }
      end
    end
  end
  if stacks > POCKET_ROWS then
    list[#list + 1] = { name = "+" .. (stacks - POCKET_ROWS) .. " MORE IN THE GAME", count = "", icon = "asset:items/unknown.png",
      hasIcon = true, desc = "", price = "" }
  end
  return list, stacks, total
end
'''

READMAP = r'''local function readMap(sb1, draw, mode)
  local mapsec = mem.u8(MAP_HEADER_ADDR + MAPSEC_OFFSET)
  local place = game.mapsecs[mapsec] or "%(mapname)s"
  local layout = mem.u32(MAP_HEADER_ADDR)
  local w, h = 0, 0
  if layout >= 0x02000000 and layout < 0x0A000000 then w, h = mem.u32(layout), mem.u32(layout + 4) end
  local x = mem.u16(PLAYER_OBJECT_ADDR + COORDS_OFFSET) - MAP_OFFSET
  local y = mem.u16(PLAYER_OBJECT_ADDR + COORDS_OFFSET + 2) - MAP_OFFSET
  -- How far across the map the player is, 0-1 (the middle when the size is unknown).
  local function across(v, size)
    if size <= 0 or size > 1000 then return 0.5 end
    return math.max(0, math.min(1, (v + 0.5) / size))
  end

  local wild = readWild(sb1)
  local mapType = mem.u8(MAP_HEADER_ADDR + MAPTYPE_OFFSET)
  local showTown = mode ~= "world"
  local out = {
    route = place, kind = MAP_KINDS[mapType] or "-", px = tostring(x), py = tostring(y),
    showTown = showTown, showWorld = not showTown,
    wild = wild and wild.mons or {}, wildMethod = wild and wild.method or "",
    hasWild = wild ~= nil, noWild = wild == nil,
    -- TOWN: the live picture of the area
    live = false, off = showTown, hasMe = false, image = "", ratio = "1.0000", mx = "50%%", my = "50%%",
    -- WORLD: the Town Map and where the player is on it
    worldImage = FALLBACK_RADAR, hasWorldMe = false, wx = "50%%", wy = "50%%", hasWorldView = true,
  }
  if showTown then
    local pic = areaPicture(draw and overworldOnScreen())
    if pic then
      out.live, out.off = true, false
      out.image, out.mx, out.my, out.hasMe = pic.image, pic.x, pic.y, pic.hasMe
    end
  else
    local cell = game.mapCells[mapsec]
    local region = cell and cell.region or 0
    local image = town_map.image(region)
    local mx, my = 50, 50
    local onMap = true
    if image then
      if cell then
        local outdoors = OUTDOORS[mapType]
        mx, my = town_map.place(cell, outdoors and across(x, w) or 0.5, outdoors and across(y, h) or 0.5)
      else
        onMap = false
      end
    else
      local function pct(v) return math.floor(math.max(0.06, math.min(0.94, v)) * 1000 + 0.5) / 10 end
      mx, my = pct(across(x, w)), pct(across(y, h))
    end
    out.worldImage = image or FALLBACK_RADAR
    out.hasWorldMe = onMap
    out.wx, out.wy = string.format("%%.2f%%%%", mx), string.format("%%.2f%%%%", my)
  end
  return place, out
end
'''

READMAP_UB = r'''local function readMap(sb1, draw)
  local mapsec = mem.u8(MAP_HEADER_ADDR + MAPSEC_OFFSET)
  local place = game.mapsecs[mapsec] or "%(mapname)s"
  local wild = readWild(sb1)
  local out = {
    route = place, kind = MAP_KINDS[mem.u8(MAP_HEADER_ADDR + MAPTYPE_OFFSET)] or "-",
    showTown = true, showWorld = false, hasWorldView = false,
    wild = wild and wild.mons or {}, wildMethod = wild and wild.method or "",
    hasWild = wild ~= nil, noWild = wild == nil,
    live = false, off = true, hasMe = false, image = "", ratio = "1.0000", mx = "50%%", my = "50%%",
    worldImage = "", hasWorldMe = false, wx = "50%%", wy = "50%%",
  }
  local pic = areaPicture(draw and overworldOnScreen())
  if pic then
    out.live, out.off = true, false
    out.image, out.mx, out.my, out.hasMe = pic.image, pic.x, pic.y, pic.hasMe
  end
  return place, out
end
'''

BAG_FR = '''  local bag, bagTotal, used, ballCount = {}, 0, 0, 0
  for pocket, spec in pairs(BAG_POCKETS) do
    local list, total = readPocket(sb1, spec, pocket ~= "keyItems")
    bag[pocket] = list
    used = used + #list
    if pocket == "balls" then ballCount = total end
    if pocket ~= "keyItems" then bagTotal = bagTotal + total end
  end
  local capacity = 0
  for _, spec in pairs(BAG_POCKETS) do capacity = capacity + spec[2] end
  bag.total, bag.used, bag.capacity = tostring(bagTotal), tostring(used), tostring(capacity)
  bag.slotsPct = used / math.max(1, capacity)
  bag.hasAny, bag.isEmpty = used > 0, used == 0
  local firstItem = bag.items[1]
'''

BAG_UB = '''    local bag, total, used, balls = {}, 0, 0, 0
    for pocket, spec in pairs(BAG_POCKETS) do
      local list, stacks, qty = readPocket(spec, pocket ~= "keyItems")
      bag[pocket] = list
      used = used + stacks
      if pocket == "balls" then balls = qty end
      if pocket ~= "keyItems" then total = total + qty end
    end
    local capacity = 0
    for _, spec in pairs(BAG_POCKETS) do capacity = capacity + spec[2] end
    bag.total, bag.used, bag.capacity = tostring(total), tostring(used), tostring(capacity)
    bag.slotsPct = used / math.max(1, capacity)
    bag.hasAny, bag.isEmpty = used > 0, used == 0
    bagCache, bagTotal, bagAge, ballCountCache = bag, total, 0, balls
'''

EXTRA_OUT = '''  -- the Emerald pages' values
  do
    local party = out.party
    out.hasParty, out.lead, out.rest, out.team = #party > 0, party[1], restOf(party), readTeam(party)
    out.badges, out.badgeCount = badges, tostring(badgeCount)
    local seen = tonumber(dex.seen) or 0
    local total = %(dextotal)s
    out.dexSeen, out.dexCaught = tostring(seen), tostring(caught)
    out.dexSeenPct, out.dexCaughtPct = seen / total, caught / total
%(nodex)s
    out.battle.balls = tostring(%(balls)s)
  end

'''

PAGE_FR = '''  if not wasReady then
    local f = firstItem or { name = "", desc = "", icon = "", hasIcon = false, count = "", price = "" }
    out.ui = out.ui or {}
    out.ui.set = { selName = f.name, selDesc = f.desc, selIcon = f.icon, selHasIcon = f.hasIcon, selQty = f.count, selPrice = f.price }
  end
  if page then out.ui = out.ui or {}; out.ui.navigate = page end
  wasReady = true
'''

def icons_for(pack):
    ids = sorted(int(f[:-4]) for f in os.listdir(os.path.join(pack, "assets/items")) if re.fullmatch(r"\d+\.png", f))
    return ",".join(map(str, ids))

def patch_lua(game, pack):
    c = dict(CFG[game]); path = os.path.join(pack, "main.lua")
    s = open(path).read()
    ub = game == "unbound"
    c["icons"] = icons_for(pack)
    if "readTeam(party)" in s and "Emerald redesign data model" in s:
        print("  main.lua already ported"); return
    # substructs also returns the trainer id
    s = sub1(s, "  return out, personality\nend", "  return out, personality, otId\nend", "substructs")
    # text helpers become assignments to the forward declarations
    s = sub1(s, "local function readString(", "function readString(", "readString")
    s = sub1(s, "local function rom(", "function rom(", "rom")
    s = sub1(s, "local function romPtr(", "function romPtr(", "romPtr")
    s = re.sub(r"\nlocal BATTLE_MOVES_ADDR = ", "\nBATTLE_MOVES_ADDR = ", s, count=1)
    assert "\nBATTLE_MOVES_ADDR = " in s
    # readName is defined after the mon reader in these files: forward-declare it too
    helpers = HELPERS % c
    helpers += "local readName\n\n"
    s = sub1(s, "local function readName(", "function readName(", "readName")
    fn = "decodeMonAt" if ub else "readMonAt"
    hdr = "local function %s(base, isLead)" % fn
    s = replace_fn(s, hdr, MON % dict(fn=fn), "mon")
    s = sub1(s, "-- ---- Party ", helpers + TEAM % {} + "\n-- ---- Party ", "party anchor") if "-- ---- Party " in s else s
    # readTeam uses hpBands: defined before; restOf/readTeam sit above the mon reader via the party anchor
    if ub:
        s = replace_fn(s, "local function readPocket(pocket)", POCKET_UB, "pocket")
    else:
        s = replace_fn(s, "local function readPocket(sb1, pocket)", POCKET_FR, "pocket")
    s = replace_fn(s, "local function readMap(sb1, draw%s)" % ("" if ub else ", mode"), (READMAP_UB if ub else READMAP) % c, "map")
    # navBase / updateOnce
    s = s.replace('wasInBattle, lastState = false, "idle"', 'wasInBattle, lastState, wasReady = false, "idle", false')
    s = sub1(s, 'local wasInBattle, lastState, pageBeforeBattle = false, "idle", "map"',
             'local wasInBattle, lastState, pageBeforeBattle = false, "idle", "map"\nlocal wasReady = false\nlocal ballCountCache = 0', "state")
    if ub:
        old = s[s.index("    local bag, total = {}, 0\n"):s.index("  local bag = bagCache\n")]
        s = s.replace(old, BAG_UB + "  end\n")
        s = sub1(s, "  local bag = bagCache\n", "  local bag = bagCache\n  local firstItem = bag.items[1]\n", "bagCache")
    else:
        old = s[s.index("  local bag, bagTotal = {}, 0\n"):s.index("  bag.total = tostring(bagTotal)\n") + len("  bag.total = tostring(bagTotal)\n")]
        s = s.replace(old, BAG_FR)
    balls = "ballCountCache" if ub else "ballCount"
    s = sub1(s, "  -- UI changes only on a transition, so the player can still tap away.",
             EXTRA_OUT % dict(dextotal=("DEX_TOTAL" if ub else "151"), balls=balls, nodex=("    if not DEX_FLAGS then out.dexSeen, out.dexCaught, out.dexSeenPct, out.dexCaughtPct = \"--\", \"--\", 0, 0 end" if ub else "")) + "  -- UI changes only on a transition, so the player can still tap away.", "extra out")
    s = sub1(s, "  if page then out.ui = { navigate = page } end\n  wasInBattle, lastState = battling, state\n",
             PAGE_FR + "  wasInBattle, lastState = battling, state\n", "page") if "  wasInBattle, lastState = battling, state\n" in s else s
    # battle mon: gender
    s = sub1(s, "    sprite = sprite(info.dex, battler == 0),\n    types = typeList(t1, t2), t1 = t1, t2 = t2,\n",
             "    sprite = sprite(info.dex, battler == 0),\n    types = typeList(t1, t2), t1 = t1, t2 = t2,\n    male = bmale, female = bfemale,\n", "battle mon")
    s = sub1(s, "  local info = speciesInfo(mem.u16(base))\n  local t1, t2 = mem.u8(base + 0x21), mem.u8(base + 0x22)\n",
             "  local info = speciesInfo(mem.u16(base))\n  local t1, t2 = mem.u8(base + 0x21), mem.u8(base + 0x22)\n  local bmale, bfemale = genderOf(mem.u32(base + 0x48), mem.u8(BASE_STATS_ADDR + mem.u16(base) * BASE_STATS_SIZE + 0x10))\n", "battle mon 2")
    open(path, "w").write(s)

def patch_layout(game, pack):
    p = os.path.join(pack, "layout.json")
    s = open(p).read()
    s = s.replace('"src": "asset:ui/hoenn.png"', '"src": "$map.worldImage"')
    if game == "unbound":
        # no Town Map in this hack: only the live area picture, so the TOWN / WORLD switch goes
        d = json.loads(s)
        def walk(n):
            if isinstance(n, dict):
                if n.get("class") == "tgs": n["visibleIf"] = "$map.hasWorldView"
                for v in n.values(): walk(v)
            elif isinstance(n, list):
                for v in n: walk(v)
        walk(d)
        s = json.dumps(d, indent=2, ensure_ascii=False)
    open(p, "w").write(s)

def port(game):
    pack = os.path.join(ROOT, "pokemon-%s-companion" % game)
    d = R.build(game)
    shutil.copy(os.path.join(EM, "layout.json"), os.path.join(pack, "layout.json"))
    patch_layout(game, pack)
    shutil.copy(d + "/style.css", pack + "/style.css")
    for f in A.UI_COPY:
        src = os.path.join(d, "assets/ui", f)
        if os.path.exists(src): shutil.copy(src, os.path.join(pack, "assets/ui", f))
    patch_lua(game, pack)
    print("ported", game)

if __name__ == "__main__":
    for g in sys.argv[1:]: port(g)

# ---- preview data: the Emerald sample with this pack's own Pokemon, places and bag -----------------------------------
import copy
def make_preview(game, pack, old):
    e = json.load(open(os.path.join(EM, "preview-data.json")))
    d = copy.deepcopy(e)
    # party: Emerald's detail fields, this pack's species / moves
    for i, m in enumerate(d["party"]):
        o = old["party"][i % len(old["party"])]
        m.update(name=o["name"].upper(), dex=o["dex"], sprite=o["sprite"], types=o["types"], level=o["level"])
        m["hp"], m["maxHp"] = o["hp"], o["maxHp"]
        for k in ("hpPct", "hpHigh", "hpMid", "hpLow", "fainted", "status", "hasStatus"): m[k] = o.get(k, m.get(k))
        m["ability"] = o.get("ability", m["ability"]).upper()
        m["nature"] = o.get("nature", "HARDY").upper()
        m["item"] = o["item"].upper() if o.get("hasItem") else "NONE"
        m["hasHeld"], m["heldIcon"] = bool(o.get("hasItem")), o.get("itemIcon", "")
        m["abilityText"] = ""
        for j, mv in enumerate(m["moves"]):
            if j < len(o["moves"]):
                om = o["moves"][j]
                mv.update(name=om["name"].upper(), type=om["type"], pp=om["pp"], desc="", contest="", cdesc="")
        m["moveDesc"], m["contestDesc"] = "", ""
        m["metPlace"] = "PALLET TOWN" if game != "unbound" else "MIRSKLE TOWN"
    d["party"][0]["lead"] = True
    d["hasParty"], d["lead"] = True, d["party"][0]
    rest = [dict(m, wide=False) for m in d["party"][1:]]
    if len(rest) % 2 == 1: rest[-1]["wide"] = True
    d["rest"] = rest
    d["partyCount"] = str(len(d["party"]))
    # trainer card / header
    d["trainer"] = {"name": old["trainer"]["name"], "id": old["trainer"]["id"]}
    d["badges"] = old["trainer"]["badgeList"]
    d["badgeCount"] = str(sum(1 for b in d["badges"] if b["earned"]))
    d["time"], d["money"] = old["time"], old["money"]
    seen, caught = 23, 21
    total = 905 if game == "unbound" else 151
    d.update(dexSeen=str(seen), dexCaught=str(caught), dexSeenPct=seen / total, dexCaughtPct=caught / total)
    # bag
    for pocket in ("items", "keyItems", "balls", "tmHm", "berries"):
        lst = old["bag"].get(pocket, [])
        d["bag"][pocket] = [dict(it, hasIcon=True, desc="", price="300", count=it.get("count", "").replace("x0", "x")) for it in lst]
    d["bag"]["used"] = str(sum(len(d["bag"][p]) for p in ("items", "keyItems", "balls", "tmHm", "berries")))
    cap = 778 if game == "unbound" else 186
    d["bag"]["capacity"] = str(cap); d["bag"]["slotsPct"] = int(d["bag"]["used"]) / cap
    d["bag"]["total"] = old["bag"].get("total", "0")
    # dex
    d["dex"] = old["dex"]
    # map
    om = old["map"]
    mp = d["map"]
    mp.update(route=om.get("town", "PALLET TOWN"), kind="TOWN", live=om.get("townLive", True), off=False, image=om.get("areaImage", ""),
              mx=om.get("areaX", "50%"), my=om.get("areaY", "50%"), hasMe=True, showTown=True, showWorld=False,
              worldImage="asset:ui/radar.png", hasWorldMe=True, wx="46.00%", wy="58.00%", hasWorldView=game != "unbound",
              wild=om["wild"], wildMethod=om["wildMethod"], hasWild=True, noWild=False)
    # battle
    b = d["battle"]; ob = old["battle"]
    b["you"] = dict(ob["you"], male=True, female=False); b["foe"] = dict(ob["foe"], male=False, female=True)
    b["youMon"] = d["party"][0]
    foe = copy.deepcopy(d["party"][2]); foe.update(name=ob["foe"]["name"].upper(), sprite=ob["foe"].get("sprite", foe["sprite"]),
                                                    types=ob["foe"]["types"], level=ob["foe"]["level"])
    b["foeMon"] = foe
    b["moves"] = ob["moves"]; b["best"], b["bestName"] = ob.get("best", b["best"]), ob.get("bestName", b["bestName"])
    b["bagText"] = ob.get("bagText", b["bagText"])
    # detail page values (ui.set) from the lead
    f = d["bag"]["items"][0] if d["bag"]["items"] else {}
    s = dict(d["party"][0])
    s.update(selName=f.get("name", ""), selDesc="", selIcon=f.get("icon", ""), selHasIcon=True, selQty=f.get("count", ""), selPrice="300")
    d["ui"] = {"set": s}
    d.update(_ambientLabel="ON", _writePermLabel="OFF", nav_bag=True)
    d.pop("location", None)
    json.dump(d, open(os.path.join(pack, "preview-data.json"), "w"), indent=1)

def preview(game):
    pack = os.path.join(ROOT, "pokemon-%s-companion" % game)
    old = json.load(open("/tmp/pmw/backup/pokemon-%s-companion/preview-data.json" % game))
    make_preview(game, pack, old)
    print("preview", game)
