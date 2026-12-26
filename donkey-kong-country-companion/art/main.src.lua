-- Donkey Kong Country (GBA, USA "A5NE"). Addresses and how they were found: NOTES.md.
local TIME, NAME, LIVES = 0x03000FC0, 0x03000FC4, 0x03000FC8
local BANANAS = 0x03000FDC
local INGAME = 0x03001018  -- non-zero once a game is loaded
local BONUS = 0x0300101C   -- bit list: one bit per bonus room found
local STATE = 0x03001036   -- 2 bits per level slot (world * 7 + position); 1 = not finished yet
local PHOTOS_AT = 0x03001174
local KONG = 0x030011FC    -- one bit per level: all four letters collected
local MAPNAME = 0x030064F0 -- the name on the world map's banner, cleared inside a level

local WORLDS = {
  "Kongo Jungle", "Monkey Mines", "Vine Valley", "Gorilla Glacier", "Kremkroc Industries Inc.", "Chimp Caverns",
}
-- per world, in the game's Level Stats order: name, then the bits of its bonus rooms
local LEVELS = {
  { { "Jungle Hijinxs", 8, 9 }, { "Ropey Rampage", 10, 11 }, { "Reptile Rumble", 12, 13, 14 }, { "Coral Capers" },
    { "Barrel Cannon Canyon", 15, 16 } },
  { { "Winky's Walkway", 17 }, { "Mine Cart Carnage" }, { "Bouncy Bonanza", 18, 19, 20 },
    { "Stop & Go Station", 21, 22 }, { "Millstone Mayhem", 23, 24, 25 } },
  { { "Vulture Culture", 26, 27, 28 }, { "Tree Top Town", 29, 30 }, { "Forest Frenzy", 31, 32 },
    { "Orang-Utan Gang", 35, 36, 37, 38, 39 }, { "Clam City" }, { "Temple Tempest", 33, 34 } },
  { { "Snow Barrel Blast", 40, 41, 42 }, { "Slipslide Ride", 43, 44, 45 }, { "Croctopus Chase" },
    { "Ice Age Alley", 46, 47 }, { "Rope Bridge Rumble", 50, 51 }, { "Torchlight Trouble", 48, 49 } },
  { { "Oil Drum Alley", 52, 53, 54, 77 }, { "Trick Track Trek", 55, 56, 57 }, { "Poison Pond" },
    { "Elevator Antics", 58, 59, 60 }, { "Blackout Basement", 64, 65 }, { "Mine Cart Madness", 61, 62, 63 } },
  { { "Tanked Up Trouble", 66 }, { "Manic Mincers", 67, 68, 69 }, { "Misty Mine", 70, 71 },
    { "Loopy Lights", 72, 73 }, { "Platform Perils", 74, 75 } },
}
local TOTAL_LEVELS, TOTAL_BONUS = 0, 0
for w, list in ipairs(LEVELS) do
  for j, l in ipairs(list) do
    l.world, l.slot, l.kong = w, (w - 1) * 7 + j - 1, TOTAL_LEVELS
    l.id = TOTAL_LEVELS
    TOTAL_LEVELS = TOTAL_LEVELS + 1
    TOTAL_BONUS = TOTAL_BONUS + #l - 1
  end
end
local BY_ID, BY_NAME = {}, {}
for _, list in ipairs(LEVELS) do
  for _, l in ipairs(list) do BY_ID[l.id], BY_NAME[l[1]] = l, l end
end
local WORLD_BY_NAME = {}
for w, n in ipairs(WORLDS) do WORLD_BY_NAME[n] = w end

--PHOTOS--

local AP = 2.168
local view = { world = 1, level = nil, pick = nil, page = 1, photo = nil, note = "" }
local cur = { level = nil, world = 1, name = "Kongo Jungle" }

local function bit(base, i) return (mem.u8(base + (i >> 3)) >> (i & 7)) & 1 == 1 end
local function finished(l) return (mem.u8(STATE + (l.slot >> 2)) >> ((l.slot & 3) * 2)) & 3 ~= 1 end
local function found(l)
  local n = 0
  for k = 2, #l do if bit(BONUS, l[k]) then n = n + 1 end end
  return n, #l - 1
end

-- INGAME is 0 on the title and on the file select (which already holds a slot's time, name and lives)
local function playing()
  return mem.u8(INGAME) ~= 0 and mem.u8(LIVES) <= 99 and mem.u32(TIME) > 0
end

local function track()
  local s = mem.read(MAPNAME, 26):match("^%Z*")
  if BY_NAME[s] then
    if cur.level ~= BY_NAME[s] then view.world = BY_NAME[s].world end
    cur.level, cur.world, cur.name = BY_NAME[s], BY_NAME[s].world, s
  elseif WORLD_BY_NAME[s] then
    cur.level, cur.world, cur.name = nil, WORLD_BY_NAME[s], s
  end
end

local function seenWorld(w)
  if w == cur.world then return true end
  for _, l in ipairs(LEVELS[w]) do if finished(l) then return true end end
  return false
end

-- a level's name shows once the game would show it (finished) or while you're at it on the map
local function known(l) return finished(l) or l == cur.level end

-- puzzle pieces still missing (six booleans), and how many are there
local function missing(p)
  local m, have = {}, 0
  for i = 0, 5 do
    local got = p.pieces ~= nil and bit(PHOTOS_AT, p.pieces + i)
    if got then have = have + 1 end
    m[i] = p.pieces ~= nil and not got
  end
  return m, have
end

local function complete(p)
  if p.pieces then return select(2, missing(p)) == 6 end
  return nil
end

local function unlocked(p)
  if p.pieces then return select(2, missing(p)) > 0 end
  if #p.any > 0 then
    for _, b in ipairs(p.any) do if bit(PHOTOS_AT, b) then return true end end
    return false
  end
  if #p.all == 0 then return false end
  for _, b in ipairs(p.all) do if not bit(PHOTOS_AT, b) then return false end end
  return true
end

local function px(v) return string.format("%.2fpx", v * AP) end

actions = {}
function actions.world(d)
  for _ = 1, #WORLDS do
    view.world = (view.world - 1 + tonumber(d)) % #WORLDS + 1
    if seenWorld(view.world) then break end
  end
end
function actions.openWorld(w)
  w = tonumber(w)
  if not seenWorld(w) then return end
  view.world = w
  return { navigate = "levels" }
end
function actions.openCurrent()
  view.world = cur.world
  return { navigate = "levels" }
end
function actions.pickLevel(id)
  local l = BY_ID[tonumber(id)]
  if l and known(l) then view.pick = l end
end
function actions.turn(d) view.page = (view.page - 1 + tonumber(d)) % #PAGES + 1 end
function actions.openPhoto(n)
  for _, p in ipairs(PAGES[view.page]) do
    if p.n == tonumber(n) and unlocked(p) then view.photo = p end
  end
end
function actions.closePop() view.pick, view.photo = nil, nil end
function actions.maxLives()
  if not playing() then return end
  if mem.u8(LIVES) >= 9 then view.note = "You already have 9 or more" return end
  local ok, why = mem.write8(LIVES, 9)
  view.note = ok and "9 lives ready" or "Turn on Game Changes first"
end

local function levelRows()
  local rows = {}
  for _, l in ipairs(LEVELS[view.world]) do
    local n, max = found(l)
    local row = { id = l.id, name = "????????????", bonus = "?/?", kong = "???", here = l == cur.level }
    if known(l) then
      row.name, row.bonus = l[1], max > 0 and n .. "/" .. max or "-"
      row.kong = bit(KONG, l.kong) and "Yes" or "No"
      row.perfect = finished(l) and bit(KONG, l.kong) and n == max
    end
    rows[#rows + 1] = row
  end
  return rows
end

local function status(out)
  local l = cur.level
  out.banner = cur.name
  local bananas = math.min(mem.u16(BANANAS), 999)
  out.bananas, out.bananaW = tostring(bananas), px(37 * math.min(bananas, 100) / 100)
  local all, n, max = false, 0, 0
  if l then
    all = bit(KONG, l.kong)
    n, max = found(l)
    out.kongText = all and "All letters" or "Not all yet"
    out.bonusLabel = "Bonus"
  else
    local got = 0
    for _, x in ipairs(LEVELS[cur.world]) do
      if bit(KONG, x.kong) then got = got + 1 end
      local a, b = found(x)
      n, max = n + a, max + b
    end
    all = got == #LEVELS[cur.world]
    out.kongText = "KONG " .. got .. "/" .. #LEVELS[cur.world]
    out.bonusLabel = "Bonus"
  end
  out.bonus = max > 0 and n .. "/" .. max or "-"
  for i = 0, 3 do out["k" .. i], out["n" .. i] = all, not all end
end

local function totals()
  local levels, bonus, kong = 0, 0, 0
  local worlds = {}
  for w, list in ipairs(LEVELS) do
    local done = 0
    for _, l in ipairs(list) do
      if finished(l) then done = done + 1 end
      if bit(KONG, l.kong) then kong = kong + 1 end
      bonus = bonus + (found(l))
    end
    levels = levels + done
    local seen = seenWorld(w)
    worlds[w] = { w = w, name = seen and WORLDS[w] or "?????????", done = seen and (done .. "/" .. #list) or "--",
      here = w == cur.world }
  end
  return levels, bonus, kong, worlds
end

function update(ui)
  if not playing() then
    cur.level, cur.world, cur.name = nil, 1, "Kongo Jungle"
    return { waiting = true, ready = false }
  end
  track()
  local page = ui.page or "status"
  if page ~= view.page_ then view.page_, view.pick, view.photo, view.note = page, nil, nil, "" end
  if ui.pvWorld then view.world = tonumber(ui.pvWorld) end
  if ui.pvPage then view.page = tonumber(ui.pvPage) end
  if ui.pvLevel then view.pick = BY_ID[tonumber(ui.pvLevel)] end
  if ui.pvPhoto then actions.openPhoto(ui.pvPhoto) end

  local levels, bonus, kong, worlds = totals()
  local minutes = mem.u32(TIME) // 3600
  local out = { waiting = false, ready = true, lives = "Lives x" .. mem.u8(LIVES), livesNow = "x" .. mem.u8(LIVES),
    footer = string.format("%02d:%02d  %d/%d  %s", minutes // 60, minutes % 60, levels, TOTAL_LEVELS,
      mem.read(NAME, 3):match("^%Z*")) }

  if page == "status" then
    status(out)
  elseif page == "levels" then
    local seen = 0
    for w = 1, #WORLDS do if seenWorld(w) then seen = seen + 1 end end
    out.worldName, out.canTurn, out.rows = WORLDS[view.world], seen > 1, levelRows()
    local l = view.pick
    if l then
      local n, max = found(l)
      out.popOn, out.popName, out.popWorld = true, l[1], WORLDS[l.world]
      out.popBonus, out.popKong = max > 0 and n .. "/" .. max or "-", bit(KONG, l.kong) and "Yes" or "No"
      out.popState = finished(l) and "Level finished" or "Not finished yet"
    end
  elseif page == "island" then
    out.worlds = worlds
    out.totalLevels = levels .. "/" .. TOTAL_LEVELS
    out.totalBonus = bonus .. "/" .. TOTAL_BONUS
    out.totalKong = kong .. "/" .. TOTAL_LEVELS
  elseif page == "scrap" then
    local got, total = 0, 0
    for _, pg in ipairs(PAGES) do
      for _, p in ipairs(pg) do
        total = total + 1
        if complete(p) or (not p.pieces and unlocked(p)) then got = got + 1 end
      end
    end
    out.found, out.pageText, out.canTurn = got .. "/" .. total, view.page .. "/" .. #PAGES, true
    out.photos = {}
    for i, p in ipairs(PAGES[view.page]) do
      out.photos[i] = { n = p.n, x = px(p.x), y = px(p.y), w = px(p.w), h = px(p.h),
        src = string.format("asset:photo/%s%02d.png", unlocked(p) and "t" or "h", p.n) }
      if p.pieces and unlocked(p) then
        for k, v in pairs((missing(p))) do out.photos[i]["m" .. k] = v end
      end
    end
    local p = view.photo
    if p then
      out.popPhoto = string.format("asset:photo/%02d.png", p.n)
      out.popW, out.popH = px(p.fw), px(p.fh)
      out.popX, out.popY = px((248 - p.fw) // 2), px((216 - p.fh) // 2)
      for k, v in pairs((missing(p))) do out["pm" .. k] = v end
    end
  elseif page == "set" then
    out.note = view.note
  end
  return out
end
