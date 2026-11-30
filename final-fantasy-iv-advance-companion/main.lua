-- Final Fantasy IV Advance companion (USA, BZ4E).
-- Addresses found with the headless harness on a new game and checked by writing them and reading the game's own menus;
-- see NOTES.md.

local N = pack.require("names")

local PARTY = 0x020069E6          -- 5 formation slots: record index or 0xFF
local REC, REC_SIZE, RECS = 0x020069F4, 0x48, 12
local NAMES = 0x02006D58          -- 8 bytes per name (A = 0xA3, a = 0xBD, 0xFF ends)
local INV, INV_SLOTS = 0x02006EE4, 48   -- (u16 id, u16 count) per slot
local GIL = 0x020072BC

-- character id -> class (the menu's) and the name slot it shows
local CLASS = { [0] = "Dark Knight", "Dragoon", "White Mage", "Summoner", "Engineer", "Sage", "Prince", "Monk", "Black Mage",
  "White Mage", "Ninja", "Lunarian", "Paladin", "Summoner", "" }
local NAME_SLOT = { [12] = 0, [13] = 3, [14] = 12 }
local DEFAULT = { [0] = "Cecil", "Kain", "Rosa", "Rydia", "Cid", "Tellah", "Edward", "Yang", "Palom", "Porom", "Edge", "FuSoYa", "Golbez" }
local SLOTS = { { 0x28, "Right Hand" }, { 0x2C, "Left Hand" }, { 0x30, "Head" }, { 0x32, "Body" }, { 0x34, "Arms" } }

local function u16(a) return mem.u8(a) | (mem.u8(a + 1) << 8) end
local function u32(a) return u16(a) | (u16(a + 2) << 16) end

local function nameAt(slot)
  local t = {}
  for i = 0, 7 do
    local c = mem.u8(NAMES + 8 * slot + i)
    if c == 0xFF then break end
    if c >= 0xA3 and c <= 0xBC then t[#t + 1] = string.char(65 + c - 0xA3)
    elseif c >= 0xBD and c <= 0xD6 then t[#t + 1] = string.char(97 + c - 0xBD)
    elseif c >= 0x80 and c <= 0x89 then t[#t + 1] = tostring(c - 0x80) end
  end
  local s = table.concat(t)
  return (#s > 0) and s or (DEFAULT[slot] or "?")
end

local function itemName(id)
  if id == 0 then return nil end
  local n = N.items[id]
  return (n and n ~= "") and n or ("Item " .. id)
end

local function member(idx, pos)
  local r = REC + REC_SIZE * idx
  local cid = mem.u8(r + 0x0E)
  local hp, maxHp, mp, maxMp = u16(r + 4), u16(r + 6), u16(r + 8), u16(r + 0x0A)
  local m = {
    idx = idx, pos = pos, cid = cid, name = nameAt(NAME_SLOT[cid] or cid), class = CLASS[cid] or "",
    face = (cid <= 14) and ("asset:portraits/p" .. cid .. ".png") or "",
    level = mem.u8(r + 0x0F), hp = hp, maxHp = maxHp, mp = mp, maxMp = maxMp, exp = u32(r + 0x44),
    hpPct = string.format("%d%%", maxHp > 0 and math.floor(hp * 100 / maxHp) or 0),
    mpPct = string.format("%d%%", maxMp > 0 and math.floor(mp * 100 / maxMp) or 0),
    low = maxHp > 0 and hp * 4 <= maxHp, ko = hp == 0, noMp = maxMp == 0,
    str = mem.u8(r + 0x18), agi = mem.u8(r + 0x19), sta = mem.u8(r + 0x1A), int = mem.u8(r + 0x1B), spi = mem.u8(r + 0x1C),
    attack = mem.u8(r + 0x1D) .. "x " .. mem.u8(r + 0x1E), precision = mem.u8(r + 0x1F) .. "%",
    defense = mem.u8(r + 0x20) .. "x " .. mem.u8(r + 0x21), evasion = mem.u8(r + 0x22) .. "%",
    mdefense = mem.u8(r + 0x23) .. "x " .. mem.u8(r + 0x24), mevasion = mem.u8(r + 0x25) .. "%", r = r,
  }
  return m
end

local function baseUpdate(ui)
  if mem.read(0x080000AC, 4) ~= "BZ4E" then return { ready = false, waiting = true } end
  local party, tabs = {}, {}
  for p = 0, 4 do
    local idx = mem.u8(PARTY + p)
    if idx < RECS then
      local m = member(idx, p)
      if m.level >= 1 and m.level <= 99 and m.maxHp > 0 and m.maxHp <= 9999 then party[#party + 1] = m end
    end
  end
  if #party == 0 then return { ready = false, waiting = true } end
  local who = tonumber(ui.who) or party[1].idx
  local sel = party[1]
  for _, m in ipairs(party) do if m.idx == who then sel = m end end
  for _, m in ipairs(party) do
    m.marked = (m == sel)
    tabs[#tabs + 1] = { slot = m.idx, name = m.name, sel = (m == sel) }
  end

  local gear = {}
  for _, s in ipairs(SLOTS) do
    local n = itemName(u16(sel.r + s[1]))
    local cnt = (s[1] <= 0x2C) and u16(sel.r + s[1] + 2) or 1
    if n and cnt > 1 then n = n .. "  x" .. cnt end
    gear[#gear + 1] = { label = s[2], item = n or "-", empty = (n == nil) }
  end

  local items, pick, selItem = {}, tonumber(ui.item) or -1, nil
  for s = 0, INV_SLOTS - 1 do
    local id, q = u16(INV + 4 * s), u16(INV + 4 * s + 2)
    if id ~= 0 and q > 0 then
      local it = { slot = s, name = itemName(id), qty = q, sel = (s == pick) }
      items[#items + 1] = it
      if it.sel then selItem = it end
    end
  end
  selItem = selItem or items[1] or { name = "", qty = 0 }

  local page = ui.page or "party"
  return {
    ready = true, waiting = false, party = party, tabs = tabs, sel = sel, gil = u32(GIL), members = #party,
    gear = gear, items = items, noItems = #items == 0, selItem = selItem, itemCount = #items .. "/" .. INV_SLOTS,
    navParty = page == "party", navStatus = page == "status", navEquip = page == "equip", navItems = page == "items",
  }
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  return r
end

-- ---- probe(): can this pack read this ROM? --------------------------------------------------------------------------
-- Cecil's level-up row in the US ROM (FFIV Advance USA, CRC32 FEEEBDE4): stats 13 10 11 6 3 and 3334 EXP for level 11.
function probe()
  if game.code ~= "BZ4E" then
    return false, "This pack is made for Final Fantasy IV Advance (USA). This ROM is " .. game.code .. "."
  end
  if mem.read(0x080E783C, 4) ~= "\x0D\x0A\x0B\x06" then
    return false, "This copy of Final Fantasy IV Advance isn't the one the pack was made for: it may be a revision, a translation or a romhack."
  end
  return true
end
