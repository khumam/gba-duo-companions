-- The Pokedex: the game's numerical list (Borrius order or National) and its entry page. Addresses found in the ROM and
-- checked against the game's screens (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local summary = pack.require("summary")

local ROWS, ROW_Y, PITCH = 9, 18, 14
local NATIONAL, LAST_SPECIES = 809, 1293
-- canvas colours: the list's own (bank 0) with the bar's white, grey and fill put in three unused slots
local INK, SHADOW, TEXT_SHADOW = 1, 3, 2
local LIGHT, WHITE, GREY, BAR = 12, 13, 14, 15

local P = {}

-- ---- the two lists --------------------------------------------------------------------------------------------------
-- mode 0 is Borrius (the hack's own order, a table of species ids), mode 1 the national numbers. Entry `i` (0-based) is
-- numbered i + 1 in both. The flags the game keeps are by national number, either way.

local lists = {}
local function listOf(mode)
  local l = lists[mode]
  if l then return l end
  l = { species = {}, nat = {} }
  -- the table of national numbers by species, read whole (a call per species would cost too much)
  local table_ = mem.read(R.NAT_DEX, LAST_SPECIES * 2)
  local function national(s) return (string.unpack("<I2", table_, (s - 1) * 2 + 1)) end
  if mode == 0 then
    local raw = mem.read(R.BORRIUS, R.BORRIUS_COUNT * 2)
    for i = 1, R.BORRIUS_COUNT do
      local s = string.unpack("<I2", raw, i * 2 - 1)
      l.species[i], l.nat[i] = s, national(s)
    end
    l.total = R.BORRIUS_COUNT
  else
    for s = 1, LAST_SPECIES do
      local n = national(s)
      if n > 0 and n <= NATIONAL and not l.species[n] then l.species[n] = s end
    end
    for n = 1, NATIONAL do l.nat[n] = n end
    l.total = NATIONAL
  end
  lists[mode] = l
  return l
end

local function bit(flags, n)
  if not n or n < 1 then return false end
  local byte = flags:byte((n - 1) // 8 + 1)
  return byte ~= nil and (byte >> ((n - 1) % 8)) & 1 == 1
end

-- the list ends at the last Pokemon seen, as the game's does
local cached
local function read(mode)
  mode = mode == 1 and 1 or 0
  local l = listOf(mode)
  local own, seen = mem.read(R.DEX_CAUGHT, 104), mem.read(R.DEX_SEEN, 104)
  local sig = mode .. own .. seen
  if cached and cached.sig == sig then return cached end
  local d = { sig = sig, mode = mode, list = l, own = own, seen = seen, count = 0, seenCount = 0, ownCount = 0 }
  for i = 1, l.total do
    local n = l.nat[i]
    if bit(seen, n) then d.count, d.seenCount = i, d.seenCount + 1 end
    if bit(own, n) then d.ownCount = d.ownCount + 1 end
  end
  cached = d
  return d
end

local function seenAt(d, index) return bit(d.seen, d.list.nat[index + 1]) end
local function ownAt(d, index) return bit(d.own, d.list.nat[index + 1]) end

local function place(d, sel, top)
  local row = math.max(0, math.min(d.count - 1, sel or 0))
  top = math.max(0, math.min(math.max(0, d.count - ROWS), top or 0))
  if d.count > 0 then top = math.max(row - ROWS + 1, math.min(row, top)) end
  return row, top
end

-- screen row `k`: its entry (0-based), and whether tapping it again opens it
function P.row(k, sel, top, mode)
  local d = read(mode)
  sel, top = place(d, sel, top)
  local index = top + k
  if index >= d.count then return nil end
  return index, index == sel and seenAt(d, index)
end

-- a page up or down, the cursor with it
function P.jump(step, sel, top, mode)
  local d = read(mode)
  sel, top = place(d, sel, top)
  top = math.max(0, math.min(math.max(0, d.count - ROWS), top + step * ROWS))
  return math.max(top, math.min(math.min(d.count - 1, top + ROWS - 1), sel)), top
end

-- the next Pokemon seen, round the end
function P.next(sel, mode)
  local d = read(mode)
  for k = 1, d.count do
    local j = (sel + k) % d.count
    if seenAt(d, j) then return j end
  end
  return sel
end

function P.open(sel, mode)
  local d = read(mode)
  return sel >= 0 and sel < d.count and seenAt(d, sel) and d.list.species[sel + 1] ~= nil
end

-- ---- backgrounds ----------------------------------------------------------------------------------------------------

local function tilemapBytes(cell)
  local t = {}
  for y = 0, 31 do
    for x = 0, 31 do t[#t + 1] = string.pack("<I2", cell(x, y)) end
  end
  return table.concat(t)
end

-- the paper is tile 14, which the game paints itself: rows of the card's white and its faint blue
local PAPER = 14
local STRIPES = string.rep(string.char(5 | 5 << 4, 5 | 5 << 4, 5 | 5 << 4, 5 | 5 << 4,
  4 | 4 << 4, 4 | 4 << 4, 4 | 4 << 4, 4 | 4 << 4), 4)
-- the entry page is a frame of nine pieces, split by a line under the picture
local FRAME = { [2] = { 4, 5, 0x404 }, [11] = { 7, 8, 0x407 }, [17] = { 10, 11, 0x40A } }
for y = 3, 10 do FRAME[y] = { 6, 1, 0x406 } end
for y = 12, 16 do FRAME[y] = { 9, 2, 0x409 } end

local maps = {}
local function backdrop(kind)
  local map = maps[kind]
  if not map then
    map = tilemapBytes(function(x, y)
      local row = kind == "entry" and FRAME[y]
      if not row or x > 29 then return PAPER end
      return row[x == 0 and 1 or x == 29 and 3 or 2]
    end)
    maps[kind] = map
  end
  local tiles = G.lz(R.DEX_TILES)
  tiles = tiles:sub(1, PAPER * 32) .. STRIPES .. tiles:sub((PAPER + 1) * 32 + 1)
  return gfx.tilemap{ tiles = tiles, map = map, palette = G.rom(R.DEX_PAL, 32), stride = 32, width = 240,
    height = 160, opaque = true }
end

-- slot 11 (unused by the text) holds the red of the D-pad's dots
local RED = 11
local function palette()
  local pal, bar = G.rom(R.DEX_PAL, 32), G.rom(R.DEX_BAR_PAL, 32)
  return pal:sub(1, 22) .. bar:sub(9, 10) .. bar:sub(7, 8) .. bar:sub(3, 6) .. bar:sub(31, 32)
end

local function put(c, x, y, codes, font)
  return c:text(x, y, codes, font or "normal", INK, SHADOW)
end

-- the game's button pictures in the bar: `tiles` of them side by side; returns the x after
local A, B, START, SELECT, PAD = 0, 1, 6, 9, 12
local function keyIcon(c, x, y, tile, tiles)
  tiles = tiles or 1
  for t = 0, tiles - 1 do
    local at = R.KEYPAD + (tile + t) * 32
    -- the D-pad shows the red dots of up (its tile) and down (the next tile's lower half)
    local low = tile == PAD and at + 32 or at
    c:blit(x + t * 8, y, G.rom(at, 16) .. G.rom(low + 0x1F0, 16), 0, 1, 1,
      { [1] = WHITE, [2] = GREY, [3] = LIGHT, [4] = RED })
  end
  return x + tiles * 8
end

local SOLID = string.rep(string.char(BAR | BAR << 4), 32)
local TITLE = G.enc("Pokémon List")
-- the header with the title and the footer; `left` and `right` are { { icon, tiles, word }, ... }
local function bars(c, left, right)
  for tx = 0, 29 do
    for _, ty in ipairs({ 0, 1, 18, 19 }) do c:tile(tx, ty, SOLID) end
  end
  c:text(120 - G.width(TITLE, "normal") // 2, 2, TITLE, "normal", WHITE, GREY)
  local x = 8
  for _, part in ipairs(left) do
    x = keyIcon(c, x, 150, part[1], part[2])
    x = c:text(x, 146, part[3], "small", WHITE, GREY) + 6
  end
  local w = 0
  for i, part in ipairs(right) do w = w + part[2] * 8 + G.width(part[3], "small") + (i > 1 and 5 or 0) end
  x = 236 - w
  for i, part in ipairs(right) do
    if i > 1 then x = x + 5 end
    x = keyIcon(c, x, 150, part[1], part[2])
    x = c:text(x, 146, part[3], "small", WHITE, GREY)
  end
end

local function number(c, x, y, n)
  x = put(c, x, y, G.enc("{NO}"), "small") + 1
  put(c, x, y, G.enc(string.format("%03d", n)), "small")
end

-- ---- the list -------------------------------------------------------------------------------------------------------

local MODE_WORD = { [0] = G.enc("Borrius"), [1] = G.enc("National") }
local PICK, OK, CANCEL = G.enc("Pick"), G.enc("OK"), G.enc("Cancel")
local DASHES = G.enc("-----")

-- st: { sel = entry under the cursor, top = first on screen, mode = 0 Borrius / 1 National }
function P.list(st)
  local d = read(st.mode)
  local sel, top = place(d, st.sel, st.top)
  local obj = G.obj()
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if top > 0 then obj:add(arrows:sub(129, 256), arrowPal, 192, 9, 16, 16) end
  if top + ROWS < d.count then obj:add(arrows:sub(129, 256), arrowPal, 192, 134, 16, 16, false, true) end
  local ball = G.rom(R.MENU_INFO, 64) .. G.rom(R.MENU_INFO + 16 * 32, 64)
  for i = 0, ROWS - 1 do
    local index, y = top + i, ROW_Y + i * PITCH
    if index >= d.count then break end
    if ownAt(d, index) then
      obj:add(ball, G.rom(R.DEX_BALL_PAL, 32), 56, y, 16, 16)
      local at = D.stats(d.list.species[index + 1])
      local type1, type2 = mem.u8(at + 6), mem.u8(at + 7)
      summary.typeChip(obj, type1, 136, y)
      if type2 ~= type1 then summary.typeChip(obj, type2, 168, y) end
    end
  end

  local sig = { sel, top, d.count, d.mode }
  local txt = G.picture("dexList", table.concat(sig, ";") .. d.sig, 240, 160, palette(), function(c)
    bars(c, { { SELECT, 3, MODE_WORD[d.mode] } }, { { PAD, 1, PICK }, { A, 1, OK }, { B, 1, CANCEL } })
    for i = 0, ROWS - 1 do
      local index, y = top + i, ROW_Y + i * PITCH
      if index >= d.count then break end
      if index == sel then put(c, 20, y, G.enc("▶")) end
      number(c, 28, y, index + 1)
      local name = seenAt(d, index) and D.speciesName(d.list.species[index + 1]) or DASHES
      put(c, 72, y, name)
    end
  end)

  return { bg = backdrop("list"), obj = obj:image(), txt = txt, sel = sel, top = top, up = top > 0,
    down = top + ROWS < d.count, mode = d.mode }
end

-- ---- an entry -------------------------------------------------------------------------------------------------------

-- the game's figures: feet and inches, and pounds with one decimal
local function height(decimetres)
  local inches = decimetres * 10000 // 254
  if inches % 10 >= 5 then inches = inches + 10 end
  local feet = inches // 120
  return string.format("%2d'%02d", feet, (inches - feet * 120) // 10)
end

local function weight(hectograms)
  local lbs = hectograms * 100000 // 4536
  if lbs % 10 >= 5 then lbs = lbs + 10 end
  return string.format("%4d.%d", lbs // 100, lbs % 100 // 10)
end

local QUOTES = 0xB2 -- the closing double quote the game writes after inches
local POKEMON, HT, WT, LBS = G.enc(" Pokémon"), G.enc("Ht"), G.enc("Wt"), G.enc(" lbs.")
local CRY, NEXT = G.enc("Cry"), G.enc("Next Data")
local UNKNOWN = G.enc("???????????")

function P.entry(st)
  local d = read(st.mode)
  local sel = math.max(0, math.min(d.count - 1, st.sel or 0))
  local n = sel + 1
  local sp = d.list.species[n]
  if not sp then return { bg = backdrop("entry"), obj = G.obj():image(), txt = G.picture("dexEntry", "none", 240, 160,
    palette(), function() end), sel = sel, mode = d.mode } end
  local own = ownAt(d, sel)
  local nat = d.list.nat[n]

  local obj = G.obj()
  obj:add(G.lz(mem.u32(R.FRONT_PICS + sp * 8)):sub(1, 2048), G.lz(mem.u32(R.PALETTES + sp * 8)):sub(1, 32), 152, 24,
    64, 64)

  local txt = G.picture("dexEntry", d.mode .. ";" .. n .. (own and "o" or "s"), 240, 160, palette(), function(c)
    bars(c, { { START, 3, CRY } }, { { A, 1, NEXT }, { B, 1, CANCEL } })
    local at = R.DEX_ENTRIES + nat * 36
    number(c, 16, 32, n)
    put(c, 44, 32, D.speciesName(sp))
    local category = own and G.str(at, 12) or UNKNOWN
    local x = put(c, 16, 48, category, "small")
    put(c, x, 48, POKEMON, "small")
    put(c, 16, 60, HT, "small")
    put(c, 16, 72, WT, "small")

    local tall = G.enc(own and height(mem.u16(at + 12)) or "??'??")
    local marks = { table.unpack(tall) }
    marks[#marks + 1] = QUOTES
    put(c, 51, 60, marks, "small")
    local heavy = G.enc(own and weight(mem.u16(at + 14)) or "????.?")
    x = put(c, 46, 72, heavy, "small")
    put(c, x, 72, LBS, "small")

    if own then
      -- the text sits at the left of its box, three lines
      local lines = G.lines(mem.u32(at + 16), 220)
      for i, line in ipairs(lines) do
        if i > 3 then break end
        c:text(14, 96 + (i - 1) * 14, line, "normal", INK, TEXT_SHADOW)
      end
    end
  end)

  return { bg = backdrop("entry"), obj = obj:image(), txt = txt, sel = sel, mode = d.mode }
end

return P
