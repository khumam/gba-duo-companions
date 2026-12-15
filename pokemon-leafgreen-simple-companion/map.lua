-- The Town Map, drawn like the game's: Kanto, or the Sevii Islands the player is on. Art and the grid of places
-- are read from the ROM; checked against the game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

local ART = R.TOWN_MAP
local COLS, ROWS, LAYER, REGION = 22, 15, 330, 660
local NONE, CERULEAN_CAVE = 0xC5, 0x8D
local OUTDOORS = { [1] = true, [2] = true, [3] = true, [5] = true, [6] = true }
-- the machine's sides: these 16 colours are not stored in the ROM as they are, so they are kept here
local SIDE_PAL = string.pack("<I2I2I2I2I2I2I2I2I2I2I2I2I2I2I2I2", 0x71C2, 0x150F, 0x1534, 0x159A, 0x16FC, 0x1235,
  0x1646, 0x1709, 0x16B9, 0x741D, 0x741D, 0x4A52, 0x6F5A, 0x20E7, 0x318C, 0x7FFF)

local M = {}

local function town(sec)
  return (sec >= 0x58 and sec <= 0x62) or (sec >= 0x8F and sec <= 0x97)
end

local grid
local function at(region, layer, x, y)
  return grid:byte(region * REGION + layer * LAYER + y * COLS + x + 1)
end

-- where each section is: its region and the box around its cells
local places
local function index()
  grid = mem.read(R.REGION_GRID, 4 * REGION)
  places = {}
  for region = 0, 3 do
    for layer = 0, 1 do
      local found = {}
      for y = 0, ROWS - 1 do
        for x = 0, COLS - 1 do
          local sec = at(region, layer, x, y)
          if sec ~= NONE and not places[sec] then
            local b = found[sec]
            if not b then
              found[sec] = { region = region, x0 = x, y0 = y, x1 = x, y1 = y }
            else
              b.x0, b.x1, b.y1 = math.min(b.x0, x), math.max(b.x1, x), y
            end
          end
        end
      end
      for sec, b in pairs(found) do places[sec] = b end
    end
  end
end

-- The cell the player's head goes on, as the game works it out: routes move along with the player.
local function player(sb1)
  local sec = mem.u8(R.MAP_HEADER + 0x14)
  local b = places[sec]
  if not b then return nil end
  local x, y = b.x0, b.y0
  if OUTDOORS[mem.u8(R.MAP_HEADER + 0x17)] then
    local layout = mem.u32(R.MAP_HEADER)
    if layout >= 0x08000000 and layout < 0x0A000000 then
      local w, h = b.x1 - b.x0 + 1, b.y1 - b.y0 + 1
      local mw, mh = mem.u32(layout), mem.u32(layout + 4)
      x = x + math.min(w - 1, mem.u16(sb1) // math.max(1, mw // w))
      y = y + math.min(h - 1, mem.u16(sb1 + 2) // math.max(1, mh // h))
    end
  end
  return b.region, x, y
end

-- The cell meant by a tap on the 2 x 2 block at (bx, by): a town first, then a dungeon, then a route.
function M.spot(bx, by)
  if not places then index() end
  local region = M.region or 0
  local best, bestRank
  for y = by, math.min(ROWS - 1, by + 1) do
    for x = bx, math.min(COLS - 1, bx + 1) do
      local a, b = at(region, 0, x, y), at(region, 1, x, y)
      local rank = town(a) and 3 or b ~= NONE and b ~= CERULEAN_CAVE and 2 or a ~= NONE and 1
      if rank and (not best or rank > bestRank) then best, bestRank = y * COLS + x, rank end
    end
  end
  return best
end

local palettes = {}
local function mapPalette()
  if not palettes.map then
    local raw = G.rom(ART.pal, 128)
    local dim = {}
    for i = 0, 63 do
      local c = string.unpack("<I2", raw, i * 2 + 1)
      local r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
      r, g, b = r - r * 6 // 16, g - g * 6 // 16, b - b * 6 // 16
      dim[#dim + 1] = string.pack("<I2", r | g << 5 | b << 10)
    end
    palettes.map = raw .. table.concat(dim)
  end
  return palettes.map
end

-- The game darkens a strip behind each name: here the tiles under it use a darker copy of their colours.
local maps = {}
local function mapBytes(region, names)
  local k = region * 4 + names
  local m = maps[k]
  if not m then
    m = G.lz(ART.maps[region + 1])
    for line = 1, names do
      for row = line * 2, line * 2 + 1 do
        local from = (row * 30 + 3) * 2
        local cells = {}
        for i = 0, 14 do
          cells[#cells + 1] = string.pack("<I2", string.unpack("<I2", m, from + i * 2 + 1) + 0x4000)
        end
        m = m:sub(1, from) .. table.concat(cells) .. m:sub(from + 31)
      end
    end
    maps[k] = m
  end
  return m
end

local frame
local function frameLayer()
  if not frame then
    frame = { tiles = G.lz(ART.frameTiles), map = G.lz(ART.frameMap), palette = G.rom(ART.pal, 64) .. SIDE_PAL }
  end
  return gfx.tilemap{ tiles = frame.tiles, map = frame.map, palette = frame.palette, stride = 30, width = 240,
    height = 160, opaque = true }
end

local function dots(obj, region)
  local tile, pal = G.lz(ART.dot):sub(1, 32), G.rom(ART.dotPal, 32)
  for y = 0, ROWS - 1 do
    for x = 0, COLS - 1 do
      local sec = at(region, 1, x, y)
      if sec ~= NONE and sec ~= CERULEAN_CAVE then
        local shift = town(at(region, 0, x, y)) and 2 or 0
        obj:add(tile, pal, 8 * x + 32 + shift, 8 * y + 32 + shift, 8, 8)
      end
    end
  end
end

-- st: { spot = cell tapped (y * 22 + x), or nil for the player's own, frame = 0|1 }
function M.draw(st)
  if not places then index() end
  local sb1 = mem.u32(R.SB1_PTR)
  local girl = mem.u8(mem.u32(R.SB2_PTR) + 0x08) == 1 and 1 or 0
  local here, hx, hy = player(sb1)
  local region = here or 0
  M.region = region

  local cx, cy = hx, hy
  if st.spot and st.spot >= 0 and st.spot < COLS * ROWS then cx, cy = st.spot % COLS, st.spot // COLS end

  local names = {}
  if cx then
    local a, b = at(region, 0, cx, cy), at(region, 1, cx, cy)
    if a ~= NONE then names[#names + 1] = D.placeName(a) end
    if b ~= NONE and b ~= CERULEAN_CAVE then names[#names + 1] = D.placeName(b) end
  end

  local obj = G.obj()
  if cx then
    obj:add(G.lz(ART.cursor):sub(st.frame * 128 + 1, st.frame * 128 + 128), G.rom(ART.cursorPal, 32), 8 * cx + 28,
      8 * cy + 28, 16, 16)
  end
  if hx then
    obj:add(G.lz(ART.icons[girl + 1]), G.rom(ART.iconPal, 32), 8 * hx + 28, 8 * hy + 28, 16, 16)
  end
  dots(obj, region)

  local sig = {}
  for _, name in ipairs(names) do sig[#sig + 1] = table.concat(name, ".") end
  local txt = G.picture("mapText", table.concat(sig, "|"), 240, 160, G.bank{ [1] = 0x7FFF, [2] = 0x318C },
    function(c)
      local key = R.KEYPAD + 34 * 32
      c:blit(144, 4, G.rom(key, 16) .. G.rom(key + 0x1F0, 16), 0, 1, 1, { [1] = 1, [2] = 2, [4] = 2 })
      c:text(152, 0, G.enc("MOVE"), "small", 1, 2)
      for i, name in ipairs(names) do c:text(26, 2 + i * 16, name, "normal", 1, 2) end
    end)

  return {
    bg = frameLayer(),
    box = gfx.tilemap{ tiles = G.lz(ART.tiles), map = mapBytes(region, #names), palette = mapPalette(), stride = 30,
      width = 240, height = 160 },
    obj = obj:image(),
    txt = txt,
    spot = cx and cy * COLS + cx,
  }
end

function M.load()
  index()
  for _, a in ipairs({ ART.tiles, ART.maps[1], ART.frameTiles, ART.frameMap, ART.cursor, ART.dot }) do G.lz(a) end
  mapPalette()
end

return M
