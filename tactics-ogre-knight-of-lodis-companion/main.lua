-- Tactics Ogre: The Knight of Lodis (USA, ATOE) companion: the army, one unit's Data screen, the stock of
-- equipment, spellbooks and supplies. Every address was found with a headless mGBA run on the ROM and the player's
-- save (2026-12-01); see NOTES.md for how each one was proven.

-- ---- addresses -------------------------------------------------------------------------------------------------
local MAGIC      = 0x02000000   -- "TOGQST02" (stamped by a save only; the pack no longer waits for it)
local ROSTER     = 0x02000060   -- units: 0x68 bytes each, the first 16 the name
local STRIDE     = 0x68
local SLOTS      = 30
local UNIQUE     = 0x02000D30   -- the named weapons (item ids 0xC8+): 28 bytes each, name 16, STR / INT / AGI u16, base item at +0x18
local INV_EQUIP  = 0x02000DA0   -- equipment stock: 4 bytes per entry (id, count, u16 equipped), unsorted
local INV_EQUIP_N = 164
local INV_SPELL  = 0x02001040   -- spellbooks, same entries
local INV_SPELL_N = 54
local INV_SUPPLY = 0x02001118   -- supplies (expendables), same entries
local INV_SUPPLY_N = 26
local FUNDS      = 0x02001184   -- war funds, u32
local MONTH, DAY = 0x0200118B, 0x0200118C   -- calendar: month 1-based (name number 415 + month - 1), day
local HOURS, MINS = 0x0200118D, 0x0200118E  -- play time
local PLACE      = 0x02001197   -- the army's map node (name number 432 + node)

local NAMES      = 0x08623678   -- 489 pointers to names (classes, items, spells, places, months)
local ITEMS      = 0x08616F60   -- item table: 36 bytes per id; +0 name number, +6 kind, +7 element, +12 PHYSICAL,
                                -- +13 MAGICAL, +19 / +20 / +21 the STR / INT / AGI it adds
local ITEM_SIZE  = 36
local ITEM_MAX   = 0xBF
local CLASSES    = 0x08615228   -- class table: 88 bytes per id; +0 name number, +24 bit 7 = uses SP instead of MP
local CLASS_SIZE = 88
local SPELLS     = 0x0861A8F0   -- spells and talents: 0x40 bytes per id; +0 name number, +8 element, +0x22 POW
local SPELL_SIZE = 0x40

-- long names ("Circlet of Wisdom") are not letters: the name holds 0x81 nn, and nn picks a picture drawn in ROM
local BIG_INDEX  = 0x0860D088   -- per picture: u16 first tile, u16 width in 8 px columns (each column 8 x 16, two tiles)
local BIG_TILES  = 0x086A2AB0
local TEXT_PAL   = 0x0861DFE8   -- the window text's palette: 1 ink, 2 shade
local ICONS      = 0x087243A8   -- item icons: 16 x 16, 128 bytes per item id
local ICON_PAL   = 0x0861E288   -- the two icon palettes (bank 0 and 1)

-- which of the two palettes each item's icon uses, by item id 0x00-0xBF, read off the game's own item lists
local ICON_BANK = "000011000101001101000010100101100111001010100000110010001010001000100010001000000100010001100010001000100010001000011000110110001000011001000010110100011101111010000000000000101000101010010011"

local ELEMENTS = { "Wind", "Fire", "Earth", "Water", "Holy", "Dark" }
local ELEMENT_COLOR = { "#6f9e3a", "#d8471c", "#a7762c", "#2f6fd0", "#c9a21a", "#6a3a8f" }
local ALIGN = { "L", "N", "C" }
local ALIGN_NAME = { "Lawful", "Neutral", "Chaotic" }

-- equipment kinds (+6 in an item record) grouped the way the game's Item tabs group them
local KINDS = {
  { id = "weapon", label = "WEAPON", icon = 0x0F, test = function(k) return k >= 1 and k <= 10 end },
  { id = "shield", label = "SHIELD", icon = 0x47, test = function(k) return k == 11 end },
  { id = "body",   label = "BODY",   icon = 0x6D, test = function(k) return k == 12 or k == 13 end },
  { id = "head",   label = "HEAD",   icon = 0x82, test = function(k) return k == 14 end },
  { id = "feet",   label = "FEET",   icon = 0x89, test = function(k) return k == 15 end },
  { id = "acc",    label = "ACCESS.", icon = 0x8E, test = function(k) return k == 16 end },
}

-- ---- probe: only the USA release this pack was mapped on --------------------------------------------------------
-- Two ROM anchors: the name table's first pointer and the class name it lists 15th ("Swordmaster").
function probe()
  if mem.read(0x080000AC, 4) ~= "ATOE" then
    return false, "This pack is made for Tactics Ogre: The Knight of Lodis (USA). This ROM is " .. tostring(game and game.code) .. "."
  end
  if mem.u32(NAMES) ~= 0x08622A18 or mem.u32(NAMES + 4 * 15) ~= 0x08622A7A then
    return false, "This copy of The Knight of Lodis isn't one the pack was made for: it may be a translation or a romhack."
  end
  return true
end

-- ---- text ------------------------------------------------------------------------------------------------------
local PUNCT = { [0x89] = " ", [0x40] = ".", [0x41] = ",", [0x46] = "'", [0x4C] = "-", [0x4B] = ":", [0x47] = "!", [0x48] = "?" }

local function decode(addr, max)
  local out = {}
  for i = 0, (max or 24) - 1 do
    local c = mem.u8(addr + i)
    if c == 0xFF then break end
    if c < 26 then out[#out + 1] = string.char(65 + c)
    elseif c < 52 then out[#out + 1] = string.char(97 + c - 26)
    elseif c >= 0x34 and c <= 0x3D then out[#out + 1] = string.char(48 + c - 0x34)
    elseif PUNCT[c] then out[#out + 1] = PUNCT[c] end
  end
  return table.concat(out)
end

local nameCache = {}
-- a name number -> { text = "Iron Helm" } or { big = picture } for the ROM-drawn long names
local function name(n)
  local hit = nameCache[n]
  if hit then return hit end
  local p = mem.u32(NAMES + 4 * n)
  local r
  if mem.u8(p) == 0x81 then
    r = { glyph = mem.u8(p + 1) }
  else
    r = { text = decode(p, 24) }
  end
  nameCache[n] = r
  return r
end

local AP = 2.168   -- 1 ap (one GBA pixel on this screen) in dp: the pictures are drawn 1:1 with the game

local function bigImage(g)
  local first, cols = mem.u16(BIG_INDEX + 4 * g), mem.u16(BIG_INDEX + 4 * g + 2)
  if cols < 1 or cols > 16 then return nil end
  local parts = {}
  for c = 0, cols - 1 do
    parts[#parts + 1] = { x = c * 8, y = 0, w = 8, h = 16, tile = 2 * c, bank = 0 }
  end
  local ok, img = pcall(gfx.sprite, { tiles = BIG_TILES + first * 32, palette = TEXT_PAL, width = cols * 8, height = 16, parts = parts })
  return ok and img or nil, cols
end

-- fill row.<key> (text) / row.<key>Img + row.<key>Big for a name number
local function putName(row, key, n)
  local nm = name(n)
  if nm.glyph then
    local img, cols = bigImage(nm.glyph)
    if img then
      row[key .. "Img"] = img; row[key .. "Big"] = true; row[key] = ""
      row[key .. "W"] = string.format("%.3fpx", cols * 8 * AP)
      return
    end
    row[key] = "?"
  else
    row[key] = nm.text
  end
  row[key .. "Big"] = false
end

local function icon(id)
  if id < 0 or id > ITEM_MAX then return nil end
  local bank = (ICON_BANK:sub(id + 1, id + 1) == "1") and 1 or 0
  local ok, img = pcall(gfx.sprite, { tiles = ICONS + id * 128, palette = ICON_PAL + bank * 32, width = 16, height = 16,
    parts = { { x = 0, y = 0, w = 16, h = 16, tile = 0, bank = 0 } } })
  return ok and img or nil
end

-- ---- items -----------------------------------------------------------------------------------------------------
local function s8(a) local v = mem.u8(a) return v >= 128 and v - 256 or v end

-- everything a row or a stat sum needs about one item id (named weapons read their record in RAM)
local function itemInfo(id)
  local info = { id = id }
  local base = id
  if id >= 0xC8 then
    local r = UNIQUE + (id - 0xC8) * 28
    base = mem.u8(r + 0x18)
    info.text = decode(r, 16); info.big = false
    info.str, info.int, info.agi = mem.u16(r + 0x10), mem.u16(r + 0x12), mem.u16(r + 0x14)
    info.unique = true
  end
  if base < 1 or base > ITEM_MAX then base = 0 end
  local rec = ITEMS + base * ITEM_SIZE
  info.base = base
  info.kind = mem.u8(rec + 6)
  info.elem = mem.u8(rec + 7)
  info.phys = mem.u8(rec + 12)
  info.mag = mem.u8(rec + 13)
  if not info.unique then
    info.str, info.int, info.agi = s8(rec + 19), s8(rec + 20), s8(rec + 21)
    local row = {}
    putName(row, "n", mem.u16(rec))
    info.text, info.img, info.big, info.w = row.n, row.nImg, row.nBig, row.nW
  end
  info.icon = icon(base)
  return info
end

local function kindOf(k)
  for i, K in ipairs(KINDS) do if K.test(k) then return i end end
  return nil
end

-- ---- units -----------------------------------------------------------------------------------------------------
local function classOf(a)
  local c = mem.u8(a + 0x1F)
  local n = mem.u16(CLASSES + c * CLASS_SIZE)
  if n == 0 then c = mem.u8(a + 0x20); n = mem.u16(CLASSES + c * CLASS_SIZE) end   -- the hero's own class
  local sp = (mem.u8(CLASSES + c * CLASS_SIZE + 24) & 0x80) ~= 0
  return n, sp
end

local function signed(v) if v > 0 then return "+" .. v elseif v < 0 then return tostring(v) end return "" end

local function bonusText(it)
  local b = {}
  if it.str ~= 0 then b[#b + 1] = "STR" .. signed(it.str) end
  if it.int ~= 0 then b[#b + 1] = "INT" .. signed(it.int) end
  if it.agi ~= 0 then b[#b + 1] = "AGI" .. signed(it.agi) end
  return table.concat(b, " ")
end

local function readUnit(slot, deep)
  local a = ROSTER + slot * STRIDE
  local first = mem.u8(a)
  local maxHp = mem.u16(a + 0x12)
  if first == 0xFF or maxHp == 0 or maxHp > 999 then return nil end
  local u = { idx = slot, name = decode(a, 16) }
  if u.name == "" then return nil end
  u.hp, u.maxHp = mem.u16(a + 0x10), maxHp
  u.mp, u.maxMp = mem.u16(a + 0x14), mem.u16(a + 0x16)
  u.level, u.exp = mem.u8(a + 0x22), mem.u8(a + 0x23)
  u.no = mem.u8(a + 0x21)
  local e, al = mem.u8(a + 0x24), mem.u8(a + 0x25)
  u.elem = ELEMENTS[e] or "-"; u.elemColor = ELEMENT_COLOR[e] or "#808060"
  u.align = ALIGN[al] or "-"; u.alignName = ALIGN_NAME[al] or ""
  local cn, sp = classOf(a)
  putName(u, "job", cn)
  u.mpLabel = sp and "SP" or "MP"; u.sp = sp
  u.hpPct = maxHp > 0 and u.hp / maxHp or 0
  u.mpPct = u.maxMp > 0 and u.mp / u.maxMp or 0
  u.low = u.hpPct < 0.34
  u.hpBar = string.format("%d%%", math.floor(u.hpPct * 100 + 0.5))
  local weapon = mem.u8(a + 0x30)
  u.weapon = weapon
  u.equipIds = { mem.u8(a + 0x30), mem.u8(a + 0x31), mem.u8(a + 0x32), mem.u8(a + 0x33) }
  u.skillIds = { mem.u8(a + 0x34), mem.u8(a + 0x35), mem.u8(a + 0x36), mem.u8(a + 0x37) }
  u.baseStr, u.baseInt, u.baseAgi = mem.u16(a + 0x18), mem.u16(a + 0x1A), mem.u16(a + 0x1C)
  if weapon > 0 and weapon ~= 0xFF then
    local w = weapon
    if w >= 0xC8 then w = mem.u8(UNIQUE + (w - 0xC8) * 28 + 0x18) end
    u.wicon = icon(w)
  end
  u.hasIcon = u.wicon ~= nil
  if deep then
    local s, i, g = u.baseStr, u.baseInt, u.baseAgi
    local gear = {}
    for k = 1, 4 do
      local id = u.equipIds[k]
      if id > 0 and id ~= 0xFF then
        local it = itemInfo(id)
        s, i, g = s + it.str, i + it.int, g + it.agi
        gear[#gear + 1] = { id = id, slot = k, n = it.text, nImg = it.img, nBig = it.big, nW = it.w, icon = it.icon,
          hasIcon = it.icon ~= nil, kind = kindOf(it.kind) or 1, empty = false,
          bonus = bonusText(it) }
      else
        gear[#gear + 1] = { id = 0, slot = k, n = "--", nBig = false, empty = true, hasIcon = false, bonus = "", kind = 1 }
      end
    end
    u.str, u.int, u.agi = s, i, g
    u.gear = gear
    local skills = {}
    for k = 1, 4 do
      local id = u.skillIds[k]
      if id > 0 and id ~= 0xFF then
        local r = SPELLS + id * SPELL_SIZE
        local row = { id = id, pow = mem.u8(r + 0x22), empty = false }
        putName(row, "n", mem.u16(r))
        local e2 = mem.u8(r + 8)
        row.color = ELEMENT_COLOR[e2] or "#7a7450"
        skills[#skills + 1] = row
      else
        skills[#skills + 1] = { id = 0, n = "--", nBig = false, pow = "--", empty = true, color = "#9a9670" }
      end
    end
    u.skills = skills
  end
  return u
end

local function roster(deepSlot)
  local all = {}
  for s = 0, SLOTS - 1 do
    local u = readUnit(s, s == deepSlot)
    if u then all[#all + 1] = u end
  end
  return all
end

-- who wears what: item id -> list of names
local function wearers(all)
  local by = {}
  for _, u in ipairs(all) do
    for k = 1, 4 do
      local id = u.equipIds[k]
      if id > 0 and id ~= 0xFF then by[id] = by[id] or {}; table.insert(by[id], u.name) end
    end
  end
  return by
end
local function casters(all)
  local by = {}
  for _, u in ipairs(all) do
    for k = 1, 4 do
      local id = u.skillIds[k]
      if id > 0 and id ~= 0xFF then by[id] = by[id] or {}; table.insert(by[id], u.name) end
    end
  end
  return by
end

-- ---- stock -----------------------------------------------------------------------------------------------------
local function stock(base, n)
  local out = {}
  for k = 0, n - 1 do
    local a = base + k * 4
    local id = mem.u8(a)
    if id ~= 0 and id ~= 0xFF then
      local cnt = math.min(mem.u8(a + 1), 99)
      local eq = mem.u16(a + 2)
      if cnt > 0 or eq > 0 then out[#out + 1] = { id = id, count = cnt, eq = eq } end
    end
  end
  return out
end

local function equipPage(ui, by)
  local kind = tonumber(ui.kind) or 1
  if kind < 1 or kind > #KINDS then kind = 1 end
  local rows, sel = {}, nil
  local want = tonumber(ui.item)
  for _, e in ipairs(stock(INV_EQUIP, INV_EQUIP_N)) do
    local it = itemInfo(e.id)
    if kindOf(it.kind) == kind then
      local row = { id = e.id, n = it.text, nImg = it.img, nBig = it.big, nW = it.w, icon = it.icon, hasIcon = it.icon ~= nil,
        phys = it.phys, count = e.count, eq = e.eq, on = (want == e.id), worn = e.eq > 0 }
      rows[#rows + 1] = row
      if want == e.id then sel = { row = row, it = it } end
    end
  end
  table.sort(rows, function(x, y) if x.phys ~= y.phys then return x.phys > y.phys end return x.id < y.id end)
  if not sel and rows[1] then
    rows[1].on = true
    sel = { row = rows[1], it = itemInfo(rows[1].id) }
  end
  local kinds = {}
  for i, K in ipairs(KINDS) do kinds[#kinds + 1] = { k = i, label = K.label, icon = icon(K.icon), on = (i == kind) } end
  local d = { has = sel ~= nil }
  if sel then
    local it, row = sel.it, sel.row
    d.n, d.nImg, d.nBig, d.nW, d.icon = row.n, row.nImg, row.nBig, row.nW, row.icon
    d.phys, d.mag = it.phys, it.mag
    d.str, d.int, d.agi = signed(it.str) ~= "" and signed(it.str) or "0", signed(it.int) ~= "" and signed(it.int) or "0", signed(it.agi) ~= "" and signed(it.agi) or "0"
    d.elem = ELEMENTS[it.elem] or "None"; d.elemColor = ELEMENT_COLOR[it.elem] or "#5a5634"
    d.owned = string.format("%d / %d", row.eq, row.count)
    local w = by[row.id]
    d.who = w and table.concat(w, ", ") or "Nobody"
    d.unique = it.unique == true
  end
  return { items = rows, kinds = kinds, item = d, kindLabel = KINDS[kind].label, itemCount = #rows, itemsEmpty = #rows == 0 }
end

local function spellPage(ui, by)
  local rows, sel = {}, nil
  local want = tonumber(ui.spell)
  for _, e in ipairs(stock(INV_SPELL, INV_SPELL_N)) do
    local r = SPELLS + e.id * SPELL_SIZE
    local row = { id = e.id, pow = mem.u8(r + 0x22), count = e.count, eq = e.eq, on = (want == e.id), worn = e.eq > 0 }
    putName(row, "n", mem.u16(r))
    local el = mem.u8(r + 8)
    row.color = ELEMENT_COLOR[el] or "#7a7450"; row.elem = ELEMENTS[el] or "None"
    rows[#rows + 1] = row
    if want == e.id then sel = row end
  end
  table.sort(rows, function(x, y) if x.pow ~= y.pow then return x.pow > y.pow end return x.id < y.id end)
  if not sel and rows[1] then rows[1].on = true; sel = rows[1] end
  local d = { has = sel ~= nil }
  if sel then
    d.n, d.nImg, d.nBig, d.nW, d.pow, d.elem, d.color = sel.n, sel.nImg, sel.nBig, sel.nW, sel.pow, sel.elem, sel.color
    d.owned = string.format("%d / %d", sel.eq, sel.count)
    local w = by[sel.id]
    d.who = w and table.concat(w, ", ") or "Nobody"
  end
  return { spells = rows, spell = d, spellCount = #rows }
end

local function supplyPage(ui)
  local rows, sel = {}, nil
  local want = tonumber(ui.supply)
  for _, e in ipairs(stock(INV_SUPPLY, INV_SUPPLY_N)) do
    if e.id <= ITEM_MAX then
      local it = itemInfo(e.id)
      local row = { id = e.id, n = it.text, nImg = it.img, nBig = it.big, nW = it.w, icon = it.icon, hasIcon = it.icon ~= nil,
        count = e.count, on = (want == e.id) }
      rows[#rows + 1] = row
      if want == e.id then sel = row end
    end
  end
  if not sel and rows[1] then rows[1].on = true; sel = rows[1] end
  local d = { has = sel ~= nil }
  if sel then d.n, d.nImg, d.nBig, d.nW, d.icon, d.count = sel.n, sel.nImg, sel.nBig, sel.nW, sel.icon, sel.count end
  local total = 0
  for _, r in ipairs(rows) do total = total + r.count end
  return { supplies = rows, sup = d, supplyKinds = #rows, supplyTotal = total }
end

-- ---- alerts: a unit levels up or joins -------------------------------------------------------------------------
local lastLevels, alert, alertTicks = nil, nil, 0
local function watch(all)
  local now = {}
  for _, u in ipairs(all) do now[u.name .. "#" .. u.idx] = u end
  if lastLevels then
    local changes = 0
    for key, u in pairs(now) do
      local before = lastLevels[key]
      if before == nil then changes = changes + 1; alert = { text = u.name .. " joined the army", idx = u.idx }
      elseif u.level > before then changes = changes + 1; alert = { text = u.name .. " reached Lv " .. u.level, idx = u.idx } end
    end
    if changes > 3 then alert = nil else if alert and changes > 0 then alertTicks = 24 end end
  end
  lastLevels = {}
  for key, u in pairs(now) do lastLevels[key] = u.level end
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update ----------------------------------------------------------------------------------------------------
local function waitingScreen()
  return { waiting = true, ready = false }
end

local function baseUpdate(ui)
  -- No save needed: "TOGQST02" is only stamped by a save, but a new game already keeps its roster live in EWRAM
  -- (empty / garbage-free before a game runs), so an empty roster is the only waiting state.
  local list = roster(-1)
  if #list == 0 then lastLevels = nil; return waitingScreen() end
  watch(list)

  -- the unit shown on the UNIT page: ui.unit is a roster slot
  local want = tonumber(ui.unit) or list[1].idx
  local pos = 1
  for k, u in ipairs(list) do if u.idx == want then pos = k end end
  local sel = readUnit(list[pos].idx, true)
  for k, u in ipairs(list) do u.on = (k == pos); u.n = k end

  local by, cast = wearers(list), casters(list)
  local month = mem.u8(MONTH)
  local monthName = (month >= 1 and month <= 14) and name(415 + month - 1).text or nil
  local place = name(432 + mem.u8(PLACE))

  local out = {
    waiting = false, ready = true,
    units = list, count = #list, sel = sel,
    prevIdx = list[(pos - 2) % #list + 1].idx, nextIdx = list[pos % #list + 1].idx,
    place = string.format("%d / %d", pos, #list),
    funds = tostring(mem.u32(FUNDS)),
    where = place.text or "", date = (monthName or "") .. " " .. mem.u8(DAY),
    time = string.format("%d:%02d", mem.u8(HOURS), mem.u8(MINS)),
    hasAlert = alert ~= nil, alertText = alert and alert.text or "", alertIdx = alert and alert.idx or 0,
  }
  local page = ui.page or "army"
  if page == "items" then for k, v in pairs(equipPage(ui, by)) do out[k] = v end end
  if page == "spells" then for k, v in pairs(spellPage(ui, cast)) do out[k] = v end end
  if page == "supply" then for k, v in pairs(supplyPage(ui)) do out[k] = v end end
  return out
end

local function navState(ui)
  local cur = ui.page or "army"
  return { ["nav_" .. cur] = true }
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then for k, v in pairs(navState(ui)) do r[k] = v end end
  return r
end

-- ---- OPEN on the waiting screen ----------------------------------------------------------------------------------
-- The waiting screen's OPEN button sets ui.openEarly: the pages then open at once with no game values.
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

-- ---- MAP: the world map of Lodis, the army's place and every place it can go (app 1.0.5) -------------------------
-- The map's art is packed with the game's own compression, so the pack copies it off the screen instead: whenever the
-- world map is up (BG0-3 control registers as below, town / castle sprites in OAM), it keeps the BG tiles, the three
-- tilemaps (BG0 parchment, BG1 land, BG3 roads; the War Funds box and the lion on BG3's palette bank 3 are left out),
-- both palettes and the node sprites, and draws them with gfx.tilemap / gfx.sprite from those bytes on every page.
-- Nodes: ROM table 0x0862122D, 44 bytes per node, +12 / +13 its tile x / y (Ostorea = node 15 at 23, 3); the place's
-- name is name number 432 + node, the army's node is 0x02001197. The game puts the army's node in OBJ palette 1.
local NODES, NODE_SIZE, NODE_MAX = 0x0862122D, 44, 24
local WM_CNT = { 0x0F03, 0x0E02, 0x2D08, 0x2C09 }
local TILE_CASTLE, TILE_TOWN = 537, 538
local wm = nil          -- the snapshot
local wmAge = 0

local function nodeAt(tx, ty)
  for n = 0, NODE_MAX - 1 do
    local r = NODES + n * NODE_SIZE
    if mem.u8(r + 12) == tx and mem.u8(r + 13) == ty then return n end
  end
  return nil
end

local function worldMapUp()
  for bg = 0, 3 do
    if mem.u16(0x04000008 + 2 * bg) ~= WM_CNT[bg + 1] then return false end
  end
  return true
end

local function snapshot()
  local oam = mem.read(0x07000000, 1024)
  local nodes = {}
  for i = 0, 127 do
    local a0, a1, a2 = string.unpack("<I2I2I2", oam, i * 8 + 1)
    local tile = a2 & 0x3FF
    if (tile == TILE_CASTLE or tile == TILE_TOWN) and (a0 >> 8) & 3 ~= 2 then
      local x, y = a1 & 0x1FF, a0 & 0xFF
      nodes[#nodes + 1] = { node = nodeAt(x // 8, y // 8), x = x, y = y, castle = tile == TILE_CASTLE }
    end
  end
  if #nodes < 3 then return end
  local roads = mem.read(0x06000000 + 12 * 0x800, 0x800)
  local t = {}
  for i = 0, 1023 do
    local e = string.unpack("<I2", roads, i * 2 + 1)
    if e >> 12 == 3 then e = 0 end
    t[#t + 1] = string.pack("<I2", e)
  end
  wm = {
    tiles0 = mem.read(0x06000000, 0x8000), tiles2 = mem.read(0x06008000, 0x4000),
    parchment = mem.read(0x06000000 + 15 * 0x800, 0x800), land = mem.read(0x06000000 + 14 * 0x800, 0x800),
    roads = table.concat(t), pal = mem.read(0x05000000, 512),
    obj = mem.read(0x06010000 + TILE_CASTLE * 32, 64), objPal = mem.read(0x05000200, 64), nodes = nodes,
  }
end

local function mapPage(ui, out)
  wmAge = wmAge + 1
  if worldMapUp() and (wm == nil or wmAge >= 20) then snapshot(); wmAge = 0 end
  out.hasWm, out.noWm = wm ~= nil, wm == nil
  local here = mem.u8(PLACE)
  local sel = tonumber(ui.node) or here
  local hereName, selName = {}, {}
  putName(hereName, "n", 432 + here)
  putName(selName, "n", 432 + sel)
  out.hereName = hereName
  out.selName, out.selHere = selName, sel == here
  if not wm then return end
  -- the picture: 224 x 160 from map cell 2 (the parchment's left strip is left out), drawn 1:1
  local ok, img = pcall(gfx.tilemap, { width = 224, height = 160, x = 2, stride = 32, palette = wm.pal, layers = {
    { tiles = wm.tiles0, map = wm.parchment, opaque = true },
    { tiles = wm.tiles0, map = wm.land },
    { tiles = wm.tiles2, map = wm.roads },
  } })
  out.wmImg, out.wmFailed = ok and img or "", not ok
  local icons = {}
  for _, castle in ipairs({ true, false }) do
    for _, on in ipairs({ false, true }) do
      local okI, im = pcall(gfx.sprite, { tiles = wm.obj, palette = wm.objPal, width = 8, height = 8,
        parts = { { x = 0, y = 0, w = 8, h = 8, tile = castle and 0 or 1, bank = on and 1 or 0 } } })
      icons[(castle and "c" or "t") .. (on and "1" or "0")] = okI and im or nil
    end
  end
  local nodes = {}
  for _, nd in ipairs(wm.nodes) do
    local isHere, isSel = nd.node == here, nd.node == sel
    nodes[#nodes + 1] = {
      node = nd.node or -1, here = isHere, on = isSel,
      img = icons[(nd.castle and "c" or "t") .. (isHere and "1" or "0")] or "",
      x = string.format("%.3f", (nd.x - 16) * 100 / 224), y = string.format("%.3f", nd.y * 100 / 160),
    }
  end
  out.wmNodes = nodes
end

do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.ready and not out.notReady and ui then
      if (ui.page or "army") == "map" then
        local okm, err = pcall(mapPage, ui, out)
        if not okm and log then log("map: " .. tostring(err)) end
      elseif worldMapUp() and wm == nil then
        pcall(snapshot)   -- keep a copy from the first time the world map is seen, whatever page is open
      end
    end
    return out
  end
end
