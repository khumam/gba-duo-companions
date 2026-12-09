-- Star Wars Episode III: Revenge of the Sith (USA, BE3E) companion.
-- Every name and description is read from the player's ROM (plain ASCII + pointer tables, see NOTES.md).
-- RAM addresses come from the libretro Code Breaker list for this game and have NOT been confirmed on a running
-- game yet: the RAM page shows the raw block so they can be checked on the device. Edit the RAM table below if a
-- field turns out to sit elsewhere.

-- ---- RAM (IWRAM block, probably a struct on the main loop's stack) -----------------------------------------------
local RAM = {
  health   = 0x030077AE,  -- u8, live health          (cheat "Infinite Health" 77AE = 6D6D)
  force    = 0x030077B0,  -- u8, live Force bar        (cheat "Infinite Force"  77B0 = 7373)
  lives    = 0x030077B2,  -- u8                        (cheat "Infinite Lives"  77B2 = 0303)
  meter    = 0x030077B4,  -- u8, Fury (Anakin) / Focus (Obi-Wan) meter (cheat "Full Fury" 77B4 = 6868)
  points   = 0x0300774A,  -- u16, customization points (cheat "Infinite Skill Points" 774A = 03E7)
  powers   = 0x0300774E,  -- 12 bytes, Force power levels (cheat "All Force Skills" 6 x 6969)
  maxHp    = 0x0300775A,  -- pair, max health          (cheat "Max Health" 775A = 6D6D)
  maxForce = 0x0300775C,  -- pair, max Force           (cheat "Max Force Bar" 775C = 7373)
  strength = 0x0300775E,  -- pair, strength            (cheat "Max Strength" 775E = 6363)
  missions = 0x03007760,  -- pair, missions open       (cheat "All Missions Open" 7760 = 1616)
  style    = 0x03007764,  -- pair, Jedi Style moves    (cheat "All Fury Attacks" 7764 = 0303)
  timer    = 0x03002A9C,  -- u8, mission timer         (cheat "Infinite Time" 2A9C = 32)
}
-- The cheats write the same byte twice into every progress halfword. Working guess: low byte Obi-Wan, high byte
-- Anakin. Swap these two if the device shows the other hero's numbers.
local PAIR = { obi = 0, ana = 1 }
-- Force powers: power i of a hero at powers + 2*i + PAIR[hero] (same guess). Set to "split" if the RAM page shows
-- Obi-Wan's six bytes first and Anakin's six after.
local POWER_LAYOUT = "pairs"
local FURY_FULL = 0x68     -- "Full Fury Meter" writes 0x68: taken as the meter's maximum
local LEVEL_MAX = 3        -- each power has three levels in the game's help text

-- ---- ROM tables (USA) --------------------------------------------------------------------------------------------
local MISSIONS = 0x080B88F8   -- 23 pointers
local N_MISSIONS = 23
local POWERS = { ana = 0x080B87FC, obi = 0x080B8868 }   -- 6 x (name ptr, blank ptr)
local STYLE  = { ana = 0x080B8AD4, obi = 0x080B8B44 }   -- 4 x (first word ptr, second word ptr)
local RANKS  = 0x080B8354                               -- 5 rank names
-- Help text: runs of string pointers. { title, level 1, level 2, level 3 } as {addr, count}
local HELP = {
  ana = {
    { {0x0B919C, 1}, {0x0B91B4, 1}, {0x0B91CC, 3}, {0x0B91FC, 3} },  -- saber throw
    { {0x0B9388, 1}, {0x0B93A8, 3}, {0x0B93E4, 3}, {0x0B9400, 3} },  -- absorb
    { {0x0B9338, 1}, {0x0B935C, 1}, {0x0B9370, 3}, {0x0B937C, 3} },  -- pull
    { {0x0B92BC, 1}, {0x0B92DC, 1}, {0x0B92F0, 3}, {0x0B931C, 3} },  -- push
    { {0x0B9218, 1}, {0x0B9228, 3}, {0x0B926C, 3}, {0x0B929C, 3} },  -- rage
    { {0x0B941C, 1}, {0x0B9434, 5}, {0x0B9494, 5}, {0x0B94CC, 5} },  -- choke
  },
  obi = {
    { {0x0B9508, 1}, {0x0B9518, 3}, {0x0B955C, 3}, {0x0B957C, 3} },  -- speed
    { {0x0B9598, 1}, {0x0B95A8, 1}, {0x0B95BC, 1}, {0x0B95D0, 1} },  -- heal
    { {0x0B9648, 1}, {0x0B964C, 1}, {0x0B9650, 3}, {0x0B965C, 3} },  -- pull
    { {0x0B95E4, 1}, {0x0B95E8, 2}, {0x0B9610, 2}, {0x0B962C, 2} },  -- push
    { {0x0B9668, 1}, {0x0B968C, 2}, {0x0B96A8, 3}, {0x0B96CC, 2} },  -- shield
    { {0x0B96F0, 1}, {0x0B970C, 2}, {0x0B9734, 2}, {0x0B975C, 2} },  -- mind trick
  },
}
local STAT_HELP = { stamina = {0x0B9778, 3}, strength = {0x0B97B4, 3}, intuition = {0x0B97F4, 3} }

local ART = pack.require("ui_art")

-- the game's pause-menu frame and its CHANGE MISSION icon, drawn from the ROM's own tiles (app 1.0.5+: tiles and
-- maps as byte strings); nil on older apps, and the stylesheet's plain look takes over
-- 0.4.1: ONE layer per gfx.tilemap call (several layers in one call misbehave on devices): the glow and the frame are
-- two pictures, stacked in the layout. The drawings are kept and asked for again each update: the app keeps only its
-- last 96 pictures and drops the oldest even while they are on screen (cheap when the picture is still there).
local artSpecs, artTried = {}, false
local function buildArt()
  artTried = true
  local parts = { string.rep("\0", 32) }
  for i, off in ipairs(ART.tiles) do parts[i + 1] = mem.read(0x08000000 + off, 32) end
  local tiles = table.concat(parts)
  local function mapstr(list)
    local t = {}
    for i, e in ipairs(list) do t[i] = string.pack("<I2", e) end
    return table.concat(t)
  end
  local function layer(list, opaque)
    return { layers = { { tiles = tiles, map = mapstr(list), opaque = opaque } },
             palette = ART.palette, stride = ART.w, width = ART.w * 8, height = ART.h * 8, scale = 1 }
  end
  artSpecs.glow = layer(ART.glow, true)
  artSpecs.frame = layer(ART.frame, false)
  artSpecs.icon = { tiles = tiles, map = mapstr(ART.missionIcon), palette = ART.palette, stride = 3, width = 24, height = 24 }
end
local function art(name)
  local spec = artSpecs[name];if not spec then return nil end
  local ok, key = pcall(gfx.tilemap, spec)
  if ok and type(key) == "string" then return key end
  artSpecs[name] = nil   -- this app can't draw it: the stylesheet's plain look takes over
  return nil
end

-- the pages in the order the L / R tabs cycle through them
local PAGE_NAME = { status = "STATUS", stats = "STATS", force = "FORCE", style = "STYLE", moves = "MOVES",
                    missions = "MISSIONS", ram = "RAM", duel = "DUEL" }

-- ---- Mission stats and duels: built, waiting for their RAM addresses ------------------------------------------------
-- Fill these in once a save state during play shows where the game counts them; a page joins the L / R cycle as soon
-- as its addresses are set (nil = not mapped yet). Widths in bytes.
local STATS = {
  deflects    = nil,   -- { addr = 0x03000000, w = 2 }
  forcePowers = nil,
  combos      = nil,
  specials    = nil,
  aerials     = nil,
  efficiency  = nil,   -- a percentage, if the game keeps one
}
local DUEL = {
  active = nil,        -- { addr = ..., w = 1 }: non-zero while a duel is on
  bossHp = nil,        -- { addr = ..., w = 1 }
  bossMax = nil,       -- { addr = ..., w = 1 } or a number
  mission = nil,       -- { addr = ..., w = 1 }: the mission index (0-22), to name the opponent
}
local function mapped(t) for _, v in pairs(t) do if v then return true end end return false end
local function readField(f)
  if type(f) == "number" then return f end
  if f.w == 2 then return mem.u16(f.addr) elseif f.w == 4 then return mem.u32(f.addr) end
  return mem.u8(f.addr)
end
local PAGES = { "status" }
if mapped(STATS) then PAGES[#PAGES + 1] = "stats" end
-- 0.4.1: the RAM page was a tool for checking addresses, not a page to play with: it stays out of the tabs unless
-- SHOW_RAM_PAGE is set to true here (for checking addresses on a device)
local SHOW_RAM_PAGE = false
for _, p in ipairs({ "force", "style", "moves", "missions" }) do PAGES[#PAGES + 1] = p end
if SHOW_RAM_PAGE then PAGES[#PAGES + 1] = "ram" end
local STAT_LABELS = 0x080B838C   -- DEFLECTS:, FORCE POWERS:, COMBOS:, SPECIAL MOVES:, AERIAL ATTACKS:, EFFICIENCY:
local STAT_KEYS = { "deflects", "forcePowers", "combos", "specials", "aerials", "efficiency" }

-- ---- Moves: the game's own move guide, read from the ROM ---------------------------------------------------------
-- The Training hints ("H1:" lines) keep each sentence as two pieces; the second piece is stored first.
local SPECIALS = { ana = 0x080B8BB4, obi = 0x080B8C08 }   -- 4 names each (text tables 14 and 15)
local HINTS = {
  obiFill = { 0x0BA748, 0x0BA728 }, obiUse = { 0x0BA6FC, 0x0BA6D8 },
  anaFill = { 0x0BA7F8, 0x0BA7D8 }, anaUse = { 0x0BA7AC, 0x0BA788 },
  defence = { { 0x0BA628 }, { 0x0BA65C }, { 0x0BA868 }, { 0x0BA88C }, { 0x0BA8B0 }, { 0x0BA694 } },
  pickups = { { label = "BACTA TANK", parts = { 0x0BA594 } }, { label = "FORCE SHADOW", parts = { 0x0BA5F0 } } },
}

local HERO = {
  obi = { name = "OBI-WAN KENOBI", short = "OBI-WAN", meter = "FOCUS", rank = "JEDI MASTER" },
  ana = { name = "ANAKIN SKYWALKER", short = "ANAKIN", meter = "FURY", rank = "JEDI KNIGHT" },
}

-- ---- text ----------------------------------------------------------------------------------------------------------
local function cstr(addr, max)
  local raw = mem.read(addr, max or 48)
  local z = raw:find("\0", 1, true)
  if z then raw = raw:sub(1, z - 1) end
  return raw
end
local function ptrstr(at) return cstr(mem.u32(at)) end
local function hint(parts)                -- ROM offsets of the pieces, in reading order
  local t = {}
  for i, off in ipairs(parts) do t[i] = cstr(0x08000000 + off, 64) end
  local line = table.concat(t, " "):gsub("^H1:", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return line
end
local function run(spec)       -- {romOffset, count} -> list of lines
  local out = {}
  for i = 0, spec[2] - 1 do
    local s = ptrstr(0x08000000 + spec[1] + 4 * i)
    if s ~= "" then out[#out + 1] = s end
  end
  return out
end
local function title(s) return (s:gsub("%s*%(.*$", "")) end           -- "RAGE (R+B)" -> "RAGE"
local function combo(s)                                                -- "RAGE (R+B)" -> "R + B"
  local c = s:match("%((.-)%)") or ""
  return (c:gsub("%s*%+%s*", " + "):gsub("%s+", " "))
end
local SHORT = { ["PAD TOWARD PLAYER"] = "BACK", ["PAD TOWARD ENEMY"] = "FWD", ["PAD UP/DOWN"] = "UP/DN" }
local function shortCombo(c)                                           -- for the small tiles only
  for k, v in pairs(SHORT) do c = c:gsub(k:gsub("[%+%-/]", "%%%0"), v) end
  return c
end
local function joinLines(t)
  -- the game breaks sentences over short lines, sometimes mid-bracket; join them back into one sentence
  return (table.concat(t, " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- built once in init(): names and help from the ROM
local T = nil
local function buildTables()
  local t = { missions = {}, powers = { obi = {}, ana = {} }, style = { obi = {}, ana = {} }, ranks = {}, stats = {} }
  for i = 0, N_MISSIONS - 1 do t.missions[i + 1] = ptrstr(MISSIONS + 4 * i) end
  for _, h in ipairs({ "obi", "ana" }) do
    for i = 0, 5 do
      local help = HELP[h][i + 1]
      local head = run(help[1])[1] or ""
      t.powers[h][i + 1] = {
        name = ptrstr(POWERS[h] + 8 * i),
        combo = combo(head),
        levels = { joinLines(run(help[2])), joinLines(run(help[3])), joinLines(run(help[4])) },
      }
    end
    for i = 0, 3 do
      t.style[h][i + 1] = ptrstr(STYLE[h] + 8 * i) .. " " .. ptrstr(STYLE[h] + 8 * i + 4)
    end
  end
  for i = 0, 4 do t.ranks[i + 1] = ptrstr(RANKS + 4 * i) end
  t.specials = { obi = {}, ana = {} }
  for _, h in ipairs({ "obi", "ana" }) do
    for i = 0, 3 do t.specials[h][i + 1] = { n = i + 1, name = ptrstr(SPECIALS[h] + 4 * i) } end
  end
  t.hints = { obiFill = hint(HINTS.obiFill), obiUse = hint(HINTS.obiUse), anaFill = hint(HINTS.anaFill),
              anaUse = hint(HINTS.anaUse), defence = {}, pickups = {} }
  for i, h in ipairs(HINTS.defence) do t.hints.defence[i] = { text = hint(h) } end
  for i, h in ipairs(HINTS.pickups) do t.hints.pickups[i] = { label = h.label, text = hint(h.parts) } end
  t.statLabels = {}
  for i = 0, 5 do t.statLabels[i + 1] = (ptrstr(STAT_LABELS + 4 * i):gsub(":$", "")) end
  for k, spec in pairs(STAT_HELP) do t.stats[k] = joinLines(run(spec)) end
  return t
end

function probe()
  if game.code ~= "BE3E" then
    return false, "Mapped on the US cartridge (BE3E). This copy is " .. tostring(game.code) .. "."
  end
  if mem.u32(MISSIONS) ~= 0x080B8AC8 or mem.read(0x080B8AC8, 8) ~= "TRAINING" then
    return false, "The ROM's mission table isn't where the US 1.0 cartridge keeps it (patched or other build?)."
  end
  return true
end

function init() T = buildTables() end

-- ---- helpers ------------------------------------------------------------------------------------------------------
local function pair(addr, hero) return mem.u8(addr + PAIR[hero]) end
local function powerByte(hero, i)   -- i from 0
  if POWER_LAYOUT == "split" then
    return mem.u8(RAM.powers + (hero == "obi" and 0 or 6) + i)
  end
  return mem.u8(RAM.powers + 2 * i + PAIR[hero])
end
local function levelOf(v) if v > LEVEL_MAX then return LEVEL_MAX end return v end
local function pct(v, m) if m <= 0 then return 0 end local p = math.floor(v * 100 / m + 0.5) if p > 100 then p = 100 end return p end
local function pips(n, on)
  local t = {}
  for i = 1, n do t[i] = { on = i <= on } end
  return t
end
local function hex(n, w) return string.format("%0" .. (w or 2) .. "X", n) end

-- ---- state kept between ticks -------------------------------------------------------------------------------------
local lastTimer, timerSeen = 0, 0
local duelOn = false
local lastHp = nil
local hitFlash = 0

function update(ui)
  if not T then T = buildTables() end
  local hero = (ui.hero == "ana") and "ana" or "obi"
  local H = HERO[hero]

  local hp, force, lives, meter = mem.u8(RAM.health), mem.u8(RAM.force), mem.u8(RAM.lives), mem.u8(RAM.meter)
  local maxHp, maxForce = pair(RAM.maxHp, hero), pair(RAM.maxForce, hero)
  if maxHp < hp then maxHp = hp end
  if maxForce < force then maxForce = force end

  -- live, never save-gated: ready as soon as the bars hold sane values
  local ready = hp > 0 and maxHp > 0 and maxHp < 250 and maxForce < 250 and lives <= 99
  local out = {
    ready = ready or ui.openEarly == 1 or ui.openEarly == "1",
    hero = hero, heroName = H.name, heroShort = H.short, isObi = hero == "obi", isAna = hero == "ana",
    meterName = H.meter, rankName = H.rank,
  }
  local pg = ui.page or "status"
  if pg == "power" then pg = "force" end
  if pg == "duel" then pg = "status" end
  if not artTried then buildArt() end
  out.uiBg, out.uiFrame, out.uiIcon = art("glow"), art("frame"), art("icon")
  if not out.uiFrame then out.uiBg = nil end
  for i, name in ipairs(PAGES) do
    if name == pg then
      local prev, nxt = PAGES[(i - 2) % #PAGES + 1], PAGES[i % #PAGES + 1]
      out.pagePrev, out.pageNext = prev, nxt
      out.tabPrev, out.tabCur, out.tabNext = PAGE_NAME[prev], PAGE_NAME[pg], PAGE_NAME[nxt]
    end
  end
  if ui.page == "duel" then out.tabCur = "DUEL" end
  out.nav = { status = pg == "status", force = pg == "force", style = pg == "style", missions = pg == "missions",
              moves = pg == "moves", stats = pg == "stats", ram = pg == "ram" }
  out.waiting = not out.ready

  -- STATUS ----------------------------------------------------------------------------------------------------------
  out.hp, out.maxHp, out.hpPct = hp, maxHp, pct(hp, maxHp)
  out.force, out.maxForce, out.forcePct = force, maxForce, pct(force, maxForce)
  out.meter, out.meterMax, out.meterPct = meter, FURY_FULL, pct(meter, FURY_FULL)
  out.meterFull = meter >= FURY_FULL
  out.hpLow = maxHp > 0 and hp * 4 <= maxHp
  out.lives = lives
  out.lifePips = pips(math.min(lives, 9), math.min(lives, 9))
  out.points = mem.u16(RAM.points)

  -- a hit: the health number dropped since the last tick
  if lastHp and hp < lastHp then hitFlash = 3 end
  lastHp = hp
  if hitFlash > 0 then hitFlash = hitFlash - 1 end
  out.hit = hitFlash > 0

  -- the timer only shows while it counts down
  local timer = mem.u8(RAM.timer)
  if timer < lastTimer and lastTimer - timer <= 2 then timerSeen = 24 end
  lastTimer = timer
  if timerSeen > 0 then timerSeen = timerSeen - 1 end
  out.timed = timerSeen > 0
  out.timer = timer

  -- FORCE -----------------------------------------------------------------------------------------------------------
  local sel = tonumber(ui.power or "") or -1
  local powers = {}
  for i = 0, 5 do
    local p = T.powers[hero][i + 1]
    local raw = powerByte(hero, i)
    local lv = levelOf(raw)
    powers[#powers + 1] = {
      i = i, name = p.name, combo = p.combo, short = shortCombo(p.combo), lv = lv, got = lv > 0, sel = i == sel,
      pips = pips(LEVEL_MAX, lv),
    }
  end
  out.powers = powers
  local got = 0
  for _, p in ipairs(powers) do if p.got then got = got + 1 end end
  out.powersGot = got
  if sel >= 0 and sel <= 5 then
    local p = T.powers[hero][sel + 1]
    local lv = powers[sel + 1].lv
    local lines = {}
    for l = 1, LEVEL_MAX do
      lines[l] = { n = "LV " .. l, text = p.levels[l], on = l <= lv, now = l == lv }
    end
    out.pd = { name = p.name, combo = p.combo, lv = lv, levels = lines, locked = lv == 0 }
  end

  -- JEDI STYLE + stats ----------------------------------------------------------------------------------------------
  local styleRaw = pair(RAM.style, hero)
  local unlocked = math.min(4, styleRaw + 1)
  local moves = {}
  for i = 1, 4 do
    local got = i <= unlocked
    moves[i] = { n = i, name = got and T.style[hero][i] or "??????", got = got }
  end
  out.moves, out.movesGot = moves, unlocked
  out.styleTitle = (hero == "obi") and "FOCUS MOVES" or "FURY MOVES"
  out.stats = {
    { key = "stamina", label = "STAMINA", value = maxHp, max = 120, pct = pct(maxHp, 120), help = T.stats.stamina },
    { key = "strength", label = "STRENGTH", value = pair(RAM.strength, hero), max = 99,
      pct = pct(pair(RAM.strength, hero), 99), help = T.stats.strength },
    { key = "intuition", label = "INTUITION", value = maxForce, max = 120, pct = pct(maxForce, 120), help = T.stats.intuition },
  }

  -- MISSIONS --------------------------------------------------------------------------------------------------------
  local open = pair(RAM.missions, hero)
  local ms = {}
  for i = 1, N_MISSIONS do
    local got = (i - 1) <= open
    local name = T.missions[i]
    ms[i] = { n = string.format("%02d", i), name = got and name or "? ? ? ? ? ? ?", got = got,
              duel = got and name:sub(1, 4) == "DUEL" }
  end
  out.missions, out.missionsOpen = ms, math.min(open + 1, N_MISSIONS)

  -- MOVES ------------------------------------------------------------------------------------------------------
  out.specials = T.specials[hero]
  out.meterFill = T.hints[hero .. "Fill"]
  out.meterUse = T.hints[hero .. "Use"]
  out.defence = T.hints.defence
  out.pickups = T.hints.pickups

  -- MISSION STATS (hidden until mapped) ------------------------------------------------------------------------
  if mapped(STATS) then
    local rows = {}
    for i, k in ipairs(STAT_KEYS) do
      if STATS[k] then
        local v = readField(STATS[k])
        rows[#rows + 1] = { label = T.statLabels[i], value = (k == "efficiency") and (v .. "%") or tostring(v) }
      end
    end
    out.statRows = rows
  end

  -- DUEL (hidden until mapped): opens by itself when a duel starts, goes back when it ends -------------------------
  if DUEL.active and DUEL.bossHp then
    local on = readField(DUEL.active) ~= 0
    if on then
      local hpB, maxB = readField(DUEL.bossHp), DUEL.bossMax and readField(DUEL.bossMax) or 0
      if maxB < hpB then maxB = hpB end
      local m = DUEL.mission and readField(DUEL.mission)
      local name = m and T.missions[m + 1] or "DUEL"
      out.duel = { boss = (name:gsub("^DUEL ", "")), hp = hpB, max = maxB, pct = pct(hpB, maxB),
                   heroHp = hp, heroMax = maxHp, heroPct = pct(hp, maxHp) }
    end
    if on and not duelOn then out.ui = { navigate = "duel" } end
    if duelOn and not on then out.ui = { back = true } end
    duelOn = on
  end

  -- RAM (check the addresses on the device) --------------------------------------------------------------------------
  if ui.page == "ram" then
    local rows = {}
    for r = 0, 7 do
      local a = 0x03007740 + r * 16
      local bytes = {}
      local raw = mem.read(a, 16)
      for k = 1, 16 do bytes[k] = hex(raw:byte(k)) end
      rows[#rows + 1] = { addr = hex(a & 0xFFFF, 4), b = table.concat(bytes, " ", 1, 8) .. "  " .. table.concat(bytes, " ", 9, 16) }
    end
    out.ramRows = rows
    out.ramTimer = hex(mem.u8(RAM.timer))
  end
  return out
end
