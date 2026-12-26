-- Dragon Ball Z: The Legacy of Goku companion (US, ALGE). Pages copy the game's pause menu
-- (Quests / Inventory / Attacks / Save / Options / Credits). Everything is read live from RAM;
-- see NOTES.md for the address table, the new-game gating and what was verified in the harness.
local data = pack.require("gamedata")
local G = data:forGame(game)

function probe()
  if not G then return false, data:unsupported(game) end
  return G:probe()
end

-- quest names in the game's own order (ROM 0x08542B44...); {byte offset from 0x03000038, bit}
local QUESTS = {
  { "Roshi's Magazines", 0, 3 }, { "Saved Lost Girl", 0, 5 }, { "Found Dino Egg", 0, 6 },
  { "Saved Old Man", 1, 3 }, { "Recovered Toy Boat", 2, 0 }, { "Flowers for Sue", 2, 2 },
  { "Returned Kitty", 2, 4 }, { "Defeated Raditz", 2, 7 }, { "Defeated Snake Queen", 3, 2 },
  { "Gathered Spirits", 3, 6 }, { "Ate Yemma's Fruit", 4, 1 }, { "Caught Bubbles", 4, 4 },
  { "Konked Gregory", 4, 5 }, { "Saved Lost Boy", 5, 1 }, { "Found Capsules", 5, 4 },
  { "Stopped Robbers", 6, 0 }, { "Defeated Nappa", 6, 2 }, { "Defeated Vegeta", 6, 4 },
  { "Saved Saplings", 6, 5 }, { "Namekian Artifacts", 6, 7 }, { "Defeated Recoome", 7, 1 },
  { "Defeated Burter", 7, 3 }, { "Defeated Jeice", 7, 5 }, { "Defeated Captain Ginyu", 7, 7 },
  { "Defeated Frieza", 8, 3 },
}
-- inventory: name (one / many), first and last byte of the item's range in `items` (0-based); count = sum
local ITEMS = {
  { "Flower", "Flowers", 0, 4 }, { "Stone", "Stones", 5, 10 }, { "Herb", "Herbs", 11, 13 },
  { "Tree", "Trees", 14, 17 }, { "Fruit", "Fruit", 18, 18 }, { "Senzu Bean", "Senzu Beans", 19, 19 },
  { "Repair Kit", "Repair Kits", 20, 20 }, { "Capsule", "Capsules", 21, 22 },
  { "Artifact", "Artifacts", 23, 25 }, { "Egg", "Eggs", 26, 26 }, { "Boat", "Boats", 27, 27 },
  { "Magazine", "Magazines", 28, 30 },
}
local ATTACKS = { "Ki Blast", "Kame Hame Ha", "Solar Flare" }
local TSPD = { "Low", "Medium", "High" }
local LEVEL_MAX = 25
local ROWS = 9

local function uget(ui, key, default)
  local n = tonumber(ui and ui[key])
  return n or default
end

local function clamp(v, a, b) if v < a then return a end if v > b then return b end return v end

local function bit(v, b) return math.floor(v / (2 ^ b)) % 2 == 1 end

local function fmt(n)
  return tostring(math.floor(n))
end

-- live player state, or nil while the game has not built it (boot, title, file select, intro text)
local function readState()
  local hpMax, hp, lv = G:ram("hpMax"), G:ram("hp"), G:ram("lvIdx")
  if hpMax < 1 or hpMax > 150000 or hp > hpMax or lv >= LEVEL_MAX then return nil end
  local exp = G:ram("exp")
  local frames = (G:ram("clockBase") + G:ram("clockFrames")) % 4294967296
  local secs = math.floor(frames / 60)
  local st = {
    hp = hp, hpMax = hpMax, ki = G:ram("ki"), kiMax = G:ram("kiMax"),
    level = lv + 1, exp = exp, attacks = G:ram("attacks"),
    optText = G:ram("optText"), optMusic = G:ram("optMusic"), optSfx = G:ram("optSfx"),
    time = string.format("%02d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60),
    quests = {}, items = {},
  }
  st.next = (lv < LEVEL_MAX - 1) and math.max(0, G:at("levelThr", lv + 1) - exp) or 0
  local flags = G:ram("questFlags")
  for _, q in ipairs(QUESTS) do
    if bit(flags[q[2] + 1], q[3]) then st.quests[#st.quests + 1] = q[1] end
  end
  local bag = G:ram("items")
  for _, it in ipairs(ITEMS) do
    local n = 0
    for k = it[3], it[4] do n = n + bag[k + 1] end
    if n > 0 then st.items[#st.items + 1] = { n, n == 1 and it[1] or it[2] } end
  end
  return st
end

-- what the game itself shows on a brand-new file (OPEN before the game is running)
local function defaults()
  return { hp = 105, hpMax = 105, ki = 100, kiMax = 100, level = 1, exp = 0, next = 350, attacks = 1,
           optText = 0, optMusic = 4, optSfx = 8, time = "00:00:00", quests = {}, items = {} }
end

function update(ui)
  ui = ui or {}
  local st = readState()
  if not st then
    if tostring(ui.openEarly) ~= "1" then return { waiting = true, ready = false } end
    st = defaults()
  end
  local out = { ready = true, waiting = false }

  local sel = clamp(uget(ui, "sel", 0), 0, 6)
  out.sel, out.orbY = tostring(sel), tostring(88 + 8 * sel)
  out.mLevel, out.mExp, out.mNext = fmt(st.level), fmt(st.exp), fmt(st.next)
  out.mHp, out.mKi, out.mTime = fmt(st.hp), fmt(st.ki), st.time

  local qtop = clamp(uget(ui, "qtop", 0), 0, math.max(0, #st.quests - ROWS))
  out.qtop = tostring(qtop)
  out.qEmpty = (#st.quests == 0)
  for i = 0, ROWS - 1 do out["q" .. i] = st.quests[qtop + i + 1] or "" end

  local itop = clamp(uget(ui, "itop", 0), 0, math.max(0, #st.items - ROWS))
  out.itop = tostring(itop)
  out.invEmpty = (#st.items == 0)
  for i = 0, ROWS - 1 do
    local it = st.items[itop + i + 1]
    out["n" .. i] = it and tostring(it[1]) or ""
    out["i" .. i] = it and it[2] or ""
  end

  for i = 0, 2 do out["a" .. i] = bit(st.attacks, i) and ATTACKS[i + 1] or "" end

  local ssel = clamp(uget(ui, "saveSel", 0), 0, 2)
  out.saveSel, out.saveOrbY = tostring(ssel), tostring(ssel == 2 and 136 or 104 + 8 * ssel)
  out.saveMsg = uget(ui, "saveMsg", 0) == 1

  local osel = clamp(uget(ui, "osel", 0), 0, 3)
  out.osel, out.oOrbY = tostring(osel), tostring(88 + 16 * osel)
  out.tspd = TSPD[clamp(st.optText, 0, 2) + 1]
  out.mvol = string.format("%02d", clamp(st.optMusic, 0, 8))
  out.svol = string.format("%02d", clamp(st.optSfx, 0, 8))
  return out
end

actions = {}

local MAIN_PAGES = { "quests", "inventory", "attacks", "save", "options", "credits" }

function actions.mainRow(i)
  i = tonumber(i) or 0
  local r = { set = { sel = tostring(i) } }
  if MAIN_PAGES[i + 1] then r.navigate = MAIN_PAGES[i + 1] end
  return r
end

-- scrolling lists: tap the top or bottom of the list to move three rows; `key` is the ui key (qtop / itop)
local function count(kind)
  local st = readState() or defaults()
  return kind == "q" and #st.quests or #st.items
end

function actions.qScroll(qtop, d)
  local t = (tonumber(qtop) or 0) + (tonumber(d) or 0) * 3
  return { set = { qtop = tostring(clamp(t, 0, math.max(0, count("q") - ROWS))) } }
end

function actions.iScroll(itop, d)
  local t = (tonumber(itop) or 0) + (tonumber(d) or 0) * 3
  return { set = { itop = tostring(clamp(t, 0, math.max(0, count("i") - ROWS))) } }
end

-- The game's Save page writes the cartridge save; a companion cannot, so it only says so (nothing is faked).
function actions.saveRow(i)
  i = tonumber(i) or 0
  if i < 2 then return { set = { saveSel = tostring(i), saveMsg = "1" } } end
  return { set = { saveSel = "2", saveMsg = "0" }, navigate = "main" }
end

function actions.saveDone()
  return { set = { saveMsg = "0" }, navigate = "main" }
end

-- args: row, then the current row selection ({osel} placeholder; actions get no ui table).
-- The first tap selects a row, a tap on the selected row cycles it and writes the game's own option byte.
function actions.optRow(i, osel)
  i, osel = tonumber(i) or 0, tonumber(osel) or 0
  local r = { set = { osel = tostring(i) } }
  if i ~= osel then return r end
  if i == 3 then r.navigate = "main"; return r end
  local st = readState()
  if not st then return r end -- game not running: nothing to write
  if i == 0 then mem.write8(G:addr("optText"), (st.optText + 1) % 3)
  elseif i == 1 then mem.write8(G:addr("optMusic"), (st.optMusic + 1) % 9)
  else mem.write8(G:addr("optSfx"), (st.optSfx + 1) % 9) end
  return r
end
