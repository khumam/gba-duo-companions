-- The Town Map, drawn like the game's: art, the grid of places and the visit flags are read from the ROM, and the
-- player's head is placed by the game's own routine (see thumb.lua). Checked against the game's screen (NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local run = pack.require("thumb")
local C = pack.require("card")

local ART = R.TOWN_MAP
local COLS, ROWS, LAYER = 22, 15, 330
local NONE, HIDDEN = 0xC5, 0x7E -- the game never dots HIDDEN, and the pack does not name it
local SCRATCH = 0x0E000000

local M = {}

local grid
local function at(layer, x, y)
  if not grid then grid = mem.read(ART.grid, 2 * LAYER) end
  return grid:byte(layer * LAYER + y * COLS + x + 1)
end

-- The cell the player's head goes on, as the game works it out. Run again only when the player has moved.
local seen = {}
local function player()
  local sb1 = mem.u32(R.SB1_PTR)
  local key = mem.read(sb1, 0x30) .. mem.read(R.MAP_HEADER, 0x18)
  if key ~= seen.key then
    local over = {}
    local function point(at32, to)
      for i = 0, 3 do over[at32 + i] = to >> i * 8 & 0xFF end
    end
    point(ART.cursorPtr, SCRATCH)
    point(ART.regionMapPtr, SCRATCH + 0x100)
    local ran = pcall(run, ART.position, over)
    local x = (over[SCRATCH] or 0) | (over[SCRATCH + 1] or 0) << 8
    local y = (over[SCRATCH + 2] or 0) | (over[SCRATCH + 3] or 0) << 8
    local ok = ran and over[SCRATCH] ~= nil and x < COLS and y < ROWS
    seen = { key = key, x = ok and x or nil, y = ok and y or nil }
  end
  return seen.x, seen.y
end

local function placeName(section)
  if section == NONE or section == HIDDEN then return nil end
  return D.placeName(section)
end

-- The cell meant by a tap on the 2 x 2 block at (bx, by): a town first, then a dungeon, then a route.
function M.spot(bx, by)
  local best, bestRank
  for y = by, math.min(ROWS - 1, by + 1) do
    for x = bx, math.min(COLS - 1, bx + 1) do
      local a, b = at(0, x, y), at(1, x, y)
      local name = a ~= NONE and D.placeName(a)
      local route = name and name[1] == 0xCC and name[2] == 0xE3 -- "Ro(ute)"
      local rank = name and not route and 3 or b ~= NONE and b ~= HIDDEN and 2 or name and 1
      if rank and (not best or rank > bestRank) then best, bestRank = y * COLS + x, rank end
    end
  end
  return best
end

-- ---- the dim strips under the names (the game darkens them by 6/16) ----------------------------------------------

local function dimmed(raw)
  local out = {}
  for i = 0, #raw // 2 - 1 do
    local c = string.unpack("<I2", raw, i * 2 + 1)
    local r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
    r, g, b = r - r * 6 // 16, g - g * 6 // 16, b - b * 6 // 16
    out[#out + 1] = string.pack("<I2", r | g << 5 | b << 10)
  end
  return table.concat(out)
end

local palettes = {}
local function mapPalette()
  if not palettes.map then
    local raw = G.rom(ART.pal, 160)
    palettes.map = raw .. string.rep("\0", 96) .. dimmed(raw) -- banks 8.. are the dark copies
  end
  return palettes.map
end

local function dimPal(pal)
  if not palettes[pal] then palettes[pal] = dimmed(pal) end
  return palettes[pal]
end

-- names: { [1] = the town / route, [2] = the dungeon }; each darkens its own row (cells 3..17)
local function inStrip(names, x, y)
  return x >= 24 and x < 144 and (names[1] and y >= 16 and y < 32 or names[2] and y >= 32 and y < 48) or false
end

local maps = {}
local function mapBytes(names)
  local k = (names[1] and 1 or 0) + (names[2] and 2 or 0)
  local m = maps[k]
  if not m then
    m = G.lz(ART.map)
    -- the last cells of the screen are not in the packed map
    m = m .. string.pack("<I2I2I2I2I2I2I2I2", 2, 2, 2, 2, 2, 1, 0, 0)
    m = m:sub(1, 1200)
    for line = 1, 2 do
      if names[line] then
        for row = line * 2, line * 2 + 1 do
          local from = (row * 30 + 3) * 2
          local cells = {}
          for i = 0, 14 do
            cells[#cells + 1] = string.pack("<I2", string.unpack("<I2", m, from + i * 2 + 1) + 0x8000)
          end
          m = m:sub(1, from) .. table.concat(cells) .. m:sub(from + 31)
        end
      end
    end
    maps[k] = m
  end
  return m
end

-- An empty pixel shows the screen's first colour whatever its bank, so every bank gets that colour in place 0.
local frame
local function frameLayer()
  if not frame then
    local raw, banks = G.rom(ART.pal, 160), {}
    for bank = 0, 4 do banks[#banks + 1] = raw:sub(1, 2) .. raw:sub(bank * 32 + 3, bank * 32 + 32) end
    frame = { tiles = G.lz(ART.frameTiles), map = G.lz(ART.frameMap), palette = table.concat(banks) }
  end
  return gfx.tilemap{ tiles = frame.tiles, map = frame.map, palette = frame.palette, stride = 30, width = 240,
    height = 160, opaque = true }
end

-- ---- sprites --------------------------------------------------------------------------------------------------------

-- Adds one 8 x 8 tile at (x, y): the pixels under a name strip with the dark palette, the rest as they are.
local function tile8(obj, dark, names, tile, pal, x, y)
  local inside, outside, ins, outs = 0, 0, {}, {}
  for row = 0, 7 do
    local a, b = 0, 0
    local bits = string.unpack("<I4", tile, row * 4 + 1)
    for col = 0, 7 do
      local px = bits & (15 << col * 4)
      if inStrip(names, x + col, y + row) then a, inside = a | px, inside + 1 else b, outside = b | px, outside + 1 end
    end
    ins[#ins + 1], outs[#outs + 1] = string.pack("<I4", a), string.pack("<I4", b)
  end
  if outside > 0 then obj:add(table.concat(outs), pal, x, y, 8, 8) end
  if inside > 0 then dark:add(table.concat(ins), dimPal(pal), x, y, 8, 8) end
end

local function sprite16(obj, dark, names, tiles, pal, x, y)
  for i = 0, 3 do
    tile8(obj, dark, names, tiles:sub(i * 32 + 1, i * 32 + 32), pal, x + i % 2 * 8, y + i // 2 * 8)
  end
end

-- The head wears the colours chosen for the player, by the same lists as the card picture's.
local function headPalette(at32)
  return C.recolor(G.rom(at32, 32),
    { kind = 1, skin = D.var(0x5022), hair = D.var(0x5023), a = D.var(0x5024), b = D.var(0x5025) })
end

local function visited(section)
  local flag = mem.u16(ART.visitFlags + (section - 0x57) * 2)
  return flag ~= 0 and flag ~= 0xFFFF and D.flag(flag)
end

local function dots(obj, dark, names)
  local both, pal = G.lz(ART.dot), G.rom(ART.dotPal, 32)
  for y = 0, ROWS - 1 do
    for x = 0, COLS - 1 do
      local section = at(1, x, y)
      if section ~= NONE and section ~= HIDDEN then
        local under = at(0, x, y)
        local shift = under ~= NONE and under ~= 0x64 and 2 or 0
        local from = visited(section) and 32 or 0
        tile8(obj, dark, names, both:sub(from + 1, from + 32), pal, 8 * x + 32 + shift, 8 * y + 32 + shift)
      end
    end
  end
end

-- st: { spot = cell tapped (y * 22 + x), or nil for the player's own, frame = 0|1 }
function M.draw(st)
  local girl = mem.u8(mem.u32(R.SB2_PTR) + 0x08) == 1
  local hx, hy = player()

  local cx, cy = hx, hy
  if st.spot and st.spot >= 0 and st.spot < COLS * ROWS then cx, cy = st.spot % COLS, st.spot // COLS end

  local names = {}
  if cx then
    names[1], names[2] = placeName(at(0, cx, cy)), placeName(at(1, cx, cy))
  end

  local head, headDark, low, lowDark = G.obj(), G.obj(), G.obj(), G.obj()
  if cx then
    sprite16(head, headDark, names, G.lz(ART.cursor):sub(st.frame * 128 + 1, st.frame * 128 + 128),
      G.rom(ART.cursorPal, 32), 8 * cx + 28, 8 * cy + 28)
  end
  if hx then
    local icon = ART.icons[girl and 2 or 1]
    sprite16(head, headDark, names, G.lz(icon[1]), headPalette(icon[2]), 8 * hx + 28, 8 * hy + 28)
  end
  dots(low, lowDark, names)

  local sig = table.concat(names[1] or {}, ".") .. "|" .. table.concat(names[2] or {}, ".")
  local txt = G.picture("mapText", sig, 240, 160, G.bank{ [1] = 0x7FFF, [2] = 0x318C, [7] = 0x4BD2 },
    function(c)
      local key = R.KEYPAD + 34 * 32
      c:blit(144, 4, G.rom(key, 16) .. G.rom(key + 0x1F0, 16), 0, 1, 1, { [1] = 1, [2] = 2, [4] = 2 })
      c:text(152, 0, G.enc("Move"), "small", 1, 2)
      if names[1] then c:text(26, 18, names[1], "normal", 1, 2) end
      if names[2] then c:text(36, 34, names[2], "normal", 7, 2) end
    end)

  return {
    bg = frameLayer(),
    box = gfx.tilemap{ tiles = G.lz(ART.tiles), map = mapBytes(names), palette = mapPalette(), stride = 30,
      width = 240, height = 160 },
    dots = low:image(),
    dotsDim = lowDark:image(),
    obj = head:image(),
    objDim = headDark:image(),
    txt = txt,
    spot = cx and cy * COLS + cx,
  }
end

function M.load()
  for _, a in ipairs({ ART.tiles, ART.map, ART.frameTiles, ART.frameMap, ART.cursor, ART.dot }) do G.lz(a) end
  mapPalette()
  at(0, 0, 0)
end

return M
