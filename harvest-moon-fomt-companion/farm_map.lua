local S = pack.require("save")
local unpackArchive = pack.require("farm_unpack")
local F = {}

local WIDTH, HEIGHT = 64, 44 -- native map, in 8-pixel cells
local FIELD_WIDTH, FIELD_HEIGHT = 43, 25
local FIELD_OFFSET = 0x9DC
local FALLBACK = "asset:ui/map-farm.png"
local EU = mem.read(0x080000AC, 4) == "A4NP"
local ART_SHIFT = EU and 0x5C or 0
local TABLE_SHIFT = EU and 0x4C or 0

local archives = {
  -- Graphics archive and its end, palette, then the BG0, BG1 and BG2 tilemaps.
  { 0x085275D0, 0x08529794, { 0x08527520, 0x08527348, 0x08527238 }, { 0xB0, 0x1D8, 0x110 },
    0x08529994, 0x08529BA8, 0x08529DA4 },
  { 0x0852AA6C, 0x0852CA40, { 0x0852A9BC, 0x0852A7EC, 0x0852A6D8 }, { 0xB0, 0x1D0, 0x114 },
    0x0852CC40, 0x0852CE54, 0x0852D050 },
}
local crops, seasons
local lastField, lastStyle, lastSeason, picture

local function loadSeason(rom)
  local tiles = unpackArchive(rom[1] + ART_SHIFT, rom[2] - rom[1], 576 * 32)
  local maps = {}
  for i, address in ipairs(rom[3]) do
    maps[i] = unpackArchive(address + ART_SHIFT, rom[4][i], WIDTH * HEIGHT * 2)
  end
  local palette = rom[2] + ART_SHIFT
  local rawPalette = mem.read(palette, 512)
  local backdrop = rawPalette:sub(1, 2)
  local banks = {}
  for bank = 0, 15 do
    -- With no opaque tile, the GBA shows palette entry zero of the entire screen.
    banks[bank + 1] = backdrop .. rawPalette:sub(bank * 32 + 3, bank * 32 + 32)
  end
  return { tiles = tiles, maps = maps, palette = palette, backdropPalette = table.concat(banks),
    doghouse = rom[5] + ART_SHIFT, mailbox = rom[6] + ART_SHIFT, window = rom[7] + ART_SHIFT }
end

function F.load()
  crops = mem.read(0x080FBDA4 + TABLE_SHIFT, 80)
  seasons = { loadSeason(archives[1]), loadSeason(archives[2]) }
end

local function patch(data, offset, replacement)
  return data:sub(1, offset) .. replacement .. data:sub(offset + #replacement + 1)
end

local function patchBuilding(map, descriptor, winter)
  local springTiles, winterTiles, x, y, w, h =
    string.unpack("<I4I4I2I2I1I1", mem.read(descriptor + TABLE_SHIFT, 14))
  local tiles = mem.read(winter and winterTiles or springTiles, w * h * 2)
  for row = 0, h - 1 do
    local start = row * w * 2
    map = patch(map, ((y + row) * WIDTH + x) * 2, tiles:sub(start + 1, start + w * 2))
  end
  return map
end

local function patchPalette(map, x, w, bank)
  for y = 3, 4 do
    for i = x, x + w - 1 do
      local offset = (y * WIDTH + i) * 2
      local entry = string.unpack("<I2", map, offset + 1)
      map = patch(map, offset, string.pack("<I2", (entry & 0xFFF) | (bank << 12)))
    end
  end
  return map
end

local function patchStyle(tiles, archive, firstTile, style)
  local count = mem.u16(archive) * 32
  return patch(tiles, firstTile * 32, mem.read(archive + 4 + style * count, count))
end

local soilTiles = { [1] = string.pack("<I2", 0x9186), [2] = string.pack("<I2", 0x9187) }
local function patchField(soilMap, cropMap, field)
  -- Farm Map draws one cell per plot, with soil in BG2 and crops in BG1.
  for y = 0, FIELD_HEIGHT - 1 do
    local start = ((y + 11) * WIDTH + 17) * 2
    local soil, plants = {}, {}
    for x = 0, FIELD_WIDTH - 1 do
      local plot = string.unpack("<I2", field, (y * FIELD_WIDTH + x) * 4 + 1)
      local tileStart = start + x * 2 + 1
      local crop, stage = (plot >> 2) & 63, (plot >> 8) & 15
      soil[x + 1] = soilTiles[plot & 3] or soilMap:sub(tileStart, tileStart + 1)
      if stage >= 1 and stage <= 8 and crop <= 38 then
        plants[x + 1] = crops:sub(crop * 2 + 1, crop * 2 + 2)
      else
        plants[x + 1] = cropMap:sub(tileStart, tileStart + 1)
      end
    end
    soilMap = patch(soilMap, start, table.concat(soil))
    cropMap = patch(cropMap, start, table.concat(plants))
  end
  return soilMap, cropMap
end

local function prepare(field, farmhouse, coop, barn, winter)
  local art = seasons[winter and 2 or 1]
  local soilMap, cropMap = patchField(art.maps[3], art.maps[2], field)
  cropMap = patchBuilding(cropMap, 0x080FBDF4 + math.min(farmhouse & 3, 2) * 16, winter)
  cropMap = patchBuilding(cropMap, 0x080FBE24 + coop * 16, winter)
  cropMap = patchBuilding(cropMap, 0x080FBE44 + barn * 16, winter)

  local window = math.min((farmhouse >> 2) & 3, 2)
  local mailbox = math.min((farmhouse >> 4) & 3, 2)
  local doghouse = math.min((farmhouse >> 6) & 3, 2)
  local tiles = patchStyle(art.tiles, art.doghouse, 22, doghouse)
  tiles = patchStyle(tiles, art.mailbox, 26, mailbox)
  tiles = patchStyle(tiles, art.window, 0, window)
  local detailMap = patchPalette(art.maps[1], 24, 2, ({ 5, 6, 5 })[doghouse + 1])
  detailMap = patchPalette(detailMap, 17, 1, (winter and { 5, 1, 1 } or { 5, 6, 8 })[mailbox + 1])

  -- The game gives all three BGs the same priority. The lower-numbered BG draws last.
  return {
    width = WIDTH * 8, height = HEIGHT * 8, stride = WIDTH, palette = art.palette,
    layers = {
      { tiles = tiles, map = soilMap, palette = art.backdropPalette, opaque = true },
      { tiles = tiles, map = cropMap },
      { tiles = tiles, map = detailMap },
    },
  }
end

function F.image(base)
  if not seasons then return FALLBACK end
  local date = mem.u8(base + 0x11)
  local season = date & 3
  if ((date >> 2) & 31) == 0 and (mem.u8(base + 0x12) & 31) < 6 then season = (season - 1) & 3 end
  local winter = season == 3
  local field = mem.read(base + FIELD_OFFSET, FIELD_WIDTH * FIELD_HEIGHT * 4)
  local farmhouse = mem.u8(base + 0x1F4)
  local coop, barn = mem.u8(base + S.coop) & 1, mem.u8(base + S.barn) & 1
  local style = farmhouse | (coop << 8) | (barn << 9)
  if field ~= lastField or style ~= lastStyle or winter ~= lastSeason then
    picture = prepare(field, farmhouse, coop, barn, winter)
    lastField, lastStyle, lastSeason = field, style, winter
  end

  -- Call again for the same image so the engine can recreate evicted textures.
  local ok, src = pcall(gfx.tilemap, picture)
  return ok and src or FALLBACK
end

return F
