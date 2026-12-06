-- Harvest Moon: Friends of Mineral Town (A4NE / A4NP).
local S = pack.require("save")
local ICONS = pack.require("icons")
local EUROPE = mem.read(0x080000AC, 4) == "A4NP"
local supported = false
if EUROPE then ICONS.base = 0x0800005C end

local TOOL_TABLE = EUROPE and 0x080EAB58 or 0x080EAB0C
local FOOD_TABLE = EUROPE and 0x080EDD24 or 0x080EDCD8
local ARTICLE_TABLE = EUROPE and 0x080EFF20 or 0x080EFED4
local FISHING_NAMES = EUROPE and 0x08103A70 or 0x08103A18

-- Product IDs (the Memo groups some ores in a different order).
local SHIP_NAMES = {
  "Turnip", "Potato", "Cucumber", "Cabbage", "Strawberry", "Tomato",
  "Corn", "Onion", "Pineapple", "Pumpkin", "Eggplant", "Carrot",
  "Sweet Potato", "Green Pepper", "Spinach", "Regular Egg", "Good Egg", "High Quality Egg",
  "Golden Egg", "P Egg", "X Egg", "Spa-Boiled Egg", "Mayonnaise (S)", "Mayonnaise (M)",
  "Mayonnaise (L)", "Mayonnaise (G)", "Mayonnaise (P)", "Mayonnaise (X)", "Milk (S)", "Milk (M)",
  "Milk (L)", "Milk (G)", "Milk (P)", "Milk (X)", "Cheese (S)", "Cheese (M)",
  "Cheese (L)", "Cheese (G)", "Cheese (P)", "Cheese (X)", "Apple", "SUGDW Apple",
  "HMSGB Apple", "AEPFE Apple", "Honey", "Bamboo Shoot", "Wild Grapes", "Mushroom",
  "Poisonous Mushroom", "Truffle", "Blue Grass", "Green Grass", "Red Grass", "Yellow Grass",
  "Orange Grass", "Purple Grass", "Indigo Grass", "Black Grass", "White Grass", "Chocolate",
  "Relax Tea Leaves", "Small Fish", "Medium Fish", "Large Fish", "Pirate Treasure", "Fossil of Fish",
  "Red Magic Grass", "Wool (S)", "Wool (M)", "Wool (L)", "Wool (G)", "Wool (P)",
  "Wool (X)", "Yarn (S)", "Yarn (M)", "Yarn (L)", "Yarn (G)", "Yarn (P)",
  "Yarn (X)", "Bracelet", "Necklace", "Earrings", "Brooch", "Junk Ore",
  "Copper", "Silver", "Gold", "Mystrile", "Orichalc", "Adamantite",
  "Mythic Stone", "Pink Diamond", "Alexandrite", "Moon Stone", "Sand Rose", "Diamond",
  "Emerald", "Ruby", "Topaz", "Peridot", "Fluorite", "Agate",
  "Amethyst",
}
local N_SHIP = #SHIP_NAMES
local function shipGroup(i)
  if i < 15 then return "Crops" elseif i < 22 then return "Eggs" elseif i < 28 then return "Mayonnaise" elseif i < 34 then return "Milk" elseif i < 40 then return "Cheese" elseif i < 67 then return "Foraged" elseif i < 79 then return "Wool and yarn" elseif i < 83 then return "Jewelry" else return "Ores and gems" end
end


local function romGfx(entry, size, fallback)
  if not entry then return fallback end
  local ok, key = pcall(gfx.decode, {
    tiles = ICONS.base + entry[1], palette = ICONS.base + entry[2], width = size, height = size,
  })
  return ok and key or fallback
end

local nameCache = {}
local function romName(tableAddress, stride, index)
  local address = tableAddress + stride * index
  if not nameCache[address] then
    local pointer = mem.u32(address)
    nameCache[address] = pointer >= 0x08000000 and pointer < 0x08800000 and S.name(pointer, 40) or "Unknown item"
  end
  return nameCache[address]
end

local function heartRow(hearts)
  local row = {}
  local full = romGfx(ICONS.heart, 8, "asset:ui/heart.png")
  for i = 1, 10 do row[i] = { src = i <= hearts and full or "asset:ui/heart-off.png" } end
  return row
end

local function animalHearts(actor)
  return math.min(10, S.affection(actor) // 25)
end

local animalIcons = {
  Chicken = { ICONS.chicken, "asset:ui/chicken.png" },
  Cow = { ICONS.cow, "asset:ui/barn.png" },
  Sheep = { ICONS.sheep, "asset:ui/barn.png" },
}

local function animalList(base, housing)
  local list = {}
  for index = 0, S.capacity(base, housing) - 1 do
    local actor, species = S.animal(base, housing, index)
    if actor then
      local flags = mem.u8(actor + 0x1C)
      local sick = (flags & 0x80) ~= 0
      local hearts = animalHearts(actor)
      local image = animalIcons[species]
      list[#list + 1] = {
        idx = index, kind = species, name = S.name(actor + 8, 13) or "Unnamed",
        icon = romGfx(image[1], 16, image[2]), hearts = hearts, heartRow = heartRow(hearts), sick = sick,
        health = sick and "Sick" or ((flags & 0x40) ~= 0 and "Unhappy" or "Healthy"),
      }
    end
  end
  return list
end

local function emptySlot()
  return { empty = true, name = "", icon = "asset:ui/crate.png" }
end

local function toolSlot(address)
  local stack = mem.u16(address)
  local id, amount = stack & 0xFF, stack >> 8
  if amount == 0 or id >= 0x51 then return emptySlot() end
  local name = romName(TOOL_TABLE, 12, id)
  local fallback = id >= 0x4D and "gem" or (id >= 0x30 and id <= 0x45 and "seed" or "tool")
  return {
    name = amount > 1 and string.format("%s ×%d", name, amount) or name,
    icon = romGfx(ICONS.tools[0x100 + id], 16, "asset:ui/" .. fallback .. ".png"),
  }
end

local function rucksack(base)
  local farmer = base + S.farmer
  local tools, grid, count = {}, {}, 0
  local equipped = toolSlot(farmer + 0x5C)
  local bag = farmer + 0x60
  for i = 0, mem.u32(bag + 0x24) - 1 do
    local address = bag + 0x28 + i * 2
    local tool = toolSlot(address)
    tool.slot, tool.stack = i, mem.u16(address)
    tools[#tools + 1] = tool
  end
  for i = 0, mem.u32(bag) - 1 do
    local address = bag + 4 + i * 4
    local flags, id = mem.u8(address), mem.u8(address + 1)
    local article, wrapped = (flags & 1) ~= 0, (flags & 2) ~= 0
    if id < (article and 0x5F or 0xAB) then
      local name = article and romName(ARTICLE_TABLE, 12, id) or romName(FOOD_TABLE, 16, id)
      local icon = wrapped and romGfx(ICONS.gift, 16, "asset:ui/gift.png")
          or romGfx(not article and ICONS.items[id], 16, "asset:ui/item.png")
      grid[i + 1] = { name = wrapped and (name .. " (gift)") or name, icon = icon }
      count = count + 1
    else
      grid[i + 1] = emptySlot()
    end
  end
  return tools, grid, count, equipped
end

local function shipments(base)
  local list, total, kinds, seen = {}, 0, 0, 0
  for i = 0, N_SHIP - 1 do
    local value = mem.u32(base + S.shipping + i * 4)
    local count = value & 0x7FFFFFFF
    if (value & 0x80000000) ~= 0 then seen = seen + 1 end
    if count > 0 then
      total, kinds = total + count, kinds + 1
      list[#list + 1] = {
        name = SHIP_NAMES[i + 1], count = count, group = shipGroup(i), idx = i,
        icon = romGfx(ICONS.ship[i], 16, "asset:ui/crate.png"),
      }
    end
  end
  return list, total, kinds, seen
end

local seasons = { "Spring", "Summer", "Fall", "Winter" }
local weekdays = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local weather = { "Sunny", "Rain", "Snow", "Typhoon", "Snowstorm" }

local function calendar(base, r)
  local year, date = mem.u8(base + 0x10), mem.u8(base + 0x11)
  local season, day = date & 3, (date >> 2) & 31
  local elapsedYears = math.max(0, (year >> 3) * 7 + (year & 7) - 1)
  local time = mem.u16(base + 0x12)
  local hour, minute = (time & 31) % 24, (time >> 5) & 63
  r.hasClock, r.season, r.day = true, seasons[season + 1], day + 1
  r.weekday = weekdays[(elapsedYears * 120 + season * 30 + day) % 7 + 1]
  r.clock = string.format("%d:%02d %s", (hour + 11) % 12 + 1, minute, hour < 12 and "AM" or "PM")
  r.weather = weather[mem.u32(base + 8) + 1] or "Unknown weather"
end

local spouses = {
  { 0x98, "Popuri", ICONS.popuri }, { 0x154, "Mary" }, { 0x1E4, "Karen" },
  { 0x210, "Elli" }, { 0x264, "Ann" }, { 0x2E4, "Harvest Goddess" },
}

local function family(base, player)
  local berries = {}
  local berry = romGfx(ICONS.berry, 8, "asset:ui/apple.png")
  for i = 1, math.min(10, mem.u8(base + S.farmer + 0x44) & 15) do berries[i] = { src = berry } end
  local rows = { {
    name = player, role = "You", icon = romGfx(ICONS.jack, 16, "asset:ui/mk-player.png"),
    berryRow = berries, hasBerries = #berries > 0,
  } }
  for _, spouse in ipairs(spouses) do
    local npc = base + S.npcs + spouse[1]
    if (mem.u8(npc + 0x16) & 7) > 5 then
      rows[#rows + 1] = {
        name = spouse[2], role = "Wife", icon = romGfx(spouse[3], 16, "asset:ui/pawn.png"),
        hasHearts = true, heartRow = heartRow(math.min(10, mem.u16(npc + 0x14) // 0x1999)),
      }
      break
    end
  end
  local dog = base + S.dog
  rows[#rows + 1] = {
    name = S.name(dog + 8, 13) or "Unnamed", role = "Dog", icon = romGfx(ICONS.spunky, 16, "asset:ui/mk-dog.png"),
    hasHearts = true, heartRow = heartRow(animalHearts(dog)),
  }
  local horse = S.horse(base)
  if horse then
    rows[#rows + 1] = {
      name = S.name(horse + 8, 13) or "Unnamed", role = "Horse", icon = romGfx(ICONS.speedy, 16, "asset:ui/mk-horse.png"),
      hasHearts = true, heartRow = heartRow(animalHearts(horse)), crown = (mem.u8(horse + 0x19) & 4) ~= 0,
    }
  end
  return rows
end

local spriteNames = { "Staid", "Nappy", "Bold", "Chef", "Aqua", "Hoggy", "Timid" }
local taskNames = { "Harvest", "Watering", "Animal care" }

local function harvestSprites(base)
  local rows = {}
  for i, name in ipairs(spriteNames) do
    local npc = base + S.npcs + 0x33C + (i - 1) * 0x24
    local work = mem.u8(npc + 0x1A)
    local days = (work >> 2) & 7
    local task = taskNames[(work & 3) + 1]
    rows[i] = {
      name = name, icon = romGfx(ICONS[name:lower()], 16, "asset:ui/sprite.png"),
      heartRow = heartRow(math.min(10, mem.u8(npc + 8) // 25)), job = task and days > 0 and task or "Idle",
      state = task and days > 0 and string.format("%d d", days) or "",
      b1 = mem.u8(npc + 0x14) / 255, b2 = mem.u8(npc + 0x15) / 255, b3 = mem.u8(npc + 0x16) / 255,
    }
  end
  return rows
end

local function fishing(base)
  local rows = {}
  for i = 0, 58 do
    local record = base + S.fishing + i * 8
    local count = mem.u32(record)
    if count > 0 then
      rows[#rows + 1] = {
        name = romName(FISHING_NAMES, 4, i), count = count,
        description = i >= 8 and string.format("Largest %d cm", mem.u32(record + 4)) or "",
      }
    end
  end
  return rows
end

local function records(base, r)
  local scoreBits = mem.u32(base)
  local distance = (mem.u16(base + S.dog + 0x2C) & 0x3FF) * 10
  r.records = {
    { name = "Harvest", value = (scoreBits >> 13) & 31 },
    { name = "Animal Husbandry", value = (scoreBits >> 18) & 127 },
    { name = "Watering", value = (scoreBits >> 25) & 63 },
    { name = "Frisbee", value = string.format("%d.%02d m", distance // 100, distance % 100) },
  }
  local account = base + S.wallet
  local function highest(history, capacity, maximum, field)
    local size = mem.u32(account + history)
    local current = size > 0 and size <= capacity and mem.u32(account + history + 4 + (size - 1) * 8 + field) or 0
    return math.max(current, mem.u32(account + maximum + field)) .. "G"
  end
  r.income = {
    { name = "Earned in one day", value = highest(8, 30, 0x120, 0) },
    { name = "Spent in one day", value = highest(8, 30, 0x120, 4) },
    { name = "Earned in one season", value = highest(0xFC, 4, 0x128, 0) },
    { name = "Spent in one season", value = highest(0xFC, 4, 0x128, 4) },
  }
end

local Maps = pack.require("maps")
local FarmMap = pack.require("farm_map")

function update(ui)
  ui = ui or {}
  local base, farm, player, gold
  if supported then base, farm, player, gold = S.active() end
  local page = ui.page or "farm"
  if not base then
    local open = ui.openEarly == true or ui.openEarly == 1 or ui.openEarly == "1"
    return { ready = open, waiting = not open,
      noSave = true, navSettings = page == "settings" }
  end

  local chickens, barn = animalList(base, "coop"), animalList(base, "barn")
  local cattle, sheep, sick = {}, {}, 0
  for _, animal in ipairs(barn) do
    local group = animal.kind == "Cow" and cattle or sheep
    group[#group + 1] = animal
    if animal.sick then sick = sick + 1 end
  end
  for _, animal in ipairs(chickens) do if animal.sick then sick = sick + 1 end end
  local shipped, shipTotal, shipKinds, shipSeen = shipments(base)
  local tools, grid, itemCount, equipped = rucksack(base)
  local bt, mt, st = ui.barnTab or "chickens", ui.memoTab or "ship", ui.mapTab or "town"
  local r = {
    ready = true, hasSave = true, farm = farm, player = player, gold = gold, coinIcon = romGfx(ICONS.coin, 16, "asset:ui/coin.png"),
    chickens = chickens, chickenCount = #chickens, barnCount = #barn, cattle = cattle, sheep = sheep,
    sickCount = sick, hasSick = sick > 0, tools = tools, equipped = equipped, equippedName = equipped.empty and "None" or equipped.name, itemGrid = grid, hasItems = itemCount > 0, noItems = itemCount == 0,
    shipped = shipped, shipTotal = shipTotal, shipKinds = shipKinds, shipSeen = shipSeen, shipAll = N_SHIP, noShipped = #shipped == 0,
    navFarm = page == "farm", navRuck = page == "ruck", navBarn = page == "barn", navMaps = page == "maps",
    navMemo = page == "memo", navSettings = page == "settings",
    tbChickens = bt == "chickens", tbCattle = bt == "cattle", tbSheep = bt == "sheep", tbSprites = bt == "sprites",
    tmShip = mt == "ship", tmFish = mt == "fish", tmRec = mt == "rec", mpTown = st == "town", mpFarm = st == "farm",
  }
  calendar(base, r)
  r.family = family(base, player)
  if page == "barn" and r.tbSprites then r.sprites = harvestSprites(base) end
  if page == "memo" and r.tmFish then
    r.fishing = fishing(base)
    r.noFishing = #r.fishing == 0
  elseif page == "memo" and r.tmRec then
    records(base, r)
  end
  if page == "maps" then
    Maps.update(base, r)
    if r.mpFarm then r.farmMap = FarmMap.image(base) end
    r.mkPlayer = romGfx(ICONS.markPlayer, 16, "asset:ui/mk-player.png")
    r.mkDog = romGfx(ICONS.markDog, 16, "asset:ui/mk-dog.png")
    r.mkHorse = romGfx(ICONS.speedy, 16, "asset:ui/mk-horse.png")
  end

  local sel = tonumber(ui.animal)
  if sel then
    local list = ui.kind == "barn" and barn or chickens
    for _, animal in ipairs(list) do
      if animal.idx == sel then
        r.dName, r.dHealth, r.dHearts = animal.name, animal.health, animal.hearts
        r.dRow, r.dSick = animal.heartRow, animal.sick
        break
      end
    end
  end
  local activeSlot = tonumber(ui.toolSlot)
  local choice = activeSlot and tools[activeSlot + 1]
  if choice and not choice.empty then
    r.toolChoice = choice
    r.hasToolChoice = true
  end
  return r
end

actions = {}

function actions.equipTool(slot, expectedStack)
  local base = supported and S.active()
  slot, expectedStack = tonumber(slot), tonumber(expectedStack)
  if not base or not slot or slot < 0 or slot % 1 ~= 0 then return end
  local equipped = base + S.farmer + 0x5C
  local count = mem.u32(equipped + 0x28)
  if (count ~= 2 and count ~= 4 and count ~= 8) or slot >= count then return end
  local offset = 0x2C + slot * 2
  local data = mem.read(equipped, offset + 2)
  local picked = string.unpack("<I2", data, offset + 1)
  if picked ~= expectedStack or picked >> 8 == 0 or (picked & 0xFF) >= 0x51 then return end
  -- Commit the swap in one permission-checked write, preserving the intervening bytes.
  local ok, reason = mem.write(equipped, data:sub(offset + 1) .. data:sub(3, offset) .. data:sub(1, 2))
  if ok then return { set = { toolSlot = false, toolNote = "" } } end
  return { set = { toolNote = tostring(reason or "Write permission required") } }
end


local function selectedAnimal(kind, i)
  local base = supported and S.active()
  if base then return S.animal(base, kind, tonumber(i)) end
end

function actions.heal(kind, i)
  local actor = selectedAnimal(kind, i)
  if not actor then return end
  local address = actor + 0x1C
  -- Only clear the sick flag and the three-bit days-sick counter.
  local ok, reason = mem.write16(address, mem.u16(address) & ~0xE080)
  return { set = { note = ok and "Healed" or ("Couldn't heal: " .. tostring(reason)) } }
end

function actions.maxHearts(kind, i)
  local actor = selectedAnimal(kind, i)
  if not actor then return end
  local address = actor + 0x18
  local packed = (mem.u32(address) & ~(0xFF << 13)) | (250 << 13)
  local ok, reason = mem.write32(address, packed)
  return { set = { note = ok and "Hearts maxed" or ("Couldn't change: " .. tostring(reason)) } }
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
-- The app asks once when the game starts (app versions without it never call this) and, on a no, shows the
-- reason instead of wrong numbers. The bytes below are what this pack's ROM tables hold in the dump it was made
-- from (Harvest Moon - Friends of Mineral Town (U) [!], A4NE v0, CRC32 8E923168); another revision, region or a patched ROM that moved them is turned down.
local PROBE_BYTES = {
  ["A4NE"] = {
    { 0x080EFED4, "88E70E082F010000" },
    { 0x08103A18, "8837100898371008" },
    { 0x080FD3A0, "215C000084D50F08" },
    { 0x080EAB0C, "68960E0893010000" },
    { 0x080EDCD8, "D8AE0E080003FF00" },
  },
  -- Europe (CRC32 F50F82AD)
  ["A4NP"] = {
    { 0x080EFF20, "D4E70E082F010000" },
    { 0x08103A70, "E0371008F0371008" },
    { 0x080FD3EC, "215C0000D0D50F08" },
    { 0x080EAB58, "B4960E0893010000" },
    { 0x080EDD24, "24AF0E080003FF00" },
  },
}
function probe()
  local checks = PROBE_BYTES[game.code]
  if not checks then
    return false, "This pack is made for Harvest Moon: Friends of Mineral Town (USA or Europe). This ROM is " .. game.code .. "."
  end
  for _, c in ipairs(checks) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of the game isn't the one the pack was made for (Harvest Moon: Friends of Mineral Town (USA or Europe)): it may be another "
        .. "revision, a translation or a romhack."
    end
  end
  supported = true
  local ok, reason = pcall(FarmMap.load)
  if not ok then log("Farm Map: " .. tostring(reason)) end
  return true
end
