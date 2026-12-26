-- art.lua: everything is drawn with the game's own menu graphics, read from the player's ROM at run time:
-- the Pokedex, Options and Hi-score screens' tilemaps, tiles and palettes, the Pokedex font, portraits and
-- menu sprites. Nothing of the game's art ships with the pack. Addresses and formats: NOTES.md.

local A = {}
local EU = mem.read(0x080000AC, 4) == "BPPP"
A.EU = EU
local function pick(us, eu) if EU then return eu end return us end

local R = {
  dexTiles = pick(0x08087B40, 0x0811045C), dexMap = pick(0x08088F60, 0x08112C9C),
  dexPal = pick(0x08089760, 0x08113C9C), dexLabels = pick(0x08082720, 0x080F7FBC),
  dexObj = pick(0x08089B60, 0x0811409C), dexObjPal = pick(0x08089960, 0x08113E9C),
  unseen = pick(0x0808F760, 0x08119C9C),
  portraits = pick(0x084C596C, 0x086FADCC), portraitPals = pick(0x0839AB8C, 0x0857172C),
  optTiles = pick(0x0852A848, 0x087B0508), optMap = pick(0x0852A048, 0x087AFD08),
  optPal = pick(0x0852B468, 0x087B4D88), optLabels = pick(0x08528828, 0x087A6468),
  optObj = pick(0x0852B868, 0x087B5188), optObjPal = pick(0x0852B668, 0x087B4F88),
  hsTiles = pick(0x0809AFC0, 0x0814957C), hsMap = pick(0x08099FC0, 0x0814857C),
  hsPal = pick(0x0809DBE0, 0x0814C19C), hsText = pick(0x080957A0, 0x0813CD5C),
  nameTable = pick(0x086A7FAC, 0x0893F338),
  arrows = pick(0x081330A0, 0x0821709C), arrowsPal = pick(0x08137780, 0x0825387C),
  font = pick(0x08090780, 0x08136D3C),
}
A.R = R

local unpk, pk = string.unpack, string.pack
local FMT30 = "<" .. string.rep("I2", 30)

-- ---- tilemaps: rows[0..26] of 30 cells ---------------------------------------------------------------------------
local function romRows(addr, n)
  local s = mem.read(addr, n * 64)
  local rows = {}
  for r = 0, n - 1 do
    local row = { unpk(FMT30, s, r * 64 + 1) }
    row[31] = nil
    rows[r] = row
  end
  return rows
end

local function copy(row) return { table.unpack(row, 1, 30) } end

local function assemble(list)
  local out = {}
  for i = 1, 27 do out[i - 1] = copy(list[i] or list[#list]) end
  return out
end

function A.blankMap(cell)
  local row = {}
  for i = 1, 30 do row[i] = cell end
  local rows = {}
  for r = 0, 26 do rows[r] = copy(row) end
  return rows
end

function A.put(rows, r, c, ...)
  local row = rows[r]
  for i = 1, select("#", ...) do row[c + i] = (select(i, ...)) end
end

function A.mapString(rows)
  local t = {}
  for r = 0, 26 do t[r + 1] = pk(FMT30, table.unpack(rows[r], 1, 30)) end
  return table.concat(t)
end

-- The Pokedex frame, four rows taller than the screen: the extra rows go into the info window, so the list and
-- the ball behind it end at the bottom as on the GBA. "desc" grows the window further, as the game's own
-- description view does.
local dexRom
function A.dexFrame(mode)
  dexRom = dexRom or romRows(R.dexMap, 20)
  local rom = dexRom
  local inner = rom[3]
  local list = {}
  local function add(row) list[#list + 1] = row end
  -- "plain" (the waiting screen) leaves the portrait box out of the window
  for r = 0, mode == "plain" and 3 or 8 do add(rom[r]) end
  if mode == "plain" then
    for _ = 1, 17 do add(inner) end
    mode = "desc"
  else
    for _ = 1, (mode == "desc") and 12 or 4 do add(inner) end
  end
  add(rom[9])
  if mode == "desc" then add(rom[18]); add(rom[19]) else for r = 10, 19 do add(rom[r]) end end
  local out = assemble(list)
  -- the weight's decimal point is three rows tall: its lower part stays next to the upper ones
  local bottom = (mode == "desc") and 21 or 13
  A.put(out, 9, 19, out[bottom][20], out[bottom][21])
  A.put(out, bottom, 19, 3, 3)
  if mode == "desc" then
    for r = 22, 26 do A.put(out, r, 1, 1) end   -- no list under it, so no scroll bar end
  end
  return out
end

local optRom
function A.optFrame()
  optRom = optRom or romRows(R.optMap, 20)
  local rom = optRom
  local inner = copy(rom[10])
  inner[19] = 3                                   -- no arrow in the added rows
  local list = {}
  local function add(row) list[#list + 1] = row end
  for r = 0, 5 do add(rom[r]) end
  add(rom[5]); add(rom[5]); add(rom[6]); add(rom[7])
  for r = 8, 17 do add(rom[r]) end
  add(inner); add(inner); add(rom[18]); add(rom[19])
  return assemble(list)
end

-- Hi-score: two boards side by side in the map; the Sapphire one is shown 16 px further left, so its screen
-- takes the last two cells of the first half and 28 of the second.
local hsRom = {}
function A.hsFrame(board)
  local rom = hsRom[board]
  if not rom then
    local first = mem.read(R.hsMap, 20 * 64)
    local second = board == 1 and mem.read(R.hsMap + 0x800, 20 * 64)
    rom = {}
    for r = 0, 19 do
      local a = { unpk("<" .. string.rep("I2", 32), first, r * 64 + 1) }
      a[33] = nil
      if board == 1 then
        local b = { unpk(FMT30, second, r * 64 + 1) }
        local row = { a[31], a[32] }
        for c = 1, 28 do row[c + 2] = b[c] end
        rom[r] = row
      else
        rom[r] = copy(a)
      end
    end
    hsRom[board] = rom
  end
  local list = {}
  for r = 0, 19 do list[#list + 1] = rom[r] end
  for _ = 1, 4 do list[#list + 1] = rom[0] end       -- the header's band again, as a footer
  return assemble(list)
end

-- ---- palettes --------------------------------------------------------------------------------------------------
local palCache = {}
-- the Sapphire table's Pokedex is the same screen with red swapped for blue
function A.dexPalette(board)
  local p = palCache[board]
  if p then return p end
  p = mem.read(R.dexPal, 512)
  if board == 1 then
    local out = {}
    for i = 1, #p, 2 do
      local c = unpk("<I2", p, i)
      local r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
      if r > g and r > b and math.abs(g - b) <= 4 then c = (c & 0x03E0) | b | (r << 10) end
      out[#out + 1] = pk("<I2", c)
    end
    p = table.concat(out)
  end
  palCache[board] = p
  return p
end

function A.tilemap(layers)
  local list = {}
  for i, l in ipairs(layers) do
    list[i] = { tiles = l[1], map = A.mapString(l[2]), palette = l[3] }
  end
  return gfx.tilemap({ layers = list, palette = list[1].palette, stride = 30, width = 240, height = 216,
    opaque = true })
end

-- ---- the game's font ---------------------------------------------------------------------------------------------
-- A code is (byte offset of the glyph in the sheet) + (advance in the low 4 bits). A glyph is two 8 x 8 tiles,
-- the lower one 0x400 bytes further, drawn in colour 4 only.
local CHAR = { [" "] = 0, ["-"] = 0x29C0, ["!"] = 0x3940, ["?"] = 0x3960, [":"] = 0x3980, [","] = 0x39C0,
  ["."] = 0x39E0, ["("] = 0x3A20, [")"] = 0x3A40, ["\1"] = 0x3AA0, ["'"] = 0x3AE0, ["&"] = -1, ["_"] = 0x2820 }
for i = 0, 9 do CHAR[tostring(i)] = 0x2880 + i * 0x20 end
for i = 0, 16 do CHAR[string.char(65 + i)] = 0x29E0 + i * 0x20 end
for i = 0, 8 do CHAR[string.char(82 + i)] = 0x3000 + i * 0x20 end
for i = 0, 22 do CHAR[string.char(97 + i)] = 0x3120 + i * 0x20 end
CHAR.x, CHAR.y, CHAR.z = 0x3800, 0x3820, 0x3840

local glyphs = {}
local function finish(g)
  local all = 0
  for r = 1, 16 do all = all | g[r] end
  local w = 0
  while all ~= 0 do all = all >> 4; w = w + 1 end
  g.w = w
  return g
end
-- the font has no '&'
do
  local art = { "  ##", " #  #", " #  #", "  ##", " ## #", "#  # ", "#   #", "#  ##", " ##  #" }
  local g = {}
  for r = 1, 16 do
    local word, line = 0, art[r - 4]
    if line then
      for x = 1, #line do if line:sub(x, x) == "#" then word = word | (1 << (4 * (x - 1))) end end
    end
    g[r] = word
  end
  glyphs[-1] = finish(g)
end
local function glyph(code)
  local key = code < 0 and code or code >> 4
  local g = glyphs[key]
  if g then return g end
  local off = code & ~0xF
  g = {}
  for r = 0, 15 do
    local at = R.font + off + (r < 8 and r * 4 or 0x400 + (r - 8) * 4)
    g[r + 1] = (mem.u32(at) >> 2) & 0x11111111
  end
  glyphs[key] = finish(g)
  return g
end

-- the font's W is too narrow to survive the bold outline
do
  local art = { "#     #", "#     #", "#     #", "#  #  #", "#  #  #", "# # # #", "# # # #", "##   ##", "#     #" }
  local g = {}
  for r = 1, 16 do
    local word, line = 0, art[r - 4]
    if line then
      for x = 1, #line do if line:sub(x, x) == "#" then word = word | (1 << (4 * (x - 1))) end end
    end
    g[r] = word
  end
  glyphs[-2] = finish(g)
  CHAR.W = -2
end

function A.codes(s)
  s = s:gsub("é", "\1")
  local out = {}
  for i = 1, #s do out[i] = CHAR[s:sub(i, i)] or 0 end
  return out
end

-- ---- ink: a 4bpp picture built in Lua, one 32-bit word per 8 pixels ---------------------------------------------
local INK
do
  local function c(hex)
    local r, g, b = (hex >> 16) & 255, (hex >> 8) & 255, hex & 255
    return pk("<I2", (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10))
  end
  local list = { 0, 0xF8F8F8, 0x000000, 0x787878, 0xF8F050, 0xF8D000, 0x585858, 0xB8B8B8, 0xC00000, 0x404040,
    0, 0, 0, 0, 0, 0 }
  local t = {}
  for i = 1, 16 do t[i] = c(list[i]) end
  INK = table.concat(t)
end
A.WHITE, A.BLACK, A.GREY, A.YELLOW, A.GOLD, A.BOX, A.LIGHT, A.RED, A.DARK = 1, 2, 3, 4, 5, 6, 7, 8, 9

local Ink = {}
Ink.__index = Ink

function A.ink(w, h)
  local px = {}
  for i = 1, (w // 8) * h do px[i] = 0 end
  return setmetatable({ w = w, h = h, n = w // 8, px = px }, Ink)
end

function Ink:fill(x, y, w, h, c)
  local n, px, col = self.n, self.px, 0x11111111 * c
  for wi = x // 8, (x + w - 1) // 8 do
    if wi >= 0 and wi < n then
      local lo, hi = math.max(x - wi * 8, 0), math.min(x + w - wi * 8, 8)
      local m = (((1 << (4 * (hi - lo))) - 1) << (4 * lo)) & 0xFFFFFFFF
      for r = math.max(y, 0), math.min(y + h, self.h) - 1 do
        local k = r * n + wi + 1
        px[k] = (px[k] & ~m) | (col & m)
      end
    end
  end
end

-- a triangle pointing "l", "r", "u" or "d", 5 deep and 9 wide, with a black edge
function Ink:arrow(x, y, dir, c)
  for pass = 1, 2 do
    local col, grow = pass == 1 and A.BLACK or (c or A.YELLOW), pass == 1 and 1 or 0
    for i = 0, 4 do
      local len = 1 + 2 * i + 2 * grow
      if dir == "l" then self:fill(x + i - grow, y + 4 - i - grow, 1 + 2 * grow, len, col)
      elseif dir == "r" then self:fill(x + 4 - i - grow, y + 4 - i - grow, 1 + 2 * grow, len, col)
      elseif dir == "u" then self:fill(x + 4 - i - grow, y + i - grow, len, 1 + 2 * grow, col)
      else self:fill(x + 4 - i - grow, y + 4 - i - grow, len, 1 + 2 * grow, col) end
    end
  end
end

-- the main menu's box: white rim, dark inside
function Ink:box(x, y, w, h, inside)
  self:fill(x, y, w, h, A.BLACK)
  self:fill(x + 1, y + 1, w - 2, h - 2, A.WHITE)
  self:fill(x + 3, y + 3, w - 6, h - 6, inside or A.BOX)
  for _, p in ipairs({ { x, y }, { x + w - 2, y }, { x, y + h - 2 }, { x + w - 2, y + h - 2 } }) do
    self:fill(p[1], p[2], 2, 2, 0)
  end
  self:fill(x + 1, y + 1, 1, 1, A.BLACK); self:fill(x + w - 2, y + 1, 1, 1, A.BLACK)
  self:fill(x + 1, y + h - 2, 1, 1, A.BLACK); self:fill(x + w - 2, y + h - 2, 1, 1, A.BLACK)
end

local function advance(code, o)
  if o.rom then
    local n = code & 0xF
    return n ~= 0 and n or (o.gap or 4)
  end
  if code == 0 then return 4 end
  return glyph(code).w + 1
end

function A.width(codes, o)
  o = o or {}
  local n = 0
  for i = 1, #codes do n = n + advance(codes[i], o) * (o.scale or 1) + (o.bold and 1 or 0) end
  return n
end

local function double(m)
  local lo, hi = 0, 0
  for k = 0, 3 do
    if (m >> (4 * k)) & 1 == 1 then lo = lo | (0x11 << (8 * k)) end
    if (m >> (4 * k + 16)) & 1 == 1 then hi = hi | (0x11 << (8 * k)) end
  end
  return lo, hi
end

-- text(x, y, string or codes, opts): y is the top of the 16 px glyph cell (capitals cover y+4 .. y+12).
-- opts: color, outline, bold, scale (1 or 2), align ("center" / "right" about x), rom (codes carry advances)
function Ink:text(x, y, s, o)
  o = o or {}
  local codes = type(s) == "string" and A.codes(s) or s
  local scale, bold = o.scale or 1, o.bold
  local width = A.width(codes, o)
  if o.align == "center" then x = x - width // 2 elseif o.align == "right" then x = x - width end
  local base = x - 1
  local nW = (width + base % 8 + 2 * scale + 10) // 8 + 1
  local H = 16 * scale + 2
  local m = {}
  for i = 1, nW * H do m[i] = 0 end
  local function place(row, pen, word)
    local k, shift = row * nW + pen // 8 + 1, 4 * (pen % 8)
    local v = word << shift
    m[k] = m[k] | (v & 0xFFFFFFFF)
    local over = v >> 32
    if over ~= 0 then m[k + 1] = m[k + 1] | over end
  end
  local pen = base % 8 + 1
  for i = 1, #codes do
    local code = codes[i]
    if code ~= 0 then
      local g = glyph(code)
      for r = 1, 16 do
        local word = g[r]
        if word ~= 0 then
          if scale == 2 then
            local lo, hi = double(word)
            for d = 0, 1 do
              local row = (r - 1) * 2 + d + 1
              if lo ~= 0 then place(row, pen, lo) end
              if hi ~= 0 then place(row, pen + 8, hi) end
            end
          else
            place(r, pen, word)
          end
        end
      end
    end
    pen = pen + advance(code, o) * scale + (bold and 1 or 0)
  end
  if bold then
    for row = 0, H - 1 do
      local prev = 0
      for wi = 1, nW do
        local k = row * nW + wi
        local w = m[k]
        m[k] = (w | (w << 4) | (prev >> 28)) & 0xFFFFFFFF
        prev = w
      end
    end
  end
  local wide
  if o.outline then
    wide = {}
    for row = 0, H - 1 do
      for wi = 1, nW do
        local k = row * nW + wi
        local w = m[k]
        local h = w | (w << 4) | (w >> 4)
        if wi > 1 then h = h | (m[k - 1] >> 28) end
        if wi < nW then h = h | ((m[k + 1] & 0xF) << 28) end
        wide[k] = h & 0xFFFFFFFF
      end
    end
  end
  local n, px, w0, top = self.n, self.px, base // 8, y - 1
  local fill, edge = o.color or A.WHITE, o.outline
  for row = 0, H - 1 do
    local yy = top + row
    if yy >= 0 and yy < self.h then
      for wi = 1, nW do
        local k = row * nW + wi
        local dx = w0 + wi - 1
        if dx >= 0 and dx < n then
          local t = yy * n + dx + 1
          if edge then
            local e = wide[k]
            if row > 0 then e = e | wide[k - nW] end
            if row < H - 1 then e = e | wide[k + nW] end
            e = e & ~m[k]
            if e ~= 0 then px[t] = (px[t] & ~(e * 15)) | (e * edge) end
          end
          local f = m[k]
          if f ~= 0 then px[t] = (px[t] & ~(f * 15)) | (f * fill) end
        end
      end
    end
  end
  return width
end

function Ink:image()
  local n, px = self.n, self.px
  local out = {}
  for ty = 0, self.h // 8 - 1 do
    for tx = 0, n - 1 do
      local k = ty * 8 * n + tx + 1
      out[#out + 1] = pk("<I4I4I4I4I4I4I4I4", px[k], px[k + n], px[k + 2 * n], px[k + 3 * n], px[k + 4 * n],
        px[k + 5 * n], px[k + 6 * n], px[k + 7 * n])
    end
  end
  return table.concat(out)
end

function A.decode(bytes, w, h)
  return gfx.decode({ tiles = bytes, palette = INK, width = w, height = h })
end

-- ---- sprites ---------------------------------------------------------------------------------------------------
-- a Pokemon's 48 x 32 Pokedex picture; nil species = the game's "not seen" ball
-- a species only seen is a black shape, as in the game: every colour black but the 15th, the box's grey
local SILHOUETTE = string.rep("\0", 30) .. "\x73\x4E"

function A.portrait(species, silhouette)
  local tiles = species and (R.portraits + species * 0x300) or R.unseen
  local pal = species and (R.portraitPals + (species + species // 15) * 0x20) or R.dexObjPal   -- 15 palettes a row of 16
  local parts = {}
  for k = 0, 5 do
    parts[k + 1] = { x = (k % 3) * 16, y = (k // 3) * 16, w = 16, h = 16, tile = k * 4, bank = 0 }
  end
  if species and silhouette then pal = SILHOUETTE end
  return gfx.sprite({ tiles = tiles, palette = pal, width = 48, height = 32, parts = parts })
end

return A
