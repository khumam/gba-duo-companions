-- Golden Sun: The Lost Age (GBA, AGFE) memory map, from the gsdata RAM map
-- https://gsdata.fandom.com/wiki/RAM_Map (written for The Lost Age)
-- Checked against a Lost Age save (SRAM = EWRAM from 0x02000000 behind a 0x10 byte header): the party blocks begin at
-- 0x02000520 and every field inside a block sits where it does in Golden Sun (0x14C bytes apart).
local romText = pack.require("rom_text")
local item_names = pack.require("item_names")
local djinn_names = pack.require("djinn_names")
local psynergy_names = pack.require("psynergy_names")

-- ---- Save block (EWRAM) ---------------------------------------------------------
local COINS = 0x02000014      -- u32
local PC_ORDER = 0x0200001C   -- saved order, when populated
local PARTY_MASK = 0x02000040 -- live membership and active roster flags
local ACTIVE_MASK = 0x02000044
local PC_BASE = 0x02000520     -- first character block (Isaac)
local PC_SIZE = 0x14C

-- Offsets inside a character block
local NAME = 0x00             -- 12 bytes ASCII
local LEVEL = 0x0F            -- u8, not checked on a device yet
local MAX_HP, MAX_PP = 0x34, 0x36
local HP, PP = 0x38, 0x3A
local ATK, DEF, AGI, LCK = 0x3C, 0x3E, 0x40, 0x42
local ELEMENTS = 0x48         -- Venus, Mercury, Mars, Jupiter: power u16, resist u16
local ITEMS = 0xD8            -- u16 each: 0x1FF id, 0x200 equipped, 0x400 broken, 0xF800 qty
local ITEM_SLOTS = 15
local SPELLS = 0x58           -- u32 each, 0 ends the list; low 15 bits are the Psynergy id
local SPELL_SLOTS = 32
local DJINN = 0xF8        -- 4 x u32 (Venus, Mercury, Mars, Jupiter): the djinn this character holds, one bit each, in ROM order
local DJINN_SET = 0x108   -- 4 x u32, same layout: the held djinn that are in Set (the others are on Standby)
local DJINN_PER_ELEMENT = 18
local EXP = 0x124             -- u32, not checked on a device yet

-- ---- Area map (the same RAM map game.lua's wide view reads) ----------------------
local MAP_GRID = 0x02010000      -- 128 x 128 u32 cells, the BG1..BG3 layers side by side
local MAP_METATILES = 0x02020000 -- 4 u16 tile entries per metatile id
local MAP_SHADOW = 0x03001AD0    -- the BG scroll the game shows next: x, y as u16 per BG, from BG0
local LEADER = 0x02030EC4        -- the party leader's actor: x (16.16) at +0, z at +4, y at +8; screen y = y - z
local MAP_SCALE = 2           -- 2 map px to a picture px
local MAP_PIC_W, MAP_PIC_H = 256, 184 -- the picture: 512 x 368 map px, the card's shape (shown scaled up to fill it)
local MAP_REDRAW = 12            -- ticks between redraws of an unchanged view (the tiles load a little late)

local mapShot = { sig = nil, image = nil, age = 0 }

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function areaMap()
  local dispcnt = mem.u16(0x04000000)
  if dispcnt & 7 ~= 0 or dispcnt & 0x0E00 ~= 0x0E00 then return nil end
  local bg = {}
  for n = 1, 3 do
    local control = mem.u16(0x04000008 + n * 2)
    if control & 0x80 ~= 0 or (control >> 14) ~= 0 then return nil end
    bg[n] = { n = n, priority = control & 3, tiles = 0x06000000 + ((control >> 2) & 3) * 0x4000,
              hx = mem.u16(MAP_SHADOW + n * 4), hy = mem.u16(MAP_SHADOW + n * 4 + 2) }
  end
  local width = bg[2].hx - bg[3].hx
  if width < 16 or width % 16 ~= 0 or width > 16 * 128 // 3 then return nil end
  if bg[1].hx - bg[2].hx ~= width or bg[1].hy ~= bg[3].hy or bg[2].hy ~= bg[3].hy then return nil end
  local cols = width // 16

  -- the ground layer fills a whole area with its own metatile past the map's end: the map is the rows
  -- above the last one that is mostly something else
  local function cell(r, c) return mem.u32(MAP_GRID + (r * 128 + c) * 4) & 0xFFF end
  local filler = cell(127, 0)
  local rows = 0
  for r = 127, 0, -1 do
    local other = 0
    for c = 0, cols - 1 do if cell(r, c) ~= filler then other = other + 1 end end
    if other * 2 >= cols then rows = r + 1 break end
  end
  if rows < 10 then return nil end
  local mapW, mapH = cols * 16, rows * 16

  -- our character: the party leader's actor, in the same pixels as the map
  local px = mem.u16(LEADER + 2)
  local py = mem.u16(LEADER + 10) - mem.u16(LEADER + 6) - 16

  -- the view follows him a tile at a time and stops at the map's edges (a map smaller than the view is centred)
  local viewW, viewH = MAP_PIC_W * MAP_SCALE, MAP_PIC_H * MAP_SCALE
  local x0 = mapW <= viewW and (mapW - viewW) // 2 or clamp((px - viewW // 2) // 16 * 16, 0, mapW - viewW)
  local y0 = mapH <= viewH and (mapH - viewH) // 2 or clamp((py - viewH // 2) // 16 * 16, 0, mapH - viewH)

  local sig = table.concat({ cols, rows, filler, x0, y0, cell(0, 0), cell(rows // 2, cols // 2), cell(rows - 1, cols - 1) }, ":")
  mapShot.age = mapShot.age + 1
  if sig ~= mapShot.sig or not mapShot.image or mapShot.age >= MAP_REDRAW then
    local layers = {}
    for n = 3, 1, -1 do
      layers[#layers + 1] = { grid = MAP_GRID + (3 - n) * cols * 4, stride = 128, cellBytes = 4, gridW = cols, gridH = 128,
                              idMask = 0xFFF, metatiles = MAP_METATILES, tiles = bg[n].tiles, priority = bg[n].priority, n = n }
    end
    table.sort(layers, function(a, b)
      if a.priority ~= b.priority then return a.priority > b.priority end
      return a.n > b.n
    end)
    mapShot.image = gfx.layers{ x = x0, y = y0, width = MAP_PIC_W, height = MAP_PIC_H, scale = MAP_SCALE,
                                palette = 0x05000000, layers = layers }
    mapShot.sig, mapShot.age = sig, 0
  end

  local fx, fy = (px - x0) / viewW, (py - y0) / viewH
  return {
    image = mapShot.image, ratio = string.format("%.4f", MAP_PIC_W / MAP_PIC_H),
    inside = fx >= 0 and fx <= 1 and fy >= 0 and fy <= 1,
    mx = string.format("%.2f%%", fx * 100), my = string.format("%.2f%%", fy * 100),
  }
end

local ELEMENT_INFO = {
  { "Venus", "#C98B3C" }, { "Mercury", "#4AA3E0" }, { "Mars", "#E5584B" }, { "Jupiter", "#B58CE0" },
}

-- Face art cropped from the game's own status screen, by character slot (the player can rename Felix, so names
-- are no key). Felix, Sheba and Piers have no art yet and show their initial.
local PORTRAITS = {
  [0] = "asset:img/portrait-isaac.png",
  [1] = "asset:img/portrait-garet.png",
  [2] = "asset:img/portrait-ivan.png",
  [3] = "asset:img/portrait-mia.png",
  [5] = "asset:img/portrait-jenna.png",
}

local function readName(base)
  local raw = mem.read(base + NAME, 12)
  local stop = raw:find("\0", 1, true)
  if stop then raw = raw:sub(1, stop - 1) end
  return raw
end

local function validName(name)
  return #name > 0 and name:match("^[%w%s%-']+$") ~= nil
end

local function readElements(base)
  local list, best, bestPower = {}, 1, -1
  for i = 1, 4 do
    local power = mem.u16(base + ELEMENTS + (i - 1) * 4)
    local resist = mem.u16(base + ELEMENTS + (i - 1) * 4 + 2)
    list[i] = { name = ELEMENT_INFO[i][1], color = ELEMENT_INFO[i][2], power = power, resist = resist }
    if power > bestPower then best, bestPower = i, power end
  end
  return list, ELEMENT_INFO[best][1]
end

local function readItems(base, selected)
  local items = {}
  for slot = 0, ITEM_SLOTS - 1 do
    local word = mem.u16(base + ITEMS + slot * 2)
    local id = word & 0x1FF
    if id ~= 0 then
      local qty = ((word >> 11) & 0x1F) + 1 -- stored as count - 1 (Isaac's 3 Herbs read 2)
      local bundledName = item_names[id]
      local name = bundledName
      if romText.hasBank then name = romText.item(id) end
      local hasIcon = name and bundledName and name:lower() == bundledName:lower() or false
      items[#items + 1] = {
        name = name or string.format("Item %02X", id),
        id = string.format("%02X", id),
        icon = string.format("asset:img/items/%03x.png", id), hasIcon = hasIcon,
        qty = qty > 1 and ("×" .. qty) or "",
        equipped = (word & 0x200) ~= 0,
        broken = (word & 0x400) ~= 0,
        selected = (#items) == selected,
      }
    end
  end
  return items
end

-- Spells with an icon in assets/img/psy (16 x 16, cut from the game's battle Psynergy menu; 12 and 140-150 and 185
-- from its field Psynergy menu). Ids without one show an empty slot.
local PSY_ICONS = {}
for _, id in ipairs({
  3, 4, 5, 6, 7, 9, 10, 12, 24, 25, 26, 27, 28, 33, 45, 46, 47, 48, 49, 51, 52, 69, 70, 72, 73, 78, 79,
  90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 106, 107, 108, 109, 110, 111, 120, 121,
  140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 185, 192, 194,
}) do
  PSY_ICONS[id] = true
end

local function readSpells(base)
  local spells = {}
  for slot = 0, SPELL_SLOTS - 1 do
    local word = mem.u32(base + SPELLS + slot * 4)
    if word == 0 then break end
    local id = word & 0x3FFF -- 0x8000 and 0x4000 are flags (class Psynergy, granted by an item)
    local info = psynergy_names[id]
    spells[#spells + 1] = {
      name = info and info[1] or ("Psynergy " .. id), pp = info and tostring(info[2]) or "—",
      icon = string.format("asset:img/psy/%03d.png", id), hasIcon = PSY_ICONS[id] == true,
      noIcon = PSY_ICONS[id] ~= true,
    }
  end
  return spells
end

-- Djinn are owned by the current party, including members in reserve after the reunion.
-- The Lost Age preloads the other team's character blocks before those characters join.
local function readDjinn(party)
  local holders = {}
  for _, member in ipairs(party) do
    holders[#holders + 1] = { base = member.base, tag = member.name:sub(1, 2):upper() }
  end
  local cols, total = {}, 0
  for e, col in ipairs(djinn_names) do
    local list, found, setN, standbyN = {}, 0, 0, 0
    for i = 1, DJINN_PER_ELEMENT do
      local d = col.djinn[i]
      local bit = 1 << (i - 1)
      local owner, inSet
      for _, h in ipairs(holders) do
        if mem.u32(h.base + DJINN + (e - 1) * 4) & bit ~= 0 then
          owner = h.tag
          inSet = mem.u32(h.base + DJINN_SET + (e - 1) * 4) & bit ~= 0
          break
        end
      end
      if owner then
        total = total + 1
        found = found + 1
        if inSet then setN = setN + 1 else standbyN = standbyN + 1 end
      end
      list[i] = { name = romText.djinn(e, i) or (d and d.name) or ("Djinni " .. i), locked = owner == nil, standby = owner ~= nil and not inSet, holder = owner or "" }
    end
    cols[e] = { element = col.element, color = col.color, djinn = list,
      count = found .. "/" .. DJINN_PER_ELEMENT, setN = tostring(setN), standbyN = tostring(standbyN) }
  end
  return cols, total
end

local function fraction(value, max)
  if max <= 0 then return 0 end
  return math.min(1, value / max)
end

local function readMember(index)
  local base = PC_BASE + index * PC_SIZE
  local name = readName(base)
  local level, maxHp = mem.u8(base + LEVEL), mem.u16(base + MAX_HP)
  if validName(name) and level >= 1 and level <= 99 and maxHp >= 1 and maxHp <= 9999 then
    return { index = index, base = base, name = name }
  end
end

local function readParty()
  local ordered, seen = {}, 0
  for slot = 0, 8 - 1 do
    local index = mem.u8(PC_ORDER + slot)
    if index == 0xFF then break end
    if index >= 8 or seen & (1 << index) ~= 0 then
      ordered = {}
      break
    end
    local member = readMember(index)
    if not member then
      ordered = {}
      break
    end
    seen = seen | (1 << index)
    ordered[#ordered + 1] = member
  end

  if #ordered > 0 then return ordered end

  local active = mem.u8(ACTIVE_MASK)
  local mask = mem.u8(PARTY_MASK) | active

  -- Title and naming screens preload character stats. A field actor with a
  -- world position distinguishes live play from those preloaded records.
  if mask == 0 or mem.u32(LEADER + 8) == 0 then return ordered end
  local party = {}
  -- Jenna leads the lighthouse prologue before the active roster is set.
  if mask == 0x30 and active == 0 then
    local jenna = readMember(5)
    if jenna then
      party[1] = jenna
      mask = mask & ~(1 << 5)
    end
  end
  for index = 0, 7 do
    if mask & (1 << index) ~= 0 then
      local member = readMember(index)
      if member then party[#party + 1] = member end
    end
  end
  return party
end

local wasWaiting = false
function update(ui)
  ui = ui or {}
  local party = readParty()
  local page = ui.page or "party"
  local returningHome = wasWaiting and #party > 0 and page ~= "party"
  if returningHome then page = "party" end
  local out = {
    ready = false, waiting = true,
    navParty = page == "party", navDjinn = page == "djinn", navPsynergy = page == "psynergy", navMaps = page == "maps", navOptions = page == "options",
  }
  -- the Party page's sub-tabs (the game's status screen, items and Psynergy for the selected member)
  local ptab = ui.ptab or "status"
  out.ptStatus, out.ptItems, out.ptPsy = ptab == "status", ptab == "items", ptab == "psy"
  if #party == 0 then
    wasWaiting = true
    return out
  end
  wasWaiting = false
  if returningHome then out.ui = { set = { page = "party" } } end

  local sel = clamp(math.floor(tonumber(ui.member) or 0), 0, #party - 1)
  local members = {}
  for i, p in ipairs(party) do
    local elements, adept = readElements(p.base)
    local mmax = mem.u16(p.base + MAX_HP)
    local mhp = math.min(mem.u16(p.base + HP), mmax)
    members[i] = {
      name = p.name, active = (i - 1) == sel, adept = adept, color = elements[1].color,
      level = mem.u8(p.base + LEVEL), hp = mhp, maxHp = mmax,
      low = mhp > 0 and mhp * 4 <= mmax, down = mhp == 0,
    }
    for _, e in ipairs(elements) do if e.name == adept then members[i].color = e.color end end
  end

  local p = party[sel + 1]
  local b = p.base
  local maxHp, maxPp = mem.u16(b + MAX_HP), mem.u16(b + MAX_PP)
  if maxHp == 0 or maxHp > 9999 then return out end
  local hp, pp = math.min(mem.u16(b + HP), maxHp), math.min(mem.u16(b + PP), maxPp)
  local elements, adept = readElements(b)
  local itemSel = tonumber(ui.item) or 0
  local items = readItems(b, itemSel)
  local current = items[itemSel + 1] or items[1] or { name = "—", id = "—", qty = "", equipped = false, broken = false }

  out.ready, out.waiting = true, false
  out.members = members
  out.coins = mem.u32(COINS)
  out.m = {
    name = p.name,
    initial = p.name:sub(1, 1):upper(),
    portrait = PORTRAITS[p.index], hasPortrait = PORTRAITS[p.index] ~= nil, noPortrait = PORTRAITS[p.index] == nil,
    color = members[sel + 1].color,
    level = mem.u8(b + LEVEL),
    adept = adept,
    sub = adept .. " Adept",
    hp = hp, maxHp = maxHp, hpPct = fraction(hp, maxHp),
    pp = pp, maxPp = maxPp, ppPct = fraction(pp, maxPp),
    exp = mem.u32(b + EXP),
    atk = mem.u16(b + ATK), def = mem.u16(b + DEF), agi = mem.u16(b + AGI), lck = mem.u8(b + LCK),
    elements = elements,
    items = items,
    spells = readSpells(b),
    nItems = #items,
    low = hp > 0 and hp * 4 <= maxHp,
    down = hp == 0,
  }
  out.item = {
    name = current.name, id = current.id,
    qty = current.qty ~= "" and current.qty or "×1",
    equipped = current.equipped and "Yes" or "No",
    broken = current.broken and "Yes" or "No",
    slot = tostring(itemSel + 1),
  }
  out.m.nSpells = #out.m.spells
  out.m.noSpells = #out.m.spells == 0
  out.m.noItems = #items == 0
  local cols, owned = readDjinn(party)
  out.djinnCols = cols
  out.djinnNote = owned .. " of " .. (#djinn_names * DJINN_PER_ELEMENT) .. " collected"
  out.map = { on = false, off = true, hasMe = false }
  if page == "maps" then
    local ok, area = pcall(areaMap)
    if ok and area then
      out.map = { on = true, off = false, hasMe = area.inside, image = area.image, ratio = area.ratio, mx = area.mx, my = area.my }
    end
  end
  return out
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
-- The app asks once when the game starts (app versions without it never call this) and, on a no, shows the
-- reason instead of wrong numbers. The bytes below are what this pack's ROM tables hold in the dump it was made
-- from (Golden Sun - The Lost Age (USA, Europe) (Virtual Console), AGFE v0, CRC32 726BB764); another revision, region or a patched ROM that moved them is turned down.
local PROBE_BYTES = {
  ["AGFE"] = {
    { 0x080135C0, "2D4B1B78002B1ED0" },
    { 0x08010000, "54C104003EC10400" },
    { 0x08100000, "F9F710F902210137" },
  },
}
local PROBE_TRUSTED = { }

function probe()
  local checks = PROBE_BYTES[game.code]
  if not checks then
    if PROBE_TRUSTED[game.code] then return true end
    return false, "This pack is made for Golden Sun: The Lost Age (USA, Europe). This ROM is " .. game.code .. "."
  end
  for _, c in ipairs(checks) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of the game isn't the one the pack was made for (Golden Sun: The Lost Age (USA, Europe)): it may be another "
        .. "revision, a translation or a romhack."
    end
  end
  return true
end
