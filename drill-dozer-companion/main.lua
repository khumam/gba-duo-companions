-- Drill Dozer (USA, V49E) companion: the Red Dozer Trailer's Equipment, Treasures and Map.
-- Addresses found with a headless mGBA run on the ROM and the player's save (2026-12-01); NOTES.md says how each was
-- proven. The loaded file sits in EWRAM at FILE, laid out like one save slot.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local INGAME  = 0x03003D52   -- 1 once a file is being played (0 on the title and file select)
local MODE    = 0x03006ADD   -- 2 in the trailer, 1 in a stage
local FILE    = 0x02034614   -- the file being played (the Equipment / Treasures screens read it)
local BIT     = FILE + 0x27  -- drill bit: 0 Normal, 1 Hard Bit, 2 Mega Bit
local TANKS   = FILE + 0x28  -- energy tanks: max energy = 100 + 100 x tanks
local SECRET  = FILE + 0x4B  -- secret / bonus areas cleared, one bit each (assumed order: the game's area order)
local CLEARED = FILE + 0x4C  -- main stages cleared, one bit each (18, assumed order: the game's area order)
local TREAS   = FILE + 0x54  -- treasures found, bit 0 = No. 01 (31 bits)
local CHIPS   = FILE + 0x5C  -- low 16 bits; the upper half is something else
local ENERGY  = FILE + 0xA8  -- u16, current energy

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local TREASURES = 0x083E75D0   -- 20 bytes per treasure: name ptr, text ptr, picture 64x64 tiles, palette, number
local N_TREAS   = 31
local STAGES    = 0x08376E9C   -- stage names, one after another, 0xFF ends each (24: 18 stages + 6 secret areas)
local N_STAGES  = 24
local LABELS    = 0x0831F474   -- pointers: drill bits 0-2, drill types 3-5, gears 6-8
local OBJPAL0   = 0x0831BB04   -- the Equipment icons' palette
local JILL, JILL_PAL = 0x0831BD84, 0x0831BB64   -- Jill on the Equipment screen, 64x64
local ICON = { bit = 0x083197E4, kind = 0x083198E4, gear = 0x083199E4, energy = 0x08319AE4, chips = 0x08319BE4 }

-- ---- text: space 00, A BB .. Z D4, a D5 .. z EE, digits A1 + n, FE line break, FF end ------------------------------
local PUNCT = { [0xAB] = "!", [0xAC] = ".", [0xAD] = ".", [0xAE] = "-", [0xB4] = "'", [0xB8] = ",", [0xB5] = "?" }
local function readText(a, max)
  local out = {}
  for i = 0, (max or 80) - 1 do
    local b = mem.u8(a + i)
    if b == 0xFF then break end
    if b == 0 or b == 0xFE then out[#out + 1] = " "
    elseif b >= 0xBB and b <= 0xD4 then out[#out + 1] = string.char(65 + b - 0xBB)
    elseif b >= 0xD5 and b <= 0xEE then out[#out + 1] = string.char(97 + b - 0xD5)
    elseif b >= 0xA1 and b <= 0xAA then out[#out + 1] = tostring(b - 0xA1)
    elseif PUNCT[b] then out[#out + 1] = PUNCT[b] end
  end
  return (table.concat(out):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function decode(tiles, pal, w, h)
  local ok, img = pcall(gfx.decode, { tiles = tiles, palette = pal, width = w, height = h })
  return ok and img or nil
end

local cache = {}
local function label(i)
  local k = "l" .. i
  if not cache[k] then cache[k] = readText(mem.u32(LABELS + 4 * i), 16) end
  return cache[k]
end

local stageCache
local function stageNames()
  if stageCache then return stageCache end
  local t, a = {}, STAGES
  for i = 1, N_STAGES do
    local s = readText(a, 60)
    t[i] = s
    for j = 0, 80 do if mem.u8(a + j) == 0xFF then a = a + j + 1; break end end
  end
  stageCache = t
  return t
end

local function treasure(i)   -- i from 1
  local k = "t" .. i
  if cache[k] then return cache[k] end
  local r = TREASURES + 20 * (i - 1)
  local t = { name = readText(mem.u32(r), 24), text = readText(mem.u32(r + 4), 90), tiles = mem.u32(r + 8), pal = mem.u32(r + 12) }
  cache[k] = t
  return t
end

local function bits(v, n) local c = 0 for i = 0, n - 1 do if (v >> i) & 1 == 1 then c = c + 1 end end return c end

-- ---- alerts: a treasure found or a stage cleared (ignored on the first tick and when many change at once) ----------
local lastT, lastC, alert, alertTicks = nil, nil, nil, 0
local function watch(tv, cv)
  if lastT and tv ~= lastT then
    local new = tv & ~lastT
    if new ~= 0 and bits(new, 32) <= 2 then
      for i = 0, N_TREAS - 1 do
        if (new >> i) & 1 == 1 then alert = { text = "Treasure found: " .. treasure(i + 1).name, page = "treasures", id = i + 1 } end
      end
      alertTicks = 24
    end
  elseif lastC and cv ~= lastC and bits(cv & ~lastC, 32) <= 2 then
    alert = { text = "Stage cleared!", page = "map" }
    alertTicks = 24
  end
  lastT, lastC = tv, cv
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- pages -------------------------------------------------------------------------------------------------------
local function equipPage(ui, out, tv, cv)
  local b = mem.u8(BIT)
  local tanks = mem.u8(TANKS)
  local maxE = 100 + 100 * tanks
  local e = math.min(mem.u16(ENERGY), maxE)
  out.jill = decode(JILL, JILL_PAL, 64, 64)
  out.icons = {}
  for k, a in pairs(ICON) do out.icons[k] = decode(a, OBJPAL0, 16, 16) end
  out.bitName = label(math.min(b, 2))
  local bitsRow = {}
  for i = 0, 2 do bitsRow[#bitsRow + 1] = { name = label(i), on = (i == b), got = (i <= b) } end
  out.bits = bitsRow
  out.energy = e .. "/" .. maxE
  out.energyPct = maxE > 0 and e / maxE or 0
  local pips = {}
  for i = 1, 6 do pips[#pips + 1] = { on = i <= tanks } end
  out.tanks, out.tankPips = tanks, pips
  -- chips are the low 16 bits; the bits above hold something else (a new file reads 0x2CA100AA, 24 bits was wrong)
  out.chips = string.format("%05d", math.min(mem.u16(CHIPS), 99999))
  out.treasN = bits(tv, N_TREAS)
  out.stageN = bits(cv, 18)
  out.secretN = bits(mem.u8(SECRET), 6)
  local info = ui.info or "bit"
  out.infoBit, out.infoEnergy, out.infoChips = info == "bit", info == "energy", info == "chips"
  out.onBit, out.onEnergy, out.onChips = out.infoBit, out.infoEnergy, out.infoChips
end

local function treasuresPage(ui, out, tv)
  local want = tonumber(ui.treasure) or 1
  local rows, sel = {}, nil
  for i = 1, N_TREAS do
    local got = (tv >> (i - 1)) & 1 == 1
    local t = treasure(i)
    local row = { i = i, no = string.format("%02d", i), got = got, missing = not got, on = (i == want),
                  pic = got and decode(t.tiles, t.pal, 64, 64) or nil }   -- no picture until found (no spoilers)
    rows[#rows + 1] = row
    if i == want then sel = row end
  end
  sel = sel or rows[1]
  local t = treasure(sel.i)
  out.treasures = rows
  out.tsel = { no = sel.no, pic = sel.pic, got = sel.got, missing = not sel.got,
               name = sel.got and t.name or "???????????",
               text = sel.got and t.text or "You haven't found this treasure yet!" }
  out.treasN = bits(tv, N_TREAS)
end

local function mapPage(ui, out, cv)
  local names = stageNames()
  local secret = mem.u8(SECRET)
  local want = tonumber(ui.stage) or 1
  local rows, main, sec, sel = {}, 0, 0, nil
  for i = 1, N_STAGES do
    local full = names[i] or ""
    local isSecret = full:find("Secret") ~= nil or full:find("Bonus") ~= nil
    local done
    if isSecret then done = (secret >> sec) & 1 == 1; sec = sec + 1
    else done = (cv >> main) & 1 == 1; main = main + 1 end
    local area, place = full:match("^(.-Area%s*[%d%-]*)%s+(.*)$")
    if not area then area, place = full:match("^(Red Dozers')%s+(.*)$") end
    area = area or ""; place = place or full
    if isSecret then area = full:match("^(Area%s*%d+)") or area; place = full:match("Area%s+(%S+%s*%S*)$") or place end
    local row = { i = i, area = area, place = place, done = done, todo = not done, secret = isSecret,
                  on = (i == want), odd = (i % 2 == 0) }
    rows[#rows + 1] = row
    if row.on then sel = row end
  end
  out.stages = rows
  out.ssel = sel or rows[1]
  out.stageN, out.secretN = bits(cv, 18), bits(secret, 6)
end

local started = false

-- ---- update ------------------------------------------------------------------------------------------------------
local function baseUpdate(ui)
  -- A new game has no file in RAM until its first save (INGAME stays 0, the block stays zero): the scene counter
  -- (MODE) leaves 0 once the intro starts, which a Continue never needs. Latch it: the pages open without a save.
  if mem.u8(MODE) ~= 0 then started = true end
  if mem.u8(INGAME) ~= 1 and not started then lastT, lastC = nil, nil; return { waiting = true, ready = false } end
  local tv, cv = mem.u32(TREAS) & 0x7FFFFFFF, mem.u32(CLEARED) & 0x3FFFF
  watch(tv, cv)
  local out = { waiting = false, ready = true }
  out.where = mem.u8(MODE) == 2 and "Red Dozer Trailer" or "On a mission"
  out.alertText = alert and alert.text or ""
  out.alertTreasure, out.alertMap = alert ~= nil and alert.page == "treasures", alert ~= nil and alert.page == "map"
  out.alertId = alert and alert.id or 1
  local page = ui.page or "equip"
  if page == "equip" then equipPage(ui, out, tv, cv)
  elseif page == "treasures" then treasuresPage(ui, out, tv)
  elseif page == "map" then mapPage(ui, out, cv) end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then r["nav_" .. (ui.page or "equip")] = true end
  return r
end

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  if mem.read(0x080000AC, 4) ~= "V49E" then
    return false, "This pack is made for Drill Dozer (USA). This ROM is " .. tostring(game and game.code) .. "."
  end
  if readText(mem.u32(TREASURES), 16) ~= "Red Diamond" or readText(mem.u32(LABELS + 8), 12) ~= "Mega Bit" then
    return false, "This copy of Drill Dozer isn't one the pack was made for: it may be a translation or a romhack."
  end
  return true
end

-- ---- OPEN on the waiting screen ----------------------------------------------------------------------------------
do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.waiting and ui and tostring(ui.openEarly) == "1" then
      out.waiting, out.ready, out.notReady = false, true, true
    end
    return out
  end
end
