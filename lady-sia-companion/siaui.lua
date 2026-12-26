-- Lady Sia's own look, drawn from the player's ROM at run time (no game art shipped):
--   font:  the game's 8 x 16 dialogue font, raw 4bpp in ROM, ASCII order from ' ', 64 bytes a glyph starting at
--          0x083DC338 (16 rows of 4 bytes: the top 8 x 8 tile, then the bottom one). Slots: 1 outline, 4 fill,
--          5 highlight, 2 shade, 3 / 6 / 7 accents
--   frame: the double gold line around the dialogue portraits: corner, top edge and left edge tiles of the framed
--          portrait at 0x080D1E74 (the game's RLE, decoded with world.lua's decompress), flipped for the other sides
--   colours: Sia's own sprite palette, sampled from a save state (the game builds its palettes at run time, so they
--          are not stored as such in the ROM)
-- Both drawings use gfx.tilemap with byte-string tiles and palettes (GBA Duo 1.0.5+); on older apps they return nil
-- and the stylesheet's plain look takes over.
local M = {}

local FONT = 0x083DC338
local PORTRAIT = 0x080D1E74
local W, H = 30, 26                       -- the backdrop in 8 x 8 tiles: 240 x 208 GBA px = the 538 x 468 dp screen

local function bgr(hex)
  local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
  local c = (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10)
  return string.char(c & 0xFF, c >> 8)
end
local function palette(list)
  local t = {}
  for i = 1, 16 do t[i] = bgr(list[i] or "#000000") end
  return table.concat(t)
end
-- Sia's sprite palette (OBJ bank 0 in the save state): 1 gold, 3 orange, 4 warm brown, 5 royal navy, 7 deep navy.
-- The frame tiles use its slots 1 (gold) and 7 (deep navy).
local SIA = { "#000000", "#e8c818", "#506068", "#e88018", "#c87840", "#202888", "#e8a890", "#081058",
              "#782000", "#009020", "#e8c8c0", "#5090e0", "#505888", "#e8e8e8", "#9080a0", "#000000" }
-- text palettes in Sia's colours, by the font's slots: 1 outline, 2 shade, 3 accent, 4 fill, 5 highlight, 6, 7
local GOLD   = { "#000000", "#100820", "#a06018", "#e88018", "#e8c818", "#f8f0a0", "#f8d878", "#c88020" }
local DIM    = { "#000000", "#0c0818", "#6a5838", "#8a6a40", "#a8946a", "#d0c4a8", "#b8a888", "#806a48" }
local BRIGHT = { "#000000", "#100820", "#c08030", "#f8a040", "#f8e060", "#ffffff", "#f8f0c0", "#e0a040" }
M.PAL = { frame = palette(SIA), gold = palette(GOLD), dim = palette(DIM), bright = palette(BRIGHT) }

local function le(n) return string.char(n & 0xFF, (n >> 8) & 0xFF) end

-- ---- text in the game's font -----------------------------------------------------------------------------------
local glyphs = {}           -- char code -> 64 bytes
local function glyph(c)
  if c < 32 or c > 127 then c = 63 end   -- '?'
  local g = glyphs[c]
  if not g then
    local ok, s = pcall(mem.read, FONT + (c - 32) * 64, 64)
    g = (ok and type(s) == "string" and #s == 64) and s or string.rep("\0", 64)
    glyphs[c] = g
  end
  return g
end

local textCache, textN = {}, 0
-- returns image key, width in GBA px (8 a character), or nil
function M.text(str, pal)
  str = tostring(str or "")
  if #str > 30 then str = str:sub(1, 29) .. "~" end
  if #str == 0 then return nil, 0 end
  pal = pal or "gold"
  local key = pal .. "|" .. str
  -- 0.9.1: keep the drawing, not the picture: the app drops its oldest pictures (96 at most) whether or not they are
  -- on screen, so a picture kept from an earlier update can be gone. Asking again costs little when it's still there.
  local hit = textCache[key]
  if hit then
    local ok, img = pcall(gfx.tilemap, hit.spec)
    if ok and type(img) == "string" then return img, hit.w end
    return nil, 0
  end
  local tiles, top, bottom, slot = { string.rep("\0", 32) }, {}, {}, {}
  for i = 1, #str do
    local c = str:byte(i)
    if not slot[c] then
      local g = glyph(c)
      tiles[#tiles + 1] = g:sub(1, 32)
      tiles[#tiles + 1] = g:sub(33, 64)
      slot[c] = #tiles - 2                -- the top half's tile index (0 is the blank tile)
    end
    top[i] = le(slot[c])
    bottom[i] = le(slot[c] + 1)
  end
  local n = #str
  local spec = { width = n * 8, height = 16, scale = 1, palette = M.PAL[pal], stride = n,
    layers = { { tiles = table.concat(tiles), map = table.concat(top) .. table.concat(bottom), stride = n } } }
  local ok, img = pcall(gfx.tilemap, spec)
  if not ok or type(img) ~= "string" then return nil, 0 end
  if textN > 48 then textCache, textN = {}, 0 end
  textCache[key] = { spec = spec, w = n * 8 }
  textN = textN + 1
  return img, n * 8
end

-- ---- the double gold frame ---------------------------------------------------------------------------------------
-- boxes in tiles: { x0, y0, x1, y1 } (inclusive)
M.BOXES = { { 0, 0, 29, 3 }, { 0, 6, 29, 25 } }      -- header, content window

local backdrop   -- the drawing (false: it can't be made); asked for again every update, as text above
function M.backdrop(world)
  if backdrop ~= nil then
    if not backdrop then return nil end
    local ok, img = pcall(gfx.tilemap, backdrop)
    return (ok and type(img) == "string") and img or nil
  end
  backdrop = false
  if not world or not world.decompress then return nil end
  local ok, raw = pcall(world.decompress, PORTRAIT)
  if not ok or type(raw) ~= "string" or #raw < 64 * 32 then return nil end
  -- 0 blank, 1 corner (portrait tile 0), 2 top edge (tile 1), 3 left edge (tile 8)
  local tiles = string.rep("\0", 32) .. raw:sub(1, 32) .. raw:sub(33, 64) .. raw:sub(8 * 32 + 1, 9 * 32)
  local HF, VF = 1024, 2048
  local map = {}
  for i = 1, W * H do map[i] = 0 end
  local function put(x, y, e) map[y * W + x + 1] = e end
  for _, b in ipairs(M.BOXES) do
    local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
    for x = x0 + 1, x1 - 1 do put(x, y0, 2); put(x, y1, 2 + VF) end
    for y = y0 + 1, y1 - 1 do put(x0, y, 3); put(x1, y, 3 + HF) end
    put(x0, y0, 1); put(x1, y0, 1 + HF); put(x0, y1, 1 + VF); put(x1, y1, 1 + HF + VF)
  end
  local m = {}
  for i, e in ipairs(map) do m[i] = le(e) end
  local spec = { width = W * 8, height = H * 8, scale = 1, palette = M.PAL.frame, stride = W,
    layers = { { tiles = tiles, map = table.concat(m), stride = W } } }
  local ok2, img = pcall(gfx.tilemap, spec)
  if ok2 and type(img) == "string" then backdrop = spec;return img end
  return nil
end

return M
