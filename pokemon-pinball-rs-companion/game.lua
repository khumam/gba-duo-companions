-- Pokemon Pinball: Ruby & Sapphire: the extra wide view shows the rest of the table above and below the frame.
--
-- The table is 240 px wide (the frame's width) and 512 px tall. BG3 holds its whole picture: the map is in ROM and
-- the game keeps the tiles of every map row decompressed in EWRAM, streaming them into VRAM as the camera moves.
-- So the margins are painted straight from EWRAM, in direct 4bpp layers (see NOTES.md). Reads only; the app checks
-- every frame that this matches what the game drew and hides the margins when it doesn't.

local BUILDS = {
  BPPE = { main = 0x0200B0C0, maps = { [0] = 0x081C08E4, [1] = 0x0826EE10 } },  -- USA
  BPPP = { main = 0x0200B0C0, maps = { [0] = 0x08328D5C, [1] = 0x0840B484 } },  -- Europe (the RAM layout is the same)
}

local REG_BG3CNT = 0x0400000E
local VRAM_MAP = 0x06000000     -- BG3's screenblock (the first 32x32 entries)
local HUD_LOW, HUD_HIGH, HUD_TILES = 0x06002000, 0x06002800, 0x06004000
local UPPER, LOWER = 0x0200FBB0, 0x020030A0   -- tiles of map rows 0-31 and 32-55, 1 KB a row
local RING = 22                 -- tile slots in VRAM; map row r uses slot (r + 10) % 22
-- Rows of the map each layer draws; each run sits in one EWRAM block and uses consecutive slots. The top run (the
-- board's name banner and the rails under it) needs a fourth layer; apps before game.wideLayers have three.
local RUNS = { { 12, 32 }, { 32, 34 }, { 34, 56 } }
local TOP_RUN = { 0, 12 }

local function rowTiles(r)
  if r < 32 then return UPPER + r * 0x400 end
  return LOWER + (r - 32) * 0x400
end

-- The BG3 map is the board's own only while the table is on screen (not in menus, the Pokedex or bonus stages).
local function onTable(build)
  if mem.u8(build.main + 2) ~= 2 then return nil end
  if mem.u16(REG_BG3CNT) ~= 0x804B then return nil end
  local map = build.maps[mem.u8(build.main + 4)]
  if not map then return nil end
  for _, row in ipairs({ 3, 9, 15, 21, 27 }) do
    for col = 4, 28, 6 do
      local off = (row * 32 + col) * 2
      if mem.u16(VRAM_MAP + off) ~= mem.u16(map + off) then return nil end
    end
  end
  return map
end

function wide(view)
  if not game.wideTileGrid then return nil end
  local build = BUILDS[game.code]
  if not build then return nil end
  local map = onTable(build)
  if not map then return nil end

  local layers = {}
  local function add(run)
    local first, last = run[1], run[2]
    local slot = (first + 10) % RING
    layers[#layers + 1] = {
      tileSize = 8,
      grid = map + first * 64,
      stride = 32, gridW = 32, gridH = last - first,
      tiles = rowTiles(first) - slot * 0x400,
      dy = -first * 8,
    }
  end
  for _, run in ipairs(RUNS) do add(run) end
  local top = 96
  if (game.wideLayers or 3) >= 4 then
    add(TOP_RUN)
    top = 0
  end

  -- the game's own scroll copies: the camera plus the tilt shake
  local x, y = mem.u16(build.main + 0x2F4), mem.u16(build.main + 0x2F6)
  local hudY = mem.u16(build.main + 0x2EA)
  -- The score bar lies over the frame's bottom edge: leave it out of the app's seam check.
  local hudScroll = (hudY + 272) % 512
  return {
    x = x, y = y,
    palette = 0x05000000,
    -- the camera also pans 16 px sideways: the table is 256 px wide, the frame 240
    bounds = { x = 0, y = top, w = 256, h = 448 - top },
    layers = layers,
    seamMask = {
      map = hudScroll >= 256 and HUD_HIGH or HUD_LOW,
      tiles = HUD_TILES,
      scrollX = mem.u16(build.main + 0x2E8),
      scrollY = hudScroll % 256,
    },
  }
end
