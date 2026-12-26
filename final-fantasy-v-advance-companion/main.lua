-- Final Fantasy V Advance companion (USA BZ5E, Europe BZ5P).
-- RAM layout from samurai goroh's FFVA RAM guide v2.3, checked in the headless harness against the game's own menus
-- (party, inventory, gil, equipment, commands, stats); see NOTES.md. Europe keeps the same save block 0x24C bytes earlier.

local N = pack.require("names")

local BASE = { BZ5E = 0x0200DABC, BZ5P = 0x0200D870 }   -- the first party record; everything below is relative to it
local EXP_TAB = { BZ5E = 0x08145A30, BZ5P = 0x08147920 }  -- ROM: u32 total EXP for level n+1 at + 8 * (n - 1)
local REC, REC_SIZE = 0x000, 0x64
local INV_ID, INV_QTY, INV_SLOTS = 0x190, 0x3B0, 256
local JOBS_OPEN = 0x4C0                -- u32, bit n = job n unlocked
local JOB_LV = 0x4C4                   -- u16 per job per character (0x34 apart): level << 12 | ABP
local LEARNED = 0x598                  -- 16 u16 per character (0x20 apart): bit n = ability id n learned
local GIL, TIME = 0x618, 0x61C         -- u32 gil, u32 play time in frames
local BATTLES = 0x698                  -- u16
local BARTZ_NAME = 0x668               -- 6 bytes, A = 0 (see NAME_CH)
local MAGIC0 = 0x0200E0DE - 0x0200DABC -- the magic words (names.lua keeps their US addresses)

local CHARS = { [0] = "Bartz", "Lenna", "Galuf", "Faris", "Krile" }
local NAME_CH = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!?"
-- hands: a weapon (+0x1A / +0x1C) or else a shield (+0x16 / +0x18); armour: 0x80 = empty
local SLOTS = { { 0x1A, "Right Hand", 0x16 }, { 0x1C, "Left Hand", 0x18 }, { 0x10, "Head" }, { 0x12, "Body" }, { 0x14, "Accessory" } }
local JOB_COLORS = { "#e8b84a", "#c86a3c", "#6fbf73", "#5e8be0", "#8a6ad8", "#d0d0d0" }

local B
local function u8(o) return mem.u8(B + o) end
local function u16(o) return mem.u8(B + o) | (mem.u8(B + o + 1) << 8) end   -- odd-safe
local function u32(o) return u16(o) | (u16(o + 2) << 16) end

local function itemName(id)
  if id == 0 or id == 0x80 then return nil end
  local n = N.items[id]
  if n == nil or n == "" then return "Item " .. id end
  return n
end
local function abilityName(id)
  if id == 0 then return nil end
  return N.abilities[id] or ("Ability " .. id)
end

local function bartzName()
  local t = {}
  for i = 0, 5 do
    local c = u8(BARTZ_NAME + i)
    if c < #NAME_CH then t[#t + 1] = NAME_CH:sub(c + 1, c + 1) end
  end
  local s = table.concat(t)
  return (#s >= 1 and not s:match("^%?+$")) and s or "Bartz"
end

local function member(c)
  local r = REC + REC_SIZE * c
  local flags = u8(r)
  local who = flags & 7
  local hp, maxHp, mp, maxMp = u16(r + 8), u16(r + 0x0A), u16(r + 0x0C), u16(r + 0x0E)
  local job = u8(r + 1)
  return {
    slot = c, who = who, absent = (flags & 0x40) ~= 0, back = (flags & 0x80) ~= 0,
    name = (who == 0) and bartzName() or (CHARS[who] or "?"), job = job, jobName = N.jobs[job] or "?",
    level = u8(r + 2), exp = u32(r + 4), hp = hp, maxHp = maxHp, mp = mp, maxMp = maxMp,
    hpPct = string.format("%d%%", maxHp > 0 and math.floor(hp * 100 / maxHp) or 0),
    mpPct = string.format("%d%%", maxMp > 0 and math.floor(mp * 100 / maxMp) or 0),
    low = maxHp > 0 and hp * 4 <= maxHp, ko = hp == 0,
    jobLv = u8(r + 0x44), abp = u16(r + 0x46),
    str = u8(r + 0x32), agi = u8(r + 0x33), sta = u8(r + 0x34), mag = u8(r + 0x35),
    eva = u8(r + 0x36), def = u8(r + 0x37), meva = u8(r + 0x38), mdef = u8(r + 0x39), weight = u8(r + 0x2D),
    attack = u16(r + 0x4F),
    cmds = { u8(r + 0x20), u8(r + 0x21), u8(r + 0x22), u8(r + 0x23) }, r = r,
  }
end

local function fmtTime(frames)
  local s = frames // 60
  return string.format("%d:%02d", s // 3600, (s // 60) % 60)
end

local function baseUpdate(ui)
  B = BASE[mem.read(0x080000AC, 4)]
  if not B then return { ready = false, waiting = true } end
  -- a loaded game has a level 1+ first member with HP; the title screen holds zeros
  local m0 = member(0)
  if m0.level < 1 or m0.level > 99 or m0.maxHp == 0 or m0.maxHp > 9999 then return { ready = false, waiting = true } end

  local party, tabs = {}, {}
  for c = 0, 3 do
    local m = member(c)
    if not m.absent and m.level >= 1 and m.maxHp > 0 then party[#party + 1] = m end
  end
  local who = tonumber(ui.who) or party[1].slot
  local sel = party[1]
  for _, m in ipairs(party) do if m.slot == who then sel = m end end
  for _, m in ipairs(party) do
    tabs[#tabs + 1] = { slot = m.slot, name = m.name, sel = (m == sel) }
    m.marked = (m == sel)
  end

  -- STATUS: gear and commands of the selected member
  local gear = {}
  for _, s in ipairs(SLOTS) do
    local n = itemName(u16(sel.r + s[1]))
    if not n and s[3] then n = itemName(u16(sel.r + s[3])) end
    gear[#gear + 1] = { label = s[2], item = n or "-", empty = (n == nil) }
  end
  local code = mem.read(0x080000AC, 4)
  local nextExp = (sel.level < 99) and (mem.u32(EXP_TAB[code] + 8 * (sel.level - 1)) - sel.exp) or 0
  sel.next = math.max(0, nextExp)
  local cmds = {}
  for i, id in ipairs(sel.cmds) do cmds[i] = { name = abilityName(id) or "-", empty = id == 0 } end

  -- JOBS: every job, locked ones hidden (no spoilers), level and ABP of the selected member
  local open = u32(JOBS_OPEN)
  local jobs, openCount = {}, 0
  for j = 0, 25 do
    local isOpen = (open >> j) & 1 == 1
    local v = u16(JOB_LV + 0x34 * sel.slot + 2 * j)
    local lv, abp = v >> 12, v & 0xFFF
    if j == sel.job then lv, abp = sel.jobLv, sel.abp end
    if isOpen then openCount = openCount + 1 end
    jobs[#jobs + 1] = { id = j, name = isOpen and N.jobs[j] or "?????", locked = not isOpen, open = isOpen, cur = (j == sel.job),
      lvTxt = isOpen and ((j == 25) and "-" or ("Lv " .. lv)) or "", abpTxt = (isOpen and j ~= 25) and (abp .. " ABP") or "",
      stars = isOpen and string.rep("*", math.min(lv, 8)) or "" }
  end

  -- ABILITIES: what the selected member has learned (bit field), the equipped ones marked
  local equipped = {}
  for _, id in ipairs(sel.cmds) do equipped[id] = true end
  local learned = {}
  for id = 1, 255 do
    local w = u16(LEARNED + 0x20 * sel.slot + 2 * (id // 16))
    if (w >> (id % 16)) & 1 == 1 then
      learned[#learned + 1] = { name = abilityName(id), on = equipped[id] == true, passive = id >= 105 }
    end
  end

  -- MAGIC: learned spells per school (party-wide)
  local schools, order, total = {}, {}, 0
  for _, s in ipairs(N.spells) do
    local school, name, addr, bit = s[1], s[2], s[3], s[4]
    local w = u16(MAGIC0 + (addr - 0x0200E0DE))
    if not schools[school] then schools[school] = { name = school, list = {}, n = 0, of = 0 }; order[#order + 1] = school end
    local sc = schools[school]
    sc.of = sc.of + 1
    if (w >> bit) & 1 == 1 then sc.n = sc.n + 1; total = total + 1; sc.list[#sc.list + 1] = { name = name } end
  end
  local school = ui.school or "White"
  local mtabs, spells = {}, {}
  for _, k in ipairs(order) do
    local sc = schools[k]
    mtabs[#mtabs + 1] = { key = k, name = k, count = sc.n .. "/" .. sc.of, sel = (k == school) }
    if k == school then spells = sc.list end
  end

  -- ITEMS: the inventory in menu order
  local items, pick = {}, tonumber(ui.item) or -1
  local selItem = nil
  for s = 0, INV_SLOTS - 1 do
    local id = u16(INV_ID + 2 * s)
    local q = u8(INV_QTY + s)
    if id ~= 0 and q > 0 then
      local it = { slot = s, id = id, name = itemName(id) or ("Item " .. id), qty = q, sel = (s == pick) }
      items[#items + 1] = it
      if it.sel then selItem = it end
    end
  end
  selItem = selItem or items[1] or { name = "", qty = 0 }

  local page = ui.page or "party"
  return {
    ready = true, waiting = false, party = party, tabs = tabs, sel = sel,
    gil = u32(GIL), time = fmtTime(u32(TIME)), battles = u16(BATTLES),
    gear = gear, cmds = cmds,
    jobs = jobs, jobsOpen = openCount .. "/26",
    learned = learned, learnedTxt = #learned .. " learned", noLearned = #learned == 0,
    mtabs = mtabs, spells = spells, noSpells = #spells == 0, spellTotal = total,
    items = items, noItems = #items == 0, itemCount = #items, selItem = selItem,
    navParty = page == "party", navJobs = page == "jobs", navAbil = page == "abilities", navMagic = page == "magic", navItems = page == "items",
    navMore = page == "more" or page == "status" or page == "equip" or page == "map",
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
-- The item and job names in the US ROM, and the European ROM's version of the same text, at the places the pack's
-- dumps had them (FFV Advance USA CRC32 7A24AB0C, Europe 7197117E).
local PROBE_BYTES = { BZ5E = { 0x083AA9A2, "390503070F010C0D" } }   -- "Unarmed" + end mark
function probe()
  if game.code ~= "BZ5E" and game.code ~= "BZ5P" then
    return false, "This pack is made for Final Fantasy V Advance (USA or Europe). This ROM is " .. game.code .. "."
  end
  local c = PROBE_BYTES[game.code]
  if c then
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of Final Fantasy V Advance isn't the one the pack was made for: it may be a translation or a romhack."
    end
  end
  return true
end

-- ---- Map page (2026-12-02): the overworld decoded from the ROM, see worldmap.lua ---------------------------------
do
  local realUpdate, wm = update, pack.require("worldmap")
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.ready then
      local ok, extra = pcall(wm.update, ui)
      if ok then for k, v in pairs(extra) do out[k] = v end elseif log then log("map error: " .. tostring(extra)) end
    end
    return out
  end
end
