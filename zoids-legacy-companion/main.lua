local ROSTER = 0x02021958
local RECORD_SIZE = 0x70
local FORMATION = 0x020281f0
local ITEM_STOCK = 0x020217f4
local ITEM_NAMES = 0x087eee10
local GOLD = 0x020282e8
local PLAYER_NAME = 0x02021774
local STORY_TASK = 0x03000b5c
local MODEL_NAMES = 0x087edd58
local PILOT_ROSTER = 0x02027378
local PILOT_RECORD_SIZE = 0x40
local PILOT_NAMES = 0x087edfb8
local MODEL_TILES = 0x087aa710
local MODEL_COUNT = 151

local function isRom(address)
  return address >= 0x08000000 and address < 0x08800000
end

local function gameName(address, length)
  if not isRom(address) and address ~= PLAYER_NAME then return "" end
  local raw = mem.read(address, length * 2)
  local result = {}
  for i = 1, #raw - 1, 2 do
    local high, low = raw:byte(i, i + 1)
    if high == 0 then break end
    local letter = "?"
    if high == 0x82 and low >= 0x60 and low <= 0x79 then
      letter = string.char(low - 0x60 + 65)
    elseif high == 0x82 and low >= 0x81 and low <= 0x9a then
      letter = string.char(low - 0x81 + 97)
    elseif high == 0x82 and low >= 0x4f and low <= 0x58 then
      letter = string.char(low - 0x4f + 48)
    elseif high == 0x81 then
      letter = ({ [0x40] = " ", [0x44] = ".", [0x66] = "'", [0x7c] = "-" })[low] or "?"
    end
    result[#result + 1] = letter
  end
  return table.concat(result):gsub("%s+$", "")
end

local function storyActive()
  -- The game attaches the story task after accepting a new name or resuming.
  -- The roster and money can already be populated at the title.
  return mem.u32(STORY_TASK) == 0x03000054
end

local function readUnit(slot)
  local base = ROSTER + (slot - 1) * RECORD_SIZE
  local model = mem.u16(base)
  local hp, maxHp = mem.u16(base + 0x06), mem.u16(base + 0x3a)
  if model == 0 or model > MODEL_COUNT or maxHp == 0 or hp > maxHp then return end
  local name = gameName(mem.u32(MODEL_NAMES + (model - 1) * 4), 20)
  if name == "" then return end
  return { slot = slot, base = base, model = model, name = name, hp = hp, maxHp = maxHp }
end

local function readFormation()
  local result, seen = {}, {}
  for i = 0, 5 do
    local slot = mem.u8(FORMATION + i)
    if slot > 0 and not seen[slot] then
      local unit = readUnit(slot)
      if unit then
        unit.position = i + 1
        result[#result + 1] = unit
        seen[slot] = true
      end
    end
  end
  return result
end

local function selectedUnit(formation, slot)
  for _, unit in ipairs(formation) do
    if unit.slot == slot then return unit end
  end
  return formation[1]
end

local function paletteAfterTiles(tiles)
  -- A 2 KiB LZ77 block can use at most 2308 input bytes including its header.
  local input = mem.read(tiles, 2308)
  local cursor, produced = 5, 0
  while produced < 2048 and cursor <= #input do
    local flags = input:byte(cursor)
    cursor = cursor + 1
    for bit = 7, 0, -1 do
      if produced >= 2048 then break end
      if (flags & (1 << bit)) == 0 then
        cursor, produced = cursor + 1, produced + 1
      else
        local pair = input:byte(cursor)
        if not pair then return end
        cursor, produced = cursor + 2, produced + (pair >> 4) + 3
      end
    end
  end
  if produced ~= 2048 then return end
  local address = tiles + ((cursor + 2) & ~3)
  if mem.u32(address) == 0x00002010 then return address end
end

local art = {}
local function modelSprite(model)
  if art[model] ~= nil then return art[model] end
  art[model] = ""
  local tiles = mem.u32(MODEL_TILES + (model - 1) * 4)
  if not isRom(tiles) or mem.u32(tiles) ~= 0x00080010 then return "" end
  local paletteAddress = paletteAfterTiles(tiles)
  if not paletteAddress then return "" end
  local ok, palette = pcall(lz77, paletteAddress)
  if not ok or #palette ~= 32 then return "" end
  local decoded, key = pcall(gfx.decode, {
    tiles = tiles, palette = palette, lz77 = true, width = 64, height = 64
  })
  if decoded then art[model] = key end
  return art[model]
end

local function pilotName(base)
  local id = mem.u8(base + 0x02)
  if id == 0 then return "Unassigned" end
  if id > 57 then return "—" end
  local character = mem.u8(PILOT_ROSTER + id * PILOT_RECORD_SIZE)
  if character == 1 then return gameName(PLAYER_NAME, 8) end
  if character == 0 or character > 94 then return "—" end
  local name = gameName(mem.u32(PILOT_NAMES + (character - 1) * 4), 16)
  return name ~= "" and name or "—"
end

local function details(unit)
  local base = unit.base
  return {
    { label = "GEP", value = mem.u16(base + 0x40) },
    { label = "SP", value = mem.u16(base + 0x42) },
    { label = "MM", value = mem.u16(base + 0x44) },
    { label = "IV", value = mem.u16(base + 0x0a) },
    { label = "DF", value = mem.u16(base + 0x46) },
    { label = "AM", value = mem.u16(base + 0x48) },
    { label = "DCP", value = mem.u16(base + 0x3c) },
    { label = "SR", value = mem.u16(base + 0x4a) },
    { label = "CLV", value = mem.u8(base + 0x39) },
    { label = "TP", value = mem.u16(base + 0x10) },
    { label = "CP", value = mem.u16(base + 0x0e) .. " / " .. mem.u16(base + 0x4c) }
  }
end

-- Native Item-List order. The last five entries need game-only battle or travel state.
local ITEMS = {
  { id = 3, info = "Recovers up to 50 HP.", hp = 50 },
  { id = 2, info = "Recovers up to 150 HP.", hp = 150 },
  { id = 1, info = "Recovers up to 300 HP.", hp = 300 },
  { id = 4, info = "Recovers up to half of max HP.", half = true },
  { id = 5, info = "Treats Freeze. Use from the battle item menu." },
  { id = 6, info = "Treats Freeze and Confusion. Use from the battle item menu." },
  { id = 7, info = "Restores HP and treats status effects. Use from the battle item menu." },
  { id = 8, info = "Choose a visited town in the game to travel to its lab." },
  { id = 9, info = "Requires a return point saved by Evactn U." }
}
local ITEMS_PER_PAGE = 3

local function pauseMenuOpen()
  -- Only write on the game's main START menu. These two markers are stable
  -- across the main menu cursor and the Zoids/Pilot view, and differ in submenus.
  return mem.u32(0x03000ae4) == 0x00820031 and mem.u32(0x03000ae8) == 0x00020000
    and mem.u32(0x03000284) == 0x00e04098 and mem.u32(0x03000288) == 0x0000f343
end

local function findItem(id)
  for _, item in ipairs(ITEMS) do
    if item.id == id then return item end
  end
end

-- The game owns the cursor, target and outcome. These are the native target
-- selector and travel confirmation handlers verified on the supported ROM.
local function battleItemMenu()
  return mem.u32(0x03000ad8) == 0x080c0913 and mem.u32(0x03001158) == 0x080c5aa1
end

local function nativeItem()
  if battleItemMenu() then
    local index = mem.u32(0x03001154)
    if index < 7 then
      local id = mem.u8(0x020322a8 + index)
      if id >= 1 and id <= 7 then return id end
    end
  elseif storyActive() and mem.u32(0x03000ad8) == 0x08099cfd then
    local dialog = mem.u32(0x03000ae4)
    local caller = mem.u32(0x030010e8)
    if dialog == 0x40 and caller == 0x080b01fd then return 8 end
    if dialog == 0x48 and caller == 0x080afb4f then return 9 end
  end
end

local function inventory(ui, snapshot)
  local owned, selectedIndex = {}, nil
  local nativeSelection = nativeItem()
  local selectedId = nativeSelection or tonumber(ui.item)
  for _, item in ipairs(ITEMS) do
    local stock = mem.u8(ITEM_STOCK + item.id)
    if stock > 0 and stock <= 99 then
      local name = gameName(mem.u32(ITEM_NAMES + item.id * 4), 12)
      owned[#owned + 1] = { id = item.id, name = name, stock = stock, info = item.info }
      if item.id == selectedId then selectedIndex = #owned end
    end
  end
  local totalPages = math.max(1, math.ceil(#owned / ITEMS_PER_PAGE))
  local nativePage = nativeSelection and selectedIndex and math.ceil(selectedIndex / ITEMS_PER_PAGE)
  local page = nativePage or math.min(totalPages, math.max(1, math.floor(tonumber(ui.itemPage) or 1)))
  local startIndex = (page - 1) * ITEMS_PER_PAGE + 1
  local endIndex = math.min(#owned, startIndex + ITEMS_PER_PAGE - 1)
  if not selectedIndex or selectedIndex < startIndex or selectedIndex > endIndex then selectedIndex = startIndex end
  local selected = owned[selectedIndex]
  snapshot.hasItems = selected ~= nil
  snapshot.noItems = selected == nil
  snapshot.itemRows = {}
  snapshot.pagination = totalPages > 1
  snapshot.pageLabel = page .. " / " .. totalPages
  snapshot.prevPage = page > 1
  snapshot.nextPage = page < totalPages
  snapshot.prevIndex = page - 1
  snapshot.nextIndex = page + 1
  if not selected then return end
  for index = startIndex, endIndex do
    local row = owned[index]
    row.selected = index == selectedIndex
    snapshot.itemRows[#snapshot.itemRows + 1] = row
  end
  local rule = findItem(selected.id)
  snapshot.item = selected
  snapshot.nativeOnly = not (rule.hp or rule.half)
  snapshot.canSelectItemTarget = snapshot.canSelectItemTarget and not snapshot.nativeOnly
  snapshot.showItemSprite = snapshot.canSelectItemTarget and snapshot.sprite ~= ""
  snapshot.nativeConfirm = snapshot.nativeOnly and nativeSelection == selected.id and input ~= nil and input.confirm ~= nil
  snapshot.nativeHint = snapshot.nativeOnly and not snapshot.nativeConfirm
  snapshot.nativeInstruction = snapshot.nativeConfirm and "Confirm the current selection in the game." or nil
  if snapshot.nativeHint then
    snapshot.nativeInstruction = not (input and input.confirm) and "Requires GBADuo with native menu confirmation."
      or (selected.id <= 7 and "Select this item and a target in the battle menu."
        or "Select this item and open its confirmation dialog in the game.")
  end
  snapshot.openStart = not snapshot.nativeOnly and not pauseMenuOpen()
  snapshot.canUseHere = not snapshot.nativeOnly and not snapshot.openStart
end

actions = {}

local function itemMessage(message)
  return { set = { itemMessage = message } }
end

function actions.confirmNativeItem(itemId)
  local id = tonumber(itemId)
  if not id or id < 5 or id > 9 or nativeItem() ~= id or mem.u8(ITEM_STOCK + id) == 0 then
    return itemMessage("Select the item and target in the game.")
  end
  if not input or not input.confirm then return itemMessage("Update GBADuo to confirm here.") end
  local queued, reason = input.confirm()
  return itemMessage(queued and "Confirmation queued." or reason or "Confirmation unavailable.")
end

function actions.useItem(itemId, slot, model)
  if not storyActive() or not pauseMenuOpen() then
    return itemMessage("Open the game's START menu.")
  end
  local item = findItem(tonumber(itemId))
  if not item or not (item.hp or item.half) then return itemMessage("Use this item in the game.") end
  slot, model = tonumber(slot), tonumber(model)
  local target = selectedUnit(readFormation(), slot)
  if not target or target.slot ~= slot or target.model ~= model then return itemMessage("Select a Zoid again.") end
  local stockAddress = ITEM_STOCK + item.id
  local count = mem.u8(stockAddress)
  if count == 0 or count > 99 then return itemMessage("Item unavailable.") end
  local gain = math.min(item.hp or (target.maxHp // 2), target.maxHp - target.hp)
  if gain == 0 then return itemMessage("No HP to recover.") end

  -- The app applies both writes synchronously in one permitted tap. Charge
  -- stock first so a denied permission never changes the Zoid.
  local charged = mem.write8(stockAddress, count - 1)
  if not charged then return itemMessage("Allow Game Changes in Settings.") end
  local applied = mem.write16(target.base + 0x06, target.hp + gain)
  if not applied then
    mem.write8(stockAddress, count)
    return itemMessage("Item could not be used.")
  end
  return itemMessage(gain .. " HP recovered.")
end

local function romText(address, limit, preserveLines)
  if not isRom(address) then return "" end
  local raw = mem.read(address, limit)
  local result, i = {}, 1
  local punctuation = {
    [0x40] = " ", [0x43] = ",", [0x44] = ".", [0x45] = ".", [0x46] = ":",
    [0x48] = "?", [0x49] = "!", [0x5b] = "-", [0x5e] = "/", [0x65] = "'",
    [0x66] = "'", [0x67] = '"', [0x68] = '"', [0x69] = "(", [0x6a] = ")",
    [0x7b] = "+", [0x7c] = "-", [0x90] = "$", [0x93] = "%", [0x95] = "&",
    [0xa0] = "□", [0xa8] = "↑"
  }
  while i <= #raw do
    local first, nextByte = raw:byte(i, i + 1)
    if first == 0 then break end
    if first == 10 then
      result[#result + 1] = preserveLines and "\n" or " "
    elseif first >= 32 and first < 127 then
      result[#result + 1] = string.char(first)
    elseif nextByte and (first == 0x81 or first == 0x82) then
      local letter
      if first == 0x81 then
        letter = punctuation[nextByte]
      elseif nextByte >= 0x60 and nextByte <= 0x79 then
        letter = string.char(nextByte - 0x60 + 65)
      elseif nextByte >= 0x81 and nextByte <= 0x9a then
        letter = string.char(nextByte - 0x81 + 97)
      elseif nextByte >= 0x4f and nextByte <= 0x58 then
        letter = string.char(nextByte - 0x4f + 48)
      end
      result[#result + 1] = letter or "?"
      i = i + 1
    elseif first < 32 then
      -- A formatting byte carries one parameter in these descriptions.
      i = i + 1
    end
    i = i + 1
  end
  local text = table.concat(result)
  if not preserveLines then text = text:gsub("%s+", " ") end
  return text:match("^%s*(.-)%s*$")
end

local romStrings = {}
local function tableText(base, id)
  local pointer = mem.u32(base + id * 4)
  if romStrings[pointer] == nil then romStrings[pointer] = romText(pointer, 1024) end
  return romStrings[pointer]
end

local function modelName(id)
  return tableText(MODEL_NAMES - 4, id)
end

local function pilotCharacterName(id)
  if id == 1 then return gameName(PLAYER_NAME, 8) end
  return tableText(PILOT_NAMES - 4, id)
end

local portraits = {}
local function portrait(id)
  if portraits[id] ~= nil then return portraits[id] end
  local entry = 0x087adbb8 + id * 64
  local tiles = mem.u32(entry)
  local colors = mem.u32(id == 75 and 0x087af604 or entry + 4)
  local sprite = ""
  if isRom(tiles) and isRom(colors) and mem.u32(tiles) == 0x00048010
      and mem.u32(colors) == 0x00002010 then
    local ok, palette = pcall(lz77, colors)
    if ok and #palette == 32 then
      local loaded, pixels = pcall(lz77, tiles)
      if loaded and #pixels == 1152 then
        -- The native screen assembles each face from four 1D OBJ blocks.
        local decoded, key = pcall(gfx.sprite, {
          tiles = pixels, palette = palette, width = 48, height = 48,
          parts = {
            {x = 0, y = 0, w = 32, h = 32, tile = 0, bank = 0},
            {x = 0, y = 32, w = 32, h = 16, tile = 16, bank = 0},
            {x = 32, y = 0, w = 16, h = 32, tile = 24, bank = 0},
            {x = 32, y = 32, w = 16, h = 16, tile = 32, bank = 0}
          }
        })
        if decoded then sprite = key end
      end
    end
  end
  portraits[id] = sprite
  return sprite
end

local function flag(base, id)
  return (mem.u8(base + id // 8) & (1 << (id % 8))) ~= 0
end

local function info(label, value)
  return { label = label, value = tostring(value) }
end

local SIZE_NAMES = { "S", "M", "L", "XL" }
local function unitSize(unit)
  return SIZE_NAMES[mem.u8(unit.base + 0x38) + 1] or "—"
end

local function choose(rows, selected)
  local current = rows[1]
  local id = tonumber(selected)
  for _, row in ipairs(rows) do
    if row.id == id then current = row end
  end
  if current then current.selected = true end
  return current
end

local function stepIds(rows, current)
  local count, index = #rows, 1
  for i, row in ipairs(rows) do if row == current then index = i end end
  local prev, nxt = rows[(index - 2) % count + 1], rows[index % count + 1]
  return prev and prev.id or 0, nxt and nxt.id or 0, index .. " / " .. count
end

local function listDetail(snapshot, rows, key, label)
  local selected = choose(rows, key)
  snapshot.entries, snapshot.hasEntry = rows, selected ~= nil
  snapshot.entryHeading = label .. "  " .. #rows
  snapshot.compactList = #rows < 5
  snapshot.listHeight = (#rows == 0 and 72 or (44 + 42 * #rows)) .. "px"
  snapshot.entryTitle = selected and selected.name or ""
  return selected
end

local function addFormation(snapshot, formation, slot)
  local positions = {}
  for _, unit in ipairs(formation) do positions[unit.position] = unit end
  local rows = {}
  for _, position in ipairs({1, 2, 3, 4, 5, 6}) do
    local unit = positions[position]
    local row = { position = tostring(position), name = "Empty", occupied = unit ~= nil, vacant = unit == nil }
    if unit then
      row.slot, row.name, row.sprite = unit.slot, unit.name, modelSprite(unit.model)
      row.pilot = pilotName(unit.base)
      row.readout = "HP " .. unit.hp .. "/" .. unit.maxHp
      row.spec = "EP " .. mem.u16(unit.base + 0x3e) .. "    Size " .. unitSize(unit)
      row.selected = unit.slot == slot
      row.hp = tostring(unit.hp)
      if unit.slot == slot then
        snapshot.tName, snapshot.tPilot, snapshot.tPortrait = unit.name, row.pilot, nil
        snapshot.tLine = "EP " .. mem.u16(unit.base + 0x3e) .. "   Size " .. unitSize(unit)
        snapshot.tHp = "HP " .. unit.hp .. " / " .. unit.maxHp
        local pid = mem.u8(unit.base + 0x02)
        if pid > 0 and pid <= 57 then
          local ch = mem.u8(PILOT_ROSTER + pid * PILOT_RECORD_SIZE)
          if ch > 1 and ch <= 94 then snapshot.tPortrait = portrait(ch) end
        end
      end
    end
    rows[#rows + 1] = row
  end
  snapshot.positions = rows
  snapshot.teamCount = #formation .. " / 6"
end

local function ownedZoids(formation)
  local rows, present = {}, {}
  local function append(unit, active)
    present[unit.slot] = true
    rows[#rows + 1] = { id = unit.slot, name = unit.name, unit = unit, tag = active and "Team" or "" }
  end
  for _, unit in ipairs(formation) do append(unit, true) end
  local reserve = {}
  for slot = 1, 206 do
    if not present[slot] then
      local unit = readUnit(slot)
      if unit then reserve[#reserve + 1] = unit end
    end
  end
  table.sort(reserve, function(a, b)
    if a.model ~= b.model then return a.model < b.model end
    return a.slot < b.slot
  end)
  for _, unit in ipairs(reserve) do append(unit, false) end
  return rows
end

local WEAPON_NAMES = 0x087ee170
local WEAPON_RECORDS = 0x087b2524
local WEAPON_COUNT = (ITEM_NAMES - WEAPON_NAMES) // 4 - 1

local function signed16(value)
  return value < 0x8000 and value or value - 0x10000
end

local function truncate(value)
  return value < 0 and math.ceil(value) or math.floor(value)
end

-- IDs 26–30 and 65–67 use alternate internal weapon groups.
local UPGRADE_GROUPS = {
  [26] = 1, [27] = 2, [28] = 3, [29] = 4, [30] = 5,
  [65] = 1, [66] = 2, [67] = 3
}

local SKILL_ATTRIBUTE = {
  [6] = 0x10, [7] = 0x10, [8] = 0x10, [9] = 0x10, [10] = 0x10, [11] = 0x10,
  [23] = 0x10, [24] = 0x10, [27] = 2, [28] = 4, [29] = 8, [30] = 1,
  [31] = 0x10, [32] = 0x10, [33] = 0x10, [36] = 2, [37] = 4, [38] = 8, [39] = 1
}

local function weaponSkill(pilot, id, attributes, model)
  for slot = 0, 9 do
    if mem.u8(pilot + 8 + slot) == id then
      local amount = signed16(mem.u16(pilot + 0x12 + slot * 2))
      local applies
      if id >= 3 and id <= 5 then
        -- The skill amount indexes a 26-byte list of compatible models.
        applies = amount >= 0 and amount <= 255 and
          mem.read(0x087a5810 + amount * 26, 26):find(string.char(model), 1, true) ~= nil
      elseif id == 25 or id == 26 or id == 34 or id == 35 then
        applies = false
      else
        local mask = SKILL_ATTRIBUTE[id]
        applies = not mask or ((attributes & mask) ~= 0) == (id ~= 6 and id ~= 7
          and id ~= 8 and id ~= 23 and id ~= 32)
      end
      if applies then return amount == 0 and 1 or amount end
    end
  end
  return 0
end

local function attackValues(unit, slot, weapon, attributes)
  local attack = signed16(mem.u16(weapon + 0x0a))
  local hit = signed16(mem.u16(weapon + 0x0c))
  local hitCap = signed16(mem.u16(weapon + 0x0e))
  local energy = signed16(mem.u16(weapon + 0x10))
  local base = unit.base

  if slot > 4 then
    local group = UPGRADE_GROUPS[unit.model] or 0
    attack = math.min(9999, attack + 20 * mem.u8(base + 0x1e + (slot - 5) + group * 4))
  end
  hit = math.min(hit, hitCap)

  local cp = signed16(mem.u16(base + 0x0e))
  local capacity = signed16(mem.u16(base + 0x4c))
  if cp > capacity then
    hit = cp >= 2 * capacity and 0 or truncate(hit * (2 * capacity - cp) / capacity)
  end

  local assignment = mem.u8(base + 2)
  if assignment == 0 or assignment > 57 then return attack, hit, energy end
  local pilot = PILOT_ROSTER + assignment * PILOT_RECORD_SIZE
  local hitCorrection = signed16(mem.u16(pilot + 0x3a))
  local level = mem.u8(pilot + 0x30)
  for skill = 3, 5 do
    if weaponSkill(pilot, skill, attributes, unit.model) ~= 0 then
      level = level + ({5, 10, 20})[skill - 2]
    end
  end
  level = math.min(99, level)
  for skill = 23, 30 do
    hitCorrection = hitCorrection - weaponSkill(pilot, skill, attributes, unit.model)
  end
  for skill = 33, 39 do
    hitCorrection = hitCorrection + weaponSkill(pilot, skill, attributes, unit.model)
  end
  hit = hit + truncate(hit * hitCorrection / 100)
  local requiredLevel = mem.u8(base + 0x39)
  if level < requiredLevel then hit = truncate(hit * level / requiredLevel) end

  if energy ~= 0 then
    local rates = {90, 70, 50, 90, 70, 50}
    for skill = 6, 11 do
      if weaponSkill(pilot, skill, attributes, unit.model) ~= 0 then
        energy = truncate(energy * rates[skill - 5] / 100)
      end
    end
    if energy == 0 then energy = 1 end
  end
  return attack, math.min(hit, hitCap), energy
end

local ASSIST_FIELDS = {
  {"DF"}, {"DF", "AM"}, {"SP"}, {"MM"}, {"SP", "MM"}, {"SR"}, {"HR"}, {"SR", "HR"},
  {"HR"}, {"GEP"}, {"ES"}, {"Eva"}, {"HP Max"}, {"EP Max"}, {"HP Max", "EP Max"},
  {"HP"}, {"EP"}, {"HP", "EP"}, {"SR"}, {"Esld"}, {"Action"}
}

local TARGET_RANGE = {"1-1", "1-2", "1-3", "2-2", "2-3", "3-3"}
local TARGET_SUFFIX = {"S", "V", "N", "W", "B", "A"}
local ATTACK_ATTRIBUTES = {"Bullet", "Missile", "Laser", "Particle", "Grapple"}

local function weaponTarget(weapon, flags)
  local range, kind = mem.u8(weapon + 8), mem.u8(weapon + 9)
  if kind == 6 then return "SELF" end
  if kind == 7 then return "ALLY" end
  local prefix = (flags & 4) ~= 0 and TARGET_RANGE[range + 1] or "ALL"
  return (prefix or "") .. (TARGET_SUFFIX[kind + 1] or "")
end

local function weaponEffects(weapon, attributes, assist)
  local variant = mem.u8(weapon + 0x15)
  if not assist and variant > 0 and variant <= 9 then
    return tableText(0x087f2e14, variant)
  end
  local effects = {}
  local function labels(base, startBit, count)
    for index = 0, count - 1 do
      if (attributes & (1 << (startBit + index))) ~= 0 then
        effects[#effects + 1] = tableText(base, index)
      end
    end
  end
  if assist then
    if (attributes & 0xff00) ~= 0 then labels(0x087a1f14, 8, 5)
    elseif (attributes & 0xff0000) ~= 0 then labels(0x087a1f28, 16, 2)
    elseif (attributes & 0x1f000000) ~= 0 then
      local sizes = {"S", "M", "L", "LL", "XL"}
      for i, size in ipairs(sizes) do
        if (attributes & (1 << (23 + i))) ~= 0 then effects[#effects + 1] = size end
      end
    end
  else
    labels(0x087a1ef0, 5, 7)
    if (attributes & 0x5000) ~= 0 then effects[#effects + 1] = tableText(0x087a1ef0, 7) end
    if (attributes & 0x4000) ~= 0 then effects[#effects + 1] = tableText(0x087a1ef0, 8) end
  end
  return table.concat(effects, ", ")
end

local function weaponStatus(ui, snapshot, unit)
  local rows = {}
  local firstEquipped
  for slot = 1, 8 do
    local id = mem.u16(unit.base + 0x52 + (slot - 1) * 4)
    local name = "Empty"
    local category = ""
    if id > 0 and id <= WEAPON_COUNT then
      local flags = mem.u16(WEAPON_RECORDS + 24 * id + 2)
      local attributes = mem.u32(WEAPON_RECORDS + 24 * id + 4)
      category = (flags & 1) ~= 0 and "A" or ((attributes & 0x10) ~= 0 and "G" or "S")
      name = tableText(WEAPON_NAMES, id)
      firstEquipped = firstEquipped or slot
    end
    rows[slot] = { id = slot, name = name, weapon = id, tag = category ~= "" and slot .. " · " .. category or tostring(slot) }
  end
  local row = listDetail(snapshot, rows, ui.weaponSlot or firstEquipped, "Weapons")
  snapshot.entryNote = unit.name
  snapshot.entrySprite = modelSprite(unit.model)
  local id = row.weapon
  if id == 0 or id > WEAPON_COUNT then
    snapshot.entryDescription = "No weapon in this slot."
    return
  end

  local weapon = WEAPON_RECORDS + id * 24
  local flags, attributes = mem.u16(weapon + 2), mem.u32(weapon + 4)
  local isAssist = (flags & 1) ~= 0
  local energy = signed16(mem.u16(weapon + 0x10))
  local facts = snapshot.entryFacts
  snapshot.entryTitle = (isAssist and "Assist" or "Attack") .. " · " .. row.name
  if isAssist then
    local effect = attributes & 0xff
    for index, label in ipairs(ASSIST_FIELDS[effect] or {}) do
      local value = signed16(mem.u16(weapon + 0x0a + (index - 1) * 2))
      local absolute = effect == 9 or effect >= 16
      facts[#facts + 1] = info(label, absolute and value or string.format("%+d", value))
    end
    if effect == 22 then facts[#facts + 1] = info("Effect", "Organoid") end
  else
    local attack, hit
    attack, hit, energy = attackValues(unit, row.id, weapon, attributes)
    facts[#facts + 1] = info("AT", attack)
    facts[#facts + 1] = info("HR", hit .. "%")
  end

  facts[#facts + 1] = info("TG", weaponTarget(weapon, flags))
  facts[#facts + 1] = info("EP", energy)
  facts[#facts + 1] = info("WP", signed16(mem.u16(weapon + 0x12)))
  if isAssist then
    facts[#facts + 1] = info("Use", (flags & 2) ~= 0 and "Passive" or "Active")
  else
    local kinds = {}
    for index, name in ipairs(ATTACK_ATTRIBUTES) do
      if (attributes & (1 << (index - 1))) ~= 0 then kinds[#kinds + 1] = name end
    end
    facts[#facts + 1] = info("ATR", #kinds > 0 and table.concat(kinds, " / ") or "None")
  end
  local effects = weaponEffects(weapon, attributes, isAssist)
  if effects ~= "" then facts[#facts + 1] = info("Effect", effects) end
end

local function zoidStatus(ui, snapshot, formation, selected)
  local rows = ownedZoids(formation)
  if ui.zoidView == "weapons" then
    local row = choose(rows, ui.zoidSlot or selected.slot)
    if row then weaponStatus(ui, snapshot, row.unit) end
    return
  end
  local row = listDetail(snapshot, rows, ui.zoidSlot or selected.slot, "Zoids")
  if not row then return end
  local unit = row.unit
  snapshot.zPrev, snapshot.zNext, snapshot.zPos = stepIds(rows, row)
  snapshot.zName, snapshot.zSprite, snapshot.zPilot = unit.name, modelSprite(unit.model), pilotName(unit.base)
  snapshot.zHp, snapshot.zHpMax = tostring(unit.hp), "of " .. unit.maxHp
  snapshot.zSize = unitSize(unit)
  snapshot.zEp = tostring(mem.u16(unit.base + 0x3e))
  snapshot.zCp = mem.u16(unit.base + 0x0e) .. "/" .. mem.u16(unit.base + 0x4c)
  snapshot.zGep, snapshot.zTp = tostring(mem.u16(unit.base + 0x40)), tostring(mem.u16(unit.base + 0x10))
  snapshot.zSp, snapshot.zMm, snapshot.zIv = tostring(mem.u16(unit.base + 0x42)), tostring(mem.u16(unit.base + 0x44)), tostring(mem.u16(unit.base + 0x0a))
  snapshot.zDf, snapshot.zAm = tostring(mem.u16(unit.base + 0x46)), tostring(mem.u16(unit.base + 0x48))
  snapshot.zDcp, snapshot.zSr = tostring(mem.u16(unit.base + 0x3c)), tostring(mem.u16(unit.base + 0x4a))
  snapshot.zClv = tostring(mem.u8(unit.base + 0x39))
  snapshot.zSlot = unit.slot
  snapshot.entrySprite = modelSprite(unit.model)
  snapshot.entryNote = pilotName(unit.base)
  snapshot.entryFacts = {
    info("HP", unit.hp .. " / " .. unit.maxHp),
    info("EP", mem.u16(unit.base + 0x3e)),
    info("Size", unitSize(unit))
  }
  for _, stat in ipairs(details(unit)) do
    snapshot.entryFacts[#snapshot.entryFacts + 1] = stat
  end

end

local function pilotStatus(ui, snapshot, formation)
  local rows, used, mounts = {}, {}, {}
  for _, row in ipairs(ownedZoids(formation)) do
    local id = mem.u8(row.unit.base + 2)
    if id > 0 then mounts[id] = row.name end
  end
  local function append(id, active)
    local base = PILOT_ROSTER + id * PILOT_RECORD_SIZE
    local character = mem.u8(base)
    if character > 0 and character <= 94 and not used[id] then
      used[id] = true
      rows[#rows + 1] = { id = id, character = character, base = base,
        name = pilotCharacterName(character), tag = active and "Team" or "" }
    end
  end
  for _, unit in ipairs(formation) do
    local id = mem.u8(unit.base + 2)
    if id > 0 and id <= 57 then append(id, true) end
  end
  for id = 1, 52 do append(id, false) end
  local row = listDetail(snapshot, rows, ui.pilotSlot, "Pilot")
  if not row then return end
  local base = row.base
  local level, exp = mem.u8(base + 0x30), mem.u32(base + 4)
  local nextExp = level >= 99 and 0 or math.max(0, mem.u32(0x087b77c8 + level * 4) - exp)
  local org = mem.u8(base + 0x31)
  local growth = mem.u8(base + 0x32)
  local function bonus(offset)
    local value = mem.u16(base + offset)
    if value >= 0x8000 then value = value - 0x10000 end
    return string.format("%+d%%", value)
  end
  snapshot.pPrev, snapshot.pNext, snapshot.pPos = stepIds(rows, row)
  snapshot.pName, snapshot.pSprite = row.name, portrait(row.character)
  snapshot.pMount = mounts[row.id] or "Unassigned"
  snapshot.pLvl, snapshot.pExp, snapshot.pNextExp = tostring(level), tostring(exp), tostring(nextExp)
  snapshot.pType = growth <= 6 and tableText(0x087a1f30, growth) or "—"
  snapshot.pGrowth = { info("HP", bonus(0x34)), info("MM", bonus(0x36)), info("DCP", bonus(0x3c)), info("SR", bonus(0x38)), info("HR", bonus(0x3a)) }
  snapshot.entrySprite = portrait(row.character)
  snapshot.entryNote = mounts[row.id] or "Unassigned"
  snapshot.entryFacts = {
    info("LVL", level), info("EXP", exp), info("NEXT", nextExp),
    info("HP", bonus(0x34)), info("MM", bonus(0x36)), info("DCP", bonus(0x3c)),
    info("SR", bonus(0x38)), info("HR", bonus(0x3a)),
    info("Org'd", org == 0 and "N/A" or tableText(0x087ee158, org)),
    info("Type", growth <= 6 and tableText(0x087a1f30, growth) or "—")
  }
  snapshot.entryExtra, snapshot.extraFacts = "Skills", {}
  local seen = {}
  for i = 0, 9 do
    local skill = mem.u8(base + 8 + i)
    if skill > 0 and skill <= 39 and not seen[skill] then
      seen[skill] = true
      local name = tableText(0x087ef2d0, skill)
      local value = mem.u16(base + 0x12 + i * 2)
      if skill >= 33 then name = name .. string.format(" %+d%%", value) end
      snapshot.extraFacts[#snapshot.extraFacts + 1] = info(name, tableText(0x087ef370, skill))
    end
  end
  snapshot.pSkills = {}
  for i, fact in ipairs(snapshot.extraFacts) do
    if i <= 2 then snapshot.pSkills[i] = { label = fact.label, value = fact.value } end
  end
  snapshot.pHasSkills = #snapshot.pSkills > 0
end

local PART_NAMES = 0x087eee60
local function ziData(ui, snapshot)
  local rows = {}
  if ui.ziTab == "parts" then
    for id = 1, 89 do
      local stock = mem.u8(0x020217fe + id)
      if stock > 0 then
        rows[#rows + 1] = { id = id, name = tableText(PART_NAMES, id), tag = "×" .. stock }
      end
    end
    local row = listDetail(snapshot, rows, ui.partId, "Parts")
    if row then
      snapshot.entryNote = "Stock " .. row.tag
      snapshot.entryDescription = tableText(0x087eefc8, row.id)
    end
    return
  end
  for id = 1, MODEL_COUNT do
    if flag(0x02021858, id) then
      local order = 0x087afcc4 + 56 * id
      rows[#rows + 1] = {
        id = id, name = modelName(id),
        order = (mem.u8(order) & 63) * 256 + mem.u8(order + 1)
      }
    end
  end
  table.sort(rows, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.id < b.id
  end)
  local row = listDetail(snapshot, rows, ui.recipeId, "Data")
  if not row then return end
  local recipe = 0x087b1e04 + row.id * 12
  local base = mem.u8(recipe)
  local first, second = mem.u8(recipe + 1), mem.u8(recipe + 2)
  local parts = {}
  for _, id in ipairs({first, second}) do
    if id > 0 then parts[#parts + 1] = tableText(PART_NAMES, id) end
  end
  local baseName = ({[200] = "Liger0 Series", [201] = "Fury Series"})[base] or modelName(base)
  snapshot.entrySprite = modelSprite(row.id)
  snapshot.entryFacts = {
    info("Base Zoids", baseName),
    info("Parts", #parts > 0 and table.concat(parts, "\n") or "None"),
    info("Cost", mem.u32(recipe + 4) .. " G")
  }
end

local function commands(ui, snapshot)
  local rows = {}
  local deck = ui.commandTab ~= "list"
  local limit = deck and 10 or 51
  for slot = 1, limit do
    local id = deck and mem.u8(0x020281f5 + slot) or slot
    if deck or flag(0x020282e0, id) then
      rows[#rows + 1] = { id = slot, command = id,
        name = id > 0 and id <= 51 and tableText(0x087ef130, id) or "Empty",
        tag = deck and tostring(slot) or "" }
    end
  end
  local row = listDetail(snapshot, rows, deck and ui.deckSlot or ui.commandId,
    deck and "Deck Command" or "Command List")
  if row and row.command > 0 and row.command <= 51 then
    snapshot.entryDescription = tableText(0x087ef200, row.command)
  end
  if row then
    if deck then
      snapshot.entryNote = "Deck slot " .. row.id
    else
      local slots = {}
      for i = 1, 10 do
        if row.command == mem.u8(0x020281f5 + i) then slots[#slots + 1] = tostring(i) end
      end
      snapshot.entryNote = #slots > 0 and ("Deck slot " .. table.concat(slots, ", ")) or "Available"
    end
  end
end

local function recordField(start, field)
  if not isRom(start) then return "" end
  local raw = mem.read(start, 260)
  local first, last = raw:find(string.char(5, field), 1, true)
  return first and romText(start + last, 190, true) or ""
end

local function database(ui, snapshot)
  local rows = {}
  local character = ui.databaseTab == "characters"
  local total = character and 75 or MODEL_COUNT
  if character then
    for series = 0, 6 do
      local group = 0x087a3d24 + series * 36
      for section = 0, (series == 1 or series == 2) and 2 or 0 do
        local base = group + section * 12
        for index = 1, mem.u8(base) do
          local id = mem.u8(base + index)
          if flag(0x020217c8, id) then
            local address = mem.u32(0x087f2928 + id * 4)
            local name = id == 1 and pilotCharacterName(1) or recordField(address, 2)
            if name == "" then name = pilotCharacterName(id) end
            rows[#rows + 1] = { id = id, name = name:gsub("%s+", " ") }
          end
        end
      end
    end
  else
    for force = 0, 3 do
      for family = 0, 15 do
        local base = 0x087a3a64 + (force * 16 + family) * 11
        for index = 1, mem.u8(base) do
          local id = mem.u8(base + index)
          if flag(0x020217b4, id) then
            rows[#rows + 1] = { id = id, name = modelName(id) }
          end
        end
      end
    end
  end
  local row = listDetail(snapshot, rows, character and ui.characterId or ui.databaseId,
    character and "Character Data" or "Zoids Data")
  snapshot.entryHeading = snapshot.entryHeading .. " / " .. total
  if not row then return end
  local id = row.id
  if character then
    local address = mem.u32(0x087f2928 + id * 4)
    snapshot.entrySprite = portrait(id)
    snapshot.entryFacts = {
      info("Title", recordField(address, 3)),
      info("Sex / age", recordField(address, 4)),
      info("Series", recordField(address, 5))
    }
    snapshot.entryDescription = tableText(0x087a38c0, id)
  else
    local address = mem.u32(0x087f26c8 + id * 4)
    snapshot.entrySprite = modelSprite(id)
    snapshot.entryNote = recordField(address, 0)
    local raw = isRom(address) and mem.read(address, 480) or ""
    local data = raw:find(string.char(2, 0, 4), 1, true)
    if data then snapshot.entryDescription = romText(address + data + 2, 150, true) end
    local lore = tableText(0x087a3660, id)
    snapshot.entryDescription = (snapshot.entryDescription or "") .. "\n\n" .. lore
  end
end

function actions.openTeamZoid(slot)
  local id = tonumber(slot)
  if not id or not storyActive() then return end
  for _, unit in ipairs(readFormation()) do
    if id == unit.slot then
      return { set = { slot = id, zoidSlot = id, statusTab = "zoids", zoidView = "stats" }, navigate = "status" }
    end
  end
end

function update(ui)
  ui = ui or {}
  local inBattleItemMenu = battleItemMenu()
  local formation = storyActive() and readFormation() or {}
  local selected = selectedUnit(formation, tonumber(ui.slot))
  local page = ui.page or "status"
  local showTeam = ui.showTeam == true
  local snapshot = {
    showTeam = showTeam, hideTeam = not showTeam, teamStripLabel = showTeam and "ON" or "OFF",
    navStatus = page == "status" and ui.statusTab ~= "pilot" and ui.zoidView ~= "weapons",
    navPilot = page == "status" and ui.statusTab == "pilot",
    navMore = page == "more" or page == "zi" or page == "commands" or page == "database"
      or (page == "status" and ui.statusTab ~= "pilot" and ui.zoidView == "weapons"),
    navItems = page == "items", navSettings = page == "settings", navTeam = page == "team",
    showZoids = selected ~= nil and page == "status" and ui.statusTab ~= "pilot" and ui.zoidView ~= "weapons",
    showWeapons = selected ~= nil and page == "status" and ui.statusTab ~= "pilot" and ui.zoidView == "weapons",
    showPilot = selected ~= nil and page == "status" and ui.statusTab == "pilot",
    tabZoidStats = ui.statusTab ~= "pilot" and ui.zoidView ~= "weapons",
    tabWeapons = ui.statusTab ~= "pilot" and ui.zoidView == "weapons",
    tabZoids = ui.statusTab ~= "pilot", tabPilot = ui.statusTab == "pilot",
    tabData = ui.ziTab ~= "parts", tabParts = ui.ziTab == "parts",
    tabDeck = ui.commandTab ~= "list", tabCommands = ui.commandTab == "list",
    tabModels = ui.databaseTab ~= "characters", tabCharacters = ui.databaseTab == "characters",
    entryFacts = {}, extraFacts = {}, compactStats = page == "status",
    settingsIcon = page == "settings" and "asset:ui/gear-selected.png" or "asset:ui/gear.png",
    navReady = selected ~= nil, showStatusTeam = showTeam and ui.statusTab ~= "pilot",
    waiting = selected == nil and not inBattleItemMenu, ready = selected ~= nil,
    itemReady = selected ~= nil or inBattleItemMenu,
    canSelectItemTarget = selected ~= nil and not inBattleItemMenu
  }
  if not selected then
    if inBattleItemMenu then
      inventory(ui, snapshot)
      if page ~= "items" then snapshot.ui = { navigate = "items" } end
    elseif page ~= "status" then
      snapshot.ui = { navigate = "status" }
    end
    return snapshot
  end
  local rows = {}
  for i, unit in ipairs(formation) do
    rows[i] = { slot = unit.slot, label = tostring(unit.position), selected = unit.slot == selected.slot }
  end
  local values = {
    roster = rows, sprite = modelSprite(selected.model),
    slot = selected.slot, model = selected.model, name = selected.name, pilot = pilotName(selected.base),
    hpText = selected.hp .. " / " .. selected.maxHp,
    hpFill = math.floor(100 * selected.hp / selected.maxHp) .. "%",
    ep = mem.u16(selected.base + 0x3e),
    size = ({ [0] = "S", [1] = "M", [2] = "L", [3] = "XL" })[mem.u8(selected.base + 0x38)] or "—",
    gold = tostring(mem.u32(GOLD)) .. " G",
    stats = details(selected)
  }
  for key, value in pairs(values) do snapshot[key] = value end
  if page == "items" then
    inventory(ui, snapshot)
  elseif page == "status" then
    if ui.statusTab == "pilot" then pilotStatus(ui, snapshot, formation)
    else zoidStatus(ui, snapshot, formation, selected) end
  elseif page == "team" then
    addFormation(snapshot, formation, selected.slot)
  elseif page == "zi" then
    ziData(ui, snapshot)
  elseif page == "commands" then
    commands(ui, snapshot)
  elseif page == "database" then
    database(ui, snapshot)
  end
  snapshot.entryEmpty = snapshot.entries ~= nil and not snapshot.hasEntry
  snapshot.hasIdentity = (snapshot.entrySprite or "") ~= "" or (snapshot.entryNote or "") ~= ""
  snapshot.hasFacts = snapshot.entryFacts ~= nil and #snapshot.entryFacts > 0
  snapshot.hasExtra = snapshot.extraFacts ~= nil and #snapshot.extraFacts > 0
  return snapshot
end
