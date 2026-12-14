-- Mother 3 companion (game code A3UJ: the Japanese original and the English fan translation v1.3): Goods / Equip / PSI / Status.
-- Memory map and sources are in NOTES.md. Everything shown is read live from RAM; names, descriptions,
-- equipment bonuses, PSI costs and the EXP curve come from data.lua (generated from the ROM by art/extract.py).

local D = pack.require("data")
local ITEMS, PSI, EXP = D.items, D.psi, D.exp

local DP_ADDR     = 0x02004868   -- u32 money; the game's menu reads this copy (the IWRAM one at 0x03006D68 is not live)
local PARTY_ADDR  = 0x02004860   -- 4 x u8, character record index + 1, in the game's menu order (0 ends it); the IWRAM block at 0x03006D72 is stale
local REC_BASE    = 0x0200417E   -- character record 0 (Flint); 0x6C bytes each
local REC_SIZE    = 0x6C
-- live HP / PP of the party (what the menu shows): 3 u16 copies per party slot, slots 12 bytes apart
local LIVE_HP     = 0x0200DE0E
local LIVE_PP     = 0x0200DE4A
-- learned PSI: 13 bytes per character record index, a bit per PSI id (bit id-1, little endian), base = Flint's entry
local PSI_BASE    = 0x02004F73
local PSI_STRIDE  = 13

-- record layout (offsets from the record start; the name sits at +0)
--   +0x00 name, u16 per letter (ascii - 0x20, 0xFFFF ends it), at most 8 letters
--   +0x10 level u8   +0x12 EXP u32   +0x16 HP u16   +0x1A PP u16   +0x1E max HP u16   +0x22 max PP u16 (base)
--   +0x26 offense u8  +0x27 defense u8  +0x28 IQ u8  +0x29 speed u8   (equipment bonuses are added on top)
--   +0x32 equipment u8 x4: weapon, body, head, other   +0x3A inventory u8 x16 (0 = empty)

-- Characters are told apart by their record index, never by the name: the player can rename them (English ROM), and the
-- Japanese ROM stores kana codes where the English one stores ascii - 0x20 (so readName() can't read them).
local KEYS = { [0] = "flint", "lucas", "duster", "kumatora", "boney", "salsa", "wess", "thomas", "ionia", "fuel", "alec", "fassad", "claus" }
local DEFAULT_NAMES = { [0] = "Flint", "Lucas", "Duster", "Kumatora", "Boney", "Salsa", "Wess", "Thomas", "Ionia", "Fuel", "Alec", "Fassad", "Claus" }
local SKILLS = { duster = "Thief Tools", boney = "Sniff" }   -- Lucas / Kumatora show "PSI" once they have learned one (see psiKnown)

-- has the character (record index) learned this PSI id?
local function psiKnown(idx, id)
  local bit = id - 1
  local b = mem.u8(PSI_BASE + PSI_STRIDE * idx + bit // 8)
  return (b // (2 ^ (bit % 8))) % 2 >= 1
end

local function psiCount(idx)
  local n = 0
  for _, p in ipairs(PSI) do if psiKnown(idx, p.id) then n = n + 1 end end
  return n
end
local PORTRAITS = { lucas = "p-lucas", kumatora = "p-kumatora", duster = "p-duster", boney = "p-boney" }
local SLOT_NAMES = { "Weapon", "Body", "Head", "Other" }

local function readName(a)
  local s = {}
  for i = 0, 7 do
    local v = mem.u16(a + i * 2)
    if v == 0xFFFF or (v == 0 and i == 0) then break end
    if v >= 0x100 then return nil end
    s[#s + 1] = string.char(v + 0x20)
  end
  local n = table.concat(s)
  if #n == 0 then return nil end
  return n
end

local function item(id)
  return ITEMS[id] or ITEMS[0]
end

local function num(v, fallback)
  v = tonumber(v)
  if v == nil then return fallback end
  return v
end

-- The English translation has its item name table at ROM 0x1F8C404 (id 0 = "EMPTY"); the Japanese original leaves it 0xFF.
local isEnglish
local function englishRom()
  if isEnglish == nil then isEnglish = mem.read(0x09F8C404, 2) ~= "\255\255" end
  return isEnglish
end

local function party()
  local out = {}
  for i = 0, 3 do
    local v = mem.u8(PARTY_ADDR + i)
    if v >= 1 and v <= 12 then
      local rec = REC_BASE + REC_SIZE * (v - 1)
      local level = mem.u8(rec + 0x10)
      -- the English ROM keeps the player's name as ascii - 0x20; the Japanese one keeps kana codes (>= 0x100), where the
      -- character's default English name is shown instead
      local name = (englishRom() and readName(rec)) or DEFAULT_NAMES[v - 1]
      if name and level >= 1 and level <= 99 then
        out[#out + 1] = { rec = rec, name = name, key = KEYS[v - 1] or "", idx = v - 1, pos = i }
      end
    end
  end
  return out
end

local function member(m)
  local rec = m.rec
  local key = m.key
  local eq = {}
  local bp = 0
  for k = 0, 3 do
    local id = mem.u8(rec + 0x32 + k)
    local it = item(id)
    eq[#eq + 1] = { slot = k, label = SLOT_NAMES[k + 1], id = id, name = id == 0 and "------" or it.n,
                    has = id ~= 0, none = id == 0, desc = id == 0 and "Nothing equipped." or (it.d or "") }
  end
  -- equipment bonuses come from the item descriptions ("Offense +100."): o, df, iq, sp, pp in data.lua
  local off, def, iq, spd = 0, 0, 0, 0
  for k = 0, 3 do
    local it = item(mem.u8(rec + 0x32 + k))
    off = off + (it.o or 0)
    def = def + (it.df or 0)
    iq = iq + (it.iq or 0)
    spd = spd + (it.sp or 0)
    bp = bp + (it.pp or 0)
  end
  local level = mem.u8(rec + 0x10)
  local exp = mem.u32(rec + 0x12)
  local nxt = EXP[level + 1]  -- EXP is 1-based: EXP[L+1] = total EXP needed to leave level L
  local pp = mem.u16(rec + 0x1A)
  local maxpp = mem.u16(rec + 0x22) + bp
  if pp > maxpp then maxpp = pp end
  local hp = mem.u16(rec + 0x16)
  local maxhp = mem.u16(rec + 0x1E)
  if hp > maxhp then maxhp = hp end
  return {
    name = m.name, key = key,
    portrait = PORTRAITS[key] and ("asset:ui/" .. PORTRAITS[key] .. ".png") or "",
    hasPortrait = PORTRAITS[key] ~= nil, noPortrait = PORTRAITS[key] == nil,
    initial = string.sub(m.name, 1, 1),
    skills = SKILLS[key] or ((key == "lucas" or key == "kumatora") and psiCount(m.idx) > 0 and "PSI") or "------",
    level = level, exp = math.min(exp, 9999999),   -- the game's EXP display stops at 9999999
    next = nxt and math.max(0, nxt - exp) or 0,
    hp = hp, maxhp = maxhp, pp = pp, maxpp = maxpp,
    hpPct = maxhp > 0 and hp / maxhp or 0,
    ppPct = maxpp > 0 and pp / maxpp or 0,
    hasPP = maxpp > 0,
    offense = mem.u8(rec + 0x26) + off,
    defense = mem.u8(rec + 0x27) + def,
    iq = mem.u8(rec + 0x28) + iq,
    speed = mem.u8(rec + 0x29) + spd,
    equip = eq,
    weapon = eq[1].name, body = eq[2].name, head = eq[3].name, other = eq[4].name,
    rec = rec,
  }
end

actions = {}

local function goods(m, selSlot, ui)
  local equipped = {}
  for k = 0, 3 do
    local id = mem.u8(m.rec + 0x32 + k)
    if id ~= 0 then equipped[id] = (equipped[id] or 0) + 1 end
  end
  local slots = {}
  local used = {}
  for s = 1, 16 do
    local id = mem.u8(m.rec + 0x3A + s - 1)
    local it = item(id)
    local isEq = false
    if id ~= 0 and (equipped[id] or 0) > (used[id] or 0) then
      isEq = true
      used[id] = (used[id] or 0) + 1
    end
    local hp = it.d and tonumber(string.match(it.d, "Restores (%d+) HP")) or nil
    local pp = it.d and tonumber(string.match(it.d, "Restores (%d+) PP")) or nil
    slots[s] = { slot = s, id = id, name = id == 0 and "" or it.n, has = id ~= 0, empty = id == 0, eq = isEq, noEq = not isEq,
                 desc = id == 0 and "" or (it.d or ""),
                 heal = (hp or pp) and { hp = hp or 0, pp = pp or 0 } or nil }
  end
  local first
  for s = 1, 16 do
    if slots[s].has then first = s break end
  end
  local sel = selSlot
  if not sel or sel < 1 or sel > 16 or not slots[sel].has then sel = first end
  local count = 0
  for s = 1, 16 do
    slots[s].on = (s == sel)
    if slots[s].has then count = count + 1 end
  end
  local cur = sel and slots[sel] or nil
  local usable = cur ~= nil and (cur.heal ~= nil)
  local mode = ui and ui.mode or ""
  return {
    rows = slots, count = count,
    canUse = usable, noUse = not usable,
    canMove = cur ~= nil and not cur.eq, noMove = not (cur ~= nil and not cur.eq),
    sheet = mode == "use" or mode == "give" or mode == "drop",
    sheetPick = mode == "use" or mode == "give",
    sheetUse = mode == "use", sheetGive = mode == "give", sheetDrop = mode == "drop",
    sheetTitle = mode == "use" and "On whom?" or mode == "give" and "Give to whom?"
                 or ("Drop " .. (cur and cur.name or "") .. "?"),
    note = ui and ui.msg or "", hasNote = ui ~= nil and ui.msg ~= nil and ui.msg ~= "", isEmpty = count == 0,
    desc = sel and slots[sel].desc or "", name = sel and slots[sel].name or "",
    hasSel = sel ~= nil,
  }
end

local psiRows = nil
local function psiList(selId, idx)
  -- only what the character has learned, like the game's PSI tab (the order is the ROM table's, not the game's)
  psiRows = {}
  for _, p in ipairs(PSI) do
    if psiKnown(idx, p.id) then psiRows[#psiRows + 1] = { id = p.id, name = p.n, pp = p.pp, desc = p.d } end
  end
  local sel = selId
  local found = false
  for _, r in ipairs(psiRows) do if r.id == sel then found = true end end
  if not found and psiRows[1] then sel = psiRows[1].id end
  local desc, pp, name = "", 0, ""
  for _, r in ipairs(psiRows) do
    r.on = (r.id == sel)
    if r.on then desc = r.desc; pp = r.pp; name = r.name end
  end
  return { rows = psiRows, desc = desc, pp = pp, name = name, total = #psiRows }
end

function update(ui)
  local out = { ready = false, waiting = true }
  local ok, p = pcall(party)
  if not ok or #p == 0 then return out end

  local chIdx = num(ui.ch, 0)
  if chIdx < 0 or chIdx >= #p then chIdx = 0 end

  local chars, members = {}, {}
  for i, m in ipairs(p) do
    local c = member(m)
    members[i] = c
    chars[i] = { idx = i - 1, name = c.name, portrait = c.portrait, hasPortrait = c.hasPortrait, noPortrait = c.noPortrait,
                 initial = c.initial, on = (i - 1 == chIdx) }
  end
  local c = members[chIdx + 1]

  local eqSel = num(ui.eq, 0)
  if eqSel < 0 or eqSel > 3 then eqSel = 0 end
  for k = 1, 4 do c.equip[k].on = (k - 1 == eqSel) end

  out.ready = true
  out.waiting = false
  out.dp = tostring(mem.u32(DP_ADDR))
  out.chars = chars
  out.ch = chIdx
  out.c = c
  out.eqDesc = c.equip[eqSel + 1].desc
  out.eqName = c.equip[eqSel + 1].name
  out.goods = goods(c, num(ui.slot, nil), ui)
  out.targets = {}
  for i, mm in ipairs(members) do
    out.targets[i] = { idx = i - 1, name = mm.name, portrait = mm.portrait, hasPortrait = mm.hasPortrait, noPortrait = mm.noPortrait,
                       initial = mm.initial, hp = mm.hp, maxhp = mm.maxhp, pp = mm.pp, maxpp = mm.maxpp, hasPP = mm.hasPP }
  end
  out.giveTargets = {}
  for i, t in ipairs(out.targets) do
    if i - 1 ~= chIdx then out.giveTargets[#out.giveTargets + 1] = t end
  end
  out.psi = psiList(num(ui.psi, nil), p[chIdx + 1].idx)
  out.ppLabel = c.hasPP and (c.pp .. "/" .. c.maxpp) or "0/0"
  return out
end


-- ---- actions: Use / Give / Drop (need the memory-write permission; each write happens only from a tap) ----

local function readInv(rec)
  local ids = {}
  for s = 1, 16 do ids[s] = mem.u8(rec + 0x3A + s - 1) end
  return ids
end

local function invBytes(ids)
  local t = {}
  for s = 1, 16 do t[s] = string.char(ids[s] or 0) end
  return table.concat(t)
end

local function removeSlot(ids, slot)
  table.remove(ids, slot)
  ids[16] = 0
  return ids
end

-- who is selected and what is in the selected slot; nil + a message when it can't be acted on
local function selection()
  local p = party()
  local ch = num(ui.ch, 0)
  local src = p[ch + 1]
  if not src then return nil, "Nobody there." end
  local slot = num(ui.slot, 0)
  local mm = member(src)
  local g = goods(mm, slot, nil)
  local row
  for _, r in ipairs(g.rows) do if r.on then row = r end end
  if not row then return nil, "Pick an item first." end
  return { p = p, src = src, mm = mm, row = row, slot = row.slot }
end

local function why(e)
  e = tostring(e)
  if string.find(e, "permission", 1, true) then
    return "Allow GAME CHANGES first (the button below), then try again."
  end
  return e
end

local function done(msg)
  return { set = { mode = "", msg = msg or "" } }
end

function actions.doUse(target)
  local sel, why = selection()
  if not sel then return done(why) end
  local heal = sel.row.heal
  if not heal then return done("Can't use that here.") end
  local dst = sel.p[num(target, -1) + 1]
  if not dst then return done("Nobody there.") end
  local t = member(dst)
  if t.hp <= 0 then return done(t.name .. " is down.") end
  local newHp = math.min(t.maxhp, t.hp + heal.hp)
  local newPp = math.min(t.maxpp, t.pp + heal.pp)
  if newHp == t.hp and newPp == t.pp then return done("It would have no effect on " .. t.name .. ".") end
  local ids = removeSlot(readInv(sel.src.rec), sel.slot)
  -- write last, after every check. The game's menu shows (and refreshes the record from) the live party-order block
  -- LIVE_HP / LIVE_PP (3 u16 copies per party slot, 12 bytes apart), so a record-only write is overwritten at once.
  local slot = dst.pos   -- the game's party position (0-3), also when an entry before it was skipped
  if newHp ~= t.hp then
    local base = LIVE_HP + 12 * slot
    for k = 0, 2 do
      local ok, e = mem.write16(base + 2 * k, newHp)
      if not ok then return done("Couldn't use it: " .. why(e)) end
    end
    local ok, e = mem.write16(dst.rec + 0x16, newHp)
    if not ok then return done("Couldn't use it: " .. why(e)) end
  end
  if newPp ~= t.pp then
    local base = LIVE_PP + 12 * slot
    for k = 0, 2 do
      local ok, e = mem.write16(base + 2 * k, newPp)
      if not ok then return done("Couldn't use it: " .. why(e)) end
    end
    local ok, e = mem.write16(dst.rec + 0x1A, newPp)
    if not ok then return done("Couldn't use it: " .. why(e)) end
  end
  local ok, e = mem.write(sel.src.rec + 0x3A, invBytes(ids))
  if not ok then return done("Couldn't use it: " .. why(e)) end
  return done(t.name .. " used " .. sel.row.name .. ".")
end

function actions.doGive(target)
  local sel, why = selection()
  if not sel then return done(why) end
  if sel.row.eq then return done("Unequip it first.") end
  local dst = sel.p[num(target, -1) + 1]
  if not dst or dst.rec == sel.src.rec then return done("Pick someone else.") end
  local dids = readInv(dst.rec)
  local free
  for s = 1, 16 do if dids[s] == 0 then free = s break end end
  if not free then return done(dst.name .. " can't carry any more.") end
  dids[free] = sel.row.id
  local sids = removeSlot(readInv(sel.src.rec), sel.slot)
  local ok, e = mem.write(dst.rec + 0x3A, invBytes(dids))
  if not ok then return done("Couldn't give it: " .. why(e)) end
  ok, e = mem.write(sel.src.rec + 0x3A, invBytes(sids))
  if not ok then return done("Couldn't give it: " .. why(e)) end
  return done(sel.src.name .. " gave " .. sel.row.name .. " to " .. dst.name .. ".")
end

function actions.doDrop()
  local sel, why = selection()
  if not sel then return done(why) end
  if sel.row.eq then return done("Unequip it first.") end
  local ok, e = mem.write(sel.src.rec + 0x3A, invBytes(removeSlot(readInv(sel.src.rec), sel.slot)))
  if not ok then return done("Couldn't drop it: " .. why(e)) end
  return done("Dropped " .. sel.row.name .. ".")
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
-- The app asks once when the game starts (app versions without it never call this) and, on a no, shows the
-- reason instead of wrong numbers. The bytes below are what this pack's ROM tables hold in the dump it was made
-- from (mother3, A3UJ v0, CRC32 8A3BC5A8); another revision, region or a patched ROM that moved them is turned down.
-- PROBE_TRUSTED: other releases the pack was made for, let through on their game code (not fingerprinted here).
local PROBE_BYTES = {
}
local PROBE_TRUSTED = { ["A3UJ"] = true }

function probe()
  local checks = PROBE_BYTES[game.code]
  if not checks then
    if PROBE_TRUSTED[game.code] then return true end
    return false, "This pack is made for Mother 3 (Japan), original or with the English fan translation. This ROM is " .. game.code .. "."
  end
  for _, c in ipairs(checks) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of the game isn't the one the pack was made for (Mother 3 (Japan), original or with the English fan translation): it may be another "
        .. "revision, a translation or a romhack."
    end
  end
  return true
end

-- ---- OPEN on the waiting screen ----------------------------------------------------------------------------------
-- The waiting screen's OPEN button sets ui.openEarly: the pages then open at once with no game values, so the
-- companion is never stuck waiting (title screen, no save yet). Nothing more is read from the game; as soon as
-- update() has the game's data the normal pages take over by themselves.
do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.waiting and ui and ui.openEarly == "1" then
      out.waiting, out.ready, out.notReady = false, true, true
    end
    return out
  end
end


-- ---- tab bar state (2026-11-30): light the open page's tab; the gear lights on Settings -------------------------------
do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" then out["nav_" .. ((ui and ui.page) or "goods")] = true end
    return out
  end
end
