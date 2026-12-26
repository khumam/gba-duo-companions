-- The POKéNAV's Hoenn map (full view), drawn like the game's. Art: pret/pokeemerald graphics/pokenav/region_map,
-- addresses found in the ROM and checked against the game's screen.

local G = pack.require("gfx")
local W = pack.require("window")

-- The map is an 8bpp affine background with colours 112..143: drawn as two 16-colour layers.
local MAP_TILES, MAP_MAP, MAP_PAL = 0x0859F77C, 0x085A04E0, 0x0859F73C
local FOOT_TILES, FOOT_MAP, FOOT_PAL = 0x08DC7B80, 0x08DC7D84, 0x0860EA4C
local TITLE_TILES, TITLE_PAL = 0x08DC87F8, 0x08DC7AC0
local CURSOR_TILES, CURSOR_PAL = 0x0859F60C, 0x0859F5EC
local ICONS = { [0] = { 0x085A084C, 0x085A082C }, [1] = { 0x085A08EC, 0x085A08CC } }
local GRID, ENTRIES = 0x085A096C, 0x085A147C
local COLS, ROWS, NONE = 28, 15, 213

local SB1_PTR, SB2_PTR, MAP_HEADER = 0x03005D8C, 0x03005D90, 0x02037318
local FLAGS = 0x1270
-- places the game keeps off the map until it has shown them to the player
local HIDDEN = { [58] = 0x8A8, [73] = 0x8A9 }
local OUTDOORS = { [1] = true, [2] = true, [3] = true, [5] = true, [6] = true }

local M = {}

local layers
local function build()
  local tiles, map = G.lz(MAP_TILES), G.lz(MAP_MAP)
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

local function shown(sb1, sec)
  return sec < NONE and (not HIDDEN[sec] or flag(sb1, HIDDEN[sec]))
end

-- The section the player is in and the grid cell their head goes on, as the game works it out.
local function player(sb1)
  local sec = mem.u8(MAP_HEADER + 0x14)
  if sec >= NONE then return nil end
  local x, y, w, h = entry(sec)
  if x >= COLS or y >= ROWS then return nil end
  if OUTDOORS[mem.u8(MAP_HEADER + 0x17)] then
    local layout = mem.u32(MAP_HEADER)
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

local function footer()
  local map = G.lz(FOOT_MAP)
  return gfx.tilemap{ tiles = G.lz(FOOT_TILES), map = string.rep("\0", 18 * 64) .. map:sub(22 * 64 + 1, 24 * 64),
    palette = G.rom(FOOT_PAL, 32), stride = 32, width = 240, height = 160 }
end

-- st: { spot = section tapped, or nil for the player's own, frame = 0|1 }
function M.draw(st)
  if not layers then build() end
  local sb1 = mem.u32(SB1_PTR)
  local girl = mem.u8(mem.u32(SB2_PTR) + 0x08) == 1 and 1 or 0
  local pal = G.rom(MAP_PAL, 64)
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
  local title, titlePal = G.lz(TITLE_TILES), G.rom(TITLE_PAL, 32)
  obj:add(title:sub(1, 32 * 32), titlePal, 128, 0, 64, 32)
  obj:add(title:sub(32 * 32 + 1, 64 * 32), titlePal, 184, 0, 64, 32)
  if cx then
    obj:add(G.lz(CURSOR_TILES):sub(st.frame * 128 + 1, st.frame * 128 + 128), G.rom(CURSOR_PAL, 32),
      8 * cx + 4, 8 * cy + 12, 16, 16)
  end
  if hx then
    local icon = ICONS[girl]
    obj:add(G.rom(icon[1], 128), G.rom(icon[2], 32), 8 * hx + 4, 8 * hy + 12, 16, 16)
  end
  out.win = obj:image()

  -- the name box, bottom right
  local name
  if sec and shown(sb1, sec) then
    local _, _, _, _, at = entry(sec)
    name = G.str(at, 24)
  end
  if name then
    out.txt = G.picture("mapName", table.concat(name, ".") .. "|" .. W.frameType(), 240, 160,
      W.palette("#000000", "#d6d6d6"), function(c)
        W.frame(c, 16, 15, 14, 4)
        W.text(c, 136, 129, name, "narrow")
      end)
  end
  out.spot = sec
  return out
end

function M.load()
  entries, grid = mem.read(ENTRIES, NONE * 8), mem.read(GRID, COLS * ROWS)
  for _, a in ipairs({ MAP_TILES, MAP_MAP, FOOT_TILES, FOOT_MAP, TITLE_TILES, CURSOR_TILES }) do G.lz(a) end
  build()
end

-- may the map be tapped on this section?
function M.has(sec)
  return shown(mem.u32(SB1_PTR), sec)
end

return M
