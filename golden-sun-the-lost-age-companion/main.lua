-- Golden Sun: The Lost Age (GBA, AGFE) memory map, from the gsdata RAM map
-- https://gsdata.fandom.com/wiki/RAM_Map (written for The Lost Age)
-- Checked against a Lost Age save (SRAM = EWRAM from 0x02000000 behind a 0x10 byte header): the party blocks begin at
-- 0x02000520 and every field inside a block sits where it does in Golden Sun (0x14C bytes apart).
local romText = pack.require("rom_text")
local item_names = pack.require("item_names")
local djinn_names = pack.require("djinn_names")
local psynergy_names = pack.require("psynergy_names")
local art = pack.require("art")
local screens = pack.require("screens")

-- ---- Save block (EWRAM) ---------------------------------------------------------
local COINS = 0x02000014      -- u32
local PC_ORDER = 0x0200001C   -- saved order, when populated
local PARTY_MASK = 0x02000040 -- live membership and active roster flags
local ACTIVE_MASK = 0x02000044
local PC_BASE = 0x02000520     -- first character block (Isaac)
local PC_SIZE = 0x14C

-- Offsets inside a character block
local NAME = 0x00             -- 12 bytes ASCII
local LEVEL = 0x0F            -- u8 (checked 2026-12-12: written 37, the status screen shows Lv 37)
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
local CLASS = 0x129           -- u8, the class id the status screen names
-- each character's own element (by block index): its level starts at 5, every djinn in Set adds 1 to its element's
local OWN_ELEMENT = { [0] = 1, 3, 4, 2, 1, 3, 4, 2 }

-- ---- Area map (the same RAM map game.lua's wide view reads) ----------------------
local MAP_GRID = 0x02010000      -- 128 x 128 u32 cells, the BG1..BG3 layers side by side
local MAP_METATILES = 0x02020000 -- 4 u16 tile entries per metatile id
local MAP_SHADOW = 0x03001120    -- the BG scroll the game shows next: x, y as u16 per BG, from BG0 (Golden Sun: 0x03001AD0)
local LEADER = 0x02032AF4        -- the party leader's actor (slot 0 of the actor array at 0x02032AEC): x (16.16) at +0, z at +4, y at +8; screen y = y - z
local MAP_SCALE = 2           -- 2 map px to a picture px
local MAP_PIC_W, MAP_PIC_H = 256, 184 -- the picture: 512 x 368 map px, the card's shape (shown scaled up to fill it)
local MAP_REDRAW = 12            -- ticks between redraws of an unchanged view (the tiles load a little late)

local mapShot = { sig = nil, image = nil, age = 0 }

local TITLE = "The Lost Age"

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
  -- Each layer is a block of the grid; a block's start in pixels is its scroll minus BG3's (the camera is the same
  -- for all three). Golden Sun puts the blocks side by side, the Lost Age puts BG2 beside BG3 and BG1 below it.
  local sx, sy, minx, miny = {}, {}, nil, nil
  for n = 1, 3 do
    sx[n], sy[n] = bg[n].hx - bg[3].hx, bg[n].hy - bg[3].hy
    if sx[n] < 0 or sy[n] < 0 or sx[n] % 16 ~= 0 or sy[n] % 16 ~= 0 then return nil end
    if sx[n] > 0 and (not minx or sx[n] < minx) then minx = sx[n] end
    if sy[n] > 0 and (not miny or sy[n] < miny) then miny = sy[n] end
  end
  if not minx or minx > 16 * 128 // 2 then return nil end
  -- only the two arrangements seen in the games: Golden Sun's three blocks side by side (BG3, BG2, BG1 left to right), or the
  -- Lost Age's BG3 / BG2 side by side with BG1 below BG3
  local side = sx[3] == 0 and sx[2] == minx and sx[1] == 2 * minx and sy[1] == 0 and sy[2] == 0
  local below = miny and sx[3] == 0 and sx[2] == minx and sx[1] == 0 and sy[1] == miny and sy[2] == 0
  if not (side or below) then return nil end
  local cols = minx // 16
  local rows = miny and miny // 16 or 128
  for n = 1, 3 do
    if sx[n] // 16 + cols > 128 or sy[n] // 16 + rows > 128 then return nil end
  end

  -- the ground layer fills a whole area with its own metatile past the map's end: the map is the rows
  -- above the last one that is mostly something else (only when the blocks don't give the height)
  local function cell(r, c) return mem.u32(MAP_GRID + (r * 128 + c) * 4) & 0xFFF end
  local filler = cell(127, 0)
  if not miny then
    rows = 0
    for r = 127, 0, -1 do
      local other = 0
      for c = 0, cols - 1 do if cell(r, c) ~= filler then other = other + 1 end end
      if other * 2 >= cols then rows = r + 1 break end
    end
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
      layers[#layers + 1] = { grid = MAP_GRID + (sy[n] // 16 * 128 + sx[n] // 16) * 4, stride = 128, cellBytes = 4, gridW = cols, gridH = rows,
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

local function bits(word)
  local n = 0
  while word ~= 0 do n, word = n + (word & 1), word >> 1 end
  return n
end

local function readElements(base, index)
  local list = {}
  for e = 1, 4 do
    local set = bits(mem.u32(base + DJINN_SET + (e - 1) * 4))
    list[e] = {
      power = mem.u16(base + ELEMENTS + (e - 1) * 4), resist = mem.u16(base + ELEMENTS + (e - 1) * 4 + 2),
      set = set, held = bits(mem.u32(base + DJINN + (e - 1) * 4)),
      lv = (OWN_ELEMENT[index] == e and 5 or 0) + set,
    }
  end
  return list
end

local function readItems(base)
  local items = {}
  for slot = 0, ITEM_SLOTS - 1 do
    local word = mem.u16(base + ITEMS + slot * 2)
    local id = word & 0x1FF
    if id ~= 0 then
      local bundledName = item_names[id]
      local name = bundledName
      if romText.hasBank then name = romText.item(id) end
      items[#items + 1] = {
        id = id,
        name = name or string.format("Item %02X", id),
        icon = string.format("asset:img/items/%03x.png", id),
        hasIcon = name and bundledName and name:lower() == bundledName:lower() or false,
        qty = ((word >> 11) & 0x1F) + 1, -- stored as count - 1 (Isaac's 3 Herbs read 2)
        equipped = (word & 0x200) ~= 0,
        broken = (word & 0x400) ~= 0,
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
    local romName, romPp = romText.psynergy(id)
    local info = psynergy_names[id]
    local pp = romPp or (info and info[2])
    spells[#spells + 1] = {
      id = id,
      name = romName or (info and info[1]) or ("Psynergy " .. id), pp = pp and tostring(pp) or "-",
      icon = string.format("asset:img/psy/%03d.png", id), hasIcon = PSY_ICONS[id] == true,
    }
  end
  return spells
end

-- Djinn are owned by the current party, including members in reserve after the reunion.
-- The Lost Age preloads the other team's character blocks before those characters join.
local function readDjinn(party)
  local cols = {}
  for e, col in ipairs(djinn_names) do
    local list = {}
    for i = 1, DJINN_PER_ELEMENT do
      local d = col.djinn[i]
      local bit = 1 << (i - 1)
      local owner, inSet
      for _, h in ipairs(party) do
        if mem.u32(h.base + DJINN + (e - 1) * 4) & bit ~= 0 then
          owner = h.name
          inSet = mem.u32(h.base + DJINN_SET + (e - 1) * 4) & bit ~= 0
          break
        end
      end
      list[i] = { name = romText.djinn(e, i) or (d and d.name) or ("Djinni " .. i), locked = owner == nil,
                  standby = owner ~= nil and not inSet, owner = owner }
    end
    cols[e] = { djinn = list }
  end
  return cols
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

local function vitals(base)
  local maxHp, maxPp = mem.u16(base + MAX_HP), mem.u16(base + MAX_PP)
  return math.min(mem.u16(base + HP), maxHp), maxHp, math.min(mem.u16(base + PP), maxPp), maxPp
end

-- what the Party page shows of the selected member
local function partyModel(model, ui, p)
  local b = p.base
  model.ptab = ui.ptab or "status"
  if model.ptab == "items" then
    local items = readItems(b)
    model.items = items
    model.itemSel = clamp(math.floor(tonumber(ui.item) or 0), 0, math.max(0, #items - 1))
    local it = items[model.itemSel + 1]
    if it then it.desc = romText.itemDescription(it.id) end
  elseif model.ptab == "psy" then
    local spells = readSpells(b)
    model.spells = spells
    model.spellSel = clamp(math.floor(tonumber(ui.spell) or 0), 0, math.max(0, #spells - 1))
    local s = spells[model.spellSel + 1]
    if s then s.desc = romText.psyDescription(s.id) end
  else
    local hp, maxHp, pp, maxPp = vitals(b)
    local class = romText.class(mem.u8(b + CLASS))
    model.m = {
      name = p.name, level = mem.u8(b + LEVEL), exp = mem.u32(b + EXP),
      hp = hp, maxHp = maxHp, pp = pp, maxPp = maxPp,
      atk = mem.u16(b + ATK), def = mem.u16(b + DEF), agi = mem.u16(b + AGI), lck = mem.u8(b + LCK),
      class = class or (romText.hasBank and "?" or "Adept"),
      elements = readElements(b, p.index),
      portrait = PORTRAITS[p.index],
    }
  end
end

local wasWaiting = false
function update(ui)
  ui = ui or {}
  local party = readParty()
  local page = ui.page or "party"
  local returningHome = wasWaiting and #party > 0 and page ~= "party"
  if returningHome then page = "party" end
  local out = { ready = false, waiting = true }
  if #party == 0 then
    wasWaiting = true
    local picture, orbs = screens.waiting(TITLE)
    out.boot = { picture = picture, orb1 = orbs[1], orb2 = orbs[2], orb3 = orbs[3], orb4 = orbs[4] }
    return out
  end
  wasWaiting = false
  if returningHome then out.ui = { set = { page = "party" } } end
  out.ready, out.waiting = true, false

  local sel = clamp(math.floor(tonumber(ui.member) or 0), 0, #party - 1)
  local members = {}
  for i, p in ipairs(party) do
    local hp, maxHp, pp, maxPp = vitals(p.base)
    members[i] = { name = p.name, hp = hp, maxHp = maxHp, pp = pp, maxPp = maxPp }
  end
  local model = { page = page, sel = sel, group = sel // 4, members = members, coins = mem.u32(COINS) }

  if page == "party" then
    partyModel(model, ui, party[sel + 1])
    out.ptStatus, out.ptItems, out.ptPsy = model.ptab == "status", model.ptab == "items", model.ptab == "psy"
  elseif page == "djinn" then
    local cols = readDjinn(party)
    model.djinn, model.perElement = cols, DJINN_PER_ELEMENT
    model.djinnSel = math.floor(tonumber(ui.djinn) or 0)
    local e, i = (model.djinnSel - 1) // 32 + 1, (model.djinnSel - 1) % 32 + 1
    if model.djinnSel > 0 and cols[e] and cols[e].djinn[i] then model.djinnDesc = romText.djinnDescription(e, i) end
  elseif page == "maps" then
    out.map = { on = false }
    local ok, area = pcall(areaMap)
    if ok and area then
      out.map = { on = true, hasMe = area.inside, image = area.image, ratio = area.ratio, mx = area.mx, my = area.my }
    end
    model.mapOn = out.map.on
  end

  local v = {}
  screens.draw(v, model)
  out.nav, v.nav = v.nav, nil
  out[page] = v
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
  if not art.ok then
    return false, "This pack can't find the menu art in this copy of the game."
  end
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
