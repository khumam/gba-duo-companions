-- Lufia: The Ruins of Lore (USA, AGDE) companion. Live from RAM, names and descriptions read from the player's ROM.
-- Addresses and how they were found: NOTES.md.

local CHARS, SIZE = 0x0203D198, 0xC8
local PARTY_N, PARTY = 0x0203BC9F, 0x0203BCA0
local GOLD, TIME_BASE, TIME_RUN = 0x0203BC98, 0x0203BC94, 0x03005970
local STATE, FIELD = 0x03005974, 0x08030211
local TITLE = { [0x0807CD49] = true, [0x0807AA31] = true }
local INV, SEEN = 0x0203E110, 0x0203E848

-- one table holds every item id; the inventory counts are indexed the same way
local T_EQUIP, T_SKILL, T_MONSTER = 0x086FDEE8, 0x086EC50C, 0x086D7490
local EQUIP_N, ITEM_FIRST, ITEM_END, DISC_FIRST, ITEM_LAST = 308, 308, 390, 391, 401
local MONSTERS = 198
-- bit of each roster id in an equipment record's "who can wear it" byte
local USER = { 1, 2, 4, 16, 8 }
-- by roster id: the hero (1) has a player-chosen name
local BBTN = { "Knife", "Rope", "Fire", "Hammer" }
local FACE = { "jacob", "torma", "rami", "bau" }
local SLOT_TAG = { "WPN", "ARM", "SHD", "HLM", "ACC" }
local CATS = { "Monsters", "Weapons", "Shields", "Armor", "Helmets", "Accessories" }
local CAT_SLOT = { [2] = 0, [3] = 2, [4] = 1, [5] = 3, [6] = 4 }

local started, permText = false, "OFF"
local view = { who = 0, tab = 0, item = nil, skill = nil, cat = 0, top = 0, slot = nil, pick = nil, note = "", noteT = 0 }

-- ------------------------------------------------------------------ ROM
local names, descs = {}, {}
local function romText(addr, n)
  local s = mem.read(addr, n):match("^%Z*")
  return (s:gsub("\\n", " "):gsub("[^\32-\126]", ""))
end

local function itemAddr(id) return T_EQUIP + id * 232 end

local function cached(t, key, addr, n)
  local s = t[key]
  if not s then
    s = romText(addr, n)
    t[key] = s
  end
  return s
end

local function itemName(id) return cached(names, id, itemAddr(id), 22) end
local function itemDesc(id) return cached(descs, id, itemAddr(id) + 22, 70) end

-- skill descriptions are two fixed-width lines, 34 bytes apart
local function descAt(key, addr)
  local s = descs[key]
  if not s then
    s = (romText(addr, 34) .. " " .. romText(addr + 34, 34)):gsub("%s+$", "")
    descs[key] = s
  end
  return s
end

local function slotOf(id) return mem.u8(T_EQUIP + id * 232 + 0x8C) end
local function canWear(id, roster) return mem.u8(T_EQUIP + id * 232 + 0x9A) & (USER[roster] or 0) ~= 0 end

local bySlot
local function slotList(slot)
  if not bySlot then
    bySlot = { [0] = {}, {}, {}, {}, {} }
    for id = 1, EQUIP_N - 1 do
      local t = bySlot[slotOf(id)]
      if t then t[#t + 1] = id end
    end
  end
  return bySlot[slot]
end

-- ------------------------------------------------------------------ RAM
local function count(id) return mem.u32(INV + id * 4) >> 1 end

local function member(roster)
  local b = CHARS + (roster - 1) * SIZE
  local name = mem.read(b, 8):match("^%Z*")
  local m = {
    roster = roster, base = b, name = name,
    lv = mem.u8(b + 0x12),
    hp = mem.u16(b + 0x14), hpMax = math.min(mem.u16(b + 0x18), 999),
    ap = mem.u16(b + 0x1A), apMax = math.min(mem.u16(b + 0x1E), 999),
    ip = math.min(mem.u16(b + 0x20), 255),
  }
  m.hp, m.ap = math.min(m.hp, 999), math.min(m.ap, 999)
  return m
end

local function party()
  local n = mem.u8(PARTY_N)
  if n < 1 or n > 4 then return nil end
  local out = {}
  for i = 0, n - 1 do
    local r = mem.u8(PARTY + i)
    if r < 1 or r > 8 then return nil end
    local m = member(r)
    if not m.name:match("^[\32-\126]+$") or m.hpMax == 0 or m.lv == 0 or m.lv > 99 then return nil end
    out[#out + 1] = m
  end
  return out
end

local function worn(m, slot) return mem.u16(m.base + 0x38 + slot * 2) >> 1 end

local function skillsOf(m)
  local bytes, out = mem.read(m.base + 0xA0, 0x28), {}
  for id = 1, 0x28 * 8 - 1 do
    if bytes:byte(id // 8 + 1) >> (id % 8) & 1 == 1 then out[#out + 1] = id end
  end
  return out
end

local function commas(n)
  local s = tostring(n)
  local r = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (r:gsub("^,", ""))
end

local function width(v, max, full)
  if max <= 0 or v <= 0 then return "0px" end
  return string.format("%.2fpx", math.max(1, math.min(1, v / max) * (full - 2)) * 2.168)
end

-- one screenful of a list; view.top is the first row shown
local function window(list, size)
  local pages = math.max(1, (#list + size - 1) // size)
  local page = math.max(0, math.min(view.top, pages - 1))
  view.top = page
  local out = {}
  for i = page * size + 1, math.min(#list, (page + 1) * size) do out[#out + 1] = list[i] end
  return out, pages > 1, (page + 1) .. "/" .. pages
end

-- what an item gives back: hp, ap (nil when the pack can't use it)
local function heal(id)
  if id < ITEM_FIRST or id >= DISC_FIRST then return nil end
  local d = itemDesc(id)
  if d:match("^Fully restores HP and AP") then return 999, 999 end
  if not d:match("^Restores") then return nil end
  local hp, ap = tonumber(d:match("(%d+) HP")), tonumber(d:match("(%d+) AP"))
  if hp or ap then return hp or 0, ap or 0 end
end

local function note(s) view.note, view.noteT = s, 12 end

function probe()
  if game.code ~= "AGDE" or romText(T_EQUIP + 232, 22) ~= "Sharp Bone" then
    return false, "Only Lufia: The Ruins of Lore (USA) is supported"
  end
  return true
end

-- ------------------------------------------------------------------ actions
actions = {}
local REFUSED = "Turn on GAME CHANGES in Options"

local function who(list) return list[math.min(view.who, #list - 1) + 1] end

function actions.pickMember(i) view.who, view.top, view.skill, view.slot = tonumber(i), 0, nil, nil end
function actions.itemTab(i) view.tab, view.top, view.item = tonumber(i), 0, nil end
function actions.pickItem(id) view.item = tonumber(id) end
function actions.pickSkill(id) view.skill = tonumber(id) end
function actions.pickCat(i) view.cat, view.top = tonumber(i), 0 end
function actions.page(d) view.top = math.max(0, view.top + tonumber(d)) end
function actions.openEquip(slot) view.slot, view.pick, view.top, view.note = tonumber(slot), nil, 0, "" end
function actions.pickEquip(id) view.pick = tonumber(id) end
function actions.closePop() view.slot, view.top = nil, 0 end
function actions.keepPop() end

local BUSY = "Do this while walking around"

function actions.useOn(i)
  view.who = tonumber(i)
  local list, id = party(), view.item
  if not list or not id then return end
  local hp, ap = heal(id)
  if not hp or count(id) == 0 then return end
  local m = who(list)
  if mem.u32(STATE) ~= FIELD then return note(BUSY) end
  if m.hp == 0 then return note(m.name .. " is down") end
  local newHp, newAp = math.min(m.hpMax, m.hp + hp), math.min(m.apMax, m.ap + ap)
  if newHp <= m.hp and newAp <= m.ap then return note("No effect") end
  if newHp > m.hp and not mem.write16(m.base + 0x14, newHp) then return note(REFUSED) end
  if newAp > m.ap and not mem.write16(m.base + 0x1A, newAp) then return note(REFUSED) end
  local n = count(id) - 1
  mem.write32(INV + id * 4, n > 0 and n * 2 + 1 or 0)
  note("Used on " .. m.name)
end

function actions.equip()
  local list, id, slot = party(), view.pick, view.slot
  if not list or not id or not slot then return end
  local m = who(list)
  if count(id) == 0 or slotOf(id) ~= slot or not canWear(id, m.roster) then return end
  local old = worn(m, slot)
  if old == id then return end
  if mem.u32(STATE) ~= FIELD then return note(BUSY) end
  if not mem.write16(m.base + 0x38 + slot * 2, id * 2) then return note(REFUSED) end
  local n = count(id) - 1
  mem.write32(INV + id * 4, n > 0 and n * 2 + 1 or 0)
  if old > 0 and old < EQUIP_N then mem.write32(INV + old * 4, math.min(99, count(old) + 1) * 2 + 1) end
  view.slot, view.pick, view.top = nil, nil, 0
end

-- ------------------------------------------------------------------ update
local function pageItems(out)
  local first, last = ITEM_FIRST, ITEM_END
  if view.tab == 1 then first, last = DISC_FIRST, ITEM_LAST end
  local list = {}
  for id = first, last do
    if count(id) > 0 then list[#list + 1] = id end
  end
  if view.item and count(view.item) == 0 then view.item = nil end
  view.item = view.item or list[1]
  local shown
  shown, out.canPage, out.pageText = window(list, 12)
  out.items = {}
  for i, id in ipairs(shown) do
    out.items[i] = { id = id, name = itemName(id), n = count(id), on = id == view.item, dim = not heal(id) }
  end
  out.noItems = #list == 0 and "No items" or ""
  out.desc = view.item and itemDesc(view.item) or ""
  out.tabItems, out.tabDiscs = view.tab == 0, view.tab == 1
end

local function pageSkills(out, m)
  local list = skillsOf(m)
  local shown
  shown, out.canPage, out.pageText = window(list, 12)
  view.skill = view.skill or list[1]
  out.skills = {}
  for i, id in ipairs(shown) do
    out.skills[i] = { id = id, name = cached(names, "s" .. id, T_SKILL + id * 156, 22),
      cost = mem.u8(T_SKILL + id * 156 + 92), on = id == view.skill }
  end
  out.noSkills = #list == 0 and "No skills" or ""
  out.desc = (view.skill and #list > 0) and descAt("s" .. view.skill, T_SKILL + view.skill * 156 + 22) or ""
  out.who, out.whoAp = m.name, "AP " .. m.ap .. "/" .. m.apMax
end

local function pageStatus(out, list, m)
  local b = m.base
  out.heads = {}
  for i, p in ipairs(list) do
    out.heads[i] = { i = i - 1, chibi = "asset:ui/chibi-" .. (FACE[p.roster] or "none") .. ".png", on = p.roster == m.roster }
  end
  out.face = "asset:ui/face-" .. (FACE[m.roster] or "none") .. ".png"
  out.name, out.lvText = m.name, "LV " .. m.lv
  out.hpFull, out.apFull = m.hp .. "/" .. m.hpMax, m.ap .. "/" .. m.apMax
  out.exp, out.next = commas(mem.u32(b + 0x48)), commas(mem.u32(b + 0x4C))
  out.ipW = width(m.ip, 255, 95)
  out.atk, out.def = math.min(999, mem.u16(b + 0x26)), math.min(999, mem.u16(b + 0x2A))
  out.agl, out.int = math.min(999, mem.u16(b + 0x2C)), math.min(999, mem.u16(b + 0x2E))
  out.mgr = math.min(999, mem.u16(b + 0x36))
  out.equip = {}
  for slot = 0, 4 do
    local id = worn(m, slot)
    out.equip[slot + 1] = { slot = slot, tag = SLOT_TAG[slot + 1],
      name = (id > 0 and id < EQUIP_N) and itemName(id) or "- - -" }
  end
  out.bbtn = BBTN[m.roster] or "- - -"
  out.statNote = "Tap a slot to change it"

  out.popOn = view.slot ~= nil
  if not view.slot then return end
  local cur = worn(m, view.slot)
  local can = {}
  for _, id in ipairs(slotList(view.slot)) do
    if count(id) > 0 and canWear(id, m.roster) then can[#can + 1] = id end
  end
  local shown
  shown, out.popPage, out.popPageText = window(can, 8)
  out.pop = {}
  for i, id in ipairs(shown) do
    out.pop[i] = { id = id, name = itemName(id), n = count(id), on = id == view.pick }
  end
  out.popTitle = m.name .. "  " .. SLOT_TAG[view.slot + 1]
  out.popWorn = (cur > 0 and cur < EQUIP_N) and itemName(cur) or "- - -"
  out.popEmpty = #can == 0 and "Nothing to equip" or ""
  out.noEquip = view.pick == nil
end

local function pageBook(out)
  local c = view.cat + 1
  local rows, found = {}, 0
  if c == 1 then
    local bits = mem.read(SEEN, 26)
    for id = 1, MONSTERS do
      local seen = bits:byte(id // 8 + 1) >> (id % 8) & 1 == 1
      if seen then found = found + 1 end
      rows[id] = { id = id, seen = seen }
    end
  else
    local slot, onBody = CAT_SLOT[c], {}
    for roster = 1, 5 do onBody[mem.u16(CHARS + (roster - 1) * SIZE + 0x38 + slot * 2) >> 1] = true end
    for _, id in ipairs(slotList(slot)) do
      local seen = mem.u32(INV + id * 4) ~= 0 or onBody[id] == true
      if seen then found = found + 1 end
      rows[#rows + 1] = { id = id, seen = seen }
    end
  end
  local shown
  shown, out.canPage, out.pageText = window(rows, 14)
  out.book = {}
  local first = view.top * 14
  for i, r in ipairs(shown) do
    local name = "????????"
    if r.seen then
      name = c == 1 and cached(names, "m" .. r.id, T_MONSTER + r.id * 292, 22) or itemName(r.id)
    end
    out.book[i] = { no = string.format("No%03d", first + i), name = name, dim = not r.seen }
  end
  out.catName, out.found = CATS[c], found .. "/" .. #rows
  for i = 0, 5 do out["cat" .. i] = i == view.cat end
end

function update(ui)
  local state = mem.u32(STATE)
  local list = party()
  if TITLE[state] or not list then
    started = false
  elseif state == FIELD then
    started = true
  end
  if not started then return { waiting = true, ready = false } end

  local page = ui.page or "party"
  if page ~= view.page then view.page, view.top, view.slot, view.pick = page, 0, nil, nil end
  if ui.pvTab then view.tab = tonumber(ui.pvTab) end
  if ui.pvCat then view.cat = tonumber(ui.pvCat) end
  if ui.pvSlot then view.slot = tonumber(ui.pvSlot) end
  if view.noteT > 0 then view.noteT = view.noteT - 1 else view.note = "" end

  local out = { waiting = false, ready = true, note = view.note, permText = ui._writePerm and "ON" or "OFF" }
  out["nav_" .. page] = true
  if view.who > #list - 1 then view.who = 0 end
  local m = who(list)

  if page == "party" then
    out.party = {}
    for i, p in ipairs(list) do
      local ko = p.hp == 0
      out.party[i] = { i = i - 1, name = p.name, lv = ko and "KO" or "LV " .. p.lv, hp = p.hp, ap = p.ap, ko = ko,
        low = not ko and p.hp * 4 <= p.hpMax, face = "asset:ui/face-" .. (FACE[p.roster] or "none") .. ".png",
        hpW = width(p.hp, p.hpMax, 49), apW = width(p.ap, p.apMax, 49), ipW = width(p.ip, 255, 36) }
    end
    local minutes = (mem.u32(TIME_BASE) + mem.u32(TIME_RUN)) // 3600
    out.time = string.format("%d:%02d", minutes // 60, minutes % 60)
    out.gold = commas(mem.u32(GOLD))
  elseif page == "items" or page == "skills" then
    out.members = {}
    for i, p in ipairs(list) do
      out.members[i] = { i = i - 1, name = p.name, hp = p.hp, ap = p.ap, ko = p.hp == 0,
        chibi = "asset:ui/chibi-" .. (FACE[p.roster] or "none") .. ".png", on = i - 1 == view.who }
    end
    if page == "items" then pageItems(out) else pageSkills(out, m) end
  elseif page == "status" then
    pageStatus(out, list, m)
  elseif page == "book" then
    pageBook(out)
  end
  return out
end
