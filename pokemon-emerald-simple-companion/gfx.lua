-- Drawing helpers: the game's own fonts, tiles and sprites, read from the player's ROM at run time.
-- Everything is placed in GBA screen pixels (240 x 160); layout.py shows each picture at 1 px = 1 art pixel.

local G = {}

-- ---- colours --------------------------------------------------------------------------------------------------------

-- "#rrggbb" -> the GBA's 15-bit BGR value
function G.rgb(s)
  local r, g, b = tonumber(s:sub(2, 3), 16), tonumber(s:sub(4, 5), 16), tonumber(s:sub(6, 7), 16)
  return (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10)
end

-- { [0..15] = colour } -> a 32-byte palette bank
function G.bank(cols)
  local t = {}
  for i = 0, 15 do t[#t + 1] = string.pack("<I2", cols[i] or 0) end
  return table.concat(t)
end

-- ---- ROM bytes ------------------------------------------------------------------------------------------------------

local blobs = {}
function G.rom(addr, len)
  local key = addr * 65536 + len
  local b = blobs[key]
  if not b then b = mem.read(addr, len); blobs[key] = b end
  return b
end

local packed = {}
function G.lz(addr)
  local b = packed[addr]
  if not b then b = lz77(addr); packed[addr] = b end
  return b
end

-- ---- text -----------------------------------------------------------------------------------------------------------
-- The game's charset. Only what the pack writes itself needs to be listed; names come from the game as codes.

local CHARS = { [" "] = 0x00, ["!"] = 0xAB, ["?"] = 0xAC, ["."] = 0xAD, ["-"] = 0xAE, ["'"] = 0xB4, [","] = 0xB8,
  ["×"] = 0xB9, ["/"] = 0xBA, [":"] = 0xF0, ["é"] = 0x1B, ["♂"] = 0xB5, ["♀"] = 0xB6, ["▶"] = 0xEF, ["$"] = 0xB7,
  ["…"] = 0xB0, ["+"] = 0x2E }

-- A string of ours -> game codes. {LV}, {PK}, {MN}, {ID}, {NO} are the game's ligatures.
local LIGATURES = { LV = 0x34, PK = 0x53, MN = 0x54, ID = 0x107, NO = 0x108 }
local encoded = {}
function G.enc(s)
  local out = encoded[s]
  if out then return out end
  out = {}
  local i = 1
  while i <= #s do
    local lig = s:match("^{(%u%u)}", i)
    if lig then
      out[#out + 1] = LIGATURES[lig]
      i = i + 4
    else
      local ch = s:match("^[\1-\127\194-\244][\128-\191]*", i)
      local b = ch:byte()
      if ch:match("^%d$") then out[#out + 1] = 0xA1 + b - 48
      elseif ch:match("^%u$") then out[#out + 1] = 0xBB + b - 65
      elseif ch:match("^%l$") then out[#out + 1] = 0xD5 + b - 97
      else out[#out + 1] = CHARS[ch] or 0 end
      i = i + #ch
    end
  end
  encoded[s] = out
  return out
end

function G.num(n)
  return G.enc(tostring(n))
end

-- A game string at `addr` (0xFF ends it) as a list of codes.
function G.str(addr, max)
  local raw, out = mem.read(addr, max), {}
  for i = 1, #raw do
    local c = raw:byte(i)
    if c == 0xFF then break end
    out[#out + 1] = c
  end
  return out
end

-- Font = width table (one byte per code); glyphs sit 0x8000 bytes below it, 64 bytes each: four 8x8 tiles of 2 bits
-- per pixel (1 = letter, 2 = shadow).
G.FONT = { snarrow = 0x08633AE4, small = 0x0863BCE4, narrow = 0x08643EE4, short = 0x0864C0E4, normal = 0x086542E4 }

local widths, glyphs = {}, {}
local function widthOf(font, code)
  local w = widths[font]
  if not w then w = mem.read(G.FONT[font], 512); widths[font] = w end
  return w:byte(code + 1) or 0
end

local function glyph(font, code)
  local key = G.FONT[font] + code
  local g = glyphs[key]
  if g then return g end
  local raw = mem.read(G.FONT[font] - 0x8000 + code * 64, 64)
  local face, shadow = {}, {}
  local w = widthOf(font, code)
  for t = 0, 3 do
    local ox, oy = (t % 2) * 8, (t // 2) * 8
    for y = 0, 7 do
      local row = raw:byte(t * 16 + y * 2 + 1) | (raw:byte(t * 16 + y * 2 + 2) << 8)
      for x = 0, 7 do
        local v = (row >> (14 - 2 * x)) & 3
        if ox + x < w then
          if v == 1 then face[#face + 1] = ox + x; face[#face + 1] = oy + y
          elseif v == 2 then shadow[#shadow + 1] = ox + x; shadow[#shadow + 1] = oy + y end
        end
      end
    end
  end
  g = { face = face, shadow = shadow, w = w }
  glyphs[key] = g
  return g
end

function G.width(codes, font)
  local w = 0
  for _, c in ipairs(codes) do w = w + widthOf(font, c) end
  return w
end

-- A game string as lines of codes: 0xFE breaks the line, 0xF9 n is glyph 0x100 + n, 0xFF ends it.
function G.lines(addr, max)
  local raw, lines, line = mem.read(addr, max), {}, {}
  local i = 1
  while i <= #raw do
    local c = raw:byte(i)
    if c == 0xFF then break end
    if c == 0xFE then
      lines[#lines + 1] = line
      line = {}
    elseif c == 0xF9 then
      i = i + 1
      line[#line + 1] = 0x100 + (raw:byte(i) or 0)
    else
      line[#line + 1] = c
    end
    i = i + 1
  end
  lines[#lines + 1] = line
  return lines
end

-- Decodes the letters the pack is sure to draw, while loading.
function G.warm(font, s)
  for _, c in ipairs(G.enc(s)) do glyph(font, c) end
end

-- ---- canvas: a picture drawn pixel by pixel with up to 15 colours ---------------------------------------------------

local Canvas = {}
Canvas.__index = Canvas

local function unpack4(bytes)
  local t = {}
  for i = 0, 31 do
    local b = bytes:byte(i + 1)
    t[i * 2], t[i * 2 + 1] = b & 15, b >> 4
  end
  return t
end

function G.canvas(w, h)
  return setmetatable({ w = w, h = h, tiles = {} }, Canvas)
end

-- A tile is 64 pixels; only tiles something was drawn on are kept.
function Canvas:plot(x, y, v)
  if x < 0 or y < 0 or x >= self.w or y >= self.h then return end
  local key = (y >> 3) * (self.w >> 3) + (x >> 3)
  local t = self.tiles[key]
  if not t then t = {}; self.tiles[key] = t
  elseif type(t) == "string" then t = unpack4(t); self.tiles[key] = t end
  t[(y & 7) * 8 + (x & 7)] = v
end

-- A whole 8x8 tile at cell (tx, ty): 32 bytes, copied as they are.
function Canvas:tile(tx, ty, bytes)
  if tx >= 0 and ty >= 0 and tx < (self.w >> 3) and ty < (self.h >> 3) then
    self.tiles[ty * (self.w >> 3) + tx] = bytes
  end
end

function Canvas:rect(x, y, w, h, v)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do self:plot(xx, yy, v) end
  end
end

-- Draws game codes; returns the x after the last letter.
function Canvas:text(x, y, codes, font, face, shadow)
  for _, c in ipairs(codes) do
    local g = glyph(font, c)
    local s = g.shadow
    for i = 1, #s, 2 do self:plot(x + s[i], y + s[i + 1], shadow) end
    local f = g.face
    for i = 1, #f, 2 do self:plot(x + f[i], y + f[i + 1], face) end
    x = x + g.w
  end
  return x
end

-- The same letters twice the size, for a big button.
function Canvas:big(x, y, codes, font, face, shadow)
  for _, c in ipairs(codes) do
    local g = glyph(font, c)
    local s = g.shadow
    for i = 1, #s, 2 do self:rect(x + 2 * s[i], y + 2 * s[i + 1], 2, 2, shadow) end
    local f = g.face
    for i = 1, #f, 2 do self:rect(x + 2 * f[i], y + 2 * f[i + 1], 2, 2, face) end
    x = x + 2 * g.w
  end
  return x
end

-- Copies 8x8 tiles from a 4bpp tile string (tile index `first`, `cols` x `rows` of them in a row-major block).
-- `map` turns a source colour into a canvas colour (nil keeps it); source colour 0 is clear.
function Canvas:blit(x, y, tiles, first, cols, rows, map, hflip, vflip)
  for r = 0, rows - 1 do
    for c = 0, cols - 1 do
      local at = (first + r * cols + c) * 32
      for py = 0, 7 do
        for px = 0, 7 do
          local b = tiles:byte(at + py * 4 + (px >> 1) + 1) or 0
          local v = (px & 1) == 1 and (b >> 4) or (b & 15)
          if v ~= 0 then
            local dx = hflip and (cols * 8 - 1 - (c * 8 + px)) or (c * 8 + px)
            local dy = vflip and (rows * 8 - 1 - (r * 8 + py)) or (r * 8 + py)
            self:plot(x + dx, y + dy, map and map[v] or v)
          end
        end
      end
    end
  end
end

local EMPTY = string.rep("\0", 32)

function Canvas:bytes()
  local cols, rows = self.w >> 3, self.h >> 3
  local out, char = {}, string.char
  for key = 0, cols * rows - 1 do
    local t = self.tiles[key]
    if not t then
      out[#out + 1] = EMPTY
    elseif type(t) == "string" then
      out[#out + 1] = t
    else
      for y = 0, 56, 8 do
        out[#out + 1] = char((t[y] or 0) | ((t[y + 1] or 0) << 4), (t[y + 2] or 0) | ((t[y + 3] or 0) << 4),
          (t[y + 4] or 0) | ((t[y + 5] or 0) << 4), (t[y + 6] or 0) | ((t[y + 7] or 0) << 4))
      end
    end
  end
  return table.concat(out)
end

-- Builds a canvas once per signature; returns its image key. `paint(canvas)` fills it.
-- Only the latest picture per slot is kept, so a changing number doesn't pile up strings.
local drawn = {}
function G.picture(slot, sig, w, h, pal, paint)
  local d = drawn[slot]
  if not d or d.sig ~= sig then
    local c = G.canvas(w, h)
    paint(c)
    d = { sig = sig, tiles = c:bytes() }
    drawn[slot] = d
  end
  return gfx.decode{ tiles = d.tiles, palette = pal, width = w, height = h }
end

-- ---- sprites: every OBJ on a page as one picture --------------------------------------------------------------------

local Obj = {}
Obj.__index = Obj

function G.obj()
  return setmetatable({ tiles = {}, n = 0, pals = {}, bankOf = {}, parts = {} }, Obj)
end

-- Adds a sprite of w x h px from `tiles` (4bpp, row by row) with a 32-byte palette. Add the front sprite first.
function Obj:add(tiles, pal, x, y, w, h, hflip, vflip)
  local bank = self.bankOf[pal]
  if not bank then
    if #self.pals == 16 then return end
    bank = #self.pals
    self.pals[#self.pals + 1] = pal
    self.bankOf[pal] = bank
  end
  if #self.parts == 32 then return end
  local size = w * h // 2
  self.parts[#self.parts + 1] = { x = x, y = y, w = w, h = h, tile = self.n, bank = bank, hflip = hflip or false,
    vflip = vflip or false }
  self.tiles[#self.tiles + 1] = tiles:sub(1, size) .. string.rep("\0", size - math.min(size, #tiles))
  self.n = self.n + size // 32
end

function Obj:image(w, h)
  if #self.parts == 0 then return "" end
  return gfx.sprite{ tiles = table.concat(self.tiles), palette = table.concat(self.pals), width = w or 240,
    height = h or 160, parts = self.parts }
end

return G
