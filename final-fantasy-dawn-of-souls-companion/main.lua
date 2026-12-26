-- Final Fantasy I & II: Dawn of Souls companion (USA BFFE, Europe BFFP).
-- One ROM, two games: the pack reads whichever game is running (FF1 or FF2) from its own save block in EWRAM.
-- Addresses found with the headless harness (NOTES.md): Europe save block, USA = Europe - 0x1354 for both games.
-- Names, descriptions, class sprites, portraits and the EXP curve are read from the player's ROM at run time.

local CODE = game and game.code or ""
local EU = CODE == "BFFP"
local OFF = EU and 0 or -0x1354

-- ---- RAM ------------------------------------------------------------------------------------------------------------
-- FF1: 4 records of 0x48 from the name (spells +0x2D: 8 levels x 3 slots); inventory = 202 slots of (type, id, qty, -)
local F1 = { party = 0x02003A20 + OFF, size = 0x48, inv = 0x02003B40 + OFF, slots = 202,
  gil = 0x02003E08 + OFF, time = 0x02003E0C + OFF }
-- FF2: 4 records of 0x80; inventory ids / counts in two arrays; keywords learned (id + 1, newest first)
local F2 = { party = 0x02003284 + OFF, size = 0x80, ids = 0x02003494 + OFF, qty = 0x02003557 + OFF, slots = 64,
  steps = 0x02003484 + OFF, gil = 0x02003488 + OFF, time = 0x0200348C + OFF, words = 0x02003728 + OFF }

-- ---- ROM tables -----------------------------------------------------------------------------------------------------
-- USA: plain Shift-JIS strings. Europe: every string is a set of 5 pointers (English first).
local R = EU and {
  f1key = 0x081AF1EC, f1item = 0x081AF314, f1weap = 0x081AF474, f1arm = 0x081AF67C, f1stride = 8, f1desc = 4,
  f1spell = 0x081B69FC, f1class = 0x081B7C74, f1exp = 0x081E4500, f1spr = 0x082006AC,
  f2item = 0x081D1E90, f2word = 0x081D44F4, f2wordStride = 4, f2face = 0x082931EC,
} or {
  f1key = 0x0819E650, f1item = 0x0819E80C, f1weap = 0x0819EA1C, f1arm = 0x0819ED28, f1stride = 12, f1desc = 8,
  f1spell = 0x081A1650, f1class = 0x081DA938, f1exp = 0x081BE3B4, f1spr = 0x081E056C,
  f2item = 0x081A3E84, f2word = 0x081A4D0C, f2wordStride = 4, f2face = 0x082388D8,
}

local function u8(a) return mem.u8(a) end
local function u16(a) return mem.u8(a) | (mem.u8(a + 1) << 8) end
local function u32(a) return u16(a) | (u16(a + 2) << 16) end
local function isRom(p) return p >= 0x08000000 and p < 0x09000000 end

local SJIS = { [0x8140] = " ", [0x8143] = ",", [0x8144] = ".", [0x8146] = ":", [0x8148] = "?", [0x8149] = "!",
  [0x815B] = "-", [0x815D] = "-", [0x815E] = "/", [0x8166] = "'", [0x8167] = "\"", [0x8168] = "\"", [0x8169] = "(",
  [0x816A] = ")", [0x817B] = "+", [0x817C] = "-", [0x8193] = "%", [0x8195] = "&", [0x8175] = "\"", [0x8176] = "\"" }

-- a game string (ASCII + Shift-JIS full-width, icon codes 0x87xx dropped) at a ROM / RAM address
local function str(a, max)
  local t, i, stop = {}, a, a + (max or 320)
  while i < stop do
    local c = u8(i)
    if c == 0 then break end
    if c < 0x80 then
      t[#t + 1] = (c == 10) and " " or string.char(c); i = i + 1
    else
      local w = (c << 8) | u8(i + 1); i = i + 2
      if w >= 0x8260 and w <= 0x8279 then t[#t + 1] = string.char(65 + w - 0x8260)
      elseif w >= 0x8281 and w <= 0x829A then t[#t + 1] = string.char(97 + w - 0x8281)
      elseif w >= 0x824F and w <= 0x8258 then t[#t + 1] = string.char(48 + w - 0x824F)
      elseif SJIS[w] then t[#t + 1] = SJIS[w] end
    end
  end
  return (table.concat(t):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local cache = {}
local function romStr(p)          -- p: pointer to the string (USA) or to the 5-language set (Europe)
  if not isRom(p) then return "" end
  if cache[p] then return cache[p] end
  local a = p
  if EU then a = u32(p); if not isRom(a) then cache[p] = ""; return "" end end
  local s = str(a)
  cache[p] = s
  return s
end
local function ptrAt(a) return u32(a) end

-- FF1 tables: entry = name pointer (+ desc pointer)
local F1TAB = { [0] = R.f1key, R.f1item, R.f1weap, R.f1arm }
local function f1name(kind, id) return romStr(ptrAt(F1TAB[kind] + R.f1stride * id)) end
local function f1desc(kind, id) return romStr(ptrAt(F1TAB[kind] + R.f1stride * id + R.f1desc)) end
local function f1spell(id) return romStr(ptrAt(R.f1spell + 8 * id)) end
local function f1spellDesc(id) return romStr(ptrAt(R.f1spell + 8 * id + 4)) end
local function f1class(c) return romStr(ptrAt(R.f1class + 4 * c)) end
local function f2item(id) return romStr(ptrAt(R.f2item + 4 * id)) end
local function f2wordDesc(k) return romStr(ptrAt(R.f2word + 4 * k)) end

-- keyword names aren't stored as text in the ROM (read off the game's own Keywords screen, NOTES.md)
local WORDS = { "Wild Rose", "Mythril", "Dreadnought", "Palamecia", "Airship", "Goddess's Bell", "Sunfire", "Mysidia",
  "Ultima Tome", "Dragoons", "Wyverns", "Cyclone", "Jade Passage", "Mask", "Ekmet Teloess" }
local SKILLS = { "Fist", "Knife", "Sword", "Staff", "Axe", "Spear", "Bow", "Shield" }
local HIDDEN = "?????????"

-- ---- sprites from the ROM ---------------------------------------------------------------------------------------------
local tileCache = {}
local function lzTiles(key, ptr, from, len)
  local t = tileCache[key]
  if t == nil then
    local ok, s = pcall(lz77, ptr)
    t = (ok and type(s) == "string") and s:sub(from, from + len - 1) or false
    tileCache[key] = t
  end
  return t or nil
end
-- FF1: the class's battle sprite (first pose of its LZ77 sheet: 9 tiles, OBJ 16x16 + 8x16 + 16x8 + 8x8)
local function f1sprite(cls)
  if cls > 11 then return "" end
  local e = R.f1spr + 8 * cls
  local t = lzTiles("c" .. cls, u32(e), 9, 9 * 32)
  if not t then return "" end
  local ok, img = pcall(gfx.sprite, { tiles = t, palette = u32(e + 4) + 8, width = 24, height = 24, parts = {
    { x = 0, y = 0, w = 16, h = 16, tile = 0, bank = 0 }, { x = 16, y = 0, w = 8, h = 16, tile = 4, bank = 0 },
    { x = 0, y = 16, w = 16, h = 8, tile = 6, bank = 0 }, { x = 16, y = 16, w = 8, h = 8, tile = 8, bank = 0 } } })
  return ok and img or ""
end
-- FF2: the hero's menu portrait (LZ77, 8-byte header, 16 tiles; palette block +8)
local function f2face(id)
  if id > 10 then return "" end
  local e = R.f2face + 32 * id
  local t = lzTiles("p" .. id, u32(e), 9, 512)
  if not t then return "" end
  local ok, img = pcall(gfx.decode, { tiles = t, palette = u32(e + 8) + 8, width = 32, height = 32 })
  return ok and img or ""
end

-- ---- which game is running ----------------------------------------------------------------------------------------
local function ff1Valid()
  local n = 0
  for i = 0, 3 do
    local b = F1.party + F1.size * i
    local hp, hpm = u16(b + 0x14), u16(b + 0x16)
    if u8(b) >= 0x82 and u8(b + 0x0D) < 12 and u8(b + 0x0F) >= 1 and u8(b + 0x0F) <= 99 and hpm > 0 and hp <= hpm and hpm <= 9999 then n = n + 1 end
  end
  return n == 4
end
local function ff2Valid()
  local n = 0
  for i = 0, 3 do
    local b = F2.party + F2.size * i
    local hp, hpm = u16(b + 0x12), u16(b + 0x14)
    -- byte 0 is the hero id, but a new game's records carry flag bits in it (0x41, 0x88), so only the name and HP are checked
    if u8(b + 2) >= 0x82 and u8(b + 1) == 0 and hpm > 0 and hp <= hpm and hpm <= 9999 then n = n + 1 end
  end
  return n == 4
end

local function pct(a, b) return string.format("%d%%", (b > 0) and math.floor(math.min(a, b) * 100 / b) or 0) end
local function clock(sec) return string.format("%d:%02d", sec // 3600, (sec // 60) % 60) end
local function commas(n)
  local s = tostring(n)
  local r = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (r:gsub("^,", ""))
end

-- ---- FF1 ------------------------------------------------------------------------------------------------------------
local F1EQ = { { 0x28, "WPN", 2 }, { 0x29, "SHD", 3 }, { 0x2A, "HLM", 3 }, { 0x2B, "ARM", 3 }, { 0x2C, "GLV", 3 } }

local function f1member(i)
  local b = F1.party + F1.size * i
  local cls = u8(b + 0x0D)
  local hp, hpm, mp, mpm = u16(b + 0x14), u16(b + 0x16), u16(b + 0x18), u16(b + 0x1A)
  local lv = u8(b + 0x0F)
  return { slot = i, base = b, name = str(b, 12), cls = cls, sub = f1class(cls), lv = lv, lvTxt = "Lv " .. lv,
    hp = hp, maxHp = hpm, mp = mp, maxMp = mpm, hpPct = pct(hp, hpm), mpPct = pct(mp, mpm),
    low = hp * 4 <= hpm, ko = hp == 0, noMp = mpm == 0, spr = f1sprite(cls) }
end

local function f1inventory()
  local list = {}
  for k = 0, F1.slots - 1 do
    local a = F1.inv + 4 * k
    local t, id, q = u8(a), u8(a + 1), u8(a + 2)
    if t >= 1 and t <= 3 and id > 0 and q > 0 then
      list[#list + 1] = { key = k, kind = t, id = id, qty = q, name = f1name(t, id), group = t }
    end
  end
  return list
end

-- what a field item does (the item's own description, checked for the Potion in the game's menu)
local F1USE = { [1] = { hp = 50 }, [2] = { hp = 150 }, [3] = { hp = -1 }, [4] = { mp = 50 }, [5] = { mp = 150 },
  [6] = { mp = -1 }, [7] = { hp = -1, mp = -1 }, [8] = { hp = -1, mp = -1, party = true }, [18] = { hp = -1, mp = -1, party = true } }

-- ---- FF2 ------------------------------------------------------------------------------------------------------------
local F2EQ = { { 0x23, "R.Hand" }, { 0x24, "L.Hand" }, { 0x25, "Head" }, { 0x26, "Body" }, { 0x27, "Hands" } }
local F2STATS = { "Strength", "Agility", "Stamina", "Intellect", "Spirit", "Magic" }

local function f2member(i)
  local b = F2.party + F2.size * i
  local id = u8(b)
  local fid = (id & 0x80) ~= 0 and 99 or (id & 0x3F)   -- flag bits in a new game's records; 99 = no portrait
  local hp, hpm, mp, mpm = u16(b + 0x12), u16(b + 0x14), u16(b + 0x16), u16(b + 0x18)
  return { slot = i, base = b, id = id, name = str(b + 2, 12), sub = "", lv = 0, lvTxt = "",
    hp = hp, maxHp = hpm, mp = mp, maxMp = mpm, hpPct = pct(hp, hpm), mpPct = pct(mp, mpm),
    low = hp * 4 <= hpm, ko = hp == 0, noMp = mpm == 0, spr = f2face(fid) }
end

local function f2group(id)
  if id < 0x10 or id == 0xC0 then return 4 end   -- key items
  if id < 0x30 then return 1 end                    -- items
  if id >= 0x98 and id < 0xC0 then return 2 end     -- tomes
  return 3                                          -- weapons and armour
end

local function f2inventory()
  local list = {}
  for k = 0, F2.slots - 1 do
    local id, q = u8(F2.ids + k), u8(F2.qty + k)
    if id > 0 and q > 0 then list[#list + 1] = { key = k, id = id, qty = q, name = f2item(id), group = f2group(id) } end
  end
  return list
end
local F2USE = { [0x1B] = { hp = -1, mp = -1, party = true } }   -- Cottage (checked in the game, outdoors)

-- ---- alerts -------------------------------------------------------------------------------------------------------
local last, alert, alertTicks, lastGame = nil, nil, 0, nil
local function watch(gameId, sig)
  if lastGame ~= gameId then last, lastGame = nil, gameId end
  if last then
    local changes, msg = 0, nil
    for k, v in pairs(sig) do
      local before = last[k]
      if before == nil then
        if k:sub(1, 1) ~= "s" then changes = changes + 1; msg = v.new end
      elseif v.n > before.n then changes = changes + 1; msg = v.up end
    end
    if changes > 0 and changes <= 3 and msg then alert, alertTicks = msg, 28 end
    if changes > 3 then alert = nil end
  end
  last = {}
  for k, v in pairs(sig) do last[k] = { n = v.n } end
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- pages --------------------------------------------------------------------------------------------------------
local GROUPS = {
  ff1 = { { 1, "ITEMS" }, { 2, "WEAPONS" }, { 3, "ARMOUR" } },
  ff2 = { { 1, "ITEMS" }, { 2, "TOMES" }, { 3, "GEAR" }, { 4, "KEY" } },
}

local function build(ui)
  local isFF1, isFF2 = ff1Valid(), false
  if not isFF1 then isFF2 = ff2Valid() end
  if not isFF1 and not isFF2 then
    return { waiting = true, ready = false }
  end
  local gid = isFF1 and "ff1" or "ff2"
  local out = { waiting = false, ready = true, isFF1 = isFF1, isFF2 = isFF2,
    title = isFF1 and "FINAL FANTASY" or "FINAL FANTASY II" }

  -- party
  local party = {}
  for i = 0, 3 do party[#party + 1] = isFF1 and f1member(i) or f2member(i) end
  local who = math.max(0, math.min(3, tonumber(ui.who) or 0))
  for _, m in ipairs(party) do m.sel = (m.slot == who) end
  for _, p in ipairs(party) do
    if isFF1 then p.subLv = p.sub .. "  " .. p.lvTxt
    else local w = u8(p.base + 0x23); p.subLv = (w > 0x30) and f2item(w) or "Bare Hands" end
  end
  out.party = party
  local G = isFF1 and F1 or F2
  out.gil = commas(u32(G.gil))
  out.time = clock(u32(G.time))
  out.steps = isFF2 and commas(u32(F2.steps)) or ""
  local hpSum, hpMax = 0, 0
  for _, m in ipairs(party) do hpSum, hpMax = hpSum + m.hp, hpMax + m.maxHp end
  out.partyHp = commas(hpSum) .. " / " .. commas(hpMax)
  out.partyPct = pct(hpSum, hpMax)
  out.leaderSpr = party[1].spr

  -- status: the selected member
  local m = party[who + 1]
  local sel = { name = m.name, sub = m.sub, lvTxt = m.lvTxt, hp = m.hp, maxHp = m.maxHp, mp = m.mp, maxMp = m.maxMp,
    hpPct = m.hpPct, mpPct = m.mpPct, low = m.low, spr = m.spr, pos = (who + 1) .. " / 4" }
  local stats, combat, equip, skills = {}, {}, {}, {}
  local eqSel = tonumber(ui.eq) or 1
  if isFF1 then
    local b = m.base
    local labels = { { 0x1D, "STR" }, { 0x1E, "AGL" }, { 0x1F, "INT" }, { 0x20, "STA" }, { 0x21, "LCK" }, { 0x1C, "M.LV" } }
    for _, s in ipairs(labels) do stats[#stats + 1] = { l = s[2], v = tostring(u8(b + s[1])) } end
    local exp = u32(b + 0x10)
    local nextLv = (m.lv < 99) and math.max(0, u32(R.f1exp + 4 * m.lv) - exp) or 0
    sel.exp = commas(exp)
    sel.next = m.lv < 99 and commas(nextLv) or "MAX"
    sel.expPct = (m.lv < 99 and m.lv >= 1) and pct(exp - u32(R.f1exp + 4 * (m.lv - 1)), u32(R.f1exp + 4 * m.lv) - u32(R.f1exp + 4 * (m.lv - 1))) or "100%"
    for k, e in ipairs(F1EQ) do
      local id = u8(b + e[1])
      equip[#equip + 1] = { k = k, lab = e[2], name = id > 0 and f1name(e[3], id) or "-", empty = id == 0, sel = k == eqSel,
        desc = id > 0 and f1desc(e[3], id) or "" }
    end
  else
    local b = m.base
    for k, l in ipairs(F2STATS) do stats[#stats + 1] = { l = l, v = tostring(u8(b + 0x29 + k)) } end
    combat = {
      { l = "Attack", v = tostring(u8(b + 0x22)) },
      { l = "Accuracy", v = u8(b + 0x20) .. " - " .. u8(b + 0x21) .. "%" },
      { l = "Defence", v = tostring(u8(b + 0x33)) },
      { l = "Evasion", v = u8(b + 0x34) .. " - " .. u8(b + 0x35) .. "%" },
      { l = "Magic Def.", v = u8(b + 0x36) .. " - " .. u8(b + 0x37) .. "%" },
    }
    for k = 0, 7 do
      local x, lv = u8(b + 0x4A + 2 * k), u8(b + 0x4B + 2 * k)
      skills[#skills + 1] = { name = SKILLS[k + 1], lv = tostring(lv), pct = pct(x, 100), top = lv >= 8 }
    end
    for k, e in ipairs(F2EQ) do
      local id = u8(b + e[1])
      local nm = (id > 0x30) and f2item(id) or "-"
      equip[#equip + 1] = { k = k, lab = e[2], name = nm, empty = nm == "-", sel = k == eqSel, desc = "" }
    end
  end
  out.prevWho, out.nextWho = (who + 3) % 4, (who + 1) % 4
  out.sel, out.stats, out.combat, out.equip, out.skills = sel, stats, combat, equip, skills
  local eqd = equip[eqSel]
  out.eqDesc = eqd and (eqd.desc ~= "" and eqd.desc or eqd.name) or ""
  out.statView = (ui.sview == "stats") and "stats" or "skills"
  out.showSkills = isFF2 and out.statView == "skills"
  out.showStats = isFF1 or out.statView == "stats"

  -- items
  local inv = isFF1 and f1inventory() or f2inventory()
  local groups = GROUPS[gid]
  local grp = tonumber(ui.grp) or 1
  if grp > #groups then grp = 1 end
  local counts = {}
  for _, it in ipairs(inv) do counts[it.group] = (counts[it.group] or 0) + 1 end
  out.groups = {}
  for _, g in ipairs(groups) do out.groups[#out.groups + 1] = { g = g[1], label = g[2], on = g[1] == grp, n = counts[g[1]] or 0 } end
  local items, selItem = {}, nil
  local want = tonumber(ui.item)
  for _, it in ipairs(inv) do
    if it.group == grp then
      it.sel = (it.key == want)
      it.qtyTxt = "x" .. it.qty
      items[#items + 1] = it
      if it.sel then selItem = it end
    end
  end
  if not selItem and items[1] then selItem = items[1]; items[1].sel = true end
  out.items, out.noItems = items, #items == 0
  out.itemCount = #inv
  local si = { name = "", qty = "", desc = "", usable = false, party = false, has = selItem ~= nil, key = -1 }
  if selItem then
    local eff = isFF1 and (selItem.kind == 1 and F1USE[selItem.id]) or (isFF2 and F2USE[selItem.id])
    si.name, si.qty, si.key = selItem.name, "x" .. selItem.qty, selItem.key
    si.desc = isFF1 and f1desc(selItem.kind, selItem.id) or ""
    si.usable = eff and true or false
    si.party = eff and eff.party or false
    si.single = si.usable and not si.party
    if si.desc == "" then
      si.desc = ({ "A field item.", "A spell tome: use it to learn its magic.", "Equip it from the game's Equipment menu.",
        "A key item." })[selItem.group] or ""
      if si.usable then si.desc = "Fully restores HP and MP for the whole party. The game allows it outdoors only." end
    end
  end
  out.selItem = si
  out.notUsable = selItem ~= nil and not si.usable

  -- magic
  local spells = {}
  local spSel = tonumber(ui.spell) or -1
  local spInfo = { name = "", lv = "", desc = "", pct = "0%", has = false }
  if isFF1 then
    local rows = {}
    for lv = 1, 8 do rows[lv] = { lv = "Lv" .. lv, list = {} } end
    for k = 0, 23 do
      local id = u8(m.base + 0x2D + k)
      if id >= 1 and id <= 64 then
        local lv = ((id - 1) % 32) // 4 + 1
        local s = { k = k, id = id, name = f1spell(id), white = id <= 32, black = id > 32, sel = k == spSel }
        table.insert(rows[lv].list, s)
        if s.sel or (spSel < 0 and not spInfo.has) then
          spInfo = { name = s.name, lv = "Lv " .. lv .. (s.white and "  White" or "  Black"), desc = f1spellDesc(id), has = true, pct = "" }
          s.sel = true; spSel = k
        end
      end
    end
    for lv = 1, 8 do rows[lv].none = #rows[lv].list == 0 end
    out.spellRows = rows
    out.spellCount = 0
    for lv = 1, 8 do out.spellCount = out.spellCount + #rows[lv].list end
  else
    for k = 0, 15 do
      local id = u8(m.base + 0x3A + k)
      if id >= 1 and id <= 40 then
        local x, lv = u8(m.base + 0x5A + 2 * k), u8(m.base + 0x5B + 2 * k)
        local nm = f2item(0x97 + id):gsub(" Tome$", "")
        local s = { k = k, name = nm, lv = tostring(lv), pct = pct(x, 100), sel = k == spSel }
        spells[#spells + 1] = s
        if s.sel or (spSel < 0 and not spInfo.has) then
          spInfo = { name = nm, lv = "Lv " .. lv, desc = (lv >= 16) and "Mastered." or (x .. " / 100 to Lv " .. (lv + 1)),
            pct = s.pct, has = true }
          s.sel = true; spSel = k
        end
      end
    end
    out.spellCount = #spells
  end
  out.spells, out.spInfo, out.noSpells = spells, spInfo, out.spellCount == 0

  -- keywords (FF2)
  local words = {}
  if isFF2 then
    local learned = {}
    for k = 0, 15 do
      local v = u8(F2.words + k)
      if v == 0 or v > #WORDS then break end
      learned[#learned + 1] = v
    end
    local wSel = tonumber(ui.word) or learned[1] or 0
    local wInfo = { name = "", desc = "", has = false }
    for _, v in ipairs(learned) do
      local w = { v = v, name = WORDS[v], sel = v == wSel, locked = false }
      words[#words + 1] = w
      if w.sel then wInfo = { name = w.name, desc = f2wordDesc(v - 1), has = true } end
    end
    for _ = #learned + 1, #WORDS do words[#words + 1] = { v = 0, name = HIDDEN, sel = false, locked = true } end
    out.wInfo = wInfo
    out.wordCount = #learned .. " / " .. #WORDS
    out.noWords = #learned == 0
  end
  out.words = words

  -- alerts: an item found, a level / skill / spell level gained, a keyword learned
  local sig = {}
  for _, it in ipairs(inv) do
    local k = "i" .. (it.kind or 0) .. "_" .. it.id
    local n = (sig[k] and sig[k].n or 0) + it.qty
    sig[k] = { n = n, new = "Obtained " .. it.name, up = "Obtained " .. it.name }
  end
  for _, p in ipairs(party) do
    if isFF1 then
      sig["s" .. p.slot] = { n = p.lv, up = p.name .. " reached Lv " .. p.lv }
    else
      for k = 0, 7 do
        local lv = u8(p.base + 0x4B + 2 * k)
        sig["s" .. p.slot .. "_" .. k] = { n = lv, up = p.name .. ": " .. SKILLS[k + 1] .. " Lv " .. lv }
      end
    end
  end
  if isFF2 then
    for _, w in ipairs(words) do if not w.locked then sig["w" .. w.v] = { n = 1, new = "Learned: " .. w.name } end end
  end
  watch(gid, sig)
  out.hasAlert = alert ~= nil
  out.alertText = alert or ""
  return out
end

local lastGood
function update(ui)
  ui = ui or {}
  local ok, r = pcall(build, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood or { waiting = true, ready = false }
  end
  if r.waiting and tostring(ui.openEarly) == "1" then r.waiting, r.ready, r.notReady = false, true, true end
  if r.ready then
    local page = ui.page or "party"
    r["nav_" .. page] = true
  end
  return r
end

-- ---- taps that change the game (memory-write) ---------------------------------------------------------------------
-- Use a field item from the Items page the way the game's Use command does: heal, then one fewer.
-- Checked in the game's own menus 2026-12-01: FF1 Potion (+50 HP, 99 -> 98), FF2 Cottage (whole party full, 5 -> 4).
actions = {}

local function heal(base, hpOff, eff)
  local hp, hpm, mp, mpm = u16(base + hpOff), u16(base + hpOff + 2), u16(base + hpOff + 4), u16(base + hpOff + 6)
  if hpm == 0 or hpm > 9999 or hp == 0 then return false end
  local changed = false
  if eff.hp and hp < hpm then
    local v = eff.hp < 0 and hpm or math.min(hpm, hp + eff.hp)
    mem.write8(base + hpOff, v & 0xFF); mem.write8(base + hpOff + 1, v >> 8); changed = true
  end
  if eff.mp and mpm > 0 and mp < mpm then
    local v = eff.mp < 0 and mpm or math.min(mpm, mp + eff.mp)
    mem.write8(base + hpOff + 4, v & 0xFF); mem.write8(base + hpOff + 5, v >> 8); changed = true
  end
  return changed
end

function actions.use(key, who)
  key, who = tonumber(key), tonumber(who) or 0
  if not key then return end
  if ff1Valid() then
    local a = F1.inv + 4 * key
    local t, id, q = u8(a), u8(a + 1), u8(a + 2)
    local eff = (t == 1) and F1USE[id]
    if not eff or q < 1 then return end
    local used = false
    for i = 0, 3 do
      if eff.party or i == who then
        if heal(F1.party + F1.size * i, 0x14, eff) then used = true end
      end
    end
    if not used then return end
    if q == 1 then mem.write8(a, 0); mem.write8(a + 1, 0); mem.write8(a + 2, 0) else mem.write8(a + 2, q - 1) end
  elseif ff2Valid() then
    local id, q = u8(F2.ids + key), u8(F2.qty + key)
    local eff = F2USE[id]
    if not eff or q < 1 then return end
    local used = false
    for i = 0, 3 do
      if eff.party or i == who then
        if heal(F2.party + F2.size * i, 0x12, eff) then used = true end
      end
    end
    if not used then return end
    if q == 1 then mem.write8(F2.qty + key, 0); mem.write8(F2.ids + key, 0) else mem.write8(F2.qty + key, q - 1) end
  end
end

-- ---- probe ----------------------------------------------------------------------------------------------------------
function probe()
  if CODE ~= "BFFE" and CODE ~= "BFFP" then
    return false, "This pack is made for Final Fantasy I & II: Dawn of Souls (USA or Europe). This ROM is " .. tostring(CODE) .. "."
  end
  if f1name(1, 1) ~= "Potion" or f2item(0x10) ~= "Potion" then
    return false, "This copy of Dawn of Souls isn't one the pack was made for: it may be a translation or a romhack."
  end
  return true
end
