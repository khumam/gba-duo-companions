-- The Settings screen, drawn like the game's: the same backdrop (from the ROM), header with the page's title and
-- dots, six rows with the cursor, and the description window below. The game has three pages (General, Battle,
-- Audio); the pack adds a fourth, "Companion", that holds GAME CHANGES and WIDE VIEW.
-- Rows show the value the game keeps in the save. With GAME CHANGES on, a tap on a value moves it to the next one
-- the way the game's own right arrow does, for the rows whose storage was found (NOTES.md); the others are read-only.

local G = pack.require("gfx")
local R = pack.require("rom")
local D = pack.require("data")

local SET = R.SETTINGS
local ROWS_ON_SCREEN, PITCH = 6, 14
local FIRST = 42 -- top of the first row
local NAME_X, VALUE_X = 18, 128

-- canvas colours of the text picture
local WHITE, GREY, RED, ORANGE, LIGHT, DEEP, DARK, GREEN, PANEL, SPOT, SPOT_SHADOW, PALE =
  1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12
local NAME, TITLE, VALUE, INK = { WHITE, GREY }, { ORANGE, RED }, { LIGHT, DEEP }, { GREY, PALE }

local O = {}

-- ---- storage -------------------------------------------------------------------------------------------------------
-- Each maker returns the row's reader (the 1-based index of the value shown, nil when the save holds none the pack
-- can read) and, when the storage was found and checked, its writer.

local function sb2()
  local p = mem.u32(R.SB2_PTR)
  if p >= 0x02000000 and p < 0x02040000 then return p end
end

-- Two values kept as a flag: the flag set means the second value (the lists run Off, On or On, Off).
local function flagRow(id)
  return function() return D.flag(id) and 2 or 1 end, function(idx) return D.setFlag(id, idx == 2) end
end

-- n values kept in a var, 0 for the first.
local function varRow(id, n)
  return function()
    local v = D.var(id)
    if v < n then return v + 1 end
  end, function(idx) return D.setVar(id, idx - 1) end
end

-- n values kept in a byte of save block 2, 1 for the first.
local function byteRow(offset, n)
  return function()
    local p = sb2()
    local v = p and mem.u8(p + offset) or 0
    if v >= 1 and v <= n then return v end
  end, function(idx)
    local p = sb2()
    if not p then return false, "no save block" end
    return mem.write(p + offset, string.char(idx))
  end
end

-- one bit of a byte of save block 2
local function bitRow(offset, bit)
  return function()
    local p = sb2()
    return p and (mem.u8(p + offset) >> bit) & 1 == 1 and 2 or 1
  end, function(idx)
    local p = sb2()
    if not p then return false, "no save block" end
    local v = mem.u8(p + offset)
    v = idx == 2 and (v | (1 << bit)) or (v & ~(1 << bit))
    return mem.write(p + offset, string.char(v))
  end
end

local function frameRow()
  return function()
    local p = sb2()
    local v = p and (mem.u8(p + 0x14) >> 3) or 0
    if v < 10 then return v + 1 end
  end, function(idx)
    local p = sb2()
    if not p then return false, "no save block" end
    return mem.write(p + 0x14, string.char((mem.u8(p + 0x14) & 7) | ((idx - 1) << 3)))
  end
end

-- Shift / Set / Semi-Shift: Set is a bit of save block 2, Semi-Shift a flag
local function styleRow()
  return function()
    local p = sb2()
    if p and (mem.u8(p + 0x15) >> 1) & 1 == 1 then return 2 end
    return D.flag(0x9F1) and 3 or 1
  end, function(idx)
    local p = sb2()
    if not p then return false, "no save block" end
    local v = mem.u8(p + 0x15)
    v = idx == 2 and (v | 2) or (v & ~2)
    local ok, why = mem.write(p + 0x15, string.char(v))
    if not ok then return false, why end
    return D.setFlag(0x9F1, idx == 3)
  end
end

-- Regular / Exp. Share / Capped Exp. Share: two flags
local function expRow()
  return function()
    if not D.flag(0x9F2) then return 1 end
    return D.flag(0x16E0) and 3 or 2
  end, function(idx)
    local ok, why = D.setFlag(0x9F2, idx ~= 1)
    if not ok then return false, why end
    return D.setFlag(0x16E0, idx == 3)
  end
end

-- After 1 Ball / Always / Always Best Ball: two flags
local function ballRow()
  return function()
    if D.flag(0x8D7) then return 3 end
    return D.flag(0x1704) and 2 or 1
  end, function(idx)
    local ok, why = D.setFlag(0x8D7, idx == 3)
    if not ok then return false, why end
    return D.setFlag(0x1704, idx >= 2)
  end
end

-- read-only: how hard the battles are (a flag and a var that also move Item Restrictions)
local function difficultyRow()
  return function()
    if not D.flag(0x16DC) then return 1 end
    local v = D.var(0x50DF)
    if v == 0 then return 2 elseif v == 2 then return 3 elseif v == 3 then return 4 end
    return 1
  end
end

-- read-only: Low, Medium, High are 1, 0, 2 in the var
local function qualityRow()
  return function()
    local v = D.var(0x50E2)
    if v == 1 then return 1 elseif v == 0 then return 2 elseif v == 2 then return 3 end
  end
end

local function unknownRow() return function() return nil end end

-- ---- the rows ------------------------------------------------------------------------------------------------------

-- text of the game: codes, 0xF8 n (a button) as 0x200 + n, 0xF9 n as 0x100 + n; the first line only
local function codes(addr, max)
  local raw, out, i = mem.read(addr, max or 64), {}, 1
  while i <= #raw do
    local c = raw:byte(i)
    if c == 0xFF or c == 0xFE then break end
    if c == 0xF8 or c == 0xF9 then
      i = i + 1
      out[#out + 1] = (c == 0xF8 and 0x200 or 0x100) + (raw:byte(i) or 0)
    else
      out[#out + 1] = c
    end
    i = i + 1
  end
  return out
end

local function inRom(p) return p >= 0x08000000 and p < 0x0A000000 end

-- the entries of a theme table: { name codes, song id }
local themes = {}
local function themeTable(at, size)
  local t = themes[at]
  if t then return t end
  t = {}
  for i = 0, 79 do
    local name = mem.u32(at + size * i)
    if not inRom(name) then break end
    t[#t + 1] = { name = codes(name, 40), id = size > 4 and mem.u16(at + size * i + 4) or 0 }
  end
  themes[at] = t
  return t
end

-- name, value list and description of entry k of a table of the ROM
local function entry(base, k)
  local at = base + 12 * k
  return mem.u32(at), mem.u32(at + 4), mem.u32(at + 8)
end

local function row(base, k, count, get, set)
  local name, list, desc = entry(base, k)
  local r = { name = codes(name, 24), desc = codes(desc, 60), get = get, set = set, n = count, values = {} }
  for i = 0, count - 1 do r.values[i + 1] = codes(mem.u32(list + 4 * i), 24) end
  return r
end

local pages

local function build()
  local g, b = SET.general, SET.battle
  local frame = (function()
    local get, set = frameRow()
    local _, _, desc = entry(g, 7)
    local r = { name = codes(SET.frame, 8), desc = codes(desc, 60), get = get, set = set, n = 10, values = {} }
    for i = 1, 10 do r.values[i] = G.enc("Frame " .. i) end
    return r
  end)()
  pages = {
    { title = codes(SET.titles[1], 24), rows = {
      row(g, 0, 5, varRow(0x506D, 5)),
      row(g, 1, 3, byteRow(0x13, 3)),
      row(g, 2, 2, flagRow(0x901)),
      row(g, 3, 3, varRow(0x5045, 3)),
      row(g, 4, 2, unknownRow()), -- Puzzle Difficulty: the save's place for it was not found
      row(g, 5, 4, varRow(0x50E4, 4)),
      row(g, 6, 2, flagRow(0x902)),
      frame,
    } },
    { title = codes(SET.titles[2], 24), rows = {
      row(b, 0, 2, bitRow(0x15, 2)),
      row(b, 1, 3, styleRow()),
      row(b, 2, 4, difficultyRow()),
      row(b, 3, 4, (varRow(0x50E6, 4))), -- read-only: Expert and Insane force it
      row(b, 4, 3, expRow()),
      row(b, 5, 2, varRow(0x50E3, 2)),
      row(b, 6, 2, flagRow(0x16EB)),
      row(b, 7, 3, ballRow()),
      row(b, 8, 2, flagRow(0x903)),
      row(b, 9, 2, flagRow(0x2F6)),
      row(b, 10, 2, flagRow(0x1705)),
      row(b, 11, 3, varRow(0x50E5, 3)),
    } },
    { title = codes(SET.titles[3], 24), rows = {} },
  }
  -- the audio page: themes are read from the song tables, the rest from the save; all read-only (the game's sound
  -- engine has to be told)
  local function theme(k, at, size, var, byIndex)
    local name, _, desc = entry(g, k)
    return { name = codes(name, 24), desc = codes(desc, 60), n = 0, show = function()
      local list, v = themeTable(at, size), D.var(var)
      if byIndex then return list[v + 1] and list[v + 1].name end
      for _, t in ipairs(list) do
        if t.id == v then return t.name end
      end
    end }
  end
  pages[3].rows = {
    theme(10, SET.overworld, 8, 0x506E, true),
    theme(11, SET.wild, 12, 0x506F, false),
    theme(12, SET.trainer, 8, 0x5070, false),
    row(g, 13, 3, qualityRow()),
    row(g, 14, 2, (bitRow(0x15, 0))),
    row(g, 15, 2, (flagRow(0x1703))),
    row(g, 16, 2, (flagRow(0x904))),
    row(g, 17, 2, (flagRow(0x905))),
  }
  pages[2].rows[3].set = nil
  pages[2].rows[4].set = nil
  -- the pack's own page
  pages[4] = { title = G.enc("Companion Options"), rows = {
    { name = G.enc("Game Changes"), desc = G.enc("Let taps change the game."), n = 0, special = "changes" },
    { name = G.enc("Wide View"), desc = G.enc("Show more of the game's map."), n = 0, special = "wide" },
  } }
end

local function ensure()
  if not pages then build() end
  return pages
end

-- the value of a row as codes: nil when the game's save holds none this pack can read
local function show(r)
  if r.show then return r.show() end
  local idx = r.get and r.get()
  return idx and r.values[idx]
end

-- ---- state ---------------------------------------------------------------------------------------------------------

local state = { page = 0, row = 0, top = 0 }

-- Keeps the cursor on screen (the window of six rows moves by the least).
local function place(row, top, count)
  row = math.max(0, math.min(count - 1, row))
  top = math.max(0, math.min(math.max(0, count - ROWS_ON_SCREEN), top))
  if row < top then top = row elseif row > top + ROWS_ON_SCREEN - 1 then top = row - ROWS_ON_SCREEN + 1 end
  return row, top
end

-- The app's state keys carry the page and the row; the window's top is kept here.
function O.sync(page, row)
  local p = ensure()
  page = math.max(0, math.min(#p - 1, page))
  if page ~= state.page then state.top = 0 end
  state.page = page
  state.row, state.top = place(row, state.top, #p[page + 1].rows)
  return state.page, state.row
end

-- Tap on slot `slot` of the six on screen; `change` moves its value on. Returns the page and row to keep and
-- false when the write was refused (the app has GAME CHANGES off).
function O.tap(slot, change)
  local p = ensure()
  local r = state.top + slot
  local rows = p[state.page + 1].rows
  if r >= #rows then return state.page, state.row, true end
  local row = rows[r + 1]
  if change and row.set and row.get then
    local ok = row.set((row.get() or 0) % row.n + 1)
    if not ok then return state.page, r, false end
  end
  state.row = r
  return state.page, r, true
end

-- A page to the left or the right of this one.
function O.pageStep(d)
  local p = ensure()
  state.page = (state.page + d) % #p
  state.row, state.top = 0, 0
  return state.page, 0
end

-- A row up or down (the arrows of the list).
function O.rowStep(d)
  local p = ensure()
  state.row, state.top = place(state.row + d, state.top, #p[state.page + 1].rows)
  return state.page, state.row
end

-- ---- art -----------------------------------------------------------------------------------------------------------

local pal
local function palette()
  if not pal then
    pal = G.bank{ [WHITE] = G.rgb("#ffffff"), [GREY] = G.rgb("#636363"), [RED] = G.rgb("#e70808"),
      [ORANGE] = G.rgb("#ffbd73"), [LIGHT] = G.rgb("#a5c6f7"), [DEEP] = G.rgb("#3152ce"), [DARK] = G.rgb("#107b52"),
      [GREEN] = G.rgb("#29ce8c"), [PANEL] = G.rgb("#39394a"), [SPOT] = G.rgb("#efefef"),
      [SPOT_SHADOW] = G.rgb("#848484"), [PALE] = G.rgb("#d6d6ce") }
  end
  return pal
end

local function backdrop()
  return gfx.tilemap{ tiles = G.lz(SET.tiles), map = G.lz(SET.map), palette = G.lz(SET.pal), stride = 32,
    width = 240, height = 160, opaque = true }
end

-- the description window: a frame that darkens outward, white inside, its corners cut
local CORNER = { "bbbbbbbb", "bbcccccc", "bccddddd", "bcddddee", "bcdddeff", "bcddefgh", "bcdefgww", "bcdefhww" }
local CORNER_COL = { b = 1, c = 2, d = 3, e = 4, f = 5, h = 6, g = 7, w = 8 }
local WIN_TOP, WIN_H = 128, 32

local winPal
local function windowPicture()
  if not winPal then
    winPal = G.bank{ [1] = G.rgb("#212121"), [2] = G.rgb("#293131"), [3] = G.rgb("#4a4a6b"), [4] = G.rgb("#736b84"),
      [5] = G.rgb("#8c8cce"), [6] = G.rgb("#ded6de"), [7] = G.rgb("#adbdad"), [8] = G.rgb("#ffffff") }
  end
  -- laid down as whole 8 x 8 tiles (a pixel at a time would be 7,680 plots): the window is the same along its
  -- middle, so only the two ends of each tile row differ
  local function value(x, y)
    local dx, dy = math.min(x, 239 - x), math.min(y, WIN_H - 1 - y)
    if dx < 8 and dy < 8 then return CORNER_COL[CORNER[dy + 1]:sub(dx + 1, dx + 1)] end
    local d = math.min(dx, dy)
    return d <= 5 and d + 1 or 8
  end
  local function tileBytes(tx, ty)
    local bytes = {}
    for y = 0, 7 do
      for x = 0, 7, 2 do
        bytes[#bytes + 1] = string.char(value(tx * 8 + x, ty * 8 + y) | (value(tx * 8 + x + 1, ty * 8 + y) << 4))
      end
    end
    return table.concat(bytes)
  end
  return G.picture("optionWindow", "w", 240, 160, winPal, function(c)
    for ty = 0, WIN_H // 8 - 1 do
      local left, middle, right = tileBytes(0, ty), tileBytes(1, ty), tileBytes(29, ty)
      for tx = 0, 29 do
        c:tile(tx, WIN_TOP // 8 + ty, tx == 0 and left or tx == 29 and right or middle)
      end
    end
  end)
end

-- bitmaps of the game's arrows
local LEFT = { "......##.", ".....#@@#", "....#@@@#", "...#@@@#.", "..#@@@@#.", ".#@@@@#..", "#@@@@@#..", "#@@@@@#..",
  ".#@@@@#..", "..#@@@@#.", "...#@@@#.", "....#@@@#", ".....#@@#", "......##." }
local SCROLL = { "......aa......", ".....abba.....", "....abbbba....", "...abbbbbba...", "..abbbbbbbba..", ".abbbbbbbbbba.",
  "abbbbaaaabbbba", "abbaa....aabba", ".aa........aa." }
local ARROW = { ["#"] = DARK, ["@"] = GREEN }
local SCROLL_COL = { a = DARK, b = GREEN }

local function bitmap(c, x, y, rows, map, flipX, flipY)
  local h = #rows
  for j = 1, h do
    local line = rows[flipY and (h + 1 - j) or j]
    local w = #line
    for i = 1, w do
      local at = flipX and (w + 1 - i) or i
      local v = map[line:sub(at, at)]
      if v then c:plot(x + i - 1, y + j - 1, v) end
    end
  end
end

-- the buttons of the game's text: { first tile, tiles wide }; each tile is a 8 x 8 cut of the keypad sheet
local ICONS = { [0] = { 0, 1 }, { 1, 1 }, { 2, 2 }, { 4, 2 }, { 6, 3 }, { 9, 3 } }
local ICON_COL = { [1] = WHITE, [2] = GREY, [3] = PALE, [4] = RED }
local ICON_DY = 4

local function icon(c, x, y, n)
  local spec = ICONS[n] or ICONS[0]
  for k = 0, spec[2] - 1 do
    local at = R.KEYPAD + (spec[1] + k) * 32
    c:blit(x + k * 8, y + ICON_DY, G.rom(at, 16) .. G.rom(at + 0x1F0, 16), 0, 1, 1, ICON_COL)
  end
  return x + spec[2] * 8
end

local function width(list)
  local w = 0
  for _, code in ipairs(list) do
    w = w + (code >= 0x200 and (ICONS[code - 0x200] or ICONS[0])[2] * 8 or G.width({ code }, "normal"))
  end
  return w
end

local function put(c, x, y, list, colour)
  for _, code in ipairs(list) do
    if code >= 0x200 then x = icon(c, x, y, code - 0x200)
    else x = c:text(x, y, { code }, "normal", colour[1], colour[2]) end
  end
  return x
end

-- the glyphs' tops sit CAP px under the y they are drawn at
local CAP = 3

local function rowTop(slot) return FIRST + PITCH * slot end

local function text(page, row, top, shown)
  local p = ensure()
  local pg = p[page + 1]
  local sig = { page, row, top }
  for _, s in ipairs(shown) do sig[#sig + 1] = s.sig end
  return G.picture("optionText", table.concat(sig, ";"), 240, 160, palette(), function(c)
    -- header: the title and one dot a page
    put(c, 120 - width(pg.title) // 2, 7 - CAP, pg.title, TITLE)
    local n = #p
    local x0 = 120 - 6 * (n - 1) - 2
    for i = 0, n - 1 do
      local x = x0 + 12 * i
      c:rect(x, 21, 3, 3, i == page and RED or SPOT)
      c:rect(x + 3, 21, 1, 4, GREY)
      c:rect(x, 24, 3, 1, GREY)
    end
    -- the rows
    for slot = 0, ROWS_ON_SCREEN - 1 do
      local y = rowTop(slot) + 3 - CAP
      local r = pg.rows[top + slot + 1]
      if not r then
        c:rect(120, rowTop(slot) + 6, 4, 4, PANEL) -- no bullet where there is no row
      else
        put(c, NAME_X, y, r.name, NAME)
        local v, w = shown[slot + 1].codes, 0
        if v then w = width(v); put(c, VALUE_X, y, v, VALUE) end
        if top + slot == row then
          put(c, 10, y, { 0xEF }, NAME)
          if not r.special then
            bitmap(c, 118, rowTop(slot), LEFT, ARROW)
            bitmap(c, VALUE_X + w + 1, rowTop(slot), LEFT, ARROW, true)
          end
        end
      end
    end
    -- more rows above or below
    if top > 0 then bitmap(c, 57, 34, SCROLL, SCROLL_COL) end
    if top + ROWS_ON_SCREEN < #pg.rows then bitmap(c, 57, 126, SCROLL, SCROLL_COL, false, true) end
    -- the description of the row under the cursor
    local r = pg.rows[row + 1]
    if r then put(c, 9, 139 - CAP, r.desc, INK) end
  end)
end

-- a picture with the words of one row's value, in a slot of the list
local function value(slot, list, name, sig)
  return G.picture(name, sig, 240, 160, palette(), function(c)
    put(c, VALUE_X, rowTop(slot) + 3 - CAP, list, VALUE)
  end)
end

-- st: { page = 0..3, row = the cursor's }
function O.draw(st)
  local p = ensure()
  local page, row = O.sync(st.page or 0, st.row or 0)
  local pg = p[page + 1]
  local top = state.top
  local shown = {}
  for slot = 0, ROWS_ON_SCREEN - 1 do
    local r = pg.rows[top + slot + 1]
    local v = r and not r.special and show(r) or nil
    if r and not r.special and not v then v = G.enc("-") end
    shown[slot + 1] = { codes = v, sig = v and table.concat(v, ",") or "" }
  end
  local out = { bg = backdrop(), win = windowPicture(), txt = text(page, row, top, shown), page = page, row = row,
    onCompanion = page == 3, onGame = page ~= 3 }
  if page == 3 then
    out.changesOn = value(0, G.enc("On"), "optionOn", "on")
    out.changesOff = value(0, G.enc("Off"), "optionOff", "off")
  else
    out.changesOn = G.picture("optionNone", "none", 240, 160, palette(), function() end)
    out.changesOff = out.changesOn
  end
  -- WIDE VIEW's three words, 16 px apart: the layout slides the one in use into its row
  out.wide = G.picture("optionWide", "w", 112, 48, palette(), function(c)
    for i, word in ipairs({ "Off", "Wide", "Extra Wide" }) do
      put(c, 0, (i - 1) * 16 + 3 - CAP, G.enc(word), VALUE)
    end
  end)
  return out
end

function O.load()
  G.warm("normal", "GeneralBattleAudioCompanionOptionsFrame 0123456789-.&=,'()!?:/+")
end

return O
