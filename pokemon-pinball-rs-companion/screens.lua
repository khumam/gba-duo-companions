-- screens.lua: one function a page. Positions are game pixels on a 240 x 216 canvas: rows 0..191 are the game's
-- screen made 32 px taller, rows 192..215 the tab bar in the main menu's style.

local A = pack.require("art")
local R = A.R
local S = {}

local LABEL = { outline = A.BLACK, bold = true }                       -- the game's white outlined lettering
local function label(extra)
  local o = { outline = A.BLACK, bold = true }
  for k, v in pairs(extra or {}) do o[k] = v end
  return o
end
local GREY = { color = A.GREY }                                        -- the Pokedex window's thin text
local function grey(extra)
  local o = { color = A.GREY }
  for k, v in pairs(extra or {}) do o[k] = v end
  return o
end
local BLANK = "________"

-- pages are composed only when what they show changes
local composed = {}
local function picture(name, sig, build)
  local c = composed[name]
  if not c or c.sig ~= sig then
    local ink = A.ink(240, 216)
    build(ink)
    c = { sig = sig, bytes = ink:image() }
    composed[name] = c
  end
  return A.decode(c.bytes, 240, 216)
end

-- ---- the tab bar ---------------------------------------------------------------------------------------------
local TABS = { { "table", "TABLE", 37 }, { "dex", "POKéDEX", 98 }, { "hiscore", "HI-SCORE", 171 } }
local tabBytes, tabWidth = {}, {}
local function tabs(out, page)
  local b = tabBytes[page]
  if not b then
    local ink = A.ink(240, 24)
    ink:box(0, 0, 240, 24)
    for _, t in ipairs(TABS) do
      tabWidth[t[1]] = ink:text(t[3], 4, t[2], label({ align = "center", color = t[1] == page and A.YELLOW or A.WHITE }))
    end
    b = ink:image()
    tabBytes[page] = b
  end
  out.tabs = A.decode(b, 240, 24)
  -- the main menu's two flippers around the open word
  out.flippers = ""
  for _, t in ipairs(TABS) do
    if t[1] == page then
      local w = tabWidth[page] or 48
      out.flippers = gfx.sprite({ tiles = R.arrows, palette = R.arrowsPal, width = 240, height = 24, parts = {
        { x = t[3] - w // 2 - 16, y = 8, w = 16, h = 8, tile = 0, bank = 0 },
        { x = t[3] + (w + 1) // 2, y = 8, w = 16, h = 8, tile = 0, bank = 0, hflip = true },
      } })
    end
  end
  out.gear = page == "options" and "asset:gear-on.png" or "asset:gear.png"
end

-- ---- shared bits -----------------------------------------------------------------------------------------------
local function icon(rows, r, c, caught)
  if caught then
    A.put(rows, r, c, 0x11BA, 0x11BB); A.put(rows, r + 1, c, 0x11DA, 0x11DB)
  else
    A.put(rows, r, c, 0x11B8, 0x11B9); A.put(rows, r + 1, c, 0x11D8, 0x11D9)
  end
end

-- the hi-score screen's digits (8 x 16, a comma inside the cell before each group of three)
local function scoreCells(rows, r, endCol, value)
  local s = string.format("%d", math.min(value, 999999999999))
  local n = #s
  local base = A.EU and 0x280 or 0x160
  for i = 1, n do
    local right = n - i
    local t = 0x8000 | (base + ((right > 0 and right % 3 == 0) and 0x40 or 0) + s:byte(i) - 48)
    A.put(rows, r, endCol - right, t)
    A.put(rows, r + 1, endCol - right, t + 0x20)
  end
end

local BALLS = { [0] = "POKé BALL", "GREAT BALL", "ULTRA BALL", "MASTER BALL" }

-- ---- Table: the live game, then the area's Pokemon -------------------------------------------------------------
function S.table(d)
  local out = {}
  local frame = A.dexFrame("normal")
  -- the title is this board's name, so take the frame's own lettering off its line
  for c = 4, 25 do frame[0][c + 1], frame[1][c + 1] = 0x0007, 0x0027 end
  for r = 0, 13 do
    for c = 1, 30 do
      if frame[r][c] >= 0x54 and frame[r][c] <= 0x59 then frame[r][c] = 3 end     -- no weight point here
    end
  end
  for r = 14, 23 do frame[r][2] = 1 end                                           -- nor the list's scroll bar
  local cells = A.blankMap(0x001F)
  for i = 1, 8 do
    local m = d.mons[i]
    if m then icon(cells, 16 + ((i - 1) % 4) * 2, i <= 4 and 3 or 16, m.caught) end
  end
  local digits = A.blankMap(0)
  scoreCells(digits, 5, 27, d.playing and d.score or d.best)
  out.bg = A.tilemap({
    { R.dexTiles, frame, A.dexPalette(d.board) },
    { R.dexLabels, cells, A.dexPalette(0) },
    { R.hsText, digits, R.hsPal },
  })

  local sig = { d.board, d.playing and 1 or 0, d.shown or -1, d.nameSig, d.lastLabel, d.balls, d.coins, d.caught, d.mult,
    d.ball, d.get, d.evo, d.bonus and 1 or 0, d.seen, d.own, d.areaName, d.tier }
  for i = 1, 8 do sig[#sig + 1] = d.mons[i] and d.mons[i].sig or "-" end
  out.ink = picture("table", table.concat(sig, "|"), function(ink)
    local title = d.board == 1 and "SAPPHIRE" or "RUBY"
    local w = ink:text(120, 0, title, label({ align = "center" }))
    if not d.playing then
      ink:arrow(120 - w // 2 - 12, 4, "l")
      ink:arrow(120 + w // 2 + 7, 4, "r")
    end
    if d.playing then
      ink:text(112, 14, d.name or A.codes(BLANK), grey({ rom = d.name ~= nil }))
    else
      ink:text(112, 14, "NOT PLAYING", GREY)
    end
    ink:text(112, 27, d.playing and "SCORE" or "HI-SCORE", LABEL)
    if d.playing then
      ink:text(112, 55, "BALLS", LABEL)
      ink:text(154, 55, tostring(d.balls), GREY)
      ink:text(172, 55, "COINS", LABEL)
      ink:text(222, 55, tostring(d.coins), grey({ align = "right" }))
      ink:text(112, 69, "CAUGHT", LABEL)
      ink:text(162, 69, tostring(d.caught), GREY)
      if d.mult > 0 then ink:text(222, 69, "x" .. d.mult, label({ align = "right", color = A.YELLOW })) end
      ink:text(24, 90, BALLS[d.ball] or "", GREY)
      if d.bonus then
        ink:text(222, 90, "BONUS STAGE", grey({ align = "right" }))
      else
        ink:text(222, 90, "GET " .. d.get .. "   EVO " .. d.evo, grey({ align = "right" }))
      end
    else
      ink:text(112, 55, "SEEN", LABEL)
      ink:text(150, 55, tostring(d.seen), GREY)
      ink:text(112, 69, "CAUGHT", LABEL)
      ink:text(162, 69, tostring(d.own), GREY)
      ink:text(24, 90, "Tap a name for its Pokédex entry.", GREY)
    end
    ink:text(60, 70, d.lastLabel, label({ align = "center" }))
    -- the area shown, and which arrow tier
    ink:arrow(18, 116, "l")
    ink:text(80, 112, d.areaName, label({ align = "center", color = d.here and A.YELLOW or A.WHITE }))
    ink:arrow(138, 116, "r")
    ink:text(224, 112, d.tier == 1 and "3 ARROWS" or "2 ARROWS", label({ align = "right" }))
    for i = 1, 8 do
      local m = d.mons[i]
      if m then
        local x, y = i <= 4 and 40 or 144, 128 + ((i - 1) % 4) * 16
        ink:text(x, y, m.name or A.codes(BLANK), { rom = m.name ~= nil, outline = A.BLACK })
      end
    end
  end)
  out.por = A.portrait(d.shown)
  for i = 1, 8 do out["has" .. i] = d.mons[i] ~= nil end
  tabs(out, "table")
  return out
end

-- ---- Pokedex: the game's own screen -----------------------------------------------------------------------------
local function digit3(cells, r, c, n, top, bottom)
  for i, v in ipairs({ n // 100 % 10, n // 10 % 10, n % 10 }) do
    A.put(cells, r, c + i - 1, top + v)
    if bottom then A.put(cells, r + 1, c + i - 1, bottom + v) end
  end
end

function S.dex(d)
  local out = {}
  local cells = A.blankMap(0x001F)
  A.put(cells, 2, 3, 0x11A0, 0x11A1); A.put(cells, 3, 3, 0x11C0, 0x11C1)          -- No.
  digit3(cells, 2, 5, d.number, 0x1020, 0x1040)
  A.put(cells, 4, 23, 0x11E1, 0x11E2, 0x11E3, 0x11E4, 0x11E5, 0x11E6)             -- POKéMON
  A.put(cells, 5, 23, 0x1201, 0x1202, 0x1203, 0x1204, 0x1205, 0x1206)
  -- height and weight: blank is digit 10, the unseen dash digit 11
  local h, w = d.ht or { 11, 11, 11, 11 }, d.wt or { 11, 11, 11, 11, 11 }
  A.put(cells, 6, 14, 0x11A2, 0x11A3, 0x1020 + h[1], 0x1020 + h[2], 0x11A4, 0x1020 + h[3], 0x1020 + h[4],
    0x11A5, 0x11A6)
  A.put(cells, 7, 14, 0x11C2, 0x11C3, 0x1040 + h[1], 0x1040 + h[2], 0x104A, 0x1040 + h[3], 0x1040 + h[4])
  A.put(cells, 7, 22, 0x11C5, 0x11C6)
  A.put(cells, 8, 14, 0x11A7, 0x11A8, 0x1000 + w[1], 0x1000 + w[2], 0x1000 + w[3], 0x1000 + w[4], 0x1000 + w[5])
  A.put(cells, 8, 22, 0x11AA, 0x11AB)
  A.put(cells, 9, 14, 0x11C7, 0x11C8, 0x11C9)
  A.put(cells, 9, 21, 0x11CA, 0x11CB)

  if not d.desc then
    for i = 1, 5 do
      local e = d.rows[i]
      if e then
        local r = 14 + (i - 1) * 2
        icon(cells, r, 4, e.caught)
        A.put(cells, r, 6, 0x11A0, 0x11A1); A.put(cells, r + 1, 6, 0x11C0, 0x11C1)
        digit3(cells, r, 8, e.number, 0x2020, 0x2040)
      end
    end
    A.put(cells, 18, 20, 0x11AD, 0x11AE, 0x11AF, 0x11B0, 0x11B1)                  -- Seen
    A.put(cells, 19, 20, 0x11CD, 0x11CE, 0x11CF, 0x11D0, 0x11D1)
    digit3(cells, 19, 25, d.seen, 0x2000)
    A.put(cells, 20, 20, 0x11B3, 0x11B4, 0x11B5, 0x11B6, 0x11B7)                  -- Own
    A.put(cells, 21, 20, 0x11D3, 0x11D4, 0x11D5, 0x11D6, 0x11D7)
    digit3(cells, 20, 25, d.own, 0x2020, 0x2040)
  end
  local pal = A.dexPalette(0)
  out.bg = A.tilemap({
    { R.dexTiles, A.dexFrame(d.desc and "desc" or "normal"), pal },
    { R.dexLabels, cells, pal },
  })

  local sig = { d.sel, d.top, d.desc and 1 or 0, d.flag, d.seen, d.own }
  for i = 1, 5 do sig[#sig + 1] = d.rows[i] and d.rows[i].flag or "-" end
  out.ink = picture("dex", table.concat(sig, "|"), function(ink)
    ink:text(112, 14, d.name or A.codes(BLANK), grey({ rom = d.name ~= nil }))
    ink:text(180, 31, d.category or A.codes(BLANK), grey({ rom = d.category ~= nil, gap = 6, align = "right" }))
    if d.flag == 4 then ink:text(60, 70, d.desc and "BACK" or "DESCRIPTION", label({ align = "center" })) end
    if d.desc then
      for i, line in ipairs(d.lines) do ink:text(16, 82 + (i - 1) * 14, line, grey({ rom = true })) end
    else
      for i, line in ipairs(d.where) do ink:text(24, 82 + (i - 1) * 11, line, GREY) end
      for i = 1, 5 do
        local e = d.rows[i]
        if e then
          ink:text(96, 112 + (i - 1) * 16, e.name or A.codes("_______"), { rom = e.name ~= nil })
        end
      end
      ink:arrow(188, 117, "u"); ink:arrow(208, 115, "u"); ink:arrow(208, 120, "u")
      ink:arrow(188, 181, "d"); ink:arrow(208, 178, "d"); ink:arrow(208, 183, "d")
      ink:fill(11, 116 + 66 * d.top // 200, 5, 8, A.BLACK)
      ink:fill(12, 117 + 66 * d.top // 200, 3, 6, A.YELLOW)
    end
  end)
  out.por = A.portrait(d.flag > 0 and d.sel or nil, d.flag ~= 4)
  out.cursor = ""
  if not d.desc then
    out.cursor = gfx.sprite({ tiles = R.dexObj, palette = R.dexObjPal, width = 240, height = 216,
      parts = { { x = 20, y = 112 + (d.sel - d.top) * 16, w = 16, h = 16, tile = 0, bank = 0 } } })
  end
  out.list, out.text = not d.desc, d.desc
  tabs(out, "dex")
  return out
end

-- ---- Hi-score: the game's own screen, one board at a time --------------------------------------------------------
local ORDINAL = {
  { { 3, 0x8001, 0x8002 }, { 3, 0x8021, 0x8022 } },
  { { 2, 0x8003, 0x8004, 0x8005 }, { 2, 0x8023, 0x8024, 0x8025 } },
  { { 2, 0x8006, 0x8007, 0x8008 }, { 2, 0x8026, 0x8027, 0x8028 } },
  { { 2, 0x8009, 0x800A, 0x800B }, { 2, 0x8029, 0x802A, 0x802B } },
  { { 2, 0x3040, 0x8041, 0x8042 }, { 2, 0x3060, 0x8061, 0x8062 } },
  { { 2, 0x8043, 0x8044, 0x8045 }, { 2, 0x8063, 0x8064, 0x8065 } },
  { { 2, 0x8046, 0x8047, 0x8048 }, { 2, 0x8066, 0x8067, 0x8068 } },
  { { 2, 0x8049, 0x804A, 0x804B }, { 2, 0x8069, 0x806A, 0x806B } },
}
local function run(from, to) local t = {} for v = from, to do t[#t + 1] = v end return table.unpack(t) end

local function header(rows, board)
  local line = A.EU and 0x4D or 0x0D
  for r = 0, 1 do
    local d = r * 0x20
    local function at(c, ...) A.put(rows, r, c, ...) end
    local function shift(...) local t = { ... } for i = 1, #t do t[i] = t[i] + d end return table.unpack(t) end
    if board == 0 then
      at(0, shift(0x800C))
      for c = 1, 28 do at(c, shift(0x8000 | line)) end
      if A.EU then
        at(3, shift(run(0x804E, 0x8057)))
        at(21, shift(run(0x8311, 0x8316)))
      else
        at(3, shift(run(0x800E, 0x8017)))
        at(20, shift(run(0x8018, 0x801E)))
      end
      at(29, shift(0x801F))
    else
      local bank = A.EU and 0xA000 or 0x8000
      at(0, shift(bank | 0x4C))
      for c = 1, 28 do at(c, shift(bank | 0x4D)) end
      at(3, shift(run(bank | 0x4E, bank | 0x57)))
      if A.EU then
        at(18, shift(bank | 0x58, run(bank | 0x318, bank | 0x31E)))
        at(26, shift(bank | 0x320, bank | 0x321))
      else
        at(18, shift(run(bank | 0x58, bank | 0x5E)))
        at(25, shift(bank | 0x21D, bank | 0x21E))
      end
      at(29, shift(bank | 0x5F))
    end
  end
end

function S.hiscore(d)
  local out = {}
  local rows = A.blankMap(0)
  header(rows, d.board)
  local glyphBase = A.EU and { one = 0x80, rest = 0x140 } or { one = 0x80, rest = 0xA0 }
  for i = 1, 8 do
    local e = d.entries[i]
    local top = i == 1 and 2 or i * 2 + 1
    A.put(rows, top, ORDINAL[i][1][1], table.unpack(ORDINAL[i][1], 2))
    A.put(rows, top + 1, ORDINAL[i][2][1], table.unpack(ORDINAL[i][2], 2))
    for j = 1, 4 do
      local t = mem.u16(R.nameTable + (e.name[j] % 64) * 2)
      local col = 5 + j
      if i > 1 then
        A.put(rows, top, col, 0x8000 | (glyphBase.rest + t)); A.put(rows, top + 1, col, 0x8000 | (glyphBase.rest + t + 0x20))
      elseif A.EU then
        A.put(rows, 2, col, 0x8000 | (glyphBase.one + t)); A.put(rows, 3, col, 0x8000 | (glyphBase.one + t + 0x20))
      else
        A.put(rows, 3, col, 0x8000 | (glyphBase.one + t))                  -- the first name is one tile tall
      end
    end
    -- 15 places, a comma inside the 3rd, 6th, 9th and 12th
    local base = i == 1 and (A.EU and 0x9200 or 0x90E0) or (A.EU and 0x8280 or 0x8160)
    local s = string.format("%d", math.min(e.score, 999999999999999))
    for k = 0, 14 do
      local at = k - (15 - #s)
      local digit = at >= 0 and s:byte(at + 1) - 48 or 10
      local t = base + (((k == 2 or k == 5 or k == 8 or k == 11) and 0x40) or 0) + digit
      A.put(rows, top, 12 + k, t)
      A.put(rows, top + 1, 12 + k, t + 0x20)
    end
  end
  out.bg = A.tilemap({
    { R.hsTiles, A.hsFrame(d.board), R.hsPal },
    { R.hsText, rows, R.hsPal },
  })
  out.ink = picture("hiscore", tostring(d.board), function(ink)
    local names = { "RUBY", "SAPPHIRE" }
    for i, x in ipairs({ 72, 168 }) do
      local on = d.board == i - 1
      local w = A.width(A.codes(names[i]), { bold = true })
      ink:text(x, 168, names[i], label({ align = "center", color = on and A.YELLOW or A.WHITE }))
      if on then
        ink:arrow(x - w // 2 - 10, 172, "r")
        ink:arrow(x + w // 2 + 5, 172, "l")
      end
    end
  end)
  tabs(out, "hiscore")
  return out
end

-- ---- Options: the game's own screen, holding the app's settings and the button config ---------------------------
local CELLS = {                                     -- BG0 of the game's Options screen, its rows 8..17
  [8] = { { 2, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x6B, 0x74 } },
  [9] = { { 2, 0x86, 0x87, 0x88, 0x89, 0x8A, 0x8B, 0x94 } },
  [10] = { { 5, 0x00, 0x01, 0x02, 0x03 }, { 12, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11 } },
  [11] = { { 5, 0x20, 0x21, 0x22, 0x23 }, { 12, 0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x31 } },
  [12] = { { 5, 0x40, 0x41, 0x42, 0x43 }, { 12, 0x4C, 0x4D, 0x4E, 0x4F, 0x50, 0x51 } },
  [13] = { { 5, 0x04, 0x05, 0x06, 0x07 }, { 12, 0x6C, 0x6D, 0x6E, 0x6F, 0x70 } },
  [14] = { { 5, 0x24, 0x25, 0x26, 0x27 }, { 12, 0x8C, 0x8D, 0x8E, 0x8F, 0x90 } },
  [15] = { { 5, 0x44, 0x45, 0x46, 0x47 }, { 12, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17 } },
  [16] = { { 5, 0x71, 0x72, 0x73 }, { 12, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37 } },
  [17] = { { 5, 0x91, 0x92, 0x93 }, { 12, 0x52, 0x53, 0x54, 0x55, 0x56, 0x57 } },
}
-- key mask -> the options screen's button picture: { tile, width }
local KEYS = { [1] = { 4, 8 }, [2] = { 5, 8 }, [4] = { 14, 8 }, [8] = { 10, 8 }, [0x10] = { 19, 8 },
  [0x20] = { 21, 8 }, [0x40] = { 18, 8 }, [0x80] = { 20, 8 }, [0x100] = { 8, 16 }, [0x200] = { 6, 16 } }
local WIDE = { "OFF", "ON", "EXTRA" }

function S.options(d)
  local out = {}
  local cells = A.blankMap(0x001F)
  for r, list in pairs(CELLS) do
    for _, c in ipairs(list) do A.put(cells, r + 2, c[1], table.unpack(c, 2)) end
  end
  out.bg = A.tilemap({ { R.optTiles, A.optFrame(), R.optPal }, { R.optLabels, cells, R.optPal } })

  out.ink = picture("options", d.note, function(ink)
    ink:text(14, 15, "GAME CHANGES", LABEL)
    ink:text(128, 15, "WIDE VIEW", LABEL)
    local option = { outline = A.GREY, bold = true }
    ink:text(36, 33, "ON", option)
    ink:text(36, 47, "OFF", option)
    for i, w in ipairs(WIDE) do ink:text(142, 31 + (i - 1) * 12, w, option) end
    ink:text(24, 160, d.note, GREY)
  end)
  -- the game's yellow marker; the layout moves it to the app's own setting
  out.marker = gfx.sprite({ tiles = R.optObj, palette = R.optObjPal, width = 8, height = 8,
    parts = { { x = 0, y = 0, w = 8, h = 8, tile = 3, bank = 0 } } })

  local parts = {
    { x = 192, y = 8, w = 32, h = 8, tile = 64, bank = 2 }, { x = 192, y = 16, w = 32, h = 8, tile = 96, bank = 2 },
    { x = 192, y = 24, w = 32, h = 8, tile = 128, bank = 2 }, { x = 192, y = 32, w = 32, h = 8, tile = 160, bank = 2 },
    { x = 192, y = 40, w = 32, h = 8, tile = 192, bank = 2 }, { x = 192, y = 48, w = 32, h = 8, tile = 224, bank = 2 },
  }
  local function add(x, y, w, tile) parts[#parts + 1] = { x = x, y = y, w = w, h = 8, tile = tile, bank = 0 } end
  add(72, 100 + math.min(d.type, 4) * 12, 8, 3)
  for i = 1, 5 do
    local first, second = KEYS[d.keys[i][1]], KEYS[d.keys[i][2]]
    local y = 100 + (i - 1) * 12
    if first then add(156, y, first[2], first[1]) end
    if second then
      local x = 156 + (first and first[2] or 0)
      add(x, y, 8, 42)                                   -- "+"
      add(x + 8, y, second[2], second[1])
    end
  end
  -- the options sprites are laid out two-dimensionally: a 16 px wide part is two tiles in one row, which is
  -- what one row of a 1D part reads too
  out.spr = gfx.sprite({ tiles = R.optObj, palette = R.optObjPal, width = 240, height = 216, parts = parts })
  tabs(out, "options")
  return out
end

-- ---- waiting: nothing to read yet ------------------------------------------------------------------------------
function S.waiting()
  local out = {}
  local frame = A.dexFrame("plain")
  for c = 4, 25 do frame[0][c + 1], frame[1][c + 1] = 0x0007, 0x0027 end
  out.bg = A.tilemap({ { R.dexTiles, frame, A.dexPalette(0) } })
  out.ink = picture("waiting", "1", function(ink)
    ink:text(120, 14, "POKéMON PINBALL", label({ align = "center", scale = 2 }))
    ink:text(120, 40, "RUBY & SAPPHIRE", label({ align = "center", scale = 2, color = A.YELLOW }))
    ink:text(120, 120, "GBA Duo companion pack", grey({ align = "center" }))
    ink:box(88, 140, 64, 24)
    ink:text(120, 144, "OPEN", label({ align = "center" }))
  end)
  out.mon1, out.mon2, out.mon3 = A.portrait(0), A.portrait(3), A.portrait(6)
  return out
end

-- ---- a catch ------------------------------------------------------------------------------------------------------
local alertBytes, alertFor
function S.alert(name)
  if alertFor ~= name then
    local ink = A.ink(240, 24)
    ink:box(0, 0, 240, 24)
    ink:text(120, 4, "GOTCHA! " .. name .. " WAS CAUGHT!", label({ align = "center", color = A.YELLOW }))
    alertBytes, alertFor = ink:image(), name
  end
  return A.decode(alertBytes, 240, 24)
end

return S
