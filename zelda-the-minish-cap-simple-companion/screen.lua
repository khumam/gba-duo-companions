-- The pause screens' graphics, drawn at runtime from the player's own ROM (gfx.tilemap, gfx.sprite).
-- The pack ships none of Nintendo's art. Addresses: addr.lua (generated), notes in NOTES.md.

local addr = pack.require("addr")

local M = {}
M.regions = addr.regions

local SIZES = { -- [shape][size] = { w, h }
  [0] = { [0] = { 8, 8 }, { 16, 16 }, { 32, 32 }, { 64, 64 } },
  [1] = { [0] = { 16, 8 }, { 32, 8 }, { 32, 16 }, { 64, 32 } },
  [2] = { [0] = { 8, 16 }, { 8, 32 }, { 16, 32 }, { 32, 64 } },
}

-- Item icons are drawn on one fixed canvas with the game's anchor point at ANCHOR, so the layout
-- places every icon the same way whatever its size (the trophy is 18x32, most are 16x16).
M.ICON_W, M.ICON_H, M.ANCHOR_X, M.ANCHOR_Y = 32, 40, 16, 32

local release
local function R()
  if release == nil then release = addr.releases[mem.read(0x080000AC, 4)] or false end
  return release or nil
end

-- gfx.* is asked on every tick (the app drops old pictures from its cache); only the arguments are
-- built once. build(r) returns them, or false when there is nothing to draw.
local cache = {}
local function draw(name, fn, build)
  local r = R()
  if not r then return "" end
  local args = cache[name]
  if args == nil then
    local ok, built = pcall(build, r)
    args = ok and built or false
    if not ok then log(name .. ": " .. tostring(built)) end
    cache[name] = args
  end
  if not args then return "" end
  local ok, key = pcall(fn, args)
  if ok then return key end
  log(name .. ": " .. tostring(key))
  return ""
end

local function one(tiles, palette, w, h)
  return { tiles = tiles, palette = palette, width = w, height = h,
    parts = { { x = 0, y = 0, w = w, h = h, tile = 0, bank = 0 } } }
end

-- Bank 0 of the stone / pattern palette (the maps use banks 13 and 14).
local function stone(r) return r.stonePal - 13 * 32 end

-- ---- backgrounds ------------------------------------------------------------------------------

-- The pale Ezlo pattern behind every pause screen.
function M.pattern()
  return draw("pattern", gfx.tilemap, function(r)
    return { tiles = r.patternTiles, map = r.patternMap, palette = stone(r), width = 240, height = 160, opaque = true }
  end)
end

-- The stone tablet of the ITEMS ("items"), QUEST STATUS ("quest") or dungeon map ("dung") screen.
function M.frame(which)
  return draw("frame " .. which, gfx.tilemap, function(r)
    return { tiles = r[which .. "Tiles"], map = r[which .. "Map"], palette = stone(r), width = 240, height = 160 }
  end)
end

local function layer(tiles, map, palette, w, h)
  return { tiles = tiles, map = map, palette = palette, width = w, height = h }
end

function M.worldFrame()
  return draw("world frame", gfx.tilemap, function(r)
    return layer(r.patternTiles, r.worldFrame, stone(r), 240, 160)
  end)
end

function M.worldTerrain()
  return draw("world terrain", gfx.tilemap, function(r)
    return layer(r.worldTiles, r.worldMap, r.worldPal - 6 * 32, 240, 160)
  end)
end

function M.regionFrame(i)
  return draw("region frame " .. i, gfx.tilemap, function(r)
    return layer(r.patternTiles, r.regions[i].frame, stone(r), 240, 160)
  end)
end

function M.regionContent(i)
  return draw("region content " .. i, gfx.tilemap, function(r)
    local g = r.regions[i]
    return layer(g.tiles, g.content, g.palette, 240, 256)
  end)
end

-- ---- sprites ----------------------------------------------------------------------------------

-- The blue ribbon with the screen's name: two 64x32 objects.
function M.title(which)
  return draw("title " .. which, gfx.sprite, function(r)
    return { tiles = r["title" .. which], palette = r.spritePal, width = 128, height = 32, parts = {
      { x = 0, y = 0, w = 64, h = 32, tile = 0, bank = 0 },
      { x = 64, y = 0, w = 64, h = 32, tile = 32, bank = 0 },
    } }
  end)
end

-- The L / R plates at the sides. Tiles 0x20 / 0x10 of the menu's shared sprite sheet.
function M.shoulder(which)
  return draw("shoulder " .. which, gfx.sprite, function(r)
    return one(r.uiSheet + (which == "L" and 0x20 or 0x10) * 32, r.spritePal, 32, 32)
  end)
end

-- One corner of the selection cursor. color: "orange" or "green"; corner: "tl", "tr", "bl", "br".
function M.corner(color, corner)
  return draw("corner " .. color .. corner, gfx.sprite, function(r)
    local green = color == "green"
    local args = one(r.uiSheet + (green and 0x0F or 0x0E) * 32, r.objPal + (green and 64 or 0), 8, 8)
    args.parts[1].hflip = corner:sub(2) == "r"
    args.parts[1].vflip = corner:sub(1, 1) == "b"
    return args
  end)
end

-- The A / B button picture.
function M.glyph(which)
  return draw("glyph " .. which, gfx.sprite, function(r)
    return one(r["glyph" .. which], r.objPal + 32, 16, 16)
  end)
end

local function s8(v) return v >= 128 and v - 256 or v end

-- The objects of one frame in gFrameObjLists: a count, then 5 bytes each (x, y, flags, tile, high).
local function frameParts(r, sprite, frame)
  local list = r.objLists + mem.u32(r.objLists + mem.u32(r.objLists + sprite * 4) + frame * 4)
  local parts = {}
  for i = 0, math.min(mem.u8(list), 32) - 1 do
    local e = list + 1 + i * 5
    local x, y, flags, tile, high = s8(mem.u8(e)), s8(mem.u8(e + 1)), mem.u8(e + 2), mem.u8(e + 3), mem.u8(e + 4)
    local size = assert(SIZES[flags >> 6][(flags >> 4) & 3], "bad object size")
    -- the pause screen's ammo counter object is filled in at runtime: leave it out
    if not (flags == 0x40 and x == -1 and y == -4 and tile == 0) then
      parts[#parts + 1] = { x = x, y = y, w = size[1], h = size[2], tile = tile, high = high, flags = flags,
        hflip = flags & 4 ~= 0, vflip = flags & 8 ~= 0 }
    end
  end
  return parts
end

local function iconFrame(r, id)
  local anim = mem.u32(r.anims + id * 4)
  assert(anim >= 0x08000000 and anim < 0x0A000000, "no animation")
  local frame = mem.u8(anim)
  assert(frame ~= 0xFF, "no frame")
  return frame
end

-- An item's pause-screen icon on the fixed icon canvas.
function M.icon(id)
  return draw("icon " .. id, gfx.sprite, function(r)
    local frame = iconFrame(r, id)
    local first = mem.u16(r.frames + frame * 4 + 2)
    local parts = {}
    for _, p in ipairs(frameParts(r, r.sprite, frame)) do
      parts[#parts + 1] = { x = p.x + M.ANCHOR_X, y = p.y + M.ANCHOR_Y, w = p.w, h = p.h, tile = first + p.tile,
        bank = ((p.flags & 1 == 1) and (p.high >> 4) or (3 + (p.high >> 4))) & 15, hflip = p.hflip, vflip = p.vflip }
    end
    return { tiles = r.icons, palette = r.objPal, width = M.ICON_W, height = M.ICON_H, parts = parts }
  end)
end

-- The grey block over a region the map doesn't show yet: frame 0x28 + 3i of the map sprite. Some reach past
-- their region's rectangle (Lake Hylia's by 8 px), so the picture has COVER_MARGIN of room all round.
local COVER_MARGIN = 8
function M.cover(i)
  return draw("cover " .. i, gfx.sprite, function(r)
    local region = addr.regions[i]
    local rx, ry, w, h = table.unpack(region.rect)
    local parts = {}
    for _, p in ipairs(frameParts(r, r.mapSprite, 0x28 + 3 * i)) do
      parts[#parts + 1] = { x = region.anchor[1] + p.x - rx + COVER_MARGIN,
        y = region.anchor[2] + p.y - ry + COVER_MARGIN, w = p.w, h = p.h,
        tile = p.tile + (p.high & 3) * 256 - 0x200, bank = p.high >> 4, hflip = p.hflip, vflip = p.vflip }
    end
    return { tiles = r.mapObj, palette = r.objPal, width = w + 2 * COVER_MARGIN, height = h + 2 * COVER_MARGIN,
      parts = parts }
  end)
end

-- Link's head, the world map's "you are here".
function M.linkHead()
  return draw("link head", gfx.sprite, function(r)
    return one(r.mapObj + 0x800, r.spritePal + 64, 16, 16)
  end)
end

function M.heartPiece(pieces)
  pieces = math.max(0, math.min(3, math.floor(pieces)))
  return draw("heart " .. pieces, gfx.sprite, function(r)
    return one(r.heartGfx + pieces * 0x200, r.spritePal + 32, 32, 32)
  end)
end

-- The tiger scroll on QUEST STATUS (24x24, three objects).
function M.scroll()
  return draw("scroll", gfx.sprite, function(r)
    return { tiles = r.scrollGfx, palette = r.objPal + 64, width = 24, height = 24, parts = {
      { x = 0, y = 0, w = 16, h = 16, tile = 0, bank = 0 },
      { x = 0, y = 16, w = 16, h = 8, tile = 4, bank = 0 },
      { x = 16, y = 0, w = 8, h = 16, tile = 6, bank = 0 },
    } }
  end)
end

local ELEMENT_PALETTE = {
  Wind = function(r) return r.elementPal end,
  Fire = function(r) return r.objPal end,
  Water = function(r) return r.objPal + 32 end,
  Earth = function(r) return r.objPal + 64 end,
}

function M.element(name)
  return draw("element " .. name, gfx.sprite, function(r)
    return one(r["elem" .. name], ELEMENT_PALETTE[name](r), 16, 16)
  end)
end

-- A floor label of the dungeon map. n: 1 = B2, 2 = B1, 3 = 1F, 4 = 2F, ...
function M.floor(n)
  return draw("floor " .. n, gfx.sprite, function(r)
    return one(r.floorGfx + (n - 1) * 0x100, r.objPal + 64, 32, 16)
  end)
end

-- The marks of the dungeon map: Link's small head (two layers), a chest, the boss's skull.
function M.mapLink()
  return draw("map link", gfx.sprite, function(r)
    -- two objects on one spot, as in the game: the upper one uses the palette 14 banks on
    return { tiles = r.mapMarks, palette = r.objPal, width = 8, height = 8, parts = {
      { x = 0, y = 0, w = 8, h = 8, tile = 0, bank = 14 },
      { x = 0, y = 0, w = 8, h = 8, tile = 4, bank = 0 },
    } }
  end)
end

function M.mapChest()
  return draw("map chest", gfx.sprite, function(r) return one(r.mapMarks + 0x60, r.objPal, 8, 8) end)
end

function M.mapBoss()
  return draw("map boss", gfx.sprite, function(r) return one(r.mapMarks + 0x4E0, r.objPal + 32, 16, 16) end)
end

-- The room colours: 16 BGR555 colours, for the picture dmap.lua builds.
function M.mapPalette()
  local r = R()
  return r and mem.read(r.mapPal, 32) or nil
end

-- The dungeon map page's map (0x50), compass (0x51) and big key (0x52), and the small key (0x53).
local DUNGEON_ITEMS = { map = { 0x50, 4 }, compass = { 0x51, 0 }, bigKey = { 0x52, 4 }, smallKey = { 0x53, 4 } }

function M.dungeonItem(kind)
  return draw("dungeon " .. kind, gfx.sprite, function(r)
    local item = DUNGEON_ITEMS[kind]
    local parts, minX, minY = frameParts(r, r.sprite + 2, iconFrame(r, item[1])), 1000, 1000
    for _, p in ipairs(parts) do minX, minY = math.min(minX, p.x), math.min(minY, p.y) end
    local out = {}
    for _, p in ipairs(parts) do
      out[#out + 1] = { x = p.x - minX, y = p.y - minY, w = p.w, h = p.h, tile = p.tile,
        bank = ((p.flags & 1 == 1) and (p.high >> 4) or (item[2] + (p.high >> 4))) & 15, hflip = p.hflip, vflip = p.vflip }
    end
    return { tiles = r.dungeonIcons, palette = r.objPal, width = 16, height = 16, parts = out }
  end)
end

return M
