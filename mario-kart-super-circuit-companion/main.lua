-- Mario Kart: Super Circuit (USA, AMKE) companion: Choose a Game / Character / Cup / Track, Time Trial records, race HUD.
-- Addresses found with a headless mGBA run on the ROM and a new game (no save exists for this game); NOTES.md says how
-- each was proven. Faces, cup icons come from the ROM at run time (LZ77 OBJ tiles).

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local SCENE   = 0x03000019   -- 0 on logo / title, 4 in the Choose a Game ... Choose a Character menus, 1 in the cup menu and race
local MODE    = 0x03000010   -- 0 Mario GP, 1 Time Trial, 2 Quick Run
local CC      = 0x03000014   -- 0 50cc, 1 100cc, 2 150cc
local CHAR    = 0x03000038   -- 0 Mario 1 Luigi 2 Peach 3 Toad 4 Yoshi 5 DK 6 Wario 7 Bowser (255 before the pick)
local COURSE  = 0x03000008   -- course id in a race: cup * 4 + race (Mushroom 0-3, Flower 4-7, ...)
local CUPID   = 0x0300001D   -- cup in a race
local FRAME   = 0x030023A0   -- u16, frames since the race loaded; the HUD clock starts at frame 285
local RANK    = 0x030023C0   -- player's place in the race, 0 = 1st
local COINS   = 0x03003D10
local QR_LAPS, QR_ITEMS, QR_COINS = 0x03002C6E, 0x03002C70, 0x03002C72   -- Quick Run settings screen (u16: laps 0 = 3, 1 = 5; items / coins 1 = OFF)
local TROPHY  = 0x02032BA8   -- 30 bytes, (cup * 3 + cc): 0 gold 1 silver 2 bronze, 0xFF none; cups 0-4 = GP, 5-9 = Extra
local RANKT   = 0x02032BC6   -- 30 bytes, same index: 0 .. 7 = 3 star .. E, 8 none
local RECORDS = 0x02032BE4   -- 40 courses x 0x20: five (u16 tag, u16 centiseconds) then the best lap at +20
local START_FRAME = 285

-- ---- ROM art -----------------------------------------------------------------------------------------------------
local FACES = {   -- LZ77 32x32 face (OBJ tiles) and its palette
  { "MARIO",  0x0807E274, 0x0807E228 }, { "LUIGI", 0x0807F0FC, 0x0807EF30 }, { "PEACH", 0x0807FABC, 0x0807FA70 },
  { "TOAD",   0x08080B04, 0x0808092C }, { "YOSHI", 0x08081510, 0x080814C4 }, { "DK",    0x08082538, 0x080824EC },
  { "WARIO",  0x080833C0, 0x08083374 }, { "BOWSER", 0x08084380, 0x08084334 } }
local FULL = { "MARIO", "LUIGI", "PEACH", "TOAD", "YOSHI", "DONKEY KONG JR.", "WARIO", "BOWSER" }
local CUP_BLOCK, CUP_PAL = 0x080B7720, 0x080B75C0   -- five 32x32 icons (Mushroom, Flower, Lightning, Star, Special), palettes 0x20 apart

local CUPS = {
  { "MUSHROOM CUP",   { "PEACH CIRCUIT", "SHY GUY BEACH", "RIVERSIDE PARK", "BOWSER CASTLE 1" } },
  { "FLOWER CUP",     { "MARIO CIRCUIT", "BOO LAKE", "CHEESE LAND", "BOWSER CASTLE 2" } },
  { "LIGHTNING CUP",  { "LUIGI CIRCUIT", "SKY GARDEN", "CHEEP-CHEEP ISLAND", "SUNSET WILDS" } },
  { "STAR CUP",       { "SNOW LAND", "RIBBON ROAD", "YOSHI DESERT", "BOWSER CASTLE 3" } },
  { "SPECIAL CUP",    { "LAKESIDE PARK", "BROKEN PIER", "BOWSER CASTLE 4", "RAINBOW ROAD" } } }
local EXTRA = {
  { "MUSHROOM CUP",   { "MARIO CIRCUIT 1", "DONUT PLAINS 1", "GHOST VALLEY 1", "BOWSER CASTLE 1" } },
  { "FLOWER CUP",     { "MARIO CIRCUIT 2", "CHOCO ISLAND 1", "GHOST VALLEY 2", "DONUT PLAINS 2" } },
  { "LIGHTNING CUP",  { "BOWSER CASTLE 2", "MARIO CIRCUIT 3", "KOOPA BEACH 1", "CHOCO ISLAND 2" } },
  { "STAR CUP",       { "GHOST VALLEY 3", "VANILLA LAKE 1", "BOWSER CASTLE 3", "MARIO CIRCUIT 4" } },
  { "SPECIAL CUP",    { "DONUT PLAINS 3", "KOOPA BEACH 2", "GHOST VALLEY 4", "VANILLA LAKE 2" } } }
local MODES = { "MARIO GP", "TIME TRIAL", "QUICK RUN" }
local CCN = { "50CC", "100CC", "150CC" }
local TROPHIES = { [0] = "GOLD", "SILVER", "BRONZE" }
local RANKS = { [0] = "3 STAR", "2 STAR", "1 STAR", "A", "B", "C", "D", "E" }

local cache = {}
local function face(i)
  local k = "f" .. i
  if cache[k] == nil then
    local f = FACES[i + 1]
    local ok, img = pcall(gfx.decode, { tiles = f[2], palette = f[3], width = 32, height = 32, lz77 = true })
    cache[k] = ok and img or false
  end
  return cache[k] or nil
end
local cupData
local function cupIcon(i)   -- i 0..4
  local k = "c" .. i
  if cache[k] == nil then
    local ok, img = pcall(function()
      cupData = cupData or lz77(CUP_BLOCK)
      return gfx.decode({ tiles = cupData:sub(i * 512 + 1, i * 512 + 512), palette = CUP_PAL + 0x20 * i, width = 32, height = 32 })
    end)
    cache[k] = ok and img or false
  end
  return cache[k] or nil
end

local function ordinal(n) return n .. ((n == 1 and "ST") or (n == 2 and "ND") or (n == 3 and "RD") or "TH") end
local function clock(cs)
  if cs <= 0 or cs >= 60000 then return "--" end
  return string.format("%d'%02d\"%02d", cs // 6000, (cs // 100) % 60, cs % 100)
end

-- ---- state ---------------------------------------------------------------------------------------------------------
local lastFrame, racing = nil, false
local function recSane() local cs = mem.u16(RECORDS + 2); return cs > 0 and cs < 36000 end

local function baseUpdate(ui)
  local scene = mem.u8(SCENE)
  if scene == 0 or not recSane() then lastFrame = nil; racing = false; return { waiting = true, ready = false } end
  local out = { waiting = false, ready = true }
  local mode, cc, ch = mem.u8(MODE), mem.u8(CC), mem.u8(CHAR)
  if mode > 2 then mode = 0 end
  if cc > 2 then cc = 0 end
  local frame = mem.u16(FRAME)
  racing = scene == 1 and frame > 0 and (lastFrame == nil or frame ~= lastFrame)
  lastFrame = frame
  local picked = ch <= 7
  out.mode, out.modeName, out.ccName = mode, MODES[mode + 1], CCN[cc + 1]
  out.isGp, out.isTt, out.isQr = mode == 0, mode == 1, mode == 2
  for i = 0, 2 do out["cc" .. i] = (i == cc) end
  out.charName = picked and FULL[ch + 1] or "NO RACER YET"
  out.face = picked and face(ch) or face(0)
  out.curName = picked and FULL[ch + 1] or ""
  local extra = tostring(ui.extra) == "1"
  out.extra, out.extraNext = extra, extra and "0" or "1"
  local cupId = mem.u8(CUPID); if cupId > 4 then cupId = 0 end
  local cid = mem.u8(COURSE)
  local set = (extra and EXTRA or CUPS)
  local courseCup = CUPS[(cid // 4) % 5 + 1]
  out.cupName = racing and CUPS[cupId + 1][1] or "READY TO RACE"
  out.courseName = racing and courseCup[2][cid % 4 + 1] or CCN[cc + 1]

  local page = ui.page or "start"
  if page == "racers" then
    local want = tonumber(ui.racer) or (picked and ch or 0)
    local rows = {}
    for i = 0, 7 do rows[#rows + 1] = { i = i, img = face(i), on = i == want, cur = picked and i == ch } end
    out.racers = rows
    out.rsel = { img = face(want), name = FULL[want + 1], sub = (picked and want == ch) and "YOUR RACER" or "TAP TO LOOK" }
  elseif page == "cups" then
    local ccSel = tonumber(ui.ccSel) or cc
    if ccSel < 0 or ccSel > 2 then ccSel = cc end
    for i = 0, 2 do out["cc" .. i] = (i == ccSel) end
    out.ccName = CCN[ccSel + 1]
    local base = extra and 5 or 0
    local want = tonumber(ui.cup) or 0
    local rows, sel = {}, nil
    local locked = false
    for i = 0, 3 do if mem.u8(TROPHY + (base + i) * 3 + ccSel) == 0xFF then locked = true end end
    for i = 0, 4 do
      local idx = (base + i) * 3 + ccSel
      local t, r = mem.u8(TROPHY + idx), mem.u8(RANKT + idx)
      local lock = (i == 4) and locked
      local row = { i = i, name = set[i + 1][1], img = (i < 4) and cupIcon(i) or nil, known = i < 4, special = i == 4,
                    on = i == want, lock = lock,
                    trophy = lock and "LOCKED" or (TROPHIES[t] or "--"),
                    rank = (r <= 7 and RANKS[r]) and ("RANK " .. RANKS[r]) or "",
                    courses = {} }
      for c = 1, 4 do row.courses[c] = { name = set[i + 1][2][c] } end
      rows[#rows + 1] = row
      if i == want then sel = row end
    end
    out.cups = rows
    out.csel = sel or rows[1]
  elseif page == "records" then
    local want = tonumber(ui.recCup) or 0
    local strips, rows = {}, {}
    local base = extra and 20 or 0
    for i = 0, 4 do strips[#strips + 1] = { i = i, img = (i < 4) and cupIcon(i) or nil, known = i < 4, special = i == 4, on = i == want } end
    for c = 0, 3 do
      local a = RECORDS + (base + want * 4 + c) * 0x20
      rows[#rows + 1] = { name = set[want + 1][2][c + 1], best = clock(mem.u16(a + 2)), lap = clock(mem.u16(a + 22)), odd = c % 2 == 1 }
    end
    out.recCups, out.recRows = strips, rows
    out.recSet = extra and "EXTRA CUPS" or "GRAND PRIX"
  elseif page == "race" then
    out.cupName = racing and CUPS[cupId + 1][1] or "NOT RACING"
    if racing then
      out.pos = ordinal(mem.u8(RANK) + 1)
      local lb = mem.u8(0x03003DC9) - 0x7F   -- 1..3 laps, 4 = finished (read-only, see NOTES)
      out.posSub = lb >= 4 and "FINISHED" or ("LAP " .. math.max(1, lb) .. " OF 3")
      out.time = clock(math.max(0, frame - START_FRAME) * 100 // 60)
      if math.max(0, frame - START_FRAME) == 0 then out.time = "0'00\"00" end
      out.coins = tostring(mem.u8(COINS))
      out.raceSub = "RACE " .. (cid % 4 + 1) .. " OF 4"
    else
      out.pos, out.posSub, out.time, out.coins, out.raceSub = "--", "START A RACE", "0'00\"00", "0", ""
      out.courseName = "WAITING FOR A RACE"
    end
  elseif page == "settings" then
    local laps, items, coins = mem.u16(QR_LAPS), mem.u16(QR_ITEMS), mem.u16(QR_COINS)
    out.setLaps0, out.setLaps1 = laps == 0, laps ~= 0
    out.setItems0, out.setItems1 = items == 0, items ~= 0
    out.setCoins0, out.setCoins1 = coins == 0, coins ~= 0
    out.msg = tostring(ui.msg or "Quick Run changes show on the game's SELECT screen")
  end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then r["nav_" .. (ui.page or "start")] = true end
  if type(r) == "table" and r.waiting and ui and tostring(ui.openEarly) == "1" then r.waiting, r.ready = false, true end
  return r
end

function probe()
  if mem.read(0x080000AC, 4) ~= "AMKE" then
    return false, "This pack is made for Mario Kart: Super Circuit (USA). This ROM is " .. tostring(game and game.code) .. "."
  end
  return true
end

-- ---- actions (memory-write) --------------------------------------------------------------------------------------
actions = {}
local function msg(t) return { set = { msg = t } } end
function actions.laps3() mem.write16(QR_LAPS, 0); return msg("Quick Run: 3 laps") end
function actions.laps5() mem.write16(QR_LAPS, 1); return msg("Quick Run: 5 laps") end
function actions.itemsOn() mem.write16(QR_ITEMS, 0); return msg("Quick Run: items on") end
function actions.itemsOff() mem.write16(QR_ITEMS, 1); return msg("Quick Run: items off") end
function actions.coinsOn() mem.write16(QR_COINS, 0); return msg("Quick Run: coins on") end
function actions.coinsOff() mem.write16(QR_COINS, 1); return msg("Quick Run: coins off") end
function actions.unlockSpecial()
  for cup = 0, 3 do for cc = 0, 2 do
    local a = TROPHY + cup * 3 + cc
    if mem.u8(a) > 2 then mem.write8(a, 0) end
  end end
  return msg("Special Cup unlocked: open the cup menu again")
end
function actions.allGold()
  for i = 0, 29 do mem.write8(TROPHY + i, 0); mem.write8(RANKT + i, 0) end
  return msg("Every cup: gold trophy, 3 star rank")
end
function actions.clearTrophies()
  for i = 0, 29 do mem.write8(TROPHY + i, 0xFF); mem.write8(RANKT + i, 8) end
  return msg("Trophies and ranks cleared")
end
