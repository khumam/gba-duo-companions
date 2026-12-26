-- main.lua: reads the pinball game's state and hands it to screens.lua. Addresses and how they were checked:
-- NOTES.md.

local A = pack.require("art")
local S = pack.require("screens")
local EU = A.EU
local function pick(us, eu) if EU then return eu end return us end

-- ---- RAM ----------------------------------------------------------------------------------------------------------
local MAIN = 0x0200B0C0                    -- gMain
local STATE, FIELD, BONUS_FIELD, CONFIG = MAIN + 2, MAIN + 4, MAIN + 6, MAIN + 0x60
local FLAGS = 0x0200B134                   -- 205 bytes: 0 not seen, 1 seen, 4 caught
local CONFIG_TYPE = pick(0x0200B203, 0x0200B204)
local SCORES = pick(0x0200B218, 0x0200B21C)  -- 2 boards x 8 x { u32 name[4], u32 hi, u32 lo }
local GAME = 0x02000000                    -- the running table
local PLAYING, OPTIONS_SCREEN = 2, 4

-- ---- ROM ----------------------------------------------------------------------------------------------------------
local SPECIES = 205
local INFO = pick({ base = 0x086A3700, stride = 24, evo = 21 }, { base = 0x08935100, stride = 44, evo = 41 })
local DEX = pick({ base = 0x0805C8B4, stride = 0x23C, ht = 3, wt = 7, name = 24, cat = 44, desc = 66 },
  { base = 0x08063910, stride = 0xAAC, ht = 3, wt = 11, name = 42, cat = 102, desc = 212 })
local WILD = pick(0x08055A84, 0x0805CAE0)  -- [14 areas][2 arrow tiers][8] u16
local EGGS = pick(0x086A4A38, 0x0893743C)  -- [2 boards][13] u16
local AREAS = pick(0x08055A68, 0x0805CAC4) -- [2 boards][7] u16, the travel roulette
local AREA_NAME = { [0] = "Forest", "Forest", "Plains", "Plains", "Ocean", "Ocean", "Cave", "Cave", "Safari Zone",
  "Volcano", "Lake", "Wilderness", "Ruins", "Ruins" }

local function words(addr, n)
  local t = { string.unpack("<" .. string.rep("I2", n), mem.read(addr, n * 2)) }
  t[n + 1] = nil
  return t
end
local function trimmed(t)
  while #t > 0 and t[#t] == 0 do t[#t] = nil end
  return t
end

local names = {}
local function speciesName(sp)
  local n = names[sp]
  if not n then
    n = (mem.read(INFO.base + sp * INFO.stride + 7, 10):match("^[^%z]*") or ""):gsub("%s+$", "")
    names[sp] = n
  end
  return n
end

local entries = {}
local function entry(sp)
  local e = entries[sp]
  if e then return e end
  local at = DEX.base + sp * DEX.stride
  local num = words(at, 3)
  e = { number = num[1] * 100 + num[2] * 10 + num[3], ht = words(at + DEX.ht * 2, 4), wt = words(at + DEX.wt * 2, 5),
    name = trimmed(words(at + DEX.name, 10)), category = trimmed(words(at + DEX.cat, 11)) }
  entries[sp] = e
  return e
end

local function description(sp)
  local e = entry(sp)
  if not e.lines then
    e.lines = {}
    local all = words(DEX.base + sp * DEX.stride + DEX.desc, 252)
    for l = 0, 5 do
      e.lines[l + 1] = trimmed({ table.unpack(all, l * 42 + 1, l * 42 + 42) })
    end
  end
  return e.lines
end

local boardsCache                          -- [0 / 1] = the board's 7 areas
local function boards()
  boardsCache = boardsCache or { [0] = words(AREAS, 7), [1] = words(AREAS + 14, 7) }
  return boardsCache
end
local wildCache = {}
local function wild(area, tier)
  local key = area * 2 + tier
  local t = wildCache[key]
  if not t then t = words(WILD + key * 16, 8); wildCache[key] = t end
  return t
end

-- where each species comes from, built once
local found
local function sources()
  if found then return found end
  found = { areas = { [0] = {}, [1] = {} }, egg = {}, prevo = {} }
  for board = 0, 1 do
    for _, area in ipairs(boards()[board]) do
      for tier = 0, 1 do
        for _, sp in ipairs(wild(area, tier)) do
          if sp < SPECIES then
            local list = found.areas[board][sp] or {}
            if list[#list] ~= AREA_NAME[area] then list[#list + 1] = AREA_NAME[area] end
            found.areas[board][sp] = list
          end
        end
      end
    end
    for _, sp in ipairs(words(EGGS + board * 26, 13)) do
      if sp < SPECIES then found.egg[sp] = board end
    end
  end
  for sp = 0, SPECIES - 1 do
    local to = mem.u8(INFO.base + sp * INFO.stride + INFO.evo)
    if to < SPECIES and to ~= sp then found.prevo[to] = sp end
  end
  return found
end

local BOARD_NAME = { [0] = "Ruby", "Sapphire" }
local function whereLines(sp, flags)
  if flags:byte(sp + 1) == 0 then return { "Not seen yet." } end
  local src, out = sources(), {}
  for board = 0, 1 do
    local list = src.areas[board][sp]
    if list then
      local text = table.concat(list, ", ", 1, math.min(#list, 3))
      if #list > 3 then text = text .. ".." end
      out[#out + 1] = BOARD_NAME[board] .. ": " .. text
    end
  end
  if src.egg[sp] then out[#out + 1] = "Hatches from an egg on " .. BOARD_NAME[src.egg[sp]] .. "." end
  local from = src.prevo[sp]
  if from then
    out[#out + 1] = "Evolves from " .. (flags:byte(from + 1) > 0 and speciesName(from) or "another one") .. "."
  end
  if #out == 0 then out[1] = "Not found in the areas." end
  out[3] = nil
  return out
end

-- ---- state -------------------------------------------------------------------------------------------------------
local sel, top, desc = 0, 0, false
local areaPick, tier = nil, 0              -- nil: follow the area being played
local boardPick = nil
local scoresPick = nil                    -- the hi-score page's own board
local shownMons, shownSpecies = {}, nil
local ticks, note, noteUntil = 0, nil, 0
local previous, alert, alertUntil = nil, nil, 0
local ready = false

local function select_(sp)
  sel = math.max(0, math.min(SPECIES - 1, sp))
  if sel < top then top = sel elseif sel > top + 4 then top = sel - 4 end
end

actions = actions or {}
function actions.pick(i)
  local sp = top + (tonumber(i) or 1) - 1
  if sp == sel and mem.u8(FLAGS + sp) == 4 then desc = true else sel = sp end
end
function actions.desc()
  if desc then desc = false elseif mem.u8(FLAGS + sel) == 4 then desc = true end
end
function actions.page(n)
  n = tonumber(n) or 0
  top = math.max(0, math.min(SPECIES - 5, top + n))
  sel = math.max(top, math.min(top + 4, sel + n))
end
local function currentBoard()
  if mem.u8(STATE) == PLAYING then return mem.u8(FIELD) % 2 end
  return boardPick or mem.u8(FIELD) % 2
end
local shownArea = 0
function actions.area(n)
  local list = boards()[currentBoard()]
  local at = 1
  for i, a in ipairs(list) do if a == shownArea then at = i end end
  areaPick = list[(at - 1 + (tonumber(n) or 1)) % #list + 1]
end
function actions.tier() tier = 1 - tier end
function actions.board()
  if mem.u8(STATE) ~= PLAYING then boardPick = 1 - currentBoard(); areaPick = nil end
end
function actions.scores(b) scoresPick = (tonumber(b) or 0) % 2 end
function actions.mon(i)
  local sp = shownMons[tonumber(i) or 0]
  if sp then select_(sp); desc = false end
end
function actions.portrait()
  if shownSpecies then select_(shownSpecies); desc = false end
end
function actions.alertOpen()
  if alert then select_(alert.species); desc = false; alert = nil end
end

-- the game's own button types: {left flipper, right flipper, tilt left, tilt right, tilt up} x {key, second key}
local TYPES = {
  [0] = { { 0x20, 0 }, { 1, 0 }, { 0x200, 0 }, { 0x100, 0 }, { 0x200, 0x100 } },
  { { 0x20, 0 }, { 1, 0 }, { 0x200, 0 }, { 0x100, 0 }, { 2, 0 } },
  { { 0x200, 0 }, { 0x100, 0 }, { 0x20, 0 }, { 1, 0 }, { 0x20, 1 } },
  { { 0x200, 0 }, { 0x100, 0 }, { 0x20, 0 }, { 0x10, 0 }, { 0x40, 0 } },
}
local TYPE_NAME = { [0] = "A", "B", "C", "D" }
local function say(text) note, noteUntil = text, ticks + 24 end
function actions.setType(t)
  t = tonumber(t) or 0
  local keys = TYPES[t]
  if not keys or not ready then return end
  if mem.u8(STATE) == OPTIONS_SCREEN then return say("Leave the game's Options screen first.") end
  local ok = mem.write8(CONFIG_TYPE, t)
  if not ok then return say("Turn GAME CHANGES on to set this.") end
  for i, pair in ipairs(keys) do
    mem.write16(CONFIG + (i - 1) * 4, pair[1])
    mem.write16(CONFIG + (i - 1) * 4 + 2, pair[2])
  end
  say("Type " .. TYPE_NAME[t] .. " set. The game saves it later.")
end

-- ---- reading ------------------------------------------------------------------------------------------------------
local function scoreEntry(board, rank)
  local at = SCORES + (board * 8 + rank) * 24
  local name = {}
  for j = 0, 3 do name[j + 1] = mem.u32(at + j * 4) end
  return { name = name, score = mem.u32(at + 16) * 100000000 + mem.u32(at + 20) }
end

local function count(flags)
  local seen, own = 0, 0
  for i = 1, SPECIES do
    local f = flags:byte(i)
    if f > 0 then seen = seen + 1 end
    if f == 4 then own = own + 1 end
  end
  return seen, own
end

-- a catch: one or two species turning "caught" between two ticks (a loaded save changes many at once)
local function watch(flags)
  if previous and previous ~= flags then
    local new = {}
    for i = 1, SPECIES do
      if flags:byte(i) == 4 and previous:byte(i) ~= 4 then new[#new + 1] = i - 1 end
    end
    if #new >= 1 and #new <= 2 then
      alert, alertUntil = { species = new[#new] }, ticks + 24
    end
  end
  previous = flags
  if alert and ticks >= alertUntil then alert = nil end
end

local function loaded()
  local st = mem.u8(STATE)
  if st < 1 or st > 11 then return false end
  local first = scoreEntry(0, 0).score
  return first > 0 and first < 1000000000000
end

local function tableData(flags, seen, own)
  local st = mem.u8(STATE)
  local playing = st == PLAYING
  local board = currentBoard()
  local d = { board = board, playing = playing, seen = seen, own = own, tier = tier, mons = {}, balls = 0, coins = 0,
    caught = 0, mult = 0, ball = 0, get = 0, evo = 0, bonus = false, score = 0, lastLabel = "" }
  local area, here = areaPick, nil
  if playing then
    d.balls, d.coins = mem.u8(GAME + 0x30), mem.u8(GAME + 0x192)
    d.score = mem.u32(GAME + 0x48) * 100000000 + mem.u32(GAME + 0x44)
    d.caught, d.mult, d.ball = mem.u16(GAME + 0x5F0), mem.u8(GAME + 0x62F), mem.u16(GAME + 0x5F6)
    d.get, d.evo = mem.u8(GAME + 0x72F), mem.u8(GAME + 0x72E)
    d.bonus = mem.u8(BONUS_FIELD) ~= 0
    local now = mem.u8(GAME + 0x35)
    if now < 14 then here = now end
    local last = mem.u16(GAME + 0x59C)
    if d.caught > 0 and last < SPECIES then d.shown, d.lastLabel = last, "LAST CATCH" else d.lastLabel = "NO CATCH" end
  end
  d.best = scoreEntry(board, 0).score
  local onBoard = false
  for _, a in ipairs(boards()[board]) do if a == (area or here) then onBoard = true end end
  shownArea = onBoard and (area or here) or boards()[board][1]
  d.areaName = AREA_NAME[shownArea]:upper()
  d.here = shownArea == here
  if d.shown then d.name, d.nameSig = entry(d.shown).name, d.shown else d.nameSig = -1 end
  local list = wild(shownArea, tier)
  shownMons = {}
  for i = 1, 8 do
    local sp = list[i]
    if sp < SPECIES then
      local f = flags:byte(sp + 1)
      d.mons[i] = { caught = f == 4, name = f > 0 and entry(sp).name or nil, sig = sp .. ":" .. f }
      shownMons[i] = sp
    end
  end
  shownSpecies = d.shown
  return d
end

local function dexData(flags, seen, own)
  if desc and flags:byte(sel + 1) ~= 4 then desc = false end
  local f = flags:byte(sel + 1)
  local e = entry(sel)
  local d = { sel = sel, top = top, desc = desc, flag = f, seen = seen, own = own, number = e.number, rows = {} }
  if f > 0 then d.name, d.category = e.name, e.category end
  if f == 4 then d.ht, d.wt = e.ht, e.wt end   -- the game keeps these for a catch
  if desc then d.lines = description(sel) else d.where = whereLines(sel, flags) end
  for i = 1, 5 do
    local sp = top + i - 1
    if sp < SPECIES then
      local flag = flags:byte(sp + 1)
      local row = entry(sp)
      d.rows[i] = { number = row.number, caught = flag == 4, flag = flag, name = flag > 0 and row.name or nil }
    end
  end
  return d
end

local function optionsData()
  local keys = {}
  for i = 1, 5 do
    keys[i] = { mem.u16(CONFIG + (i - 1) * 4), mem.u16(CONFIG + (i - 1) * 4 + 2) }
  end
  if note and ticks >= noteUntil then note = nil end
  return { type = mem.u8(CONFIG_TYPE), keys = keys, note = note or "Tap a type to change the buttons." }
end

-- ---- update -------------------------------------------------------------------------------------------------------
local view, fails = {}, {}
local function draw(key, fn, ...)
  local ok, result = pcall(fn, ...)
  if ok then view[key], fails[key] = result, 0; return nil end
  log("draw " .. key .. ": " .. tostring(result))
  -- a slow first tick runs out of time and the next one succeeds: only a lasting failure is worth a message
  fails[key] = (fails[key] or 0) + 1
  if fails[key] >= 3 then return "This screen needs GBA Duo 1.0.5 or newer." end
end

function update(ui)
  ticks = ticks + 1
  ready = loaded()
  if not ready and tostring(ui.openEarly) ~= "1" then
    previous = nil
    local err = draw("waiting", S.waiting)
    return { ready = false, waiting = true, v = view, drawError = err }
  end
  local flags = ready and mem.read(FLAGS, SPECIES) or string.rep("\0", SPECIES)
  if ready then watch(flags) else previous = nil end
  local seen, own = count(flags)

  local page = ui.page or "table"
  local out = { ready = true, waiting = false, v = view }
  if page == "dex" then
    out.drawError = draw("dex", S.dex, dexData(flags, seen, own))
  elseif page == "hiscore" then
    local board = scoresPick or mem.u8(FIELD) % 2
    local list = {}
    for i = 1, 8 do list[i] = scoreEntry(board, i - 1) end
    out.drawError = draw("hiscore", S.hiscore, { board = board, entries = list })
  elseif page == "options" then
    out.drawError = draw("options", S.options, optionsData())
  else
    out.drawError = draw("table", S.table, tableData(flags, seen, own))
  end
  if alert then
    local ok, image = pcall(S.alert, speciesName(alert.species))
    if ok then out.alert, out.alertImage = true, image end
  end
  return out
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
function probe()
  if game.code ~= "BPPE" and game.code ~= "BPPP" then
    return false, "This pack is made for Pokémon Pinball: Ruby & Sapphire (USA or Europe). This ROM is " .. game.code .. "."
  end
  if mem.read(INFO.base + 7, 7) ~= "TREECKO" or mem.u16(AREAS + 2) ~= 9 or mem.u16(AREAS + 14) ~= 1 then
    return false, "This copy of the game isn't the one the pack was made for: it may be another revision, "
      .. "a translation or a romhack."
  end
  return true
end
