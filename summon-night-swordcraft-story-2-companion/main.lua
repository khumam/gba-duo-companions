-- Summon Night: Swordcraft Story 2 (USA, BSKE). Addresses and how they were checked: NOTES.md.
local P = 0x02001000
local LEVEL, RANK, NAME, MAXHP, HP = P + 0x01, P + 0x02, P + 0x04, P + 0x1E, P + 0x20
local ATK, DEF, AGL, EQUIP, ACC = P + 0x22, P + 0x2C, P + 0x36, P + 0x40, P + 0x43
local EXP, NEXT, PARTNER, PNAME, MAG = P + 0x4C, P + 0x50, P + 0x54, P + 0x56, P + 0x70
local SUPPORT, MAGIC, WEAPONS, ORDER = P + 0x7C, P + 0x80, P + 0xC0, P + 0x408
local ITEMS, TECH, SEEN, MONEY, PLACE = P + 0x42B, P + 0x4FA, P + 0x514, P + 0x524, P + 0x528

-- a battle keeps its own copy of HP and writes it back when it ends, so a heal made meanwhile is lost with the item.
-- This IWRAM pointer holds FIELD_CB everywhere outside battle (field, menus, talk) and a RAM routine inside one.
local CALLBACK, FIELD_CB = 0x03002D04, 0x08003A29
local ITEMDB, WEAPDB, MAGDB, FOEDB = 0x084E0B28, 0x084E7248, 0x084EDF98, 0x084F4984
local ICONS, ICONPAL, ICONBANK = 0x0894980C, 0x0894CA8C, 0x084F091C
local CURSOR, CURPAL, PICS = 0x089A332C, 0x089A376C, 0x089A5C7C
local PICSIZES = { 368,448,464,368,432,560,416,432,416,432,512,512,448,560,496,560,544,528,592,560,512,416,544,576,592,608,416,400,608,480,576,640,656,704,688,704,640,560,688,736,464,480,544,496,464,544,576,576,512,544,656,528,592,528,656,736,736,592,704,704,688,720,688,752,656,768,560,496,736,768,800,656,704,848,864,880,816,752,816,784,400,400,480,432,432,496,416,432,464,448,448,464,464,512,496,496,608,528,528,544,464,480,496,544,528,528,464,432,576,480,528,496,608,592,608,672,656,560,656,608,352,368,432,368,400,464,400,432,384,432,400,400,400,416,400,384,416,416,416,400,400,400,416,432,400,448,416,416,400,448,448,448,400,464,448,480,416,416,432,448,384,400,400,384,400,464,432,416,416,416,416,416,400,432,416,432,480,416,416,432,432,432,400,432,432,416,400,416,432,432,416,480,416,448,432,432,496,448,480 }

local RANKS = { [0] = "Apprentice", "Amateur", "Pro", "Famous", "Master", "Hero", "Legend" }
local UNKNOWN = "?????????"
local TYPES = { [0] = "Sword", "Axe", "Spear", "Knuckle", "Drill" }
local FOES = 123

-- ---- text: the game keeps it as Shift-JIS full-width letters -----------------------------------------------------
local PUNCT = { [0x40] = " ", [0x43] = ",", [0x44] = ".", [0x46] = ":", [0x48] = "?", [0x49] = "!", [0x5E] = "/",
  [0x63] = "...", [0x65] = "'", [0x66] = "'", [0x67] = "\"", [0x68] = "\"", [0x69] = "(", [0x6A] = ")",
  [0x7B] = "+", [0x7C] = "-", [0x93] = "%", [0x95] = "&", [0x97] = " " }
local function sjis(addr, max)
  local s = mem.read(addr, max or 64)
  local out, i = {}, 1
  while i < #s do
    local a, b = s:byte(i), s:byte(i + 1)
    if a == 0 then break end
    if a == 0x82 and b >= 0x4F and b <= 0x58 then out[#out + 1] = string.char(48 + b - 0x4F)
    elseif a == 0x82 and b >= 0x60 and b <= 0x79 then out[#out + 1] = string.char(65 + b - 0x60)
    elseif a == 0x82 and b >= 0x81 and b <= 0x9A then out[#out + 1] = string.char(97 + b - 0x81)
    elseif a == 0x81 and PUNCT[b] then out[#out + 1] = PUNCT[b] end
    i = i + 2
  end
  return (table.concat(out):gsub("  +", " "))
end

local cache = {}
local function cached(key, fn)
  local v = cache[key]
  if v == nil then v = fn(); cache[key] = v end
  return v
end

-- ---- ROM records ---------------------------------------------------------------------------------------------------
local function item(id)
  return cached("i" .. id, function()
    local a = ITEMDB + id * 0x84
    return { name = sjis(a, 34), icon = mem.u8(a + 0x23), hp = mem.u16(a + 0x30), dur = mem.u16(a + 0x32),
      desc = sjis(a + 0x3A, 72) }
  end)
end
local function weapon(id)
  return cached("w" .. id, function()
    local a = WEAPDB + id * 0x84
    local function s16(o) local v = mem.u16(a + o); return v >= 0x8000 and v - 0x10000 or v end
    return { name = sjis(a, 34), type = mem.u8(a + 0x22), atk = s16(0x2A), def = s16(0x2C), agl = s16(0x2E),
      dur = mem.u8(a + 0x30), desc = sjis(a + 0x38, 72) }
  end)
end
local function itemType(id)
  if id < 50 then return "Recover" elseif id < 100 then return "Wpn Mat" elseif id < 150 then return "Equipment" end
  return "Quest Item"
end

-- ---- graphics, all from the player's ROM ---------------------------------------------------------------------------
local function icon(i)
  return gfx.decode({ tiles = ICONS + i * 0x80, palette = ICONPAL + 32 * mem.u8(ICONBANK + i), width = 16, height = 16 })
end

-- a weapon's picture: BIOS RLE block holding "CG4 " (header 0x30, 64x64 tiles, then palettes). Cut to its own pixels.
local function picture(id)
  return cached("p" .. id, function()
    local at = PICS
    for i = 1, id do at = at + PICSIZES[i] end
    if mem.u8(at) ~= 0x30 or mem.read(at + 5, 3) ~= "CG4" then return false end
    local need, i, raw, out, n = 0x850, 5, mem.read(at, 1100), {}, 0
    while n < need and i <= #raw do
      local f = raw:byte(i)
      if f >= 128 then
        local c = (f & 127) + 3
        out[#out + 1] = string.rep(raw:sub(i + 1, i + 1), c); n = n + c; i = i + 2
      else
        out[#out + 1] = raw:sub(i + 1, i + 1 + f); n = n + f + 1; i = i + 2 + f
      end
    end
    local d = table.concat(out)
    if #d < need then return false end
    local px, x0, y0, x1, y1 = {}, 64, 64, -1, -1
    for t = 0, 63 do
      for y = 0, 7 do
        local at4 = 0x31 + t * 32 + y * 4
        local a, b, c, e = d:byte(at4, at4 + 3)
        if a + b + c + e > 0 then
          local row = { a, b, c, e }
          for x = 0, 7 do
            local v = (row[x // 2 + 1] >> ((x & 1) * 4)) & 15
            if v > 0 then
              local X, Y = (t % 8) * 8 + x, (t // 8) * 8 + y
              px[Y * 64 + X] = v
              if X < x0 then x0 = X end
              if X > x1 then x1 = X end
              if Y < y0 then y0 = Y end
              if Y > y1 then y1 = Y end
            end
          end
        end
      end
    end
    if x1 < 0 then return false end
    local w, h = x1 - x0 + 1, y1 - y0 + 1
    local cw, ch = (w + 7) // 8 * 8, (h + 7) // 8 * 8
    local ox, oy = (cw - w) // 2, (ch - h) // 2
    local tiles = {}
    for ty = 0, ch // 8 - 1 do
      for tx = 0, cw // 8 - 1 do
        local bytes = {}
        for y = 0, 7 do
          for bx = 0, 3 do
            local v = 0
            for k = 0, 1 do
              local X, Y = tx * 8 + bx * 2 + k - ox + x0, ty * 8 + y - oy + y0
              if X >= x0 and X <= x1 and Y >= y0 and Y <= y1 then v = v | ((px[Y * 64 + X] or 0) << (4 * k)) end
            end
            bytes[#bytes + 1] = string.char(v)
          end
        end
        tiles[#tiles + 1] = table.concat(bytes)
      end
    end
    local ok, key = pcall(gfx.decode, { tiles = table.concat(tiles), palette = d:sub(0x831, 0x850), width = cw, height = ch })
    if not ok then return false end
    return { key = key, w = cw, h = ch }
  end)
end

-- the picture scaled to fit a box of the layout (sizes in ap; 1 ap = 2.168 px)
local function fitted(id, boxW, boxH)
  local p = picture(id)
  if not p then return nil end
  local k = math.min(boxW / p.w, boxH / p.h, 2)
  local w, h = p.w * k, p.h * k
  return { src = p.key, w = string.format("%.1fpx", w * 2.168), h = string.format("%.1fpx", h * 2.168),
    x = string.format("%.1fpx", (boxW - w) / 2 * 2.168), y = string.format("%.1fpx", (boxH - h) / 2 * 2.168) }
end

-- ---- live state ----------------------------------------------------------------------------------------------------
local function playing()
  local lv, max, hp = mem.u8(LEVEL), mem.u16(MAXHP), mem.u16(HP)
  -- No save needed: a new game builds this block at Character Select with a Japanese place name; once the story
  -- starts the place is written in full-width letters (0x82..).
  return lv >= 1 and lv <= 99 and max > 0 and max <= 9999 and hp <= max and mem.u8(NAME) == 0x82 and mem.u8(PLACE) == 0x82
end

local function ms16(a) local v = mem.u16(a); return v >= 0x8000 and v - 0x10000 or v end

local function magicAt(k)   -- learned spell record k: id, uses left, max uses
  if k > 15 then return nil end
  local a = MAGIC + k * 4
  local id, cur, max = mem.u8(a), mem.u8(a + 2), mem.u8(a + 3)
  if id >= 40 or max == 0 then return nil end
  local r = MAGDB + id * 0x70
  return { id = id, name = sjis(r, 34), icon = mem.u8(r + 0x22), cur = cur, max = max, desc = sjis(r + 0x26, 72) }
end

-- the partner's four support slots hold spells (high bit set: learned record index) or item ids
local function supportAt(k)
  if mem.u8(PARTNER) == 0xFF then return nil end
  local b = mem.u8(SUPPORT + k)
  if b >= 0x80 then
    local m = magicAt(b - 0x80)
    return m and { spell = true, id = m.id, name = m.name, icon = m.icon, n = m.cur } or nil
  end
  if b >= 200 or mem.u8(ITEMS + b) == 0 then return nil end
  local it = item(b)
  return { spell = false, id = b, name = it.name, icon = it.icon, n = mem.u8(ITEMS + b) }
end

local function inBattle() return mem.u32(CALLBACK) ~= FIELD_CB end

local function slot(i)
  if i > 34 then return nil end
  local a = WEAPONS + i * 24
  local id = mem.u8(a + 1)
  if id >= 200 then return nil end
  local db = weapon(id)
  if db.name == "" then return nil end
  return { slot = i, id = id, db = db, dur = mem.u8(a + 2), durMax = mem.u8(a + 3), tec = mem.u8(a + 5),
    atk = ms16(a + 0xC), def = ms16(a + 0xE), agl = ms16(a + 0x10) }
end

local function weaponList()
  local out, used = {}, {}
  for i = 0, 34 do
    local s = mem.u8(ORDER + i)
    if s <= 34 and not used[s] then
      used[s] = true
      local w = slot(s)
      if w then out[#out + 1] = w end
    end
  end
  return out
end

local function ratio(a, b) if b == 0 then return 0 end return math.min(1, a / b) end
local function pct(a, b) return string.format("%d%%", math.floor(ratio(a, b) * 100 + 0.5)) end
local function bit(base, n) return (mem.u8(base + n // 8) >> (n % 8)) & 1 == 1 end
local function equippedAs(s)
  for k = 0, 2 do if mem.u8(EQUIP + k) == s then return k + 1 end end
  return nil
end

-- ---- pages ---------------------------------------------------------------------------------------------------------
local function statusPage(ui, out)
  out.cols = {}
  for k = 0, 3 do
    local w = k > 0 and slot(mem.u8(EQUIP + k - 1)) or nil
    -- the game's cached totals are in the order slot 1, 2, 3, bare hand
    local c = k == 0 and 3 or k - 1
    out.cols[k + 1] = { atk = ms16(ATK + 2 * c), def = ms16(DEF + 2 * c), agl = ms16(AGL + 2 * c),
      dur = w and w.dur or 0, tec = w and w.tec or 0, icon = w and icon(w.db.type) or "" }
  end
  for k = 1, 4 do for key, v in pairs(out.cols[k]) do out["c" .. k .. key] = v end end
  out.c1has, out.c2has, out.c3has, out.c4has = false, out.c2icon ~= "", out.c3icon ~= "", out.c4icon ~= ""
  out.exp, out.next = mem.u32(EXP), mem.u32(NEXT)
  out.money = mem.u32(MONEY) .. " b"
  out.owned = "weapons " .. #weaponList() .. " / 35"
  out.place = sjis(PLACE, 48)
  out.rank = RANKS[mem.u8(RANK)] or ""
end

local function equipPage(ui, out)
  local sel = tonumber(ui.eq) or 1
  out.eqRows = {}
  for k = 1, 3 do
    local w = slot(mem.u8(EQUIP + k - 1))
    out.eqRows[k] = { k = k, on = k == sel, has = w ~= nil, empty = w == nil, icon = w and icon(w.db.type) or "",
      name = w and w.db.name or "- - - - - - - -", dur = w and ("DUR " .. w.dur .. " / " .. w.durMax) or "",
      ratio = w and ratio(w.dur, w.durMax) or 0 }
  end
  local a = mem.u8(ACC)
  local acc = a < 200 and item(a) or nil
  out.accHas = acc ~= nil and acc.name ~= ""
  out.accIcon = out.accHas and icon(acc.icon) or ""
  out.accName = out.accHas and acc.name or "- - - - - - - -"
  local w = slot(mem.u8(EQUIP + sel - 1))
  out.eqSel = w and { has = true, name = w.db.name, atk = w.atk, def = w.def, agl = w.agl, tec = w.tec .. " / 255",
    left = pct(w.dur, w.durMax), desc = w.db.desc, pic = fitted(w.id, 66, 36) } or { has = false, name = "No weapon",
    atk = "-", def = "-", agl = "-", tec = "-", left = "-", desc = "Nothing equipped in slot " .. sel .. "." }
end

local function itemList(lo, hi)
  local out = {}
  for id = lo, hi do
    local n = mem.u8(ITEMS + id)
    if n > 0 and n <= 99 then
      local it = item(id)
      if it.name ~= "" then out[#out + 1] = { id = id, n = n, db = it } end
    end
  end
  return out
end

local function itemPage(ui, out)
  local list = itemList(0, 149)
  local sel = tonumber(ui.item)
  local chosen
  for _, e in ipairs(list) do if e.id == sel then chosen = e end end
  chosen = chosen or list[1]
  out.items = {}
  local worn = {}   -- the game marks the partner's support items with an E
  for k = 0, 3 do
    local e = supportAt(k)
    if e and not e.spell then worn[e.id] = true end
  end
  for i, e in ipairs(list) do
    out.items[i] = { id = e.id, name = e.db.name, count = "x " .. e.n, icon = icon(e.db.icon), on = e == chosen, eq = worn[e.id] == true }
  end
  out.noItems = #list == 0
  local s = { has = chosen ~= nil, name = "", type = "-", desc = "No items yet.", kind = "", amount = "", change = "",
    note = "", who = sjis(NAME, 24), ratio = 0, gain = "", maxText = "", canUse = false, full = false, battle = false, hpItem = false, id = -1 }
  if chosen then
    local db, hp, max = chosen.db, mem.u16(HP), mem.u16(MAXHP)
    s.id, s.name, s.type, s.desc = chosen.id, db.name, itemType(chosen.id), db.desc
    if chosen.id < 50 and db.hp > 0 then
      local after = math.min(max, hp + db.hp)
      s.kind, s.amount, s.hpItem = "HP", "+ " .. db.hp, true
      s.change, s.ratio = hp .. " -> " .. after, ratio(hp, max)
      s.maxText, s.gain = "max " .. max, "+" .. (after - hp)
      s.battle = inBattle()
      s.canUse, s.full = not s.battle and hp < max and hp > 0, not s.battle and hp >= max
      s.note = s.battle and "HP after battle" or "USE changes the game"
    elseif chosen.id < 50 and db.dur > 0 then
      s.kind, s.amount, s.note = "DUR", "+ " .. db.dur, "Use it from the game's menu"
    end
  end
  s.noUse = not s.canUse and not s.full and not s.battle
  out.sel = s
end

local function weaponPage(ui, out)
  local list = weaponList()
  local sel = tonumber(ui.wslot)
  local chosen
  for _, w in ipairs(list) do if w.slot == sel then chosen = w end end
  chosen = chosen or list[1]
  out.weapons = {}
  for i, w in ipairs(list) do
    out.weapons[i] = { slot = w.slot, name = w.db.name, icon = icon(w.db.type), on = w == chosen,
      eq = equippedAs(w.slot) ~= nil }
  end
  out.weaponCount = #list .. " / 35"
  out.noWeapons = #list == 0
  if chosen then
    local base = slot(mem.u8(EQUIP))
    local cmp = ""
    if base and base.slot ~= chosen.slot then
      local d = chosen.atk - base.atk
      cmp = "vs equipped 1:  ATK " .. (d >= 0 and "+" or "") .. d
    elseif equippedAs(chosen.slot) then cmp = "equipped in slot " .. equippedAs(chosen.slot) end
    out.wsel = { has = true, atk = chosen.atk, def = chosen.def, agl = chosen.agl, dur = chosen.dur .. " / " .. chosen.durMax,
      durRatio = ratio(chosen.dur, chosen.durMax), tec = chosen.tec .. " / 255", tecRatio = chosen.tec / 255, cmp = cmp,
      desc = chosen.db.desc, pic = fitted(chosen.id, 74, 46) }
  else
    out.wsel = { has = false, desc = "No weapons forged yet." }
  end
end

local function supportPage(ui, out)
  local has = mem.u8(PARTNER) ~= 0xFF and mem.u8(PNAME) == 0x82
  out.partner = has and sjis(PNAME, 24) or UNKNOWN
  out.partnerSub = has and "partner" or "not met yet"
  out.mag = has and tostring(mem.u16(MAG)) or "-"
  out.supports = {}
  local worn = {}
  for k = 0, 3 do
    local e = supportAt(k)
    if e and e.spell then worn[e.id] = true end
    out.supports[k + 1] = { k = k + 1, has = e ~= nil, empty = e == nil, icon = e and icon(e.icon) or "",
      name = e and e.name or "- - - - - - - -", count = e and ("x " .. e.n) or "" }
  end
  out.magics = {}
  local chosen = tonumber(ui.magic)
  for k = 0, 15 do
    local m = has and magicAt(k)
    if m then
      out.magics[#out.magics + 1] = { id = m.id, name = m.name, icon = icon(m.icon), count = m.cur .. " / " .. m.max,
        desc = m.desc, on = chosen == m.id, eq = worn[m.id] == true, has = true }
    end
  end
  out.magicNote = "toca un hechizo para leerlo"
  for _, m in ipairs(out.magics) do if m.on then out.magicNote = m.desc end end
  if #out.magics == 0 then
    for k = 1, 3 do out.magics[k] = { id = -1, name = UNKNOWN, icon = "", count = "", has = false, off = true } end
    out.magicNote = "se muestra al aprenderlo"
  end
end

local function morePage(ui, out)
  local cat = ui.cat or "best"
  local kind = tonumber(ui.kind) or 0
  local quest = itemList(150, 199)
  local tech = {}
  for t = 0, 4 do
    local n = 0
    for i = 0, 39 do if bit(TECH, t * 40 + i) then n = n + 1 end end
    tech[t] = n
  end
  local seen = 0
  for i = 0, FOES - 1 do if bit(SEEN, i) then seen = seen + 1 end end
  out.questCount = #quest .. " held"
  out.techCount = "Sword " .. tech[0] .. "  Axe " .. tech[1] .. "  Spear " .. tech[2]
  out.techCount2 = "Knuckle " .. tech[3] .. "  Drill " .. tech[4]
  out.seenCount = seen .. " recorded"
  out.questOn, out.techOn, out.bestOn = cat == "quest", cat == "tech", cat == "best"
  out.questIcon = quest[1] and icon(quest[1].db.icon) or icon(6)
  out.techIcon, out.bestIcon = icon(kind), "asset:img/emblem.png"
  out.listTitle = cat == "quest" and "quest" or (cat == "tech" and "tech" or "best")
  out.isQuest, out.isTech, out.isBest = out.questOn, out.techOn, out.bestOn
  out.notTech = not out.techOn
  out.kindName = TYPES[kind] .. "  >"
  out.nextKind = (kind + 1) % 5
  local rows, sel, foot = {}, tonumber(ui.row), "tap a row for details"
  if cat == "quest" then
    for i, e in ipairs(quest) do
      rows[i] = { id = e.id, no = "", name = e.db.name, icon = icon(e.db.icon), on = sel == e.id, has = true }
      if sel == e.id then foot = e.db.desc end
    end
    if #rows == 0 then foot = "No quest items yet." end
  elseif cat == "tech" then
    for i = 0, 39 do
      local id = kind * 40 + i
      local db = weapon(id)
      if db.name == "" then break end
      local known = bit(TECH, id)
      rows[#rows + 1] = { id = id, no = string.format("%02d", i + 1), name = known and db.name or UNKNOWN, on = sel == id,
        unseen = not known }
      if sel == id then
        foot = known and ("ATK " .. db.atk .. "  DEF " .. db.def .. "  AGL " .. db.agl .. "  DUR " .. db.dur) or "Not learned yet."
      end
    end
  else
    for i = 0, FOES - 1 do
      local a = FOEDB + i * 0xB8
      local known = bit(SEEN, i)
      rows[#rows + 1] = { id = i, no = string.format("%03d", i + 1), name = known and cached("f" .. i, function() return sjis(a, 34) end) or UNKNOWN,
        on = sel == i, unseen = not known }
      if sel == i then
        foot = known and ("Lv " .. mem.u16(a + 0x22) .. "  HP " .. mem.u16(a + 0x24) .. "  ATK " .. mem.u16(a + 0x26) ..
          "  DEF " .. mem.u16(a + 0x28) .. "  AGL " .. mem.u16(a + 0x2A)) or "Not recorded yet."
      end
    end
  end
  out.rows, out.foot = rows, foot
end

-- ---- alerts: found items / new weapons / level / low HP / low DUR (ignored on the first tick and on big jumps) ----
local last, alert, ticks = nil, nil, 0
local function snapshot()
  local s = { lv = mem.u8(LEVEL), items = { mem.read(ITEMS, 200):byte(1, 200) }, weapons = {}, low = mem.u16(HP) * 4 <= mem.u16(MAXHP) }
  for i = 0, 34 do s.weapons[i] = mem.u8(WEAPONS + i * 24 + 1) end
  s.worn = {}
  for k = 0, 2 do
    local w = slot(mem.u8(EQUIP + k))
    s.worn[k] = w ~= nil and w.durMax > 0 and w.dur * 5 <= w.durMax
  end
  return s
end
local function watch()
  local s = snapshot()
  if ticks > 0 then ticks = ticks - 1 else alert = nil end
  if last then
    local new
    local got, gotId = 0, nil
    for id = 1, 200 do if s.items[id] > last.items[id] then got = got + 1; gotId = id - 1 end end
    local forged, forgedSlot = 0, nil
    for i = 0, 34 do if s.weapons[i] < 200 and last.weapons[i] >= 200 then forged = forged + 1; forgedSlot = i end end
    if s.lv > last.lv and s.lv - last.lv <= 3 then new = { text = "LEVEL UP   Lv " .. s.lv, page = "status" }
    elseif forged == 1 then new = { text = "NEW WEAPON   " .. weapon(s.weapons[forgedSlot]).name, page = "weapon", key = "wslot", value = forgedSlot }
    elseif got >= 1 and got <= 3 and item(gotId).name ~= "" then
      new = { text = "NEW ITEM   " .. item(gotId).name .. " x" .. s.items[gotId + 1], page = gotId >= 150 and "more" or "item",
        key = gotId >= 150 and "row" or "item", value = gotId, cat = gotId >= 150 and "quest" or nil }
    elseif s.low and not last.low then new = { text = "LOW HP", page = "item" }
    else
      for k = 0, 2 do if s.worn[k] and not last.worn[k] then new = { text = "LOW DUR   weapon " .. (k + 1), page = "equip", key = "eq", value = k + 1 } end end
    end
    if new then alert, ticks = new, 24 end
  end
  last = s
end

-- ---- update --------------------------------------------------------------------------------------------------------
local PAGES = { equip = equipPage, support = supportPage, item = itemPage, weapon = weaponPage, status = statusPage, more = morePage }
local function baseUpdate(ui)
  if not playing() then last, alert, ticks = nil, nil, 0; return { waiting = true, ready = false } end
  watch()
  local out = { waiting = false, ready = true }
  local hp, max = mem.u16(HP), mem.u16(MAXHP)
  out.hp, out.hpMax, out.hpRatio, out.hpText = hp, max, ratio(hp, max), hp .. " / " .. max
  out.lv, out.name = mem.u8(LEVEL), sjis(NAME, 24)
  out.cursor = gfx.decode({ tiles = CURSOR, palette = CURPAL, width = 16, height = 16 })
  out.alertOn = alert ~= nil
  out.alert = alert and { text = alert.text, page = alert.page } or { text = "", page = "status" }
  local fn = PAGES[ui.page or "status"]
  if fn then fn(ui, out) end
  return out
end

local lastGood
function update(ui)
  ui = ui or {}
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.waiting and tostring(ui.openEarly) == "1" then r.waiting, r.ready = false, true end
  if r and r.ready then r["nav_" .. (ui.page or "status")] = true end
  return r
end

-- ---- taps ----------------------------------------------------------------------------------------------------------
actions = {}
-- tapping the alert banner: open the page it is about, with that row chosen
function actions.openAlert()
  if not alert then return end
  local set = {}
  if alert.key then set[alert.key] = alert.value end
  if alert.cat then set.cat = alert.cat end
  local page = alert.page
  alert, ticks = nil, 0
  return { set = set, navigate = page }
end

-- a support slot opens what it holds: a spell is read in place, an item goes to the Item page
function actions.openSupport(k)
  k = tonumber(k) or 0
  if k < 1 or k > 4 then return end
  local e = supportAt(k - 1)
  if not e then return end
  if e.spell then return { set = { magic = tostring(e.id) } } end
  return { set = { item = tostring(e.id) }, navigate = "item" }
end

-- the one change to the game (memory-write): use a healing item as the Item menu does, HP up and one fewer
function actions.useItem(id)
  id = tonumber(id)
  if not id or id < 0 or id >= 50 or not playing() or inBattle() then return end
  local n, hp, max, heal = mem.u8(ITEMS + id), mem.u16(HP), mem.u16(MAXHP), item(id).hp
  if n < 1 or n > 99 or heal == 0 or hp == 0 or hp >= max then return end
  mem.write16(HP, math.min(max, hp + heal))
  mem.write8(ITEMS + id, n - 1)
end

-- ---- probe: the USA release this pack was mapped on ----------------------------------------------------------------
function probe()
  if mem.read(0x080000AC, 4) ~= "BSKE" then
    return false, "This pack is made for Summon Night: Swordcraft Story 2 (USA)."
  end
  if sjis(ITEMDB, 20) ~= "Bandage" or sjis(WEAPDB, 34) ~= "Amateur Knife" then
    return false, "This copy of Swordcraft Story 2 isn't one the pack was made for: it may be a translation or a romhack."
  end
  return true
end
