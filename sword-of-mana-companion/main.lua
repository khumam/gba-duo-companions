-- Sword of Mana USA/Australia and Europe Rev 0. The two revisions use the
-- same packed gameplay fields but different RAM bases, name widths and ROM artwork addresses.
local builds = {
  AVSE = {
    gear = 0x02020A80, weaponData = 0x08E3FB48, armourData = 0x08E3FFE0,
    materials = 0x08E3532C, gearText = 0x08D434E0, accessories = 0x08E35FF8,
    crc = 0x7F1EAC75, party = 0x02020D20, actors = 0x020203F0,
    names = 0x0202102C, nameStride = 0x10, nameGlyphBytes = 2,
    portraitTiles = 0x08D67430, portraitPalette = 0x08D86C30,
    iconPalette = 0x08D87B50, swordTiles = 0x08E5C094, weaponTiles = 0x08DB441C,
    spiritTiles = 0x0881E790, itemTiles = 0x08DAED1C,
    room = 0x020003B4, storyFlags = 0x020148D0, mapFlags = 0x08E4339E,
    mapPositions = 0x08370634, mapTiles = 0x08E65CF8, mapPalette = 0x08E680FC,
    mapEntries = 0x08E68344, pinTiles = 0x08E6817C, pinPalette = 0x08E6825C,
    landmarks = 0x083704B4, landmarkFlags = 0x08E433C4, roomText = 0x08D50C18,
  },
  AVSP = {
    gear = 0x02020A90, weaponData = 0x08DDE144, armourData = 0x08DDE5DC,
    materials = 0x08DD3928, gearText = 0x08D8007C, accessories = 0x08DD45F4,
    crc = 0x88E64A8A, party = 0x02020D30, actors = 0x02020400,
    names = 0x0202103C, nameStride = 0x08, nameGlyphBytes = 1,
    portraitTiles = 0x08CBE1C8, portraitPalette = 0x08CDD9C8,
    iconPalette = 0x08CDE8E8, swordTiles = 0x08DFA664, weaponTiles = 0x08DCFDD4,
    spiritTiles = 0x0881E09C, itemTiles = 0x08DCA6D4,
    room = 0x020003C4, storyFlags = 0x020148E0, mapFlags = 0x08DE196E,
    mapPositions = 0x0836FFD0, mapTiles = 0x08E042C8, mapPalette = 0x08E066CC,
    mapEntries = 0x08E06914, pinTiles = 0x08E0674C, pinPalette = 0x08E0682C,
    landmarks = 0x0836FE50, landmarkFlags = 0x08DE1994, roomText = 0x08D88640,
  },
}
local build = builds[game.code]
local fieldScene = pack.require("field")

local actorSize = 0x58
local weaponPaletteBanks = { 2, 0, 0, 2, 2, 2, 2, 2, 2 }
local spiritPaletteBanks = { 2, 1, 2, 2, 1, 0, 2, 0 }
local spiritTileOffsets = { 0, 0x280, 0x500, 0x780, 0xA00, 0xC80, 0xE00, 0x1100 }

function probe()
  if build and game.version == 0 and game.crc32 == build.crc then return true end
  return false, "This companion supports Sword of Mana USA/Australia and Europe Rev 0."
end

local classes = {
  "Fighter", "Knight", "Gladiator", "Paladin", "Warlord", "Weapon Master", "Duelist",
  "Grappler", "Monk", "Bashkar", "God Hand", "Warrior Monk", "Dervish", "Death Hand",
  "Thief", "Ranger", "Ninja", "Nomad", "Rogue", "Ninja Master", "Nightblade",
  "Magician", "Sorcerer", "Delphi", "Grand Diviner", "Archmage", "Runeseer", "Magus",
  "Cleric", "Priest", "Enchanter", "Bishop", "Sage", "Necromancer", "Dark Shaman",
  "Barbarian", "Aesir", "Rune Knight", "Odin", "Starlancer", "Dragon Master", "Fenrir Knight",
}

-- Entry order matches the icons on the Status screen; the offsets need not be contiguous.
local weaponLevels = {
  { 0x06, 3 }, { 0x1C, 11 }, { 0x1E, 2 }, { 0x1F, 4 }, { 0x20, 3 },
  { 0x20, 10 }, { 0x22, 1 }, { 0x23, 3 }, { 0x03, 0 },
}
local spiritLevels = {
  { 0x30, 12 }, { 0x32, 3 }, { 0x33, 2 }, { 0x34, 5 },
  { 0x34, 12 }, { 0x36, 3 }, { 0x37, 2 }, { 0x38, 6 },
}
local spiritStockOffsets = { 0x04, 0x04, 0x08, 0x08, 0x09, 0x09, 0x0A, 0x0A }

-- Each attribute has a base field and a bonus field. The game's sum saturates at 255.
local attributes = {
  { "pow", 0x0B, 6, 0x10, 6 },
  { "def", 0x0C, 6, 0x10, 14 },
  { "int", 0x0C, 14, 0x12, 6 },
  { "mnd", 0x0E, 6, 0x13, 6 },
  { "agl", 0x0F, 6, 0x14, 6 },
}

local function field(address, shift, mask)
  -- Byte reads also work for fields starting at an odd address.
  local value = mem.u8(address) | (mem.u8(address + 1) << 8) | (mem.u8(address + 2) << 16)
  return (value >> shift) & mask
end

local function letterGlyph(ch)
  if ch >= 0x27 and ch <= 0x40 then return string.char(ch - 0x27 + 65) end
  if ch >= 0x41 and ch <= 0x5A then return string.char(ch - 0x41 + 97) end
  if ch >= 0x1D and ch <= 0x26 then return string.char(ch - 0x1D + 48) end
  if ch == 0 then return " " end
end

local function nameOf(actor)
  local parts = {}
  local address = build.names + actor * build.nameStride
  for offset = 0, build.nameStride - build.nameGlyphBytes, build.nameGlyphBytes do
    local ch = mem.u8(address + offset + build.nameGlyphBytes - 1)
    if ch == 0xFF then break end
    parts[#parts + 1] = letterGlyph(ch) or "?"
  end
  local name = table.concat(parts):match("^%s*(.-)%s*$")
  return name ~= "" and name or "Hero"
end

local roomPunctuation = {
  AVSE = { [0x03] = " · ", [0x04] = " - ", [0x04A1] = ". ", [0x04A4] = "'" },
  AVSP = { [0x01] = ". ", [0x04] = " - ", [0x08] = " · ", [0x93] = "'" },
}
local namedRoom, roomTitle

local function roomName(room)
  if room == namedRoom then return roomTitle end
  namedRoom, roomTitle = room, nil
  local tableAddress = build.roomText
  local first = mem.u16(tableAddress + room * 2)
  local nextEntry = mem.u16(tableAddress + (room + 1) * 2)
  local step = build.nameGlyphBytes
  if first < mem.u16(tableAddress) or nextEntry <= first or nextEntry - first > 96 then return nil end
  if (nextEntry - first) % step ~= 0 then return nil end
  -- The Notebook's offset table is four bytes past the text base. AVSE glyphs are big-endian.
  local parts = {}
  for address = tableAddress - 4 + first, tableAddress - 5 + nextEntry, step do
    local ch = mem.u8(address)
    if step == 2 then ch = ch * 256 + mem.u8(address + 1) end
    local glyph = letterGlyph(ch) or roomPunctuation[game.code][ch]
    if not glyph then return nil end
    parts[#parts + 1] = glyph
  end
  local clean = table.concat(parts):gsub("%s+", " "):match("^%s*(.-)%s*$")
  if clean ~= "" then roomTitle = clean end
  return roomTitle
end

local function nextExperience(address, level)
  local effectiveLevel = level + (mem.u8(address + 4) & 0x7F)
  local step, total = 30, 30
  for _ = 2, effectiveLevel do
    step = math.min(999999, (step * 11) // 10)
    total = total + step
  end
  return math.max(0, total - mem.u32(address + 0x50))
end

local mapColumns, mapRows = 28, 16
local mapRoomCount = 550
local landmarkSpriteOffsets = { -0x40, -0x20, 0x20 }
local worldTiles

local function storyFlag(flag)
  return (mem.u8(build.storyFlags + (flag >> 3)) & (1 << (flag & 7))) ~= 0
end

local function mapVariant()
  -- Popoi's Notebook chooses the first active flag in ROM order.
  for i = 0, 17 do
    local flag = mem.u16(build.mapFlags + i * 2)
    if storyFlag(flag) then
      return 18 - i
    end
  end
  return 0
end

local function mapLandmarks()
  -- The Notebook uses three landmark sprites around the player's pin in the same sprite sheet.
  local spriteByType = {}
  local landmarks = {}
  for index = 0, 31 do
    if storyFlag(mem.u16(build.landmarkFlags + index * 2)) then
      local record = build.landmarks + index * 12
      local kind = mem.u16(record + 6) + 1
      spriteByType[kind] = spriteByType[kind] or gfx.decode{
        tiles = build.pinTiles + landmarkSpriteOffsets[kind], palette = build.pinPalette, width = 8, height = 8,
      }
      landmarks["point" .. index] = {
        image = spriteByType[kind],
        x = mem.u16(record) * 100 / (mapColumns * 8),
        y = mem.u16(record + 2) * 100 / (mapRows * 8),
      }
    end
  end
  return landmarks
end

local function updateMap(result)
  worldTiles = worldTiles or lz77(build.mapTiles)
  result.worldMap = gfx.tilemap{
    tiles = worldTiles, palette = build.mapPalette,
    map = build.mapEntries + mapVariant() * 0x800,
    width = mapColumns * 8, height = mapRows * 8, stride = 32, opaque = true,
  }

  result.landmarks = mapLandmarks()

  -- Resolve the current room directly so the pin also updates outside the Notebook menu.
  result.mapCaption = "Popoi’s Notebook"
  local room = mem.u16(build.room) >> 2
  if room >= mapRoomCount then return end
  local position = mem.u16(build.mapPositions + room * 2)
  if position >= mapColumns * mapRows then return end
  result.mapCaption = roomName(room) or result.mapCaption

  result.showMapPin = true
  result.mapPin = gfx.decode{
    tiles = build.pinTiles, palette = build.pinPalette, width = 8, height = 8,
  }
  result.mapX = (position % mapColumns) * 100 / mapColumns
  result.mapY = (position // mapColumns) * 100 / mapRows
end

local function activeActor()
  local actor = field(build.party + 4, 13, 0x1F)
  if actor > 1 then return nil end
  local address = build.actors + actor * actorSize
  local level = mem.u8(address + 2) & 0x7F
  if level < 1 or level > 99 or mem.u8(address) ~= actor then return nil end
  return address, actor, level
end

local recovery = {
  { stat = "HP", amount = 80 },
  { stat = "HP", amount = 1023 },
  { stat = "MP", amount = 80 },
}

local function itemNotice(message)
  return { set = { useNotice = message } }
end

actions = {}
function actions.useItem(index)
  index = tonumber(index)
  local item = recovery[index]
  if not item then return itemNotice("Use this item in the game.") end

  local address = activeActor()
  if not address or not fieldScene.world() then return itemNotice("Use items during gameplay.") end
  local packed = mem.u32(address + 8)
  if (packed & 0x3FF) == 0 then return itemNotice("Your character has fallen.") end

  local stock = build.party + 0x3A + (index - 1) * 2
  local count = mem.u16(stock)
  if count == 0 then return itemNotice("None left.") end

  local shift = item.stat == "HP" and 0 or 20
  local maximum = item.stat == "HP" and field(address + 0x1C, 1, 0x3FF) or ((packed >> 10) & 0x3FF)
  local current = (packed >> shift) & 0x3FF
  if current >= maximum then return itemNotice(item.stat .. " is already full.") end
  local restored = math.min(item.amount, maximum - current)
  local updated = (packed & ~(0x3FF << shift)) | ((current + restored) << shift)

  local ok, reason = mem.write16(stock, count - 1)
  if not ok then
    if reason and reason:find("permission", 1, true) then
      return itemNotice("Game Changes required.")
    end
    return itemNotice(reason or "Game Changes unavailable.")
  end
  -- Both addresses are live work RAM. Undo the stock change if the second write is refused.
  ok, reason = mem.write32(address + 8, updated)
  if not ok then
    mem.write16(stock, count)
    return itemNotice(reason or "Item use failed.")
  end
  return itemNotice(("Restored %d %s"):format(restored, item.stat))
end

-- Text groups use adjacent offsets to delimit names. US glyphs are two bytes.
local function gearText(group, index)
  local bank = build.gearText + mem.u32(build.gearText + 4 * group) - 12
  local first = mem.u16(bank + 4 + 2 * index)
  local last = mem.u16(bank + 6 + 2 * index)
  local chars = {}
  for offset = first, math.min(last, first + 64) - 1, build.nameGlyphBytes do
    local code = mem.u8(bank + offset + build.nameGlyphBytes - 1)
    chars[#chars + 1] = letterGlyph(code) or roomPunctuation[game.code][code] or "?"
  end
  return table.concat(chars):match("^%s*(.-)%s*$")
end

local attackTraits = { "Slash", "Bash", "Bash", "Jab", "Slash", "Jab", "Jab", "Slash", "Bash" }
local elements = { "Wisp", "Shade", "Luna", "Salamander", "Undine", "Dryad", "Jinn", "Gnome" }
local armourSlots = { "Helm", "Body", "Gloves", "Boots", "Accessory" }
local gearStats = {
  { "stat1", 17, 0x7F, 15, 0x7F },
  { "stat2", 24, 0x7F, 22, 0xFF },
  { "stat3", 31, 0x7F, 29, 0x7F },
  { "elementPower", 38, 0x7F, 36, 0x7F },
}

local function gearField(address, shift, mask)
  return field(address + shift // 8, shift % 8, mask)
end

local function readGear(address, id, armour)
  local base = (armour and build.armourData or build.weaponData) + id * 8
  local materialId = gearField(base, 4, 0x3F)
  local material = mem.u32(build.materials + materialId * 4)
  local gear = {
    name = gearText(armour and 13 or 11, id),
    material = gearText(0, 140 + materialId),
    limit = math.max(0, gearField(base, 10, 0x7F) - gearField(address, 8, 0x7F)),
  }
  for _, stat in ipairs(gearStats) do
    gear[stat[1]] = gearField(base, stat[2], stat[3]) + gearField(address, stat[4], stat[5])
  end

  local element = (material >> 20) & 0xF
  local baseElementPower = gearField(base, 38, 0x7F)
  local bonusElementPower = gearField(address, 36, 0x7F)
  if element > 8 then
    gear.element = "All"
  elseif element == 0 or baseElementPower == bonusElementPower then
    gear.element = "Neutral"
  else
    gear.element = elements[element]
  end
  local effect = (material >> (armour and 15 or 10)) & 0x1F
  gear.effect = effect > 0 and gearText(armour and 49 or 48, effect) or "—"
  return gear
end

local function showGear(result, category, entries, selected)
  if not entries[selected] then
    for index = 1, category == "arms" and 9 or 5 do
      if entries[index] then
        selected = index
        break
      end
    end
  end
  local detail = entries[selected]
  result[category] = { entries = {}, detail = detail, hasGear = detail ~= nil, empty = detail == nil,
    standard = detail ~= nil and not detail.accessory, accessory = detail ~= nil and detail.accessory }
  for index, entry in pairs(entries) do
    entry.current = index == selected
    result[category].entries["entry" .. index] = entry
  end
end

local function updateWeapons(result, actor, ui)
  local entries = {}
  for slot = 0, 81 do
    local address = build.gear + slot * 8
    local id = mem.u8(address)
    if id ~= 0 and field(address + 5, 3, 0xF) == actor then
      local weapon = mem.u8(build.weaponData + id * 8) & 0xF
      if attackTraits[weapon] and not entries[weapon] then
        local entry = readGear(address, id, false)
        entry.icon = result["statusWeapon" .. weapon]
        entry.level = result["weaponLevel" .. weapon]
        entry.trait = attackTraits[weapon]
        entries[weapon] = entry
      end
    end
  end
  showGear(result, "arms", entries, tonumber(ui.armsGear) or 1)
end

local function updateArmour(result, actorAddress, ui)
  local entries = {}
  local slots = {
    gearField(actorAddress + 0x17, 5, 0x7F),
    gearField(actorAddress + 0x18, 4, 0x7F),
    gearField(actorAddress + 0x18, 11, 0x7F),
    gearField(actorAddress + 0x1A, 2, 0x7F),
  }
  for index, slot in ipairs(slots) do
    local address = build.gear + 0x600 + slot * 8
    local id = mem.u8(address)
    if id ~= 0 then
      entries[index] = readGear(address, id, true)
      entries[index].slot = armourSlots[index]
    end
  end
  local accessory = gearField(actorAddress + 0x1B, 1, 0xFF)
  if accessory >= 128 and accessory <= 222 then
    local base = build.accessories + 12 * accessory
    entries[5] = {
      name = gearText(0, accessory), slot = armourSlots[5], accessory = true,
      pow = "+" .. gearField(base, 13, 0x7F), def = "+" .. gearField(base, 21, 0x7F),
      int = "+" .. gearField(base, 29, 0x7F), mnd = "+" .. gearField(base, 37, 0x7F),
      agl = "+" .. gearField(base, 45, 0x7F),
    }
  end
  showGear(result, "armour", entries, tonumber(ui.armourGear) or 1)
end

local function commaSeparated(number)
  local digits = tostring(number)
  if #digits <= 3 then return digits end
  return digits:sub(1, -4) .. "," .. digits:sub(-3)
end

function update(ui)
  local party = build.party
  local address, actor, level = activeActor()
  if not address then return { ready = false, waiting = true } end
  local maxHP = field(address + 0x1C, 1, 0x3FF)
  local currentHP = field(address + 0x08, 0, 0x3FF)
  local currentMP = field(address + 0x0A, 4, 0x3FF)
  local maxMP = field(address + 0x08, 10, 0x3FF)
  if maxHP < 1 then
    return { ready = false, waiting = true }
  end

  local rank = classes[field(party + 0x14, 3, 0x7F)]
  local lucre = field(party, 0, 0x1FFFF)
  local result = {
    ready = true,
    waiting = false,
    statusPortrait = gfx.decode{
      tiles = build.portraitTiles + actor * 0x600,
      palette = build.portraitPalette + actor * 0x20,
      width = 48, height = 64,
    },
    heroName = nameOf(actor),
    rank = rank or "",
    showRank = rank ~= nil,
    level = level,
    hp = ("%d / %d"):format(currentHP, maxHP),
    mp = ("%d / %d"):format(currentMP, maxMP),
    nextExp = nextExperience(address, level),
    hpRatio = math.min(1, currentHP / maxHP),
    mpRatio = maxMP > 0 and math.min(1, currentMP / maxMP) or 0,
    lucre = lucre,
    lucreLabel = commaSeparated(lucre),
    selection = {
      spirits = { [ui.spiritsChoice or "entry1"] = true },
    },
  }

  for _, attr in ipairs(attributes) do
    result[attr[1]] = math.min(255, field(address + attr[2], attr[3], 0xFF)
      + field(address + attr[4], attr[5], 0xFF))
  end
  for index, entry in ipairs(weaponLevels) do
    local value = field(address + entry[1], entry[2], 0x7F)
    local tiles = index == 1 and build.swordTiles or build.weaponTiles + (index - 2) * 0x80
    result["statusWeapon" .. index] = gfx.decode{
      tiles = tiles, palette = build.iconPalette + weaponPaletteBanks[index] * 0x20, width = 16, height = 16,
    }
    result["weaponLevel" .. index] = value
    result["weaponZero" .. index] = value == 0
  end
  local spiritAccess = (mem.u8(address + 0x4C) >> 7) | ((mem.u8(address + 0x4D) & 0x7F) << 1)
  for index, entry in ipairs(spiritLevels) do
    local value = field(address + entry[1], entry[2], 0x7F)
    result["statusSpirit" .. index] = gfx.decode{
      tiles = build.spiritTiles + spiritTileOffsets[index],
      palette = build.iconPalette + spiritPaletteBanks[index] * 0x20,
      width = 16, height = 16,
    }
    result["spiritLevel" .. index] = value
    result["spiritZero" .. index] = value == 0
    local owned = (spiritAccess & (1 << (index - 1))) ~= 0
    local shift = ((index - 1) % 2) * 4
    result["spiritCount" .. index] = owned and ((mem.u8(party + spiritStockOffsets[index]) >> shift) & 0xF) or 0
  end
  local firstItem, selectedItem
  for index = 1, 6 do
    local offset = (index - 1) * 0x80
    local palette = build.iconPalette + (index <= 3 and 0 or 0x40)
    result["item" .. index] = gfx.decode{
      tiles = build.itemTiles + offset, palette = palette, width = 16, height = 16,
    }
    local count = mem.u16(party + 0x3A + (index - 1) * 2)
    result["itemCount" .. index] = count
    result["itemOwned" .. index] = count > 0
    if count > 0 then
      firstItem = firstItem or index
      if tonumber(ui.bagItem) == index then selectedItem = index end
    end
  end

  selectedItem = selectedItem or firstItem
  result.bagEmpty = selectedItem == nil
  if selectedItem then result["itemSelected" .. selectedItem] = true end

  if ui.page == "arms" then updateWeapons(result, actor, ui) end
  if ui.page == "armour" then updateArmour(result, address, ui) end
  if ui.page == "map" then updateMap(result) end
  return result
end
