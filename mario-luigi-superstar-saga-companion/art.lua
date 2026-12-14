-- art.lua: draws with the game's own menu graphics, read from the player's ROM at run time: the suitcase tilemaps
-- and tiles, the menu sprites, the palettes and the text font. Nothing of the game's art ships with the pack.
-- The formats are described in NOTES.md.

local A = {}
local EU = mem.read(0x080000AC, 4) == "A88P"
local function pick(us, eu) return EU and eu or us end

-- ---- ROM locations ---------------------------------------------------------------------------------------------
-- compressed blocks: { address, compressed length } (the same bytes in both releases)
local PACKED = {
  ui        = { pick(0x08A57A88, 0x08A59458), 0x217F },   -- digits, labels, icons, coin tin, pouches
  stache    = { pick(0x08A59C08, 0x08A5B5D8), 0x2C2 },
  cursor    = { pick(0x08A62D00, 0x08A646D0), 0x539 },
  portraits = { pick(0x08A6373C, 0x08A6510C), 0x11F3 },
  mdoll     = { pick(0x08524344, 0x08525D14), 0xAE },
  ldoll     = { pick(0x085243F4, 0x08525DC4), 0xDD },
  frame     = { pick(0x08A6323C, 0x08A64C0C), 0x4FD },
  char1     = { pick(0x08A5BED8, 0x08A5D8A8), 0x1931 },   -- window tiles
  char2     = { pick(0x08A5D80C, 0x08A5F1DC), 0xF6 },
  case      = { pick(0x08A5E0B0, 0x08A5FA80), 0x239 },    -- tilemaps, 32 entries a row
  passports = { pick(0x08A5E2EC, 0x08A5FCBC), 0x20C },
  strip     = { pick(0x08A5E548, 0x08A5FF18), 0x18A },
  list      = { pick(0x08A5E864, 0x08A60234), 0xBA },
  infoM     = { pick(0x08A5EEAC, 0x08A6087C), 0x12B },
  notes     = { pick(0x08A5EFD8, 0x08A609A8), 0x1F2 },
  infoL     = { pick(0x08A5F1CC, 0x08A60B9C), 0x12B },
  notesL    = { pick(0x08A5F2F8, 0x08A60CC8), 0x1F2 },
}
local DOLL_M, DOLL_L = pick(0x0853D008, 0x0853E9D8), pick(0x0852A670, 0x0852C040)
local FONT_W, FONT_G = pick(0x0851E120, 0x0851FAF0), pick(0x0851E1A0, 0x0851FB70)

-- ---- AlphaDream's compression (the game's own routine, read from its code) ----------------------------------------
local function unpackBlock(addr, n)
  local s = mem.read(addr, n)
  local byte = string.byte
  local p = 2 + (byte(s, 1) >> 6)          -- header: unpacked size (not needed, the stream ends itself)
  local out, m = {}, 0
  while p <= n do
    local c = byte(s, p); p = p + 1
    if c >= 0x80 then
      local len, kind = (c & 31) + 1, c & 0x60
      if kind == 0 then
        for i = p, p + len - 1 do m = m + 1; out[m] = byte(s, i) end
        p = p + len
      elseif kind == 0x20 then
        for i = p, p + len - 1 do out[m + 1] = 0; out[m + 2] = byte(s, i); m = m + 2 end
        p = p + len
      elseif kind == 0x40 then
        local v = byte(s, p); p = p + 1
        for _ = 0, len do m = m + 1; out[m] = v end
      else
        if c == 0xFF then len = byte(s, p) + 32; p = p + 1 end
        for _ = 1, len do m = m + 1; out[m] = 0 end
      end
    else
      local d = byte(s, p); p = p + 1
      if c == 0x7F and d == 0xFF then break end
      local back, len = 0x400 - (((c & 3) << 8) | d), 2 + (c >> 2)
      for _ = 1, len do
        m = m + 1
        local j = m - back
        out[m] = j > 0 and out[j] or 0
      end
    end
  end
  local parts = {}
  for i = 1, m, 2048 do parts[#parts + 1] = string.char(table.unpack(out, i, math.min(m, i + 2047))) end
  return table.concat(parts)
end

local blocks = {}
function A.block(name)
  local b = blocks[name]
  if b then return b end
  if name == "char" then
    b = A.block("char1"):sub(1, 0x3800) .. A.block("char2")
  elseif name == "mraw" then
    b = mem.read(DOLL_M, 32)
  elseif name == "lraw" then
    b = mem.read(DOLL_L, 32)
  else
    local at = PACKED[name]
    b = unpackBlock(at[1], at[2])
  end
  blocks[name] = b
  return b
end

-- ---- palettes: the banks are scattered in the ROM, so both 16-bank tables are put together here ------------------
local bgPal, objPal
local function zero(n) return string.rep("\0", n) end
function A.bgPalette()
  bgPal = bgPal or table.concat({
    mem.read(pick(0x08A5DCF0, 0x08A5F6C0), 224),       -- banks 0-6
    mem.read(pick(0x088CA6C8, 0x088CC098), 160),       -- banks 7-11
    zero(64),
    mem.read(pick(0x08A5DEB0, 0x08A5F880), 32),        -- 14: text
    mem.read(pick(0x083B8F24, 0x083BA8B8), 32),        -- 15
  })
  return bgPal
end
function A.objPalette()
  objPal = objPal or table.concat({
    mem.read(pick(0x08518DC4, 0x0851A794), 32),
    mem.read(pick(0x08518DE4, 0x0851A7B4), 224),       -- 1-7
    mem.read(pick(0x083D3E00, 0x083D57D0), 32),        -- 8
    mem.read(pick(0x083D3E80, 0x083D5850), 32),        -- 9
    mem.read(pick(0x08519004, 0x0851A9D4), 32),        -- 10
    mem.read(pick(0x08519024, 0x0851A9F4), 32),        -- 11
    mem.read(pick(0x083CC874, 0x083CE244), 32),        -- 12
    mem.read(pick(0x083CC8B4, 0x083CE284), 32),        -- 13
    zero(64),
  })
  return objPal
end

-- ---- sprites ---------------------------------------------------------------------------------------------------
-- The round window the game shows the brothers' portraits through (it moves the window every scanline): centre
-- (40, 47), radius 29. Returns the part's tiles with the pixels outside it cleared (unflipped parts only).
local function round(data, x, y, w, h)
  local out, n = {}, 0
  for ty = 0, h // 8 - 1 do
    for tx = 0, w // 8 - 1 do
      local sx, at = x + tx * 8, (ty * (w // 8) + tx) * 32
      for r = 0, 7 do
        local dy, mask = y + ty * 8 + r - 47, 0
        if dy >= -28 and dy <= 28 then
          local half = math.floor(math.sqrt(841 - dy * dy))
          local lo, hi = math.max(0, 40 - half - sx), math.min(8, 40 + half - sx)
          if hi > lo then mask = ((1 << (4 * (hi - lo))) - 1) << (4 * lo) end
        end
        n = n + 1
        out[n] = string.pack("<I4", string.unpack("<I4", data, at + 4 * r + 1) & mask)
      end
    end
  end
  return table.concat(out)
end

-- A part is { x, y, w, h, block, offset, palette, flip (1 = h, 2 = v), round } in the game's OAM order (first is on
-- top); [round] parts are cut to the portrait window.
-- gfx.sprite takes one tile string and 32 parts, so each call gets exactly the tiles its parts use.
local function spriteArgs(list, from, to)
  local tiles, parts, at, size = {}, {}, {}, 0
  for i = from, to do
    local q = list[i]
    local len = q[3] * q[4] // 2
    local key = q[5] .. ":" .. q[6] .. ":" .. len .. (q[9] and (":" .. q[1] .. "," .. q[2]) or "")
    local t = at[key]
    if not t then
      t = size // 32
      at[key] = t
      local data = A.block(q[5]):sub(q[6] + 1, q[6] + len)
      if #data < len then data = data .. zero(len - #data) end
      if q[9] then data = round(data, q[1], q[2], q[3], q[4]) end
      tiles[#tiles + 1] = data
      size = size + len
    end
    local flip = q[8] or 0
    parts[#parts + 1] = { x = q[1], y = q[2], w = q[3], h = q[4], tile = t, bank = q[7],
      hflip = (flip & 1) == 1, vflip = (flip & 2) == 2 }
  end
  return { tiles = table.concat(tiles), palette = A.objPalette(), width = 240, height = 216, parts = parts }
end

-- Keys for a whole list, 32 parts an image; [cache] keeps the built arguments while the list doesn't change.
local spriteCache = {}
function A.sprites(name, sig, build)
  local c = spriteCache[name]
  if not c or c.sig ~= sig then
    local list = build()
    c = { sig = sig, args = {} }
    for i = 1, #list, 32 do c.args[#c.args + 1] = spriteArgs(list, i, math.min(#list, i + 31)) end
    spriteCache[name] = c
  end
  local keys = {}
  for i, a in ipairs(c.args) do keys[i] = gfx.sprite(a) end
  return keys
end

-- Unpack everything once when the script loads (that budget is five times a tick's).
function A.warm()
  for name in pairs(PACKED) do A.block(name) end
  A.block("char"); A.bgPalette(); A.objPalette()
end

-- ---- tilemaps ---------------------------------------------------------------------------------------------------
-- A canvas is 27 rows of 30 map entries (240 x 216), built from rows of the ROM's tilemaps.
function A.canvas()
  local c = {}
  local blank = zero(60)
  for r = 0, 26 do c[r] = blank end
  return c
end
-- rows [from .. from+count-1] of block [name] go to canvas rows [at ..]
function A.rows(c, at, name, from, count)
  local m = A.block(name)
  for i = 0, count - 1 do
    local row = m:sub((from + i) * 64 + 1, (from + i) * 64 + 60)
    if #row == 60 and at + i >= 0 and at + i <= 26 then c[at + i] = row end
  end
end

-- three-row windows, 6 entries wide: the cream equipment slot and the blue description bar
local CREAM = { { 0x5130, 0x5131, 0x5530 }, { 0x512F, 0x5103, 0x552F }, { 0x5132, 0x5133, 0x5532 } }
local BLUE = { { 0x00E1, 0x00E2, 0x04E1 }, { 0x0020, 0x0021, 0x0420 }, { 0x0101, 0x0102, 0x0501 } }
local function span(t, n)
  return string.pack("<I2", t[1]) .. string.rep(string.pack("<I2", t[2]), n - 2) .. string.pack("<I2", t[3])
end
-- the tab bar (canvas rows 24-26): [tabs] is a list of { col, cols, selected }
function A.tabs(c, tabs)
  for r = 1, 3 do
    local row, col = {}, 0
    for _, t in ipairs(tabs) do
      if t[1] > col then row[#row + 1] = zero((t[1] - col) * 2) end
      row[#row + 1] = span((t[3] and CREAM or BLUE)[r], t[2])
      col = t[1] + t[2]
    end
    row[#row + 1] = zero((30 - col) * 2)
    c[23 + r] = table.concat(row)
  end
end

local function joined(c)
  local t = {}
  for r = 0, 26 do t[r + 1] = c[r] end
  return table.concat(t)
end
-- canvases bottom first -> one image
function A.picture(...)
  local layers = {}
  for i, c in ipairs({ ... }) do layers[i] = { map = joined(c), tiles = A.block("char"), palette = A.bgPalette() } end
  if #layers == 1 then
    return gfx.tilemap({ tiles = layers[1].tiles, palette = layers[1].palette, map = layers[1].map, stride = 30,
      width = 240, height = 216 })
  end
  return gfx.tilemap({ layers = layers, palette = layers[1].palette, stride = 30, width = 240, height = 216 })
end

-- ---- text in the game's font ------------------------------------------------------------------------------------
local widths, glyphs
-- A glyph is 8 x 12: three pairs of words (fill, shadow) for four rows each, the nibble its x and the bit its row.
-- Kept as one 32-bit row of 4bpp pixels per line: [fill] 1 where only filled, [shadow] 1 where shadowed.
local function glyph(code)
  if code < 32 or code > 126 then code = 63 end      -- '?'
  local g = glyphs[code]
  if g then return g end
  local w = widths:byte(code // 2 + 1)
  w = (code & 1 == 1) and (w >> 4) or (w & 15)
  g = { w = w, fill = {}, shadow = {} }
  local off = 24 * (code - 32)
  local data = A.fontData
  for pair = 0, 2 do
    local f, s = string.unpack("<I4I4", data, off + 8 * pair + 1)
    for r = 0, 3 do
      local fm, sm = (f >> r) & 0x11111111, (s >> r) & 0x11111111
      g.fill[pair * 4 + r + 1], g.shadow[pair * 4 + r + 1] = fm & ~sm, fm & sm
    end
  end
  glyphs[code] = g
  return g
end

local function loadFont()
  if widths then return end
  widths = mem.read(FONT_W, 64)
  A.fontData = mem.read(FONT_G + 24 * 32, 24 * 95)
  glyphs = {}
end

function A.textWidth(s)
  loadFont()
  local n = 0
  for i = 1, #s do n = n + glyph(s:byte(i)).w + 1 end
  return math.max(0, n - 1)
end

-- colours of the text palette (bank 14): fill, shadow
local STYLES = { white = { 1, 2 }, grey = { 3, 4 }, dark = { 5, 6 } }
local textCache = {}
local function compose(s, style, W, align)
  loadFont()
  local fill, shadow = STYLES[style][1], STYLES[style][2]
  local tw = A.textWidth(s)
  local ox = (align == "right" and W - tw - 2) or (align == "center" and (W - tw - 2) // 2) or 0   -- + outline
  if ox < 0 then ox = 0 end
  local tiles = W // 8
  local rows = {}                       -- rows[(y * tiles) + tile column] = 8 pixels
  for i = 1, #s do
    local g = glyph(s:byte(i))
    local tx, shift = ox // 8, 4 * (ox % 8)
    for r = 1, 12 do
      local word = g.fill[r] * fill + g.shadow[r] * shadow
      if word ~= 0 and tx < tiles then
        word = word << shift
        local k = (r - 1) * tiles + tx
        rows[k] = (rows[k] or 0) | (word & 0xFFFFFFFF)
        if tx + 1 < tiles then rows[k + 1] = (rows[k + 1] or 0) | (word >> 32) end
      end
    end
    ox = ox + g.w + 1
  end
  local out, n, pack4 = {}, 0, string.pack
  for ty = 0, 1 do
    for tx = 0, tiles - 1 do
      for r = 0, 7 do
        n = n + 1
        out[n] = pack4("<I4", rows[(ty * 8 + r) * tiles + tx] or 0)
      end
    end
  end
  return table.concat(out)
end

local textPal
local cached = 0
-- One line, W px wide (a multiple of 8) and 16 high. align: "left" (default), "right", "center".
function A.text(s, style, W, align)
  if s == nil or s == "" then return "" end
  local key = style .. "|" .. W .. "|" .. (align or "") .. "|" .. s
  local bytes = textCache[key]
  if not bytes then
    if cached > 300 then textCache, cached = {}, 0 end
    bytes = compose(s, style, W, align)
    textCache[key] = bytes
    cached = cached + 1
  end
  textPal = textPal or A.bgPalette():sub(14 * 32 + 1, 15 * 32)
  return gfx.decode({ tiles = bytes, palette = textPal, width = W, height = 16 })
end

-- cut a line to fit W px
function A.fit(s, W)
  if A.textWidth(s) <= W then return s end
  while #s > 1 and A.textWidth(s .. "..") > W do s = s:sub(1, -2) end
  return s .. ".."
end

return A
