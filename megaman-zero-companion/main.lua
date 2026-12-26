-- Mega Man Zero (USA / Europe, AZCE) companion, rebuilt 2026-12-01 from the player's save. No decompilation exists:
-- every address was found with the headless harness (writes watched on the pause screen); NOTES.md lists the proof.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local ENTITY = 0x0202B600             -- Zero's entity; +0x0C is a per-state vtable only while a stage runs
local VT_LO, VT_HI = 0x08598000, 0x0859A000
local HP     = ENTITY + 0x2C          -- u8, 16 = full
local SAVE   = 0x0202A560             -- the loaded file (save-slot layout); the pause screen reads lives / time here
local LIVES  = SAVE + 0x70            -- u8 ("ZERO x8")
local FRAMES = SAVE + 0x78            -- u32, 60 a second
local RUN    = 0x0202B674             -- the run's copy of the file (same layout), the pause screen reads the rest here
local RANK   = RUN + 0xA4             -- u8: 0 F .. 6 S ("LEVEL S")
local CODE   = RUN + 0xA5             -- u8: code name, index from the END of the ROM's name list (5 = IMMORTAL, 0 = HUNTER)
local OWNED  = RUN + 0xB4             -- u8 bits: weapons the player has (bit n = weapon n)
local MAIN   = RUN + 0xB6             -- u8: main weapon (0 Buster, 1 Saber, 2 Rod, 3 Boomerang)
local SUB    = RUN + 0xB7             -- u8: sub weapon
local WLEVEL = RUN + 0xC0             -- u8 x4: weapon level; stars filled = level + base (see WEAPONS)
local CRYSTALS = 0x0202B79E           -- u16

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local CODENAMES = 0x80C9120          -- 20 names, ASCII, each in a 4-byte-aligned slot ("MASTER" .. "HUNTER")
local PORTRAIT, PORTRAIT_PAL = 0x082F5A94, 0x082FDB34   -- Zero on the pause screen: a 2D sheet, 32 tiles a row

local RANKS = { [0] = "F", "E", "D", "C", "B", "A", "S" }
-- name, filled stars at level 0, all stars (read off the pause screen at every level, 2026-12-01)
local WEAPONS = {
  { key = "buster", name = "Z Buster", base = 2, max = 4, kind = "Gun" },
  { key = "saber", name = "Z Saber", base = 3, max = 7, kind = "Sword" },
  { key = "rod", name = "Triple Rod", base = 1, max = 5, kind = "Spear" },
  { key = "boomerang", name = "Shield Boomerang", base = 1, max = 3, kind = "Shield" },
}

local function stageRunning()
  local vt = mem.u32(ENTITY + 0x0C)
  return vt >= VT_LO and vt < VT_HI
end

local names
local function codeNames()
  if names then return names end
  names = {}
  local a = CODENAMES
  for i = 1, 20 do
    local s = {}
    for k = 0, 15 do
      local b = mem.u8(a + k)
      if b == 0 then break end
      s[#s + 1] = string.char(b)
    end
    names[i] = table.concat(s)
    a = a + #names[i] + 1
    while mem.u8(a) == 0 do a = a + 1 end
  end
  return names
end

local function clock(frames)
  local s = frames // 60
  return string.format("%d:%02d'%02d", s // 3600, (s // 60) % 60, s % 60)
end

local function portrait()
  local parts = {}
  for r = 0, 3 do                                      -- 56 px: the app's parts are 8, 16, 32 or 64 wide
    for _, piece in ipairs({ { 0, 32 }, { 32, 16 }, { 48, 8 } }) do
      parts[#parts + 1] = { x = piece[1], y = r * 8, w = piece[2], h = 8, tile = r * 32 + 1 + piece[1] // 8, bank = 0 }
    end
  end
  local ok, img = pcall(gfx.sprite, { tiles = PORTRAIT, palette = PORTRAIT_PAL, width = 56, height = 32, parts = parts })
  return ok and img or nil
end

-- ---- this run: life seen tick by tick while a stage is running -----------------------------------------------------
local run = { ticks = 0, hits = 0, lowest = 16, prev = nil, maxHp = 16 }
local alert, alertTicks = nil, 0
local lastRank, lastLives

local function track(hp)
  run.ticks = run.ticks + 1
  run.maxHp = math.max(run.maxHp, hp)
  if run.prev and hp < run.prev then run.hits = run.hits + 1 end
  run.lowest = math.min(run.lowest, hp)
  run.prev = hp
end

local function watch(rank, lives)
  if lastRank and rank > lastRank then alert = "LEVEL UP: " .. (RANKS[rank] or "?"); alertTicks = 20
  elseif lastLives and lives > lastLives and lives - lastLives <= 2 then alert = "EXTRA LIFE: ZERO x" .. lives; alertTicks = 20 end
  lastRank, lastLives = rank, lives
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update ------------------------------------------------------------------------------------------------------
local function baseUpdate(ui)
  local code = mem.u8(CODE)
  local rank = mem.u8(RANK)
  local lives = mem.u8(LIVES)
  local frames = mem.u32(FRAMES)
  -- lives is 0 at the title and 3 from a new game's first frame; the play-time counter is still 0 until the first save
  if rank > 6 or code > 19 or lives < 1 or lives > 9 or frames > 360000000 then
    return { waiting = true, ready = false }
  end
  local inStage = stageRunning()
  local hp = mem.u8(HP)
  if inStage and hp <= 64 then track(hp) end
  watch(rank, lives)

  local out = { waiting = false, ready = true }
  out.portrait = portrait()
  out.lives = lives
  out.rank = RANKS[rank] or "?"
  local n = codeNames()
  out.codeName = n[20 - code] or "?"
  out.crystals = mem.u16(CRYSTALS)
  out.time = clock(frames)
  out.inStage, out.atBase = inStage, not inStage

  -- arsenal
  local owned, main, sub = mem.u8(OWNED), mem.u8(MAIN), mem.u8(SUB)
  local want = tonumber(ui.weapon) or main
  local rows = {}
  for i, w in ipairs(WEAPONS) do
    local id = i - 1
    local lvl = mem.u8(WLEVEL + id)
    local filled = math.min(lvl + w.base, w.max)
    local stars = {}
    for s = 1, w.max do stars[#stars + 1] = { on = s <= filled } end
    rows[#rows + 1] = { id = id, key = w.key, name = w.name, kind = w.kind, stars = stars, filled = filled, max = w.max,
      have = (owned >> id) & 1 == 1, locked = (owned >> id) & 1 == 0, isMain = id == main, isSub = id == sub,
      on = id == want, icon = "asset:ui/w-" .. w.key .. ".png" }
  end
  out.weapons = rows
  local s = rows[want + 1] or rows[1]
  out.wsel = { id = s.id, name = s.name, kind = s.kind, stars = s.filled .. " / " .. s.max, isMain = s.isMain, isSub = s.isSub,
               canMain = s.have and not s.isMain, canSub = s.have and not s.isSub, icon = s.icon, starList = s.stars,
               role = s.isMain and "EQUIPPED AS MAIN" or (s.isSub and "EQUIPPED AS SUB" or (s.have and "IN STOCK" or "NOT FOUND")),
               maxed = s.filled >= s.max }
  out.mainName, out.subName = (WEAPONS[main + 1] or {}).name or "--", (WEAPONS[sub + 1] or {}).name or "--"
  out.mainIcon, out.subIcon = rows[main + 1] and rows[main + 1].icon or "", rows[sub + 1] and rows[sub + 1].icon or ""
  out.mainStars, out.subStars = rows[main + 1] and rows[main + 1].stars or {}, rows[sub + 1] and rows[sub + 1].stars or {}
  local have, total, full = 0, 0, 0
  for _, r in ipairs(rows) do
    if r.have then have = have + 1 end
    total = total + r.filled
    full = full + r.max
  end
  out.arsenalLine = have .. " weapons, " .. total .. "/" .. full .. " stars"
  out.codeNo = "TITLE " .. (20 - code) .. " OF 20"

  -- mission (live)
  local maxHp = math.max(16, run.maxHp)
  local segs = {}
  for i = maxHp, 1, -1 do segs[#segs + 1] = { on = inStage and hp >= i, low = hp <= 4 } end
  out.hp, out.maxHp, out.hpSegs = inStage and hp or 0, maxHp, segs
  out.hpText = (inStage and hp or 0) .. " / " .. maxHp
  out.stageWord = inStage and "Zero is on a mission." or "Zero is at the base."
  out.hpLow = inStage and hp <= 4
  out.runTime = string.format("%d:%02d", (run.ticks // 4) // 60, (run.ticks // 4) % 60)
  out.hits, out.lowest = run.hits, run.lowest
  out.alertText, out.hasAlert = alert or "", alert ~= nil
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then r["nav_" .. (ui.page or "status")] = true end
  return r
end

-- ---- taps that change the game: equip a weapon as the pause screen does (memory-write) ------------------------------
-- Writing MAIN / SUB switched both the pause screen and the in-stage HUD in the harness (2026-12-01). The game never has
-- the same weapon in both slots, so picking the other slot's weapon swaps them.
actions = {}
local function equip(slot, id)
  id = tonumber(id)
  if not id or id < 0 or id > 3 or (mem.u8(OWNED) >> id) & 1 == 0 then return end
  local mine, other = slot == "main" and MAIN or SUB, slot == "main" and SUB or MAIN
  local cur = mem.u8(mine)
  if mem.u8(other) == id then mem.write8(other, cur) end
  mem.write8(mine, id)
end
function actions.setMain(id) equip("main", id) end
function actions.setSub(id) equip("sub", id) end
function actions.resetRun() run = { ticks = 0, hits = 0, lowest = 16, prev = nil, maxHp = run.maxHp } end

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  if mem.read(0x080000AC, 4) ~= "AZCE" then
    return false, "This pack is made for Mega Man Zero (USA / Europe). This ROM is " .. tostring(game and game.code) .. "."
  end
  if mem.read(CODENAMES, 6) ~= "MASTER" then
    return false, "This copy of Mega Man Zero isn't one the pack was made for: it may be a translation or a romhack."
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
