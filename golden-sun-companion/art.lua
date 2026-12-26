-- art.lua: draws with the game's own menu window and font, read from the player's ROM while the pack runs. Nothing of
-- that art ships with the pack. One 256-tile set holds it all (tile N is character N; 0x10-0x1A are the window frame,
-- 0x01-0x04 the element orbs). Same file in Golden Sun and The Lost Age.

local A = {}

local spack, sunpack = string.pack, string.unpack
local max, min = math.max, math.min

-- ---- where the set is ----------------------------------------------------------------------------------------------
local FRAME_TOP = "\xBB\xBB\xBB\xBB\x11\x11\x11\x11\xCC\xCC\xCC\xCC" -- tile 0x11, its first three lines

local function romAddress(a) return a >= 0x08000000 and a < 0x0A000000 end
local function isSet(base) return romAddress(base) and mem.read(base + 0x11 * 32, 12) == FRAME_TOP end

local function findSet()
  if mem.read(0x080000AC, 4) == "AGFE" then
    return isSet(0x08682010) and 0x08682010 or nil
  end
  -- Golden Sun: entry 0x13 of the resource table. The table's address is the literal after the game's getter
  -- (ldr r3,[pc,#4]; lsls r0,r0,#2; ldr r0,[r3,r0]; bx lr), so other regions of the same build are found too.
  local code = mem.read(0x08002000, 0x2000)
  local at = code:find("\x01\x4B\x80\x00\x18\x58\x70\x47", 1, true)
  if not at then return nil end
  local list = sunpack("<I4", code, at + 8)
  if not romAddress(list) then return nil end
  local base = mem.u32(list + 0x13 * 4)
  return isSet(base) and base or nil
end

local SET = findSet()
A.ok = SET ~= nil

-- ---- colours --------------------------------------------------------------------------------------------------------
-- The window's 16 colours as the game shows them (the ROM's template has placeholders where the game writes the
-- window colour). Index 2, unused by the frame and the font, is our copy of the selection bar's blue.
local function palette(colors) -- a list from colour 0 up
  local out = {}
  for i = 1, 16 do out[i] = spack("<I2", colors[i] or 0) end
  return table.concat(out)
end

local C = { white = 1, sel = 2, black = 3, fill = 4, dim = 12, red = 13, yellow = 14, blue = 15 }
A.C = C
local PAL = palette({ 0, 0x7FFF, 0x6AA9, 0x0000, 0x4580, 0x3960, 0x3140, 0x2920, 0x4DA1, 0x55C1, 0x5E01, 0x294A,
                      0x5294, 0x001F, 0x03FF, 0x7C00 })
local ORB_PAL = palette({ 0, 0, 0x001F, 0x01DF, 0x03FF, 0x03E0, 0x1DC7, 0x7FE0, 0x7C00, 0x59DC, 0x3ADF, 0x01D6,
                          0x000E, 0x1CE7, 0x4580, 0x7FFF })
local MARK_PAL = palette({ 0, 0x23E8, 0, 0 })
local HAND_PAL = palette({ 0, 0, 0x001F, 0x01DF, 0x03FF, 0x03E0, 0x1DC7, 0x7FE0, 0x7C00, 0x59DC, 0x3ADF, 0x01D6,
                           0x000E, 0x1CE7, 0x4E73, 0x7FFF })

-- the menu's pointing hand (16 x 16 object tiles, not compressed); nil where it is not at a known place
local HAND_ROW = "\x00\x00\x00\x00\x00\x00\x11\x11\x00\x10\xEE\xE1\x00\xE1\xFF\xEF"
local HAND = mem.read(0x080000AC, 4) == "AGFE" and 0x080597F8 or 0x080310A4
if mem.read(HAND, 16) ~= HAND_ROW then HAND = nil end

-- ---- tiles and glyphs -----------------------------------------------------------------------------------------------
local tiles = {}
local function tile(n)
  local t = tiles[n]
  if not t then
    local data = SET and mem.read(SET + n * 32, 32) or string.rep("\0", 32)
    t = { sunpack("<I4I4I4I4I4I4I4I4", data) }
    t[9] = nil
    tiles[n] = t
  end
  return t
end

-- advance of the characters whose width is not their rightmost ink (the game's width table)
local WIDTH = { [" "] = 5, ["!"] = 4, ["$"] = 8, ["*"] = 5, [","] = 4, ["."] = 4, ["1"] = 7, [":"] = 5, [";"] = 5,
                ["<"] = 5, ["="] = 6, ["^"] = 6, ["|"] = 4 }

local glyphs = {}
local function glyph(code)
  local g = glyphs[code]
  if g then return g end
  local words = tile(code)
  g = {}
  local right = 0
  for r = 1, 8 do
    local v, mask, ink = words[r], 0, 0
    for x = 0, 7 do
      local n = (v >> (4 * x)) & 15
      if n == 1 or n == 3 then
        mask = mask | (15 << (4 * x))
        if n == 1 then ink = ink | (15 << (4 * x)) end
        right = max(right, x + 1)
      end
    end
    g[2 * r - 1], g[2 * r] = mask, ink
    g[16 + r] = v & mask
  end
  g.w = WIDTH[string.char(code)] or (right > 0 and right or 5)
  glyphs[code] = g
  return g
end

local function clean(s) return (tostring(s):gsub("\xC3\x97", "x"):gsub("[\x80-\xFF]+", "-")) end

function A.width(s)
  local n = 0
  for i = 1, #s do n = n + glyph(s:byte(i)).w end
  return n
end

-- [s] cut with ".." so that it fits [w] pixels
function A.fit(s, w)
  s = clean(s)
  if A.width(s) <= w then return s end
  local room = w - A.width("..")
  local used, i = 0, 0
  while i < #s do
    local gw = glyph(s:byte(i + 1)).w
    if used + gw > room then break end
    used, i = used + gw, i + 1
  end
  return s:sub(1, i) .. ".."
end

-- ---- canvases -------------------------------------------------------------------------------------------------------
-- [w] x [h] pixels (multiples of 8) as 32-bit words of eight 4bpp pixels, one per tile column and line.
local Canvas = {}
Canvas.__index = Canvas

function A.canvas(w, h)
  return setmetatable({ w = w, h = h, cols = w // 8, rows = {} }, Canvas)
end

-- a whole tile of the set; x must be a multiple of 8
function Canvas:tile(n, x, y)
  local words, rows, cols = tile(n), self.rows, self.cols
  local at = y * cols + x // 8
  for r = 0, 7 do rows[at + r * cols] = words[r + 1] end
end

function Canvas:fill(x, y, w, h, c)
  local rows, cols = self.rows, self.cols
  local cw = c * 0x11111111
  local x0, x1 = max(0, x), min(self.w, x + w)
  for py = max(0, y), min(self.h, y + h) - 1 do
    local px = x0
    while px < x1 do
      local at = px % 8
      local n = min(8 - at, x1 - px)
      local mask = ((1 << (4 * n)) - 1) << (4 * at)
      local k = py * cols + px // 8
      rows[k] = ((rows[k] or 0) & ~mask) | (cw & mask)
      px = px + n
    end
  end
end

-- the game's window: corners, edges and fill, all in whole tiles
function Canvas:window(x, y, w, h)
  local tw, th = w // 8, h // 8
  for j = 0, th - 1 do
    local left, mid, right = 0x16, 0x20, 0x17
    if j == 0 then left, mid, right = 0x10, 0x11, 0x12 elseif j == th - 1 then left, mid, right = 0x13, 0x14, 0x15 end
    for i = 0, tw - 1 do
      self:tile(i == 0 and left or i == tw - 1 and right or mid, x + i * 8, y + j * 8)
    end
  end
end

-- One line of text in the game's font (its black shadow included). align: "right" (x is the right edge) or
-- "center" (x is the middle). Returns the x after the last character.
function Canvas:text(s, x, y, color, align)
  s = clean(s)
  if align == "right" then x = x - A.width(s) elseif align == "center" then x = x - A.width(s) // 2 end
  local rows, cols, height = self.rows, self.cols, self.h
  local paint = color and color ~= C.white and color * 0x11111111
  for i = 1, #s do
    local g = glyph(s:byte(i))
    local col, shift = x // 8, 4 * (x % 8)
    for r = 0, 7 do
      local mask = g[2 * r + 1]
      local py = y + r
      if mask ~= 0 and py >= 0 and py < height then
        local value = g[17 + r]
        if paint then
          local ink = g[2 * r + 2]
          value = (value & ~ink) | (paint & ink)
        end
        local m, v = mask << shift, value << shift
        if col >= 0 and col < cols then
          local k = py * cols + col
          rows[k] = ((rows[k] or 0) & ~(m & 0xFFFFFFFF)) | (v & 0xFFFFFFFF)
        end
        if m > 0xFFFFFFFF and col + 1 >= 0 and col + 1 < cols then
          local k = py * cols + col + 1
          rows[k] = ((rows[k] or 0) & ~(m >> 32)) | (v >> 32)
        end
      end
    end
    x = x + g.w
  end
  return x
end

-- the game's HP / PP bar: blue for what is left, red for what is gone
function Canvas:bar(x, y, w, value, most)
  local left = most > 0 and min(w, (w * value + most - 1) // most) or 0
  self:fill(x, y, left, 2, C.blue)
  self:fill(x + left, y, w - left, 2, C.red)
end

function Canvas:bytes()
  local out, n, rows, cols = {}, 0, self.rows, self.cols
  for ty = 0, self.h // 8 - 1 do
    local base = ty * 8 * cols
    for col = 0, cols - 1 do
      local k = base + col
      n = n + 1
      out[n] = spack("<I4I4I4I4I4I4I4I4", rows[k] or 0, rows[k + cols] or 0, rows[k + 2 * cols] or 0,
                     rows[k + 3 * cols] or 0, rows[k + 4 * cols] or 0, rows[k + 5 * cols] or 0, rows[k + 6 * cols] or 0,
                     rows[k + 7 * cols] or 0)
    end
  end
  return table.concat(out)
end

-- ---- pictures -------------------------------------------------------------------------------------------------------
local cache, count = {}, 0

local function cached(key, w, h, draw)
  local bytes = cache[key]
  if not bytes then
    if count >= 160 then cache, count = {}, 0 end
    local c = A.canvas(w, h)
    draw(c)
    bytes = c:bytes()
    cache[key], count = bytes, count + 1
  end
  return bytes
end

-- the picture [key] names, drawn by [draw] the first time it is asked for
function A.picture(key, w, h, draw)
  return gfx.decode({ tiles = cached(key, w, h, draw), palette = PAL, width = w, height = h })
end

-- element 1..4 (Venus, Mercury, Mars, Jupiter)
function A.orb(element)
  return gfx.decode({ tiles = SET + element * 32, palette = ORB_PAL, width = 8, height = 8 })
end

function A.hand()
  if HAND then return gfx.decode({ tiles = HAND, palette = HAND_PAL, width = 16, height = 16 }) end
end

-- the green "E" on an equipped item's icon
function A.equipped()
  local bytes = cached("mark:E", 8, 8, function(c) c:text("E", 1, 0) end)
  return gfx.decode({ tiles = bytes, palette = MARK_PAL, width = 8, height = 8 })
end

return A
