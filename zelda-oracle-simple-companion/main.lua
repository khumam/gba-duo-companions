-- The Legend of Zelda: Oracle of Seasons and Oracle of Ages, pause-menu companion.
--
-- Three pages copied from the game: MAP (what SELECT shows), ITEMS (the pause menu's first screen) and GEAR (its
-- other two: key items and rings, then essences and heart pieces). Every picture is a capture from the game
-- (art/capture.py). Addresses are the oracles-disasm project's include/wram.s (NOTES.md says which are checked).

local UNKNOWN = "?????????"

-- Same address in both games.
local MENU = 0xCBCB          -- which of the game's own menus is open, 0 = none
local MINIMAP_GROUP = 0xC63A -- last place outdoors: where the game puts you on its map while indoors
local MINIMAP_ROOM = 0xC63B
local ROOM_FLAGS = { [0] = 0xC700, [1] = 0xC800 } -- one byte per room, bit 4 = visited

local SEASONS = {
  key = "seasons", art = "asset:seasons/", title = "ORACLE OF SEASONS",
  b = 0xC680, a = 0xC681, bag = 0xC682, flags = 0xC692, health = 0xC6A2, maxHealth = 0xC6A3, pieces = 0xC6A4,
  rupees = 0xC6A5, shieldLevel = 0xC6A9, bombs = 0xC6AA, swordLevel = 0xC6AC, bombchus = 0xC6AD, fluteIcon = 0xC6AF,
  boomerangLevel = 0xC6B1, magnet = 0xC6B2, slingshotLevel = 0xC6B3, featherLevel = 0xC6B4, seeds = 0xC6B5,
  gasha = 0xC6BA, essences = 0xC6BB, trade = 0xC6BC, satchelSeed = 0xC6BE, shooterSeed = 0xC6BF, ringBox = 0xC6C0,
  ring = 0xC6C5, boxLevel = 0xC6C6, group = 0xCC49, room = 0xCC4C, season = 0xCC4E, hudRefresh = 0xCBEA,
  items = { 0x01, 0x03, 0x05, 0x06, 0x07, 0x08, 0x0C, 0x0D, 0x0E, 0x13, 0x15, 0x16, 0x17, 0x19 },
  -- item id -> the value that picks its picture, lowest and highest
  variants = { [0x01] = { "shieldLevel", 1, 3 }, [0x05] = { "swordLevel", 1, 3 }, [0x06] = { "boomerangLevel", 1, 2 },
    [0x08] = { "magnet", 0, 1 }, [0x0E] = { "fluteIcon", 1, 3 }, [0x13] = { "slingshotLevel", 1, 2 },
    [0x17] = { "featherLevel", 1, 2 } },
  worlds = { [0] = { name = "HOLODRUM", x = 16, y = 8, cols = 16, rows = 16 },
    [1] = { name = "SUBROSIA", x = 32, y = 40, cols = 11, rows = 8 } },
}

local AGES = {
  key = "ages", art = "asset:ages/", title = "ORACLE OF AGES",
  b = 0xC688, a = 0xC689, bag = 0xC68A, flags = 0xC69A, health = 0xC6AA, maxHealth = 0xC6AB, pieces = 0xC6AC,
  rupees = 0xC6AD, shieldLevel = 0xC6AF, bombs = 0xC6B0, swordLevel = 0xC6B2, bombchus = 0xC6B3, fluteIcon = 0xC6B5,
  hookLevel = 0xC6B6, song = 0xC6B7, braceletLevel = 0xC6B8, seeds = 0xC6B9, gasha = 0xC6BE, essences = 0xC6BF,
  trade = 0xC6C0, satchelSeed = 0xC6C4, shooterSeed = 0xC6C5, ringBox = 0xC6C6, ring = 0xC6CB, boxLevel = 0xC6CC,
  group = 0xCC2D, room = 0xCC30, tileset = 0xCC34, hudRefresh = 0xCBE9,
  items = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x0A, 0x0C, 0x0D, 0x0E, 0x0F, 0x11, 0x15, 0x16, 0x17, 0x19 },
  variants = { [0x01] = { "shieldLevel", 1, 3 }, [0x05] = { "swordLevel", 1, 3 }, [0x0A] = { "hookLevel", 1, 2 },
    [0x0E] = { "fluteIcon", 1, 3 }, [0x11] = { "song", 1, 3 }, [0x16] = { "braceletLevel", 1, 2 } },
  worlds = { [0] = { name = "PRESENT", x = 24, y = 16, cols = 14, rows = 14 },
    [1] = { name = "PAST", x = 24, y = 16, cols = 14, rows = 14 } },
}

local GAMES = { ["CGB-AZ7E"] = SEASONS, ["CGB-AZ7P"] = SEASONS, ["CGB-AZ8E"] = AGES, ["CGB-AZ8P"] = AGES }
for _, g in pairs({ SEASONS, AGES }) do
  g.hasPicture = {}
  for _, id in ipairs(g.items) do g.hasPicture[id] = true end
end

-- ---- reading ------------------------------------------------------------------------------------

local live = false -- false after OPEN on the title screen: the pages show, empty

local function u8(a) return live and mem.u8(a) or 0 end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function bcd(v) return (v >> 4) * 10 + (v & 15) end
local function digit(n) return "asset:ui/digit-" .. n .. ".png" end
-- positions inside the 160 x 144 game screen, as percentages of it
local function across(v) return string.format("%.4f%%", v / 1.6) end
local function down(v) return string.format("%.4f%%", v / 1.44) end

-- A game is running once Link has 3 to 16 whole heart containers and no more health than that.
local function playing(g)
  local max, health = mem.u8(g.maxHealth), mem.u8(g.health)
  return max >= 12 and max <= 64 and max % 4 == 0 and health <= max
end

local function owns(g, id)
  return (u8(g.flags + id // 8) >> (id % 8)) & 1 == 1
end

-- ---- items: the ones that go on A and B. Descriptions are this pack's own words. ----------------

local SEEDS = { [0] = "Ember", "Scent", "Pegasus", "Gale", "Mystery" }
local SONGS = { "Tune of Echoes", "Tune of Currents", "Tune of Ages" }
local FLUTES = { "Ricky's Flute", "Dimitri's Flute", "Moosh's Flute" }

local ITEMS = {
  [0x01] = { name = "Shield", names = { "Wooden Shield", "Iron Shield", "Mirror Shield" }, level = true,
    text = "Blocks hits and pushes foes back." },
  [0x03] = { name = "Bombs", count = "bombs", text = "Blow up cracked walls." },
  [0x04] = { name = "Cane of Somaria", text = "Makes a block out of thin air." },
  [0x05] = { name = "Sword", names = { "Wooden Sword", "Noble Sword", "Master Sword" }, level = true,
    text = "Hold the button to charge a spin." },
  [0x06] = { name = "Boomerang", names = { "Boomerang", "Magic Boomerang" }, level = true,
    text = "Stuns foes and fetches things." },
  [0x07] = { name = "Rod of Seasons", text = "Swing it on a stump to change season." },
  [0x08] = { name = "Magnetic Gloves", text = "Pull and push along metal." },
  [0x0A] = { name = "Switch Hook", names = { "Switch Hook", "Long Hook" }, level = true,
    text = "Trade places with what it grabs." },
  [0x0C] = { name = "Biggoron's Sword", text = "A giant sword that takes both hands." },
  [0x0D] = { name = "Bombchus", count = "bombchus", text = "Bombs that crawl after foes." },
  [0x0E] = { name = "Strange Flute", text = "Play it to call a friend." },
  [0x0F] = { name = "Seed Shooter", seed = "shooterSeed" },
  [0x11] = { name = "Harp of Ages", text = "Play a tune to move through time." },
  [0x13] = { name = "Slingshot", names = { "Slingshot", "Hyper Slingshot" }, seed = "shooterSeed" },
  [0x15] = { name = "Shovel", text = "Digs up soft ground." },
  [0x16] = { name = "Power Bracelet", names = { "Power Bracelet", "Power Glove" }, level = true,
    text = "Lift and throw heavy things." },
  [0x17] = { name = "Roc's Feather", names = { "Roc's Feather", "Roc's Cape" }, level = true,
    text = "Jump over holes." },
  [0x19] = { name = "Seed Satchel", seed = "satchelSeed" },
}

-- What a slot holding this item looks like and says, or nil.
local function item(g, id)
  if not g.hasPicture[id] then return nil end
  local info, variant = ITEMS[id], g.variants[id]
  local value = variant and clamp(u8(g[variant[1]]), variant[2], variant[3])
  local out = {
    icon = g.art .. string.format("item-%02x%s.png", id, value and ("-" .. value) or ""),
    name = info.name, text = info.text or "",
  }
  if value and info.names then out.name = info.names[value] or info.name end
  if value and info.level then
    out.t1, out.t2 = "asset:ui/level.png", digit(value)
  elseif info.count then
    local n = bcd(u8(g[info.count]))
    out.t1, out.t2 = digit(n // 10 % 10), digit(n % 10)
  elseif info.seed then
    local s = clamp(u8(g[info.seed]), 0, 4)
    local n = bcd(u8(g.seeds + s))
    out.seed = g.art .. "seed-" .. s .. ".png"
    out.t1, out.t2 = digit(n // 10 % 10), digit(n % 10)
    out.text = "Loaded: " .. SEEDS[s] .. " Seeds, " .. n .. " left."
  end
  if id == 0x08 then out.t1 = "asset:ui/magnet-" .. value .. ".png" end
  if id == 0x0E and value then out.name = FLUTES[value] end
  if id == 0x11 and value then out.text = "Now set to the " .. SONGS[value] .. "." end
  return out
end

local function slot(it, selected)
  return {
    has = it ~= nil, sel = selected,
    icon = it and it.icon or "",
    t1 = it and it.t1 or "", hasT1 = it ~= nil and it.t1 ~= nil,
    t2 = it and it.t2 or "", hasT2 = it ~= nil and it.t2 ~= nil,
    seed = it and it.seed or "", hasSeed = it ~= nil and it.seed ~= nil,
  }
end

-- The item selected on the ITEMS page: "0".."15" for the bag, "a" / "b" for the buttons.
local function itemSelection(g, ui)
  local sel = ui.item
  if sel == "a" or sel == "b" then return sel end
  local i = tonumber(sel)
  if i and i >= 0 and i <= 15 then return tostring(math.floor(i)) end
  for n = 0, 15 do
    if g.hasPicture[u8(g.bag + n)] then return tostring(n) end
  end
  return "0"
end

local function addressOf(g, sel)
  if sel == "a" then return g.a end
  if sel == "b" then return g.b end
  return g.bag + tonumber(sel)
end

local function itemsView(g, ui)
  local sel = itemSelection(g, ui)
  local out = { frame = g.art .. "screen-items.png", sel = sel }
  for i = 0, 15 do
    out["s" .. i] = slot(item(g, u8(g.bag + i)), sel == tostring(i))
  end
  local chosen = item(g, u8(addressOf(g, sel)))
  out.name = chosen and chosen.name or ""
  out.text = chosen and chosen.text or "Nothing in this slot yet."
  out.nothing = chosen == nil
  if ui.note and ui.note ~= "" then out.text = ui.note end
  return out
end

-- The status bar along the top of the pause screens.
local function hudView(g, sel, onItems)
  local out = {
    b = slot(item(g, u8(g.b)), onItems and sel == "b"),
    a = slot(item(g, u8(g.a)), onItems and sel == "a"),
  }
  local low, high = u8(g.rupees), u8(g.rupees + 1) -- binary-coded decimal, at an odd address
  out.d1, out.d2, out.d3 = digit((high & 15) % 10), digit((low >> 4) % 10), digit((low & 15) % 10)
  local max, health = u8(g.maxHealth), u8(g.health)
  for i = 0, 13 do -- two rows of seven
    local there = i < max // 4
    out["hasHeart" .. i] = there
    out["heart" .. i] = there and ("asset:ui/heart-q" .. clamp(health - 4 * i, 0, 4) .. ".png") or ""
  end
  return out
end

-- ---- MAP ----------------------------------------------------------------------------------------

-- Which of the game's two overworlds Link is in, and which room of it.
local function linkPlace(g)
  local group = u8(g.group)
  local world
  if g.tileset then
    world = (u8(g.tileset) & 0x80) ~= 0 and 1 or 0 -- Ages: "this area is in the past"
  elseif group <= 1 then
    world = group
  else
    world = u8(MINIMAP_GROUP) & 1
  end
  local room = group <= 1 and u8(g.room) or u8(MINIMAP_ROOM)
  return world, room
end

local function roomFlags(world)
  return live and mem.read(ROOM_FLAGS[world], 256) or string.rep("\0", 256)
end

-- Subrosia / the past stays a question mark until a room of it has been visited.
local function secondWorldKnown(g)
  if not live then return false end
  if linkPlace(g) == 1 then return true end
  local flags = roomFlags(1)
  local spec = g.worlds[1]
  for row = 0, spec.rows - 1 do
    for col = 0, spec.cols - 1 do
      if flags:byte(row * 16 + col + 1) & 0x10 ~= 0 then return true end
    end
  end
  return false
end

local function mapView(g, ui)
  local linkWorld, linkRoom = linkPlace(g)
  local known = secondWorldKnown(g)
  local world = tonumber(ui.world) or linkWorld
  if world ~= 1 or not known then world = 0 end
  local spec = g.worlds[world]
  local flags = roomFlags(world)
  local out = {
    bg = g.art .. "map" .. world .. ".png", cover = g.art .. "cover" .. world .. ".png",
    marker = g.art .. "here" .. world .. ".png", covers = {},
    w0 = g.worlds[0].name, w1 = known and g.worlds[1].name or UNKNOWN,
    on0 = world == 0, on1 = world == 1, locked1 = not known,
  }
  local col, row = linkRoom % 16, linkRoom // 16
  local here = live and world == linkWorld and col < spec.cols and row < spec.rows
  for r = 0, spec.rows - 1 do
    for c = 0, spec.cols - 1 do
      local room = r * 16 + c
      if flags:byte(room + 1) & 0x10 == 0 and not (here and room == linkRoom) then
        out.covers[#out.covers + 1] = { x = across(spec.x + 8 * c), y = down(spec.y + 8 * r), cover = out.cover }
      end
    end
  end
  if here then
    out.hasHere = true
    out.hereLeft, out.hereTop = across(spec.x + 8 * col - 4), down(spec.y + 8 * row - 4)
  end
  return out
end

-- ---- GEAR: key items, rings, essences -----------------------------------------------------------

-- treasure id -> column, row on the game's screen, name, one line
local KEY_ITEMS = {
  seasons = {
    [0x2E] = { 0, 0, "Zora's Flippers", "Link can swim." },
    [0x54] = { 0, 0, "Master's Plaque", "Proof of a master swordsman." },
    [0x2F] = { 1, 0, "Magic Potion", "Revives Link once when he falls." },
    [0x41] = { 2, 0, "Trade Item", "Someone out there wants this." },
    [0x36] = { 3, 0, "Maku Seed", "The Maku Tree's own seed." },
    [0x34] = { 4, 0, "Gasha Seeds", "Plant one in soft soil and wait." },
    [0x42] = { 0, 1, "Gnarled Key", "The key to the first dungeon." },
    [0x43] = { 1, 1, "Floodgate Key", "Works the floodgates." },
    [0x48] = { 1, 1, "Ricky's Gloves", "Ricky has been looking for these." },
    [0x49] = { 2, 1, "Bomb Flower", "A flower that explodes." },
    [0x58] = { 2, 1, "Bomb Flower", "Half of a flower that explodes." },
    [0x4A] = { 2, 1, "Pirate's Bell", "A bell for a pirate ship." },
    [0x4B] = { 3, 1, "Treasure Map", "Shows where the jewels hide." },
    [0x4C] = { 4, 1, "Round Jewel", "One of four jewels." },
    [0x4D] = { 4, 1, "Pyramid Jewel", "One of four jewels." },
    [0x4E] = { 4, 1, "Square Jewel", "One of four jewels." },
    [0x4F] = { 4, 1, "X-Shaped Jewel", "One of four jewels." },
    [0x44] = { 0, 2, "Dragon Key", "The key to a dungeon." },
    [0x45] = { 0, 2, "Star-Shaped Ore", "Someone has been looking for it." },
    [0x46] = { 0, 2, "Ribbon", "A pretty present." },
    [0x47] = { 0, 2, "Spring Banana", "Someone would love to eat this." },
    [0x50] = { 1, 2, "Red Ore", "One of two ores to melt together." },
    [0x52] = { 1, 2, "Hard Ore", "Ore melted into one hard piece." },
    [0x51] = { 2, 2, "Blue Ore", "One of two ores to melt together." },
    [0x53] = { 3, 2, "Member's Card", "Gets Link into a members' shop." },
    [0x2D] = { 4, 2, "Unnamed Rings", "Take them to Vasu to have them named." },
  },
  ages = {
    [0x2E] = { 0, 0, "Zora's Flippers", "Link can swim." },
    [0x4A] = { 0, 0, "Mermaid Suit", "Link can dive and swim in deep sea." },
    [0x2F] = { 1, 0, "Magic Potion", "Revives Link once when he falls." },
    [0x41] = { 2, 0, "Trade Item", "Someone out there wants this." },
    [0x36] = { 3, 0, "Maku Seed", "The Maku Tree's own seed." },
    [0x4E] = { 3, 0, "Zora Scale", "A keepsake from the Zoras." },
    [0x4F] = { 3, 0, "Tokay Eyeball", "The eye of a statue." },
    [0x50] = { 3, 0, "Empty Bottle", "Something could go in it." },
    [0x51] = { 3, 0, "Fairy Powder", "Powder that breaks a spell." },
    [0x34] = { 4, 0, "Gasha Seeds", "Plant one in soft soil and wait." },
    [0x42] = { 0, 1, "Graveyard Key", "Opens the way in the graveyard." },
    [0x48] = { 1, 1, "Ricky's Gloves", "Ricky has been looking for these." },
    [0x52] = { 1, 1, "Cheval Rope", "A rope for building a raft." },
    [0x53] = { 1, 1, "Member's Card", "Gets Link into a members' shop." },
    [0x54] = { 1, 1, "Island Chart", "A chart for sailing." },
    [0x43] = { 2, 1, "Crown Key", "The key to a dungeon." },
    [0x49] = { 2, 1, "Bomb Flower", "A flower that explodes." },
    [0x58] = { 2, 1, "Bomb Flower", "Half of a flower that explodes." },
    [0x4C] = { 2, 1, "Tuni Nut", "A nut with a job to do." },
    [0x4D] = { 2, 1, "Scent Seedling", "Plant it in the right soil." },
    [0x5B] = { 3, 1, "Brother's Emblem", "The Gorons call you brother." },
    [0x4B] = { 4, 1, "Slates", "Pieces of an old stone tablet." },
    [0x44] = { 0, 2, "Mermaid Key", "The key to a dungeon." },
    [0x59] = { 0, 2, "Goron Letter", "A letter to carry." },
    [0x5A] = { 0, 2, "Lava Juice", "A drink only a Goron enjoys." },
    [0x45] = { 1, 2, "Old Mermaid Key", "A key from long ago." },
    [0x5C] = { 1, 2, "Goron Vase", "A fine old vase." },
    [0x5D] = { 1, 2, "Goronade", "A cool drink for a Goron." },
    [0x5E] = { 1, 2, "Rock Brisket", "A Goron's favourite meal." },
    [0x46] = { 2, 2, "Library Key", "Opens the old library." },
    [0x55] = { 3, 2, "Book of Seals", "A book from the library." },
    [0x2D] = { 4, 2, "Unnamed Rings", "Take them to Vasu to have them named." },
  },
}

local TRADE_NAMES = {
  seasons = { [0] = "Cuccodex", "Lon Lon Egg", "Ghastly Doll", "Iron Pot", "Lava Soup", "Goron Vase", "Fish",
    "Megaphone", "Mushroom", "Wooden Bird", "Engine Grease", "Phonograph" },
  ages = { [0] = "Poe Clock", "Stationery", "Stink Bag", "Tasty Meat", "Doggie Mask", "Dumbbell", "Cheesy Mustache",
    "Funny Joke", "Touching Book", "Magic Oar", "Sea Ukulele", "Broken Sword" },
}

local RINGS = {
  [0] = "Friendship", "Power L-1", "Power L-2", "Power L-3", "Armor L-1", "Armor L-2", "Armor L-3", "Red", "Blue",
  "Green", "Cursed", "Expert's", "Blast", "Rang L-1", "GBA Time", "Maple's", "Steadfast", "Pegasus", "Toss",
  "Heart L-1", "Heart L-2", "Swimmer's", "Charge", "Light L-1", "Light L-2", "Bomber's", "Green Luck", "Blue Luck",
  "Gold Luck", "Red Luck", "Green Holy", "Blue Holy", "Red Holy", "Snowshoe", "Roc's", "Quicksand", "Red Joy",
  "Blue Joy", "Gold Joy", "Green Joy", "Discovery", "Rang L-2", "Octo", "Moblin", "Like Like", "Subrosian",
  "First Gen", "Spin", "Bombproof", "Energy", "Double Edged", "GBA Nature", "Slayer's", "Rupee", "Victory", "Sign",
  "100th", "Whisp", "Gasha", "Peace", "Zora", "Fist", "Whimsical", "Protection",
}
local RING_SLOTS = { [0] = 0, 1, 3, 5 } -- by ring box level

local ESSENCES = {
  seasons = { "Fertile Soil", "Gift of Time", "Bright Sun", "Soothing Rain", "Nurturing Warmth", "Blowing Wind",
    "Seed of Life", "Changing Seasons" },
  ages = { "Eternal Spirit", "Ancient Wood", "Echoing Howl", "Burning Flame", "Sacred Soil", "Lonely Peak",
    "Rolling Sea", "Falling Star" },
}
local SEASON_NAMES = { [0] = "Spring", "Summer", "Autumn", "Winter" }
local ORDINAL = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth" }

-- When several key items share a spot the game draws one of them: earlier in this list wins.
-- (Checked in the emulator, pair by pair.)
local WINS = {
  seasons = { 0x2E, 0x54, 0x43, 0x48, 0x4A, 0x49, 0x58, 0x44, 0x47, 0x45, 0x46, 0x52, 0x50 },
  ages = { 0x4A, 0x2E, 0x36, 0x4F, 0x4E, 0x51, 0x50, 0x53, 0x54, 0x48, 0x52, 0x43, 0x49, 0x58, 0x4C, 0x4D, 0x44,
    0x59, 0x5A, 0x45, 0x5D, 0x5C, 0x5E },
}
-- Pieces of one picture, drawn together: the two halves of the bomb flower, and Seasons' four jewels.
local PIECES = {
  seasons = { [0x49] = "flower", [0x58] = "flower", [0x4C] = "jewel", [0x4D] = "jewel", [0x4E] = "jewel",
    [0x4F] = "jewel" },
  ages = { [0x49] = "flower", [0x58] = "flower" },
}
local RANK = {}
for key, list in pairs(WINS) do
  RANK[key] = {}
  for i, id in ipairs(list) do RANK[key][id] = i end
end

-- What one spot shows: the item that wins it, with its other pieces if it has any.
local function keysAt(g, spot)
  local found = {}
  for id, k in pairs(KEY_ITEMS[g.key]) do
    if k[2] * 5 + k[1] == spot and owns(g, id) then found[#found + 1] = id end
  end
  local rank = RANK[g.key]
  table.sort(found, function(x, y)
    local rx, ry = rank[x] or 99, rank[y] or 99
    if rx ~= ry then return rx < ry end
    return x < y
  end)
  local pieces = PIECES[g.key]
  local shown = { found[1] }
  for i = 2, #found do
    if pieces[found[1]] and pieces[found[i]] == pieces[found[1]] then shown[#shown + 1] = found[i] end
  end
  return shown
end

local function tradeStep(g) return clamp(u8(g.trade), 0, 11) end

local function keyPicture(g, id)
  if id == 0x41 then return g.art .. "trade-" .. tradeStep(g) .. ".png" end
  return g.art .. string.format("key-%02x.png", id)
end

local function ringSlots(g) return RING_SLOTS[clamp(u8(g.boxLevel), 0, 3)] end

local function ringAt(g, i)
  if i >= ringSlots(g) then return nil end
  local id = u8(g.ringBox + i)
  return id < 64 and id or nil
end

local function worn(g, id)
  local ring = u8(g.ring)
  return ring ~= 0xFF and (ring & 0x3F) == id
end

local function questView(g, ui, out)
  out.frame = g.art .. "screen-quest" .. clamp(u8(g.boxLevel), 0, 3) .. ".png"
  local owned = {}
  for spot = 0, 14 do owned[spot] = keysAt(g, spot) end

  local sel = ui.key
  if not sel then
    for spot = 0, 14 do
      if #owned[spot] > 0 then sel = "k" .. spot break end
    end
    sel = sel or "k0"
  end

  for spot = 0, 14 do
    local ids = owned[spot]
    local cell = { sel = sel == "k" .. spot }
    for layer = 1, 4 do
      local id = ids[layer]
      cell["has" .. layer] = id ~= nil
      cell["l" .. layer] = id and keyPicture(g, id) or ""
    end
    if ids[1] == 0x34 then
      local n = bcd(u8(g.gasha))
      cell.hasCount, cell.t1, cell.t2 = true, digit(n // 10 % 10), digit(n % 10)
    end
    out["k" .. spot] = cell
  end
  for i = 0, 4 do
    local id = ringAt(g, i)
    out["r" .. i] = {
      there = i < ringSlots(g), has = id ~= nil, sel = sel == "r" .. i,
      icon = id and ("asset:ui/ring-" .. id .. ".png") or "",
      worn = id ~= nil and worn(g, id),
    }
  end

  local kind, n = sel:sub(1, 1), tonumber(sel:sub(2)) or 0
  if kind == "r" then
    local id = ringAt(g, n)
    out.name = id and (RINGS[id] .. " Ring") or ""
    if not id then out.text = "An empty ring slot."
    elseif worn(g, id) then out.text = "Worn. Tap it again to take it off."
    else out.text = "Tap it again to wear it." end
  else
    local ids = owned[n] or {}
    local top = ids[1]
    if not top then
      out.name, out.text = "", "Nothing here yet."
    else
      local info = KEY_ITEMS[g.key][top]
      out.name, out.text = info[3], info[4]
      if top == 0x41 then out.name = TRADE_NAMES[g.key][tradeStep(g)] end
      if PIECES[g.key][top] == "jewel" then
        out.name, out.text = "Jewels", #ids .. " of the 4 jewels."
      end
    end
  end
  out.sel = sel
end

local function essenceView(g, ui, out)
  out.frame = g.art .. "screen-essence.png"
  local bits = u8(g.essences)
  local sel = ui.essence
  if not sel then
    for i = 0, 7 do
      if bits >> i & 1 == 1 then sel = "e" .. i break end
    end
    sel = sel or "e0"
  end
  for i = 0, 7 do
    out["e" .. i] = { has = bits >> i & 1 == 1, sel = sel == "e" .. i, icon = g.art .. "essence-" .. i .. ".png" }
  end
  local pieces = u8(g.pieces) & 3
  out.heart = g.art .. "heart-" .. pieces .. ".png"
  out.hasSeason = g.season ~= nil
  local season = g.season and (u8(g.season) & 3) or 0
  out.season = g.season and (g.art .. "season-" .. season .. ".png") or ""
  out.heartSel, out.seasonSel, out.saveSel = sel == "heart", sel == "season", sel == "save"

  if sel == "heart" then
    out.name, out.text = "Heart Pieces", pieces .. " of 4. Four make a new heart."
  elseif sel == "season" then
    out.name, out.text = SEASON_NAMES[season], "The season where Link is now."
  elseif sel == "save" then
    out.name, out.text = "Save", "Save from the game's own pause menu."
  else
    local i = tonumber(sel:sub(2)) or 0
    if bits >> i & 1 == 1 then
      out.name = ESSENCES[g.key][i + 1]
      out.text = "The " .. ORDINAL[i + 1] .. " essence."
    else
      out.name, out.text = UNKNOWN, "An essence not found yet."
    end
  end
end

local function gearView(g, ui)
  local essence = ui.gearView == "essence"
  local out = { isQuest = not essence, isEssence = essence, quest = {}, ess = {} }
  questView(g, ui, out.quest)
  essenceView(g, ui, out.ess)
  if ui.note and ui.note ~= "" then out.quest.text = ui.note end
  return out
end

-- ---- update -------------------------------------------------------------------------------------

function update(ui)
  ui = ui or {}
  local g = GAMES[game.code] or SEASONS
  live = playing(g)
  local base = { title = g.title, isAges = g.key == "ages" }
  if not live and tostring(ui.openEarly) ~= "1" then
    base.ready, base.waiting = false, true
    return base
  end
  local page = ui.page or "map"
  base.ready, base.waiting = true, false
  base.tab = { map = page == "map", items = page == "items", gear = page == "gear", settings = page == "settings" }
  -- the tabs' pictures: the map's marker, the first sword, a heart, so nothing still to be found is given away
  base.icon = { map = g.art .. "here0.png", items = g.art .. "item-05-1.png" }
  base.items = itemsView(g, ui)
  base.hud = hudView(g, base.items.sel, page == "items")
  base.map = mapView(g, ui)
  base.gear = gearView(g, ui)
  return base
end

-- ---- taps ---------------------------------------------------------------------------------------

actions = actions or {}

local DENIED = "Turn on GAME CHANGES in Settings."
local BUSY = "Close the game's own menu first."
local BIG_SWORD = "Use the game's menu for the big sword."

local function running()
  local g = GAMES[game.code]
  if not g or not playing(g) then return nil end
  live = true
  return g
end

local function note(text) return { set = { note = text } } end

-- PUT ON B / PUT ON A: swap what is selected with what the button holds, as the game's menu does.
function actions.put(button, sel)
  local g = running()
  sel = tostring(sel)
  local n = tonumber(sel)
  if not g or not (sel == "a" or sel == "b" or (n and n >= 0 and n <= 15)) then return end
  if n then sel = tostring(math.floor(n)) end
  local from, to = addressOf(g, sel), button == "B" and g.b or g.a
  local id, old = mem.u8(from), mem.u8(to)
  if from == to or not g.hasPicture[id] then return end
  if mem.u8(MENU) ~= 0 then return note(BUSY) end
  -- the big sword sits on both buttons at once and the game moves three things for it
  if id == 0x0C or mem.u8(g.a) == 0x0C or mem.u8(g.b) == 0x0C then return note(BIG_SWORD) end
  if not mem.write8(to, id) then return note(DENIED) end
  mem.write8(from, old)
  mem.write8(g.hudRefresh, mem.u8(g.hudRefresh) | 0x01) -- bit 0: the game redraws B and A on its status bar
  return note("")
end

-- A first tap on a ring picks it, a second one puts it on or takes it off.
function actions.ring(i, selected)
  i = tonumber(i)
  if not i then return end
  i = math.floor(i)
  if selected ~= "r" .. i then return { set = { key = "r" .. i, note = "" } } end
  local g = running()
  if not g then return end
  local id = ringAt(g, i)
  if not id then return end
  if mem.u8(MENU) ~= 0 then return note(BUSY) end
  if not mem.write8(g.ring, worn(g, id) and 0xFF or id) then return note(DENIED) end
  return note("")
end

-- The world buttons under the map. Picking the world Link is in goes back to following him.
function actions.world(w)
  w = tonumber(w)
  local g = running()
  if not g or (w == 1 and not secondWorldKnown(g)) then return end
  if w == linkPlace(g) then return { set = { world = "" } } end
  return { set = { world = tostring(math.floor(w)) } }
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------

function probe()
  if not GAMES[game.code] then
    return false, "This pack is made for Oracle of Seasons and Oracle of Ages (USA or Europe). This ROM is "
      .. game.code .. "."
  end
  if mem.read(0x0134, 5) ~= "ZELDA" then
    return false, "This ROM doesn't look like an Oracle game."
  end
  return true
end
