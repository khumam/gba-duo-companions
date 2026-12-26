-- The Legend of Zelda: The Minish Cap, pause-menu companion.
--
-- Three screens copied from the game's own pause menu: MAP, GEAR (the game's QUEST STATUS) and ITEMS.
-- Memory map from the zeldaret/tmc decompilation (save.h, player.h, item.h, area.h), as used by the
-- full Minish Cap pack. Everything saved lives in gSave, at the same address in US and EU.

local screen = pack.require("screen")
local dmap = pack.require("dmap")

local SAVE = 0x02002A40
local SAVE_INVALID, SAVE_INITIALIZED = SAVE + 0x000, SAVE + 0x001
local WINDCRESTS = SAVE + 0x040 -- u32, bit i = world map region i is revealed
local STATS = SAVE + 0x0A8
local HEART_PIECES, HEALTH, MAX_HEALTH = STATS + 0x01, STATS + 0x02, STATS + 0x03
local BOMBS, ARROWS = STATS + 0x04, STATS + 0x05
local EQUIPPED_A, EQUIPPED_B = STATS + 0x0C, STATS + 0x0D
local BOTTLES = STATS + 0x0E -- 4 bytes: what each bottle holds
local RUPEES, SHELLS = STATS + 0x18, STATS + 0x1A
local INVENTORY = SAVE + 0x0F2 -- 2 bits per item id
local GLOBAL_FLAGS = SAVE + 0x25C
local DUNGEON_KEYS, DUNGEON_ITEMS = SAVE + 0x45C, SAVE + 0x46C -- items: bit 0 map, 1 compass, 2 big key

local AREA_FLAGS, AREA_DUNGEON_IDX = 0x02033A90, 0x02033A93 -- flags: bit 0 overworld, bit 1 dungeon
local PLAYER_STATUS = 0x030010AC
local DUNGEON_MAP_Y = PLAYER_STATUS + 0x12 -- >> 11 = floor row, 0 = top
local OVERWORLD_MAP_X, OVERWORLD_MAP_Y = PLAYER_STATUS + 0x14, PLAYER_STATUS + 0x16
local PLAYER_X, PLAYER_Y = 0x03001160 + 0x2E, 0x03001160 + 0x32 -- live position, world units outdoors
local WORLD_W, WORLD_H = 0xF90, 0xC60

local AP = 2.168 -- CSS px per art pixel (one GBA pixel), as in art/layout.py
local UNKNOWN = "?????????"

local REGION_NAMES = {
  [0] = "Mt. Crenel", "Mt. Crenel's Base", "Castor Wilds", "Wind Ruins", "Royal Valley", "Trilby Highlands",
  "Western Wood", "Hyrule Castle Garden", "North Hyrule Field", "Hyrule Town", "South Hyrule Field", "Veil Falls",
  "Lon Lon Ranch", "Eastern Hills", "Cloud Tops", "Lake Hylia", "Minish Woods",
}
local ALWAYS_REVEALED = 0x10780 -- the game adds these itself whenever it opens the map

local DUNGEONS = { "Deepwood Shrine", "Cave of Flames", "Fortress of Winds", "Temple of Droplets",
  "Palace of Winds", "Dark Hyrule Castle" }
-- gDungeonFloorMetadatas per dungeon id: floor count, top floor, boss floor (3 = 1F, 2 = B1).
local FLOORS = { [0] = { 1, 2, 2 }, { 3, 3, 3 }, { 4, 3, 0 }, { 3, 5, 5 }, { 3, 2, 2 }, { 5, 7, 7 }, { 5, 5, 5 } }

-- What A / B can hold.
local EQUIP_NAMES = {
  [0x01] = "Smith's Sword", [0x02] = "White Sword", [0x03] = "White Sword +2", [0x04] = "White Sword +3",
  [0x06] = "Four Sword", [0x07] = "Bombs", [0x08] = "Remote Bombs", [0x09] = "Bow", [0x0A] = "Light Arrows",
  [0x0B] = "Boomerang", [0x0C] = "Magic Boomerang", [0x0D] = "Small Shield", [0x0E] = "Mirror Shield",
  [0x0F] = "Flame Lantern", [0x10] = "Flame Lantern", [0x11] = "Gust Jar", [0x12] = "Cane of Pacci",
  [0x13] = "Mole Mitts", [0x14] = "Roc's Cape", [0x15] = "Pegasus Boots", [0x17] = "Ocarina of Wind",
  [0x1C] = "Bottle", [0x1D] = "Bottle", [0x1E] = "Bottle", [0x1F] = "Bottle",
}
local BOTTLE_NAMES = {
  [0x20] = "Empty Bottle", [0x21] = "Butter", [0x22] = "Lon Lon Milk", [0x23] = "Lon Lon Milk (1/2)",
  [0x24] = "Red Potion", [0x25] = "Blue Potion", [0x26] = "Water", [0x27] = "Mineral Water", [0x28] = "Fairy",
  [0x29] = "Red Picolyte", [0x2A] = "Orange Picolyte", [0x2B] = "Yellow Picolyte", [0x2C] = "Green Picolyte",
  [0x2D] = "Blue Picolyte", [0x2E] = "White Picolyte", [0x2F] = "Nayru's Charm", [0x30] = "Farore's Charm",
  [0x31] = "Din's Charm",
}

-- The ITEMS grid in the game's order. ids: best first. bottle: bottle number 1-4.
local ITEM_SLOTS = {
  { ids = { 0x06, 0x04, 0x03, 0x02, 0x01 } }, { ids = { 0x11 } }, { ids = { 0x12 } }, { ids = { 0x0C, 0x0B } },
  { ids = { 0x0E, 0x0D } }, { ids = { 0x13 } }, { ids = { 0x10, 0x0F } }, { ids = { 0x08, 0x07 }, ammo = BOMBS },
  { ids = { 0x15 } }, { ids = { 0x14 } }, { ids = { 0x17 } }, { ids = { 0x0A, 0x09 }, ammo = ARROWS },
  { bottle = 1 }, { bottle = 2 }, { bottle = 3 }, { bottle = 4 },
}

-- GEAR: the things with one item id each. Descriptions are this pack's own words.
local GEAR_ITEMS = {
  wind = { id = 0x43, name = "Wind Element", text = "Found in the Palace of Winds." },
  fire = { id = 0x41, name = "Fire Element", text = "Found in the Cave of Flames." },
  water = { id = 0x42, name = "Water Element", text = "Found in the Temple of Droplets." },
  earth = { id = 0x40, name = "Earth Element", text = "Found in the Deepwood Shrine." },
  grip = { id = 0x44, name = "Grip Ring", text = "Link can climb rough walls." },
  brace = { id = 0x45, name = "Power Bracelets", text = "Tiny Link can push heavy things." },
  flippers = { id = 0x46, name = "Flippers", text = "Link can swim in deep water." },
  trophy = { id = 0x3D, name = "Tingle Trophy", text = "A prize for your kinstone fusions." },
  medal = { id = 0x3E, name = "Carlov Medal", text = "A prize for the figurine collection." },
}
local QUEST_ITEMS = {
  { 0x36, "Dog Food" }, { 0x37, "Lon Lon Ranch Key" }, { 0x38, "Wake-Up Mushroom" }, { 0x39, "Library Book" },
  { 0x3A, "Library Book" }, { 0x3B, "Library Book" }, { 0x3C, "Graveyard Key" },
}
local SKILLS = { 0x48, 0x49, 0x4A, 0x4B, 0x4C, 0x4D, 0x4E, 0x4F, 0x73, 0x74, 0x75 }

-- ---- reading ------------------------------------------------------------------------------------

-- A loaded file is initialized, not marked invalid, and has 3-20 hearts.
local function saveLoaded()
  local maxHealth = mem.u8(MAX_HEALTH)
  return mem.u8(SAVE_INITIALIZED) == 1 and mem.u8(SAVE_INVALID) == 0
    and maxHealth >= 24 and maxHealth <= 160 and maxHealth % 8 == 0
end

local live = false -- false after OPEN on the title screen: the pages show, empty

local function u8(a) return live and mem.u8(a) or 0 end
local function u16(a) return live and mem.u16(a) or 0 end

local function hasItem(id)
  return live and (mem.u8(INVENTORY + id // 4) >> ((id % 4) * 2)) & 3 ~= 0
end

local function flag(n)
  return (u8(GLOBAL_FLAGS + n // 8) >> (n % 8)) & 1 == 1
end

local function revealed(i)
  local bits = (live and mem.u32(WINDCRESTS) or 0) | ALWAYS_REVEALED
  return (bits >> i) & 1 == 1
end

local function px(v) return string.format("%.3fpx", v * AP) end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Link's spot on the world map in screen pixels, or nil before there is one.
local function linkSpot()
  if not live then return nil end
  local x, y = mem.u16(OVERWORLD_MAP_X), mem.u16(OVERWORLD_MAP_Y)
  if mem.u8(AREA_FLAGS) & 1 == 1 then
    local lx, ly = mem.u16(PLAYER_X), mem.u16(PLAYER_Y)
    if lx > 0 and lx < WORLD_W and ly > 0 and ly < WORLD_H then x, y = lx, ly end
  end
  if (x == 0 and y == 0) or x >= WORLD_W or y >= WORLD_H then return nil end
  return x * 160 // WORLD_W + 40, y * 128 // WORLD_H + 12
end

local function regionAt(x, y)
  if not x then return nil end
  for i = 0, 16 do
    local rx, ry, w, h = table.unpack(screen.regions[i].rect)
    if x >= rx and x < rx + w and y >= ry and y < ry + h then return i end
  end
  return nil
end

local function dungeonIdx()
  if u8(AREA_FLAGS) & 2 == 0 then return nil end
  local idx = u8(AREA_DUNGEON_IDX)
  if idx < 1 or idx > 6 then return nil end
  return idx
end

-- ---- MAP ----------------------------------------------------------------------------------------

local visit, visitIdx = 0, nil -- counts dungeon entries, so WORLD MAP lasts until the next one

local function dungeonView(ui, idx)
  local meta = FLOORS[idx]
  local count, top, boss = meta[1], meta[2], meta[3]
  local row = math.min(u16(DUNGEON_MAP_Y) >> 11, count - 1)
  local sel = tonumber(ui.floor) or row
  if sel < 0 or sel >= count then sel = row end
  local bits = u8(DUNGEON_ITEMS + idx)
  local hasMap, hasCompass, hasBigKey = bits & 1 ~= 0, bits & 2 ~= 0, bits & 4 ~= 0
  local cleared = flag(idx + 1)

  local map = dmap.read(idx, sel, row, hasMap, hasCompass)
  if map then
    local icon = screen.mapChest()
    for _, c in ipairs(map.chests) do c.left, c.top, c.icon = px(c.x), px(c.y), icon end
    if map.showLink then
      map.linkLeft, map.linkTop, map.linkIcon = px(map.linkX), px(map.linkY), screen.mapLink()
    end
  end
  local out = {
    frame = screen.frame("dung"),
    name = DUNGEONS[idx],
    top = px((5 - count) * 6 + 38), -- fewer floors sit in the middle of the column
    linkTop = px((5 - count) * 6 + 38 + row * 12),
    link = screen.linkHead(),
    upRow = math.max(sel - 1, 0),
    downRow = math.min(sel + 1, count - 1),
    map = map,
    bossIcon = screen.mapBoss(),
    keys = "x " .. u8(DUNGEON_KEYS + idx),
    keyIcon = screen.dungeonItem("smallKey"),
    mapIcon = screen.dungeonItem("map"), hasMap = hasMap,
    keyBigIcon = screen.dungeonItem("bigKey"), hasBigKey = hasBigKey,
    compassIcon = screen.dungeonItem("compass"), hasCompass = hasCompass,
  }
  for i = 0, 4 do
    out["f" .. i] = i < count and { show = true, src = screen.floor(top - i), sel = i == sel,
      -- the compass shows the boss's floor until the boss is beaten, as in the game
      boss = hasCompass and not cleared and (top - i) == boss } or { show = false }
  end
  return out
end

local function mapView(ui)
  local lx, ly = linkSpot()
  local linkRegion = regionAt(lx, ly)
  local sel = tonumber(ui.region) or linkRegion or 10 -- 10: where Link lives, before there is a position
  if not screen.regions[sel] then sel = 10 end

  local idx = dungeonIdx()
  if idx ~= visitIdx then
    if idx then visit = visit + 1 end
    visitIdx = idx
  end
  local mode = ui.mapMode
  if idx and tonumber(ui.mapVisit) ~= visit then mode = "dungeon"
  elseif mode ~= "zoom" then mode = "world" end
  if mode == "zoom" and not revealed(sel) then mode = "world" end

  local out = {
    isWorld = mode == "world", isZoom = mode == "zoom", isDungeon = mode == "dungeon",
    inDungeon = idx ~= nil,
    visit = visit,
    sel = sel,
    linkRegion = linkRegion or sel,
    name = revealed(sel) and REGION_NAMES[sel] or UNKNOWN,
    canZoom = revealed(sel), noZoom = not revealed(sel),
    hasLink = linkRegion ~= nil,
    scroll = 0,
  }

  if mode == "world" then
    out.frame, out.terrain = screen.worldFrame(), screen.worldTerrain()
    for i = 0, 16 do
      local shown = revealed(i)
      out["r" .. i] = { sel = i == sel, hidden = not shown, cover = shown and "" or screen.cover(i) }
    end
    if lx then
      out.link = screen.linkHead()
      out.linkLeft, out.linkTop = px(lx - 8), px(ly - 8)
    end
  elseif mode == "zoom" then
    local reg = screen.regions[sel]
    local scroll = clamp(tonumber(ui.scroll) or reg.scroll // 2, 0, reg.scroll)
    out.scroll = scroll
    out.zoomFrame, out.zoomContent = screen.regionFrame(sel), screen.regionContent(sel)
    out.contentTop = px(reg.contentY - scroll - 8)
    out.low = reg.frameY == 4 -- the taller window sits 4 px lower
    out.scrollable = reg.scroll > 0
    out.atTop, out.atBottom = scroll == 0, scroll == reg.scroll
  end

  if mode == "dungeon" then out.dungeon = dungeonView(ui, idx) end
  return out
end

-- ---- ITEMS --------------------------------------------------------------------------------------

-- The item a grid slot holds now: id (what A / B store), icon id, name, owned.
local function slotItem(slot, a, b)
  if slot.bottle then
    local id = 0x1B + slot.bottle
    if not hasItem(id) then return nil end
    local content = u8(BOTTLES + slot.bottle - 1)
    if not BOTTLE_NAMES[content] then content = 0x20 end
    return id, content, BOTTLE_NAMES[content]
  end
  local pick
  for _, id in ipairs(slot.ids) do
    if hasItem(id) then
      pick = pick or id
      if id == a or id == b then pick = id break end
    end
  end
  if not pick then return nil end
  return pick, pick, EQUIP_NAMES[pick]
end

local function equippedIcon(id)
  if id >= 0x1C and id <= 0x1F then
    local content = u8(BOTTLES + id - 0x1C)
    return screen.icon(BOTTLE_NAMES[content] and content or 0x20)
  end
  return EQUIP_NAMES[id] and screen.icon(id) or ""
end

local function itemsView(ui)
  local a, b = u8(EQUIPPED_A), u8(EQUIPPED_B)
  local sel = tonumber(ui.item) or 0
  local out = {
    frame = screen.frame("items"),
    a = equippedIcon(a), b = equippedIcon(b),
    rupees = tostring(u16(RUPEES)),
    name = UNKNOWN, selId = 0, canEquip = false,
  }
  for i, slot in ipairs(ITEM_SLOTS) do
    local id, icon, name = slotItem(slot, a, b)
    local s = {
      owned = id ~= nil,
      icon = id and screen.icon(icon) or "",
      sel = i - 1 == sel,
      onA = id ~= nil and id == a, onB = id ~= nil and id == b,
      count = (id and slot.ammo) and tostring(u8(slot.ammo)) or "",
    }
    s.equipped = s.onA or s.onB
    s.hasCount = s.count ~= ""
    out["s" .. (i - 1)] = s
    if s.sel and id then
      out.name, out.selId, out.canEquip = name, id, true
      out.onA, out.onB = s.onA, s.onB
    end
  end
  out.cantEquip = not out.canEquip
  if ui.note and ui.note ~= "" then out.name = ui.note end -- why the last SET A / B did nothing
  return out
end

-- ---- GEAR ---------------------------------------------------------------------------------------

local function gearView(ui)
  local sel = ui.gear or "heart"
  local pieces = u8(HEART_PIECES) % 4
  local skills = 0
  for _, id in ipairs(SKILLS) do
    if hasItem(id) then skills = skills + 1 end
  end
  local out = {
    frame = screen.frame("quest"),
    rupees = tostring(u16(RUPEES)),
    shells = tostring(u16(SHELLS)),
    name = UNKNOWN,
    text = "Not found yet.",
  }
  local function pick(key, name, text)
    if sel == key then out.name, out.text = name, text end
  end

  for key, g in pairs(GEAR_ITEMS) do
    local owned = hasItem(g.id)
    local icon = ""
    if owned then
      if key == "wind" or key == "fire" or key == "water" or key == "earth" then
        icon = screen.element((key:gsub("^%l", string.upper)))
      else
        icon = screen.icon(g.id)
      end
    end
    out[key] = { owned = owned, icon = icon, sel = sel == key }
    if owned then pick(key, g.name, g.text) end
  end

  local hearts = u8(MAX_HEALTH) // 8
  out.heart = { icon = screen.heartPiece(pieces), sel = sel == "heart", count = pieces .. "/4" }
  pick("heart", "Heart Piece", string.format("%d of 4 for a new heart. Hearts: %d.", pieces, hearts))

  out.scrolls = { owned = skills > 0, icon = skills > 0 and screen.scroll() or "", sel = sel == "scrolls",
    count = "x" .. skills }
  if skills > 0 then pick("scrolls", "Tiger Scrolls", skills .. " of " .. #SKILLS .. " sword skills learned.") end

  local carried, names = {}, {}
  for _, q in ipairs(QUEST_ITEMS) do
    if hasItem(q[1]) and #carried < 3 then
      carried[#carried + 1] = screen.icon(q[1])
      names[#names + 1] = q[2]
    end
  end
  out.quest = { sel = sel == "quest", i1 = carried[1] or "", i2 = carried[2] or "", i3 = carried[3] or "" }
  if #names > 0 then pick("quest", names[1], "Carrying: " .. table.concat(names, ", ") .. ".")
  else pick("quest", "Quest Item", "Nothing to deliver right now.") end

  out.purse = { sel = sel == "purse" }
  pick("purse", "Rupees", u16(RUPEES) .. " rupees in the wallet.")
  out.shell = { sel = sel == "shell" }
  pick("shell", "Mysterious Shells", u16(SHELLS) .. " shells for the figurine machine.")
  return out
end

-- ---- update ------------------------------------------------------------------------------------

local function corners(color)
  return {
    tl = screen.corner(color, "tl"), tr = screen.corner(color, "tr"),
    bl = screen.corner(color, "bl"), br = screen.corner(color, "br"),
  }
end

local function common(page)
  return {
    bg = screen.pattern(),
    titleMap = screen.title("Map"), titleGear = screen.title("Gear"), titleItems = screen.title("Items"),
    btnL = screen.shoulder("L"), btnR = screen.shoulder("R"),
    glyphA = screen.glyph("A"), glyphB = screen.glyph("B"),
    cur = corners("orange"), green = corners("green"),
    tab = { map = page == "map", gear = page == "gear", items = page == "items", settings = page == "settings" },
    -- the tabs' pictures: a dungeon map, a heart, the first sword, so nothing still to be found is given away
    tabIcon = { map = screen.dungeonItem("map"), gear = screen.heartPiece(3), items = screen.icon(0x01) },
  }
end

function update(ui)
  ui = ui or {}
  local loaded = saveLoaded()
  if not loaded and ui.openEarly ~= "1" then
    return { ready = false, waiting = true, bg = screen.pattern() }
  end
  live = loaded
  local out = common(ui.page or "map")
  out.ready, out.waiting = true, false
  out.map = mapView(ui)
  out.items = itemsView(ui)
  out.gear = gearView(ui)
  return out
end

-- ---- taps ---------------------------------------------------------------------------------------

actions = actions or {}

local function zoomTo(i)
  local reg = screen.regions[i]
  return { set = { region = i, mapMode = "zoom", scroll = reg.scroll // 2 } }
end

-- A tap on a region selects it; a second tap opens its close-up.
function actions.tapRegion(i, selected)
  i, selected = tonumber(i), tonumber(selected)
  if not i or not screen.regions[i] then return end
  live = saveLoaded()
  if i == selected and revealed(i) then return zoomTo(i) end
  return { set = { region = i } }
end

function actions.zoom(selected)
  local i = tonumber(selected)
  live = saveLoaded()
  if not i or not screen.regions[i] or not revealed(i) then return end
  return zoomTo(i)
end

function actions.scrollMap(direction, scroll, selected)
  local reg = screen.regions[tonumber(selected) or -1]
  if not reg then return end
  return { set = { scroll = clamp((tonumber(scroll) or 0) + (tonumber(direction) or 0) * 32, 0, reg.scroll) } }
end

-- SET A / SET B. Like the game, one item sits on one button: taking the other button's item swaps them.
function actions.equip(button, itemId)
  local id = tonumber(itemId)
  live = saveLoaded()
  if not live or not id or not EQUIP_NAMES[id] or not hasItem(id) then return end

  local mine, other = EQUIPPED_A, EQUIPPED_B
  if button == "B" then mine, other = EQUIPPED_B, EQUIPPED_A end
  local old = mem.u8(mine)
  local swap = mem.u8(other) == id and old ~= id

  local ok = mem.write8(mine, id)
  if ok and swap then ok = mem.write8(other, old) end
  if not ok then return { set = { note = "Turn on GAME CHANGES" } } end
  return { set = { note = "" } }
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------

function probe()
  local addr = pack.require("addr")
  local release = addr.releases[game.code]
  if not release then
    return false, "This pack is made for The Minish Cap, USA or Europe. This ROM is " .. game.code .. "."
  end
  for _, c in ipairs(release.check) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of The Minish Cap isn't the one the pack was made for: it may be another "
        .. "revision, a translation or a romhack."
    end
  end
  return true
end
