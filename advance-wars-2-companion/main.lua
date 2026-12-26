-- Advance Wars 2: Black Hole Rising companion (USA AW2E, Europe AW2P).
-- Addresses found with the headless harness on both ROMs (Versus mode battles); see NOTES.md.
-- The RAM layout is the same in both regions; the ROM tables sit 0x82698 later in the European ROM (5 languages of text).

local ROMS = {
  AW2E = { name = "USA",    utab = 0x085C3CF4, dmg = 0x085C458C, mg = 0x085C47CC, def = 0x085C4C18, meta = 0x080BFBC4 },
  AW2P = { name = "Europe", utab = 0x0864638C, dmg = 0x08646C24, mg = 0x08646E64, def = 0x086472B0, meta = 0x080C0750 },
}

-- RAM (both regions)
local DAY      = 0x03004080     -- the day (32-bit)
local TURN     = 0x03004084     -- whose turn: 0x20 << player slot
local ARMIES   = 0x02022690     -- units: 64 records of 12 bytes per player slot, 0x300 apart (id, -, x, y, hp | 0x80 done, -, fuel, ...)
local ARMY_GAP = 0x300
local SLOTS    = 64
local PLAYER   = 0x020232C0     -- one record per player slot, 0x3C apart, anchored on the funds
local P_GAP    = 0x3C
local P_FUNDS, P_INCOME, P_PROPS, P_ARMY, P_CO, P_POWER = 0x00, 0x08, 0x11, 0x1A, 0x1D, 0x20   -- the meter is a u32 (a 6-star CO passes 65535)
local MAP_NAME = 0x0202266A     -- the map's name (ASCII)
local MAP_DIMS = 0x0201E450     -- width, height (u16 each)
local MAP_GRID = 0x0201EE72     -- one u16 metatile id per cell, row-major (stride = width)
local MAP_CODES = 0x0201F882    -- one terrain code per cell: kind | owner << 5 (6 city, 8 HQ, 10 airport, 11 port, 14 base)
local MAP_TILES = 0x06008000    -- the terrain layer's tiles (BG3's character base) while the field is on screen
local USIZE = 0x58              -- a unit type in the ROM: move, ammo, vision, -, min range, max range, fuel ... cost/10 at +0x0C,
-- move cost by terrain id (255 = cannot enter): the game's own clear-weather rows, 0x14 bytes each, right after the defence table
-- (row 0 foot, 1 mech, 2 tread, 3 tires, 4 air, 5 sea). The unit record's copy of the Recon row says 4 on wood, the game uses 3.
local MOVE_ROW = { [1] = 0, [5] = 2, [6] = 3, [19] = 4, [21] = 5 }
local TYPES = 25

-- armies by the id the player record holds (1 Orange Star .. 5 Black Hole)
local ARMY = {
  [1] = { name = "Orange Star",  slug = "orange", acc = "#f75239", soft = "#ffd6c6" },
  [2] = { name = "Blue Moon",    slug = "blue",   acc = "#5a6bf7", soft = "#d6dcff" },
  [3] = { name = "Green Earth",  slug = "green",  acc = "#39a54a", soft = "#d0f0c8" },
  [4] = { name = "Yellow Comet", slug = "yellow", acc = "#d6a500", soft = "#fff0a8" },
  [5] = { name = "Black Hole",   slug = "black",  acc = "#6b4a8c", soft = "#e0d6ea" },
}
local OWNER_COLORS = { [0] = "#d6d6d6", "#f75239", "#5a6bf7", "#39a54a", "#e8c800", "#6b4a8c" }

-- COs by id (the order of the ROM's CO name text, which starts one entry earlier), with their CO Power / Super CO Power stars
local CO = {
  [0] = { "Nell", 3, 6 }, { "Andy", 3, 6 }, { "Max", 3, 6 }, { "Olaf", 3, 7 }, { "Sami", 3, 8 }, { "Grit", 3, 6 }, { "Kanbei", 4, 7 },
  { "Sonja", 3, 5 }, { "Eagle", 3, 9 }, { "Drake", 4, 7 }, { "Sturm", 6, 10 }, { "Flak", 3, 6 }, { "Lash", 4, 7 }, { "Adder", 2, 5 },
  { "Hawke", 5, 9 }, { "Hachi", 3, 5 }, { "Colin", 2, 6 }, { "Jess", 3, 6 }, { "Sensei", 2, 6 },
}
local STAR = 9000               -- power meter per star before any power was used (the game adds 20% per use)

-- unit types (ids are the game's own); the icons are cut from the game's Build list, one set per army
local UNITS = {
  [1] = { "Infantry", "infantry" }, [2] = { "Mech", "mech" }, [3] = { "Md Tank", "md-tank" }, [5] = { "Tank", "tank" },
  [6] = { "Recon", "recon" }, [7] = { "APC", "apc" }, [8] = { "Neotank", "neotank" }, [10] = { "Artillery", "artillery" },
  [11] = { "Rockets", "rockets" }, [14] = { "A-Air", "anti-air" }, [15] = { "Missiles", "missiles" }, [16] = { "Fighter", "fighter" },
  [17] = { "Bomber", "bomber" }, [19] = { "B Copter", "b-copter" }, [20] = { "T Copter", "t-copter" }, [21] = { "Battleship", "battleship" },
  [22] = { "Cruiser", "cruiser" }, [23] = { "Lander", "lander" }, [24] = { "Sub", "sub" },
}
local BUILD_ORDER = { 1, 2, 6, 5, 3, 8, 7, 10, 11, 14, 15, 16, 17, 19, 20, 21, 22, 23, 24 }   -- the Build lists' order
local function iconOf(id, army) return UNITS[id] and ("asset:units/" .. UNITS[id][2] .. "-" .. (ARMY[army] or ARMY[1]).slug .. ".png") or "" end

local R          -- the ROM table set for this ROM
local typeCache = {}
local function utype(id)
  if id < 1 or id >= TYPES or not UNITS[id] then return nil end
  local t = typeCache[id]
  if t == nil then
    local a = R.utab + USIZE * id
    t = { id = id, name = UNITS[id][1], move = mem.u8(a), ammo = mem.u8(a + 1), vision = mem.u8(a + 2), rmin = mem.u8(a + 4),
          rmax = mem.u8(a + 5), fuel = mem.u8(a + 6), cost = mem.u16(a + 0x0C) * 10, rec = a }
    if t.cost == 0 then t = false end
    typeCache[id] = t
  end
  return t or nil
end

local function playerRec(n)
  local p = PLAYER + P_GAP * n
  return { funds = mem.u32(p + P_FUNDS), income = mem.u32(p + P_INCOME), props = mem.u8(p + P_PROPS), army = mem.u8(p + P_ARMY),
           co = mem.u8(p + P_CO), power = mem.u32(p + P_POWER) }
end

local function units(n, army)
  local base = ARMIES + ARMY_GAP * n
  local list = {}
  for s = 0, SLOTS - 1 do
    local a = base + 12 * s
    local id = mem.u8(a)
    local ut = utype(id)
    local hp = mem.u8(a + 4) & 0x7F
    if ut and hp > 0 and hp <= 100 then
      list[#list + 1] = { id = id, x = mem.u8(a + 2), y = mem.u8(a + 3), hp = hp, tens = (hp + 9) // 10, cost = ut.cost, icon = iconOf(id, army) }
    end
  end
  local value = 0
  for _, u in ipairs(list) do value = value + u.cost * u.tens // 10 end
  return list, value
end

local function mapName()
  local t = {}
  for i = 0, 23 do
    local b = mem.u8(MAP_NAME + i)
    if b == 0 then break end
    if b >= 32 and b < 127 then t[#t + 1] = string.char(b) end
  end
  return table.concat(t)
end

-- the map picture: the game's own terrain layer, drawn by the engine from RAM grid + ROM metatiles + VRAM tiles
local mapKey, mapW, mapH, mapSig, mapDay, seenSig, seenCount
local function dims()
  local w, h = mem.u16(MAP_DIMS), mem.u16(MAP_DIMS + 2)
  if w < 5 or w > 60 or h < 5 or h > 60 then return nil end
  return w, h
end
local function terrain(day)
  local w, h = dims()
  if not w then return nil end
  local sig, bad = 0, 0
  for i = 0, w * h - 1 do
    local v = mem.u16(MAP_GRID + 2 * i)
    sig = (sig * 31 + v) % 2147483647
    if v > 0x1FF then bad = bad + 1 end
  end
  if sig == seenSig then seenCount = seenCount + 1 else seenSig, seenCount = sig, 1 end
  local want = (mapKey == nil or sig ~= mapSig or day ~= mapDay or w ~= mapW or h ~= mapH)
  -- draw only on the field (BG3 holds the terrain then) and once the grid held still for two updates
  if want and bad == 0 and seenCount >= 2 and mem.u16(0x0400000E) == 0x1F0B then
    local ok, key = pcall(gfx.layers, { x = 0, y = 0, width = w * 16, height = h * 16, palette = 0x05000000,
      layers = { { grid = MAP_GRID, cellBytes = 2, stride = w, gridW = w, gridH = h, idMask = 0x1FF, metatiles = R.meta, tiles = MAP_TILES } } })
    if ok and key then mapKey, mapW, mapH, mapSig, mapDay = key, w, h, sig, day end
  end
  if mapKey and mapW == w and mapH == h then return mapKey, w, h end
  return nil
end

-- damage at full HP: the best of main gun and machine gun (24 x 24 byte tables, row = attacker id - 1, column = defender id - 1)
local function dmg(a, d)
  local o = (a - 1) * 24 + (d - 1)
  return math.max(mem.u8(R.dmg + o), mem.u8(R.mg + o))
end
local TARGETS = { 1, 5, 3, 8, 19, 21 }           -- infantry, tank, md tank, neotank, b copter, battleship
local TERR = { { 1, "Plain", "plain" }, { 5, "Road", "road" }, { 4, "Wood", "wood" }, { 3, "Mountain", "mountain" }, { 2, "River", "river" },
  { 12, "Bridge", "bridge" }, { 13, "Shoal", "shoal" }, { 7, "Sea", "sea" }, { 19, "Reef", "reef" }, { 6, "City", "city" },
  { 14, "Base", "base" }, { 10, "Airport", "airport" }, { 11, "Port", "port" }, { 8, "HQ", "hq" }, { 9, "Pipe", "pipe" } }
local MOVERS = { { 1, "Foot" }, { 5, "Tread" }, { 6, "Tires" }, { 19, "Air" }, { 21, "Sea" } }

local function pct(v, max) return string.format("%d%%", math.max(0, math.min(100, math.floor(v * 100 / max + 0.5)))) end
local function px(v) return string.format("%.1fpx", v) end
local function money(v)
  local s = tostring(v)
  return s
end

local function baseUpdate(ui)
  R = ROMS[mem.read(0x080000AC, 4)]
  if not R then return { ready = false, waiting = true } end
  local day = mem.u32(DAY)
  if day < 1 or day > 999 then return { ready = false, waiting = true } end
  local turnBits, turn = mem.u32(TURN), 0
  while turnBits > 0x20 and turn < 3 do turnBits = turnBits >> 1; turn = turn + 1 end

  -- the armies in play: a player slot with an army id and units or properties
  local sides = {}
  for n = 0, 3 do
    local p = playerRec(n)
    if ARMY[p.army] then
      local list, value = units(n, p.army)
      if #list > 0 or p.props > 0 then
        sides[#sides + 1] = { n = n, p = p, list = list, value = value, count = #list }
      end
    end
  end
  if #sides == 0 then return { ready = false, waiting = true } end
  local me = sides[1]
  for _, s in ipairs(sides) do if s.n == turn then me = s end end
  local foe = (sides[1] == me) and (sides[2] or me) or sides[1]
  local A = ARMY[me.p.army]

  -- INTEL: the game's Status table, one row per army
  local rows = {}
  for _, s in ipairs(sides) do
    rows[#rows + 1] = { emblem = "asset:ui/crate-" .. ARMY[s.p.army].slug .. ".png", n = s.count, props = s.p.props, income = s.p.income,
      funds = s.p.funds, value = string.format("%dk", s.value // 1000), turn = (s == me), name = ARMY[s.p.army].name }
  end
  local function bar(a, b, icon)
    local t = math.max(1, a + b)
    return { a = a, b = b, aw = pct(a, t), icon = icon }
  end
  local bars = {}
  if foe ~= me then
    bars = { bar(me.count, foe.count, "asset:ui/units.png"), bar(me.value // 1000, foe.value // 1000, "asset:ui/coin.png"),
             bar(me.p.props, foe.p.props, "asset:terrain/city.png") }
  end

  -- CO: name, army and the power meter in stars for every army
  local cos = {}
  for _, s in ipairs(sides) do
    local c = CO[s.p.co] or { "?????", 3, 6 }
    local full = s.p.power / STAR
    local stars = {}
    for i = 1, c[3] do
      local f = math.max(0, math.min(1, full - (i - 1)))
      local big = i > c[2]
      stars[i] = { big = big, on = f >= 1, part = f > 0 and f < 1, fill = pct(f, 1),
        src = "asset:ui/star-" .. (big and "b" or "s") .. "-" .. ((f >= 1) and "gold" or "off") .. ".png" }
    end
    cos[#cos + 1] = { name = c[1], army = ARMY[s.p.army].name, emblem = "asset:ui/crate-" .. ARMY[s.p.army].slug .. ".png",
      acc = ARMY[s.p.army].acc, soft = ARMY[s.p.army].soft, stars = stars, turn = (s == me),
      cop = full >= c[2], scop = full >= c[3], copTxt = (full >= c[3]) and "SUPER CO POWER" or ((full >= c[2]) and "CO POWER" or ""),
      meter = string.format("%.1f / %d", math.min(full, c[3]), c[3]), hasPower = full >= c[2] }
  end

  -- UNIT: the Build list (every unit type) and the dossier of the picked one
  local have = {}
  for _, u in ipairs(me.list) do have[u.id] = (have[u.id] or 0) + 1 end
  local pick = tonumber(ui.type) or 5
  if not utype(pick) then pick = 1 end
  local tiles = {}
  for _, id in ipairs(BUILD_ORDER) do
    local t = utype(id)
    if t then
      tiles[#tiles + 1] = { id = id, icon = iconOf(id, me.p.army), name = t.name, cost = t.cost, on = (id == pick),
        poor = me.p.funds < t.cost, hasOwned = (have[id] or 0) > 0, ownedTxt = "x" .. (have[id] or 0) }
    end
  end
  local pt = utype(pick)
  local canBuy = 0
  for _, t in ipairs(tiles) do if not t.poor then canBuy = canBuy + 1 end end
  local foeArmy = (foe ~= me) and foe.p.army or ((me.p.army == 2) and 1 or 2)
  local dmgRows, best, bestV = {}, 0, 0
  for k, d in ipairs(TARGETS) do
    local v = dmg(pick, d)
    if v > bestV then best, bestV = k, v end
    dmgRows[k] = { icon = iconOf(d, foeArmy), txt = (v > 0) and tostring(v) or "-", w = pct(v, 120), none = v == 0 }
  end
  for k, r in ipairs(dmgRows) do r.best = (k == best) end

  -- TERRAIN: the tiles, the picked one's defence and the move cost of each kind of mover
  local tpick = tonumber(ui.terr) or 3
  local terr, tsel = {}, TERR[4]
  for _, t in ipairs(TERR) do
    local on = (t[1] == tpick)
    if on then tsel = t end
    terr[#terr + 1] = { id = t[1], img = "asset:terrain/" .. t[3] .. ".png", on = on }
  end
  local nStars = mem.u8(R.def + tsel[1]) // 10
  local stars = {}
  for i = 1, 4 do stars[i] = { src = (i <= nStars) and "asset:ui/star-s-gold.png" or "asset:ui/star-s-off.png" } end
  local costs = {}
  for i, m in ipairs(MOVERS) do
    local c = mem.u8(R.def + 0x14 + 0x14 * MOVE_ROW[m[1]] + tsel[1])
    local ok = c > 0 and c < 99
    costs[i] = { icon = iconOf(m[1], me.p.army), kind = m[2], txt = ok and tostring(c) or "-", blocked = not ok }
  end

  -- MAP: terrain picture, properties by owner, every unit, the box the top screen shows
  local mapImg, mw, mh = terrain(day)
  local mapUnits, mapProps, mapSize, viewBox, hasView = {}, {}, {}, {}, false
  if mapImg then
    local s = math.min(336 / (mw * 16), 290 / (mh * 16))
    local cell = 16 * s
    mapSize = { w = px(mw * cell), h = px(mh * cell) }
    for y = 0, mh - 1 do
      for x = 0, mw - 1 do
        local code = mem.u8(MAP_CODES + y * mw + x)
        local kind, owner = code & 0x1F, code >> 5
        if (kind == 6 or kind == 8 or kind == 10 or kind == 11 or kind == 14) and OWNER_COLORS[owner] then
          local sz = cell * ((kind == 8) and 0.62 or 0.46)
          mapProps[#mapProps + 1] = { left = px(x * cell + cell - sz - 1), top = px(y * cell + cell - sz - 1), size = px(sz),
            color = OWNER_COLORS[owner], hq = kind == 8 }
        end
      end
    end
    for _, sd in ipairs(sides) do
      for _, u in ipairs(sd.list) do
        mapUnits[#mapUnits + 1] = { left = px(u.x * cell), top = px(u.y * cell), size = px(cell), icon = u.icon }
      end
    end
    if mw > 15 or mh > 10 then      -- the top screen shows 15 x 10 cells; BG3's scroll says where
      local hx, vy = mem.u16(0x0400001C) & 0x1FF, mem.u16(0x0400001E) & 0x1FF
      viewBox = { left = px(hx / 16 * cell), top = px(vy / 16 * cell), width = px(15 * cell), height = px(10 * cell) }
      hasView = true
    end
  end
  local mrows = {}
  for _, sd in ipairs(sides) do
    mrows[#mrows + 1] = { emblem = "asset:ui/crate-" .. ARMY[sd.p.army].slug .. ".png", icon = iconOf(1, sd.p.army), n = sd.count,
      p = sd.p.props, turn = (sd == me) }
  end

  local page = ui.page or "co"
  return {
    ready = true, waiting = false, day = day, funds = me.p.funds, income = me.p.income, hasIncome = me.p.income > 0,
    mapName = mapName(), turnName = A.name, accent = A.acc, soft = A.soft, foeAcc = ARMY[foeArmy].acc,
    emblem = "asset:ui/crate-" .. A.slug .. ".png", region = R.name,
    rows = rows, bars = bars, hasBars = #bars > 0, noBars = #bars == 0, cos = cos,
    tiles = tiles, pickName = pt.name, pickIcon = iconOf(pick, me.p.army), pickCost = pt.cost, pickPoor = me.p.funds < pt.cost,
    pickMove = pt.move, pickVision = pt.vision, pickFuel = pt.fuel, pickAmmo = (pt.ammo > 0) and tostring(pt.ammo) or "-",
    pickRange = (pt.rmax > 1) and string.format("%d-%d", pt.rmin, pt.rmax) or "1", pickOwned = have[pick] or 0, dmg = dmgRows, tilesTxt = canBuy .. " / " .. #tiles,
    terr = terr, terrName = tsel[2], terrImg = "asset:terrain/" .. tsel[3] .. ".png", defN = tostring(nStars), stars = stars, costs = costs,
    mapImg = mapImg or "", noMap = (mapImg == nil), hasMap = (mapImg ~= nil), mapW = mapSize.w or "10px", mapH = mapSize.h or "10px",
    mapUnits = mapUnits, mapProps = mapProps, hasView = hasView, view = viewBox, mrows = mrows,
    onCo = (page == "co"), onIntel = (page == "intel"), onUnits = (page == "units"), onTerrain = (page == "terrain"), onMap = (page == "map"),
  }
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end      -- keep the last good screen instead of going blank
    r = lastGood
  end
  return r
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
-- Newer apps ask once at game start. The bytes are what the pack's ROM tables hold in the dumps it was made from:
-- Advance Wars 2 (USA) AW2E CRC32 5AD0E571 and (Europe) AW2P CRC32 5A09AAE6. Another revision or a patched ROM that
-- moved them is turned down instead of showing wrong numbers.
local PROBE_BYTES = {
  ["AW2E"] = { { 0x085C3D4C, "0300020101016301" }, { 0x085C45EC, "231E0F0037554B0F" }, { 0x085C4C18, "000A002814001E00" } },
  ["AW2P"] = { { 0x086463E4, "0300020101016301" }, { 0x08646C84, "231E0F0037554B0F" }, { 0x086472B0, "000A002814001E00" } },
}
function probe()
  local checks = PROBE_BYTES[game.code]
  if not checks then return false, "This pack is made for Advance Wars 2 (USA or Europe). This ROM is " .. game.code .. "." end
  for _, c in ipairs(checks) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of Advance Wars 2 isn't one the pack was made for: it may be another revision, a translation or a romhack."
    end
  end
  return true
end
