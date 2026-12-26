-- The tab row: the game's own start menu bar, one icon a page. The open page's icon is in colour and the others grey,
-- as in the game. Art and colours are read from the ROM (see NOTES.md).

local G = pack.require("gfx")
local R = pack.require("rom")
local bag = pack.require("bag")

local ART = R.START_BAR
local ITEM_TOWN_MAP, ITEM_BATTLE = 361, 75

-- The icons, in the order of the game's bar (its Pokemon, Cube, DACA card, Settings, Pokedex) with the pack's own
-- MAP and BATTLE added: where each one comes from and where it sits (the game's own spacing, 32 px apart).
-- sheet = icon n of the game's sheet, more = icon n of the cube's sheet, item = a bag icon.
local TABS = {
  { page = "party", sheet = 2, x = 8 },
  { page = "bag", more = 0, x = 40 },
  { page = "card", sheet = 5, x = 72 },
  { page = "map", item = ITEM_TOWN_MAP, x = 104 },
  { page = "option", sheet = 6, x = 136 },
  { page = "dex", sheet = 0, x = 168 },
  { page = "battle", item = ITEM_BATTLE, x = 200 },
}
local ARROW = 8 -- icon 8 of the sheet is the red arrow over the open tab; its pixels are rows 12 to 19

local T = {}

-- every tab's x and width, for layout.py
T.CELLS = {}
for _, t in ipairs(TABS) do T.CELLS[#T.CELLS + 1] = { t.page, t.x, 32 } end

-- the game draws the closed icons in the grey of each colour's brightness
local function grey(pal)
  local out = {}
  for i = 0, 15 do
    local c = string.unpack("<I2", pal, i * 2 + 1)
    local r, g, b = c & 31, c >> 5 & 31, c >> 10 & 31
    local l = (r * 30 + g * 59 + b * 11) // 100
    out[#out + 1] = string.pack("<I2", i == 0 and c or l | l << 5 | l << 10)
  end
  return table.concat(out)
end

local greys = {}
local function dimmed(pal)
  if not greys[pal] then greys[pal] = grey(pal) end
  return greys[pal]
end

local function iconArt(t)
  if t.item then
    local tiles, pal = bag.icon(t.item)
    return tiles, pal, 4 -- 24 x 24 in the middle of its 32 x 32 cell
  end
  local sheet = G.lz(t.sheet and ART.sheet or ART.more)
  local at = (t.sheet or t.more) * 512
  return sheet:sub(at + 1, at + 512), G.rom(ART.iconPal, 32), 0
end

-- the game's Cube icon (the bag's), 32 x 32: tiles and colours
function T.cube()
  local tiles, pal = iconArt({ more = 0 })
  return tiles, pal
end

-- the arrow: only the rows with pixels (12 to 19 of its 32), cut out of tile rows 1 and 2 into one row of tiles
local arrow
local function arrowTiles()
  if not arrow then
    local sheet, out = G.lz(ART.sheet), {}
    local at = ARROW * 512
    for c = 0, 3 do
      local top, bottom = at + (4 + c) * 32, at + (8 + c) * 32
      out[#out + 1] = sheet:sub(top + 17, top + 32) .. sheet:sub(bottom + 1, bottom + 16)
    end
    arrow = table.concat(out)
  end
  return arrow
end

-- the bar itself: the rows of the game's map from the empty one above it to the gold line under it, with the
-- "SELECT Move" hint that the game writes into the bottom row left out
local bar
local function barPicture()
  if not bar then
    local m = G.lz(ART.map)
    local cells = {}
    for y = 14, 19 do
      for x = 0, 31 do
        local tile = string.unpack("<I2", m, (y * 32 + x) * 2 + 1) & 0x03FF
        if y == 19 then tile = 8 end
        cells[#cells + 1] = string.pack("<I2", tile)
      end
    end
    bar = { map = table.concat(cells), pal = G.lz(ART.pal) }
  end
  return gfx.tilemap{ tiles = G.lz(ART.tiles), map = bar.map, palette = bar.pal, stride = 32, width = 240, height = 48 }
end

-- open: the page whose icon is lit and under the arrow; battling: the BATTLE icon shows
function T.draw(open, battling)
  local obj = G.obj()
  local armPal = G.rom(ART.iconPal, 32)
  for _, t in ipairs(TABS) do
    if t.page ~= "battle" or battling then
      local tiles, pal, pad = iconArt(t)
      obj:add(tiles, t.page == open and pal or dimmed(pal), t.x + pad, 11 + pad, 32, 32)
      if t.page == open then obj:add(arrowTiles(), armPal, t.x, 0, 32, 8) end
    end
  end
  return { bar = barPicture(), obj = obj:image(240, 48) }
end

function T.load()
  barPicture()
  G.lz(ART.sheet)
  G.lz(ART.more)
end

return T
