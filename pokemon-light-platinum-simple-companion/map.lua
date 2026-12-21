-- The POKéNAV's Hoenn map (full view), drawn like the game's, with the game's own art.

local R = pack.require("rom")
local G = pack.require("gfx")
local W = pack.require("window")

-- The map is an 8bpp affine background with colours 112..143: drawn as two 16-colour layers.
local COLS, ROWS, NONE = 28, 15, 88
local FLAGS = 0x1220
-- places the game keeps off the map until it has shown them to the player: the Battle Tower and Southern Island
local HIDDEN = { [58] = 0x848, [73] = 0x849 }
local OUTDOORS = { [1] = true, [2] = true, [3] = true, [5] = true, [6] = true }

local M = {}

local layers
local function build()
  local tiles, map = G.lz(R.MAP_TILES), G.lz(R.MAP_MAP)
  local a, b = G.canvas(240, 160), G.canvas(240, 160)
  local done = {}
  for ty = 0, 19 do
    for tx = 0, 29 do
      local t = map:byte(ty * 64 + tx + 1)
      local pair = done[t]
      if not pair then
        local lo, hi = {}, {}
        local px = { tiles:byte(t * 64 + 1, t * 64 + 64) }
        for i = 1, 32 do
          local p, q = px[i * 2 - 1], px[i * 2]
          local pl = (p >= 112 and p < 128) and p - 112 or 0
          local ql = (q >= 112 and q < 128) and q - 112 or 0
          local ph = (p >= 128 and p < 144) and p - 128 or 0
          local qh = (q >= 128 and q < 144) and q - 128 or 0
          lo[i], hi[i] = pl | (ql << 4), ph | (qh << 4)
        end
        pair = { string.char(table.unpack(lo)), string.char(table.unpack(hi)) }
        done[t] = pair
      end
      a:tile(tx, ty, pair[1])
      b:tile(tx, ty, pair[2])
    end
  end
  layers = { a:bytes(), b:bytes() }
end

local function u32(s, at)
  return string.unpack("<I4", s, at + 1)
end

local entries, grid
local function entry(sec)
  local x, y, w, h = entries:byte(sec * 8 + 1, sec * 8 + 4)
  return x, y, math.max(1, w), math.max(1, h), u32(entries, sec * 8 + 4)
end

local function flag(sb1, id)
  return (mem.u8(sb1 + FLAGS + id // 8) >> (id % 8)) & 1 == 1
end

-- A place's name without the game's control code (0xFC and its argument), which the town names carry.
local function placeName(at)
  local raw, out = G.str(at, 24), {}
  local i = 1
  while i <= #raw do
    if raw[i] == 0xFC then i = i + 2
    else out[#out + 1], i = raw[i], i + 1 end
  end
  return out
end

local function shown(sb1, sec)
  return sec < NONE and (not HIDDEN[sec] or flag(sb1, HIDDEN[sec]))
end

-- The section the player is in and the grid cell their head goes on, as the game works it out.
local function player(sb1)
  local sec = mem.u8(R.MAP_HEADER + 0x14)
  if sec >= NONE then return nil end
  local x, y, w, h = entry(sec)
  if x >= COLS or y >= ROWS then return nil end
  if OUTDOORS[mem.u8(R.MAP_HEADER + 0x17)] then
    local layout = mem.u32(R.MAP_HEADER)
    if layout >= 0x08000000 and layout < 0x0A000000 then
      local mw, mh = mem.u32(layout), mem.u32(layout + 4)
      local px, py = mem.u16(sb1), mem.u16(sb1 + 2)
      x = x + math.min(w - 1, px // math.max(1, mw // w))
      y = y + math.min(h - 1, py // math.max(1, mh // h))
    end
  end
  return sec, x, y
end

-- The first cell of a section on the map.
local function cellOf(sec)
  local at = grid:find(string.char(sec), 1, true)
  if at then return (at - 1) % COLS, (at - 1) // COLS end
end

-- the bar along the bottom: rows 22 and 23 of its map (the game scrolls that layer 32 pixels), shown on rows 18 and 19
local footTiles, footMap
local function footer()
  if not footMap then
    -- the rows above must show nothing: they name a blank tile put after the sheet's own
    local tiles = G.lz(R.FOOT_TILES)
    local blank = string.pack("<I2", #tiles // 32)
    footTiles = tiles .. string.rep("\0", 32)
    footMap = string.rep(blank, 18 * 32)
    -- the words beside the two buttons are cells the game writes over the bar (the letters are in the sheet)
    local rom = G.lz(R.FOOT_MAP)
    for row, words in ipairs({
      { 0x1080, 0x1081, 0x1082, 0x101E, 0x101E, 0x101F, 0x101D, 0x1086, 0x1087, 0x1088, 0x1089, 0x108A, 0x101E, 0x101E,
        0x101E },
      { 0x1083, 0x1084, 0x1085, 0x1000, 0x1000, 0x102E, 0x102F, 0x108B, 0x108C, 0x108D, 0x108E, 0x108F, 0x1000, 0x1000,
        0x1000 } }) do
      local line = rom:sub((21 + row) * 64 + 1, (22 + row) * 64)
      local cells = {}
      for _, cell in ipairs(words) do cells[#cells + 1] = string.pack("<I2", cell) end
      footMap = footMap .. line:sub(1, 4) .. table.concat(cells) .. line:sub(5 + #words * 2)
    end
  end
  local none = string.rep("\0", 32)
  return gfx.tilemap{ tiles = footTiles, map = footMap,
    palette = none .. G.rom(R.FOOT_PAL, 32) .. none .. G.rom(R.FOOT_PAL2, 32), stride = 32, width = 240, height = 160 }
end

-- st: { spot = section tapped, or nil for the player's own, frame = 0|1 }
function M.draw(st)
  if not layers then build() end
  local sb1 = R.SB1
  local girl = mem.u8(R.SB2 + 0x08) == 1
  local pal = G.rom(R.MAP_PAL, 64)
  local out = {
    bg = gfx.decode{ tiles = layers[1], palette = pal:sub(1, 32), width = 240, height = 160 },
    box = gfx.decode{ tiles = layers[2], palette = pal:sub(33, 64), width = 240, height = 160 },
    obj = footer(),
  }

  local here, hx, hy = player(sb1)
  local sec, cx, cy = st.spot, nil, nil
  if sec and sec ~= here and shown(sb1, sec) then cx, cy = cellOf(sec) end
  if not cx then sec, cx, cy = here, hx, hy end

  local obj = G.obj()
  local title, titlePal = G.lz(R.TITLE_TILES), G.rom(R.TITLE_PAL, 32)
  obj:add(title:sub(1, 32 * 32), titlePal, 120, 1, 64, 32)
  obj:add(title:sub(32 * 32 + 1, 64 * 32), titlePal, 184, 1, 64, 32)
  if cx then
    obj:add(G.lz(R.MAP_CURSOR):sub(st.frame * 128 + 1, st.frame * 128 + 128), G.rom(R.MAP_CURSOR_PAL, 32),
      8 * cx + 4, 8 * cy + 12, 16, 16)
  end
  if hx then
    obj:add(G.rom(girl and R.HEAD_GIRL or R.HEAD_BOY, 128), G.rom(girl and R.HEAD_GIRL_PAL or R.HEAD_BOY_PAL, 32),
      8 * hx + 4, 8 * hy + 12, 16, 16)
  end
  out.win = obj:image()

  -- the name box, bottom right
  local name
  if sec and shown(sb1, sec) then
    local _, _, _, _, at = entry(sec)
    name = placeName(at)
  end
  if name then
    out.txt = G.picture("mapName", table.concat(name, ".") .. "|" .. W.frameType(), 240, 160, W.palette(), function(c)
      W.frame(c, 13, 15, 17, 4)
      W.text(c, 112, 128, name, "narrow")
    end)
  end
  out.spot = sec
  return out
end

function M.load()
  entries, grid = mem.read(R.REGION_ENTRIES, NONE * 8), mem.read(R.REGION_GRID, COLS * ROWS)
  for _, a in ipairs({ R.MAP_TILES, R.MAP_MAP, R.FOOT_TILES, R.FOOT_MAP, R.TITLE_TILES, R.MAP_CURSOR }) do G.lz(a) end
  build()
end

-- may the map be tapped on this section?
function M.has(sec)
  return shown(R.SB1, sec)
end

return M
