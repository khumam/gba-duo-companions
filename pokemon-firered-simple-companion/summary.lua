-- The summary screen (POKéMON INFO, POKéMON SKILLS, KNOWN MOVES and a move's detail), drawn like the game's: its own
-- page background with the header dots, its page tilemaps, fonts, type pictures, bars and cursor. Positions were
-- measured on the game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local party = pack.require("party")

local STR = R.STR
local P = {}
local TITLES = { [0] = STR.info, STR.skills, STR.moves }

-- the game draws a 32x12 picture per type: its first tile in the menu info sheet (16 tiles wide)
local TYPE_AT = { [0] = 0x20, 0x64, 0x60, 0x80, 0x48, 0x44, 0x6C, 0x68, 0x88, 0xA4, 0x24, 0x28, 0x2C, 0x40, 0x84,
  0x4C, 0xA0, 0x8C }

-- the header's cells for the page dots (rows 0 and 1, from column 13), per screen; INFO is the ROM's own map
local DOTS = {
  [1] = { { 0x018A, 0x015A, 0x016A, 0x0169 }, { 0x019A, 0x016C, 0x017A, 0x0179 } },
  [2] = { { 0x018A, 0x015A, 0x018A, 0x015A, 0x016A, 0x0189 }, { 0x019A, 0x016C, 0x019A, 0x016C, 0x017A, 0x0199 } },
  detail = { { 0x018A, 0x015A, 0x018A, 0x015A, 0x018B, 0x0189 }, { 0x019A, 0x016C, 0x019A, 0x016C, 0x019B, 0x0199 } },
}

-- the buttons at the top right: button pictures (tiles of the keypad sheet) and words
local A, LEFT, RIGHT, UPDOWN, LEFTRIGHT = 0, 14, 15, 32, 33
local HINTS = {
  [0] = { RIGHT, "PAGE ", A, "CANCEL" },
  { LEFTRIGHT, "PAGE" },
  { LEFT, "PAGE ", A, "DETAIL" },
  detail = { A, "CANCEL" },
}

-- ---- palettes -------------------------------------------------------------------------------------------------------

local function colour(addr, i) return mem.u16(addr + i * 2) end

local bgPal
local function backPalette()
  if not bgPal then
    local none = string.rep("\0", 32)
    bgPal = G.rom(R.SUM_PAL, 160) .. none .. G.rom(R.MENU_INFO_PAL, 32) .. G.rom(R.SUM_PAL_TEXT, 32)
      .. G.rom(R.SUM_PAL_PP, 32) .. string.rep(none, 7)
  end
  return bgPal
end

-- text colours, taken from the game's own palettes: pairs of letter, shadow
local WHITE, INK, MOVE, MALE, FEMALE = { 1, 2 }, { 3, 4 }, { 5, 6 }, { 8, 7 }, { 10, 9 }
local txtPal
local function textPalette()
  if not txtPal then
    local head, ink, move = R.SUM_PAL_TEXT, R.MENU_INFO_PAL, R.SUM_PAL_PP
    txtPal = G.bank{ [1] = colour(head, 1), [2] = colour(head, 2), [3] = colour(ink, 14), [4] = colour(ink, 10),
      [5] = colour(move, 7), [6] = colour(move, 8), [7] = colour(head, 8), [8] = colour(head, 9),
      [9] = colour(head, 4), [10] = colour(head, 5) }
  end
  return txtPal
end

-- PP colours by how much is left: 0 half gone, 1 nearly, 2 none, 3 fine
local function ppState(pp, max)
  if pp == max then return 3 end
  if max <= 2 then
    if pp <= 1 then return 2 - pp end
  elseif max <= 7 then
    if pp <= 2 then return 2 - pp end
  else
    if pp == 0 then return 2 end
    if pp <= max // 4 then return 1 end
    if pp > max // 2 then return 3 end
  end
  return 0
end

-- ---- the background: page background, page map, and the detail box over it -------------------------------------------

local function withDots(map, dots)
  if not dots then return map end
  local out = map
  for row = 0, 1 do
    local cells = {}
    for _, e in ipairs(dots[row + 1]) do cells[#cells + 1] = string.pack("<I2", e) end
    local at = (row * 32 + 13) * 2
    out = out:sub(1, at) .. table.concat(cells) .. out:sub(at + #dots[row + 1] * 2 + 1)
  end
  return out
end

local back = {}
local function backdrop(page, detail)
  local key = detail and "detail" or page
  local layers = back[key]
  if not layers then
    local maps
    if detail then
      maps = { withDots(G.lz(R.SUM_BG_DETAIL), DOTS.detail), G.lz(R.SUM_MOVES), G.lz(R.SUM_DETAIL) }
    else
      local own = ({ [0] = R.SUM_INFO, R.SUM_SKILLS, R.SUM_MOVES })[page]
      maps = { withDots(G.lz(R.SUM_BG), DOTS[page]), G.lz(own) }
    end
    layers = {}
    for i, map in ipairs(maps) do
      layers[i] = { tiles = G.lz(R.SUM_TILES), map = map, palette = backPalette(), stride = 32, opaque = i == 1 }
    end
    back[key] = layers
  end
  return gfx.tilemap{ layers = layers, width = 240, height = 160 }
end

-- ---- text -----------------------------------------------------------------------------------------------------------

local function put(c, x, y, codes, col, font)
  return c:text(x, y, codes, font or "normal", col[1], col[2])
end

-- ends at x
local function putRight(c, x, y, codes, col, font)
  return put(c, x - G.width(codes, font or "normal"), y, codes, col, font)
end

local function str(addr) return G.str(addr, 24) end

local function join(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    for _, k in ipairs(part) do out[#out + 1] = k end
  end
  return out
end

local function digits(n, len)
  local s = tostring(n)
  return G.enc(string.rep("0", len - #s) .. s)
end

-- "a/b" ending at x, each number right-aligned in its own field of `len` digits, as the game pads them
local function fraction(c, x, y, a, b, len, col)
  local field = len * G.width(G.num(0), "normal")
  putRight(c, x, y, G.num(b), col)
  local slash = G.enc("/")
  local at = x - field - G.width(slash, "normal")
  put(c, at, y, slash, col)
  putRight(c, at, y, G.num(a), col)
end

-- one button picture: the game's 8x12 icon, of which the lower 8 rows of the sheet's tile pair are seen
local function keyIcon(c, x, y, tile)
  local at = R.KEYPAD + tile * 32
  c:blit(x, y, G.rom(at, 16) .. G.rom(at + 0x1F0, 16), 0, 1, 1, { [1] = 1, [2] = 2, [4] = 9 })
end

local function hints(c, list)
  local w = 0
  for _, part in ipairs(list) do
    w = w + (type(part) == "number" and 8 or G.width(G.enc(part), "small"))
  end
  local x = 236 - w
  for _, part in ipairs(list) do
    if type(part) == "number" then
      keyIcon(c, x, 4, part)
      x = x + 8
    else
      x = put(c, x, 0, G.enc(part), WHITE, "small")
    end
  end
end

-- The trainer memo: the game's own sentence, with its value placeholders filled in.
local function memo(c, addr, values)
  local raw = mem.read(addr, 100)
  local x, y, i = 8, 115, 1
  local function write(codes) x = put(c, x, y, codes, INK) end
  while i <= #raw do
    local b = raw:byte(i)
    if b == 0xFF then break end
    if b == 0xF7 then
      i = i + 1
      local v = values[raw:byte(i)]
      if v then write(v) end
    elseif b == 0xF9 then
      i = i + 1
      write({ 0x100 + raw:byte(i) })
    elseif b == 0xFE then
      x, y = 8, y + 14
    else
      write({ b })
    end
    i = i + 1
  end
end

local function memoFor(m, d)
  local place = D.placeName(d.metLocation)
  local values = { [0] = D.natureName(d.nature), [1] = G.num(d.metLevel == 0 and 5 or d.metLevel), [2] = place or {} }
  local kind
  if d.metLocation == 0xFF then kind = "memoFateful"
  elseif d.metLocation == 0xFE or not place then kind = "memoTrade"
  elseif not D.isMine(m, d) then kind = "memoProbably"
  elseif d.metLevel == 0 then kind = "memoHatched"
  else kind = "memoMet" end
  return STR[kind], values
end

local function paintInfo(c, m, d)
  local number = not m.egg and D.dexNumber(m.species)
  put(c, 167, 21, number and digits(number, 3) or G.enc("???"), INK)
  put(c, 167, 35, m.egg and m.nick or D.speciesName(m.species), INK)
  if m.egg then
    put(c, 167, 65, G.enc("?????"), INK)
    put(c, 167, 80, G.enc("?????"), INK)
  else
    put(c, 167, 65, d.otName, INK)
    put(c, 167, 80, digits(m.otId & 0xFFFF, 5), INK)
  end
  put(c, 167, 95, m.item ~= 0 and D.itemName(m.item) or G.enc("NONE"), INK)
  if m.egg then
    -- how close it is to hatching (for an egg the friendship byte counts the cycles left)
    local f = d.friendship
    local addr = f <= 5 and STR.eggAlmost or f <= 10 and STR.eggSoon or f <= 40 and STR.eggSome or STR.eggLong
    for i, line in ipairs(G.lines(addr, 100)) do put(c, 8, 101 + i * 14, line, INK) end
  else
    local addr, values = memoFor(m, d)
    memo(c, addr, values)
  end
end

local function paintSkills(c, m, d)
  putRight(c, 237, 20, join(G.num(m.hp), G.enc("/"), G.num(m.maxHp)), INK)
  local stats = { m.atk, m.def, m.spatk, m.spdef, m.speed }
  for i, v in ipairs(stats) do putRight(c, 237, 25 + i * 13, G.num(v), INK) end
  put(c, 74, 103, str(STR.expPoints), INK)
  put(c, 74, 116, str(STR.nextLv), INK)
  putRight(c, 238, 103, G.num(d.exp), INK)
  local left = d.expNext and d.expNext - d.exp or 0
  putRight(c, 238, 116, left >= 0 and G.num(left) or G.enc("????"), INK)
  put(c, 74, 129, D.abilityName(d.ability), INK)
  for i, line in ipairs(D.abilityText(d.ability)) do put(c, 10, 129 + i * 14, line, INK) end
end

local function paintMoves(c, d, selected)
  for i = 1, 4 do
    local mv = d.moves[i]
    put(c, 163, 21 + (i - 1) * 28, mv and D.moveName(mv.id) or G.enc("-"), MOVE)
  end
  if not selected then return end
  put(c, 163, 133, G.enc("CANCEL"), MOVE)
  local mv = d.moves[selected]
  if not mv then return end
  putRight(c, 75, 57, mv.power > 1 and G.num(mv.power) or G.enc("---"), INK)
  putRight(c, 75, 71, mv.accuracy > 0 and G.num(mv.accuracy) or G.enc("---"), INK)
  for i, line in ipairs(D.moveText(mv.id)) do put(c, 7, 84 + i * 14, line, INK) end
end

-- PP, in the colours that warn when it runs low
local function paintPP(c, d)
  for i = 1, 4 do
    local mv = d.moves[i]
    local y = 32 + (i - 1) * 28
    local state = mv and ppState(mv.pp, mv.maxPp) or 3
    local col = { state * 2 + 1, state * 2 + 2 }
    put(c, 196, y, G.enc("PP"), col, "small")
    if mv then fraction(c, 236, y, mv.pp, mv.maxPp, 2, col)
    else putRight(c, 236, y, G.enc("--"), col) end
  end
end

-- ---- sprites --------------------------------------------------------------------------------------------------------

function P.typeChip(obj, type, x, y)
  local at = R.MENU_INFO + (TYPE_AT[type] or TYPE_AT[9]) * 32
  obj:add(G.rom(at, 128) .. G.rom(at + 16 * 32, 128), G.rom(R.MENU_INFO_PAL, 32), x, y, 32, 16)
end

local function frontPic(m, d)
  local species, pic = m.species, m.species
  if m.egg then species, pic = D.EGG, D.EGG end
  -- Unown: the letter comes from the personality
  if species == 201 then
    local p = m.personality
    local letter = (((p & 0x03000000) >> 18) | ((p & 0x00030000) >> 12) | ((p & 0x00000300) >> 6) | (p & 3)) % 28
    if letter > 0 then pic = 412 + letter end
  end
  local shiny = d.shiny and not m.egg
  local pal = G.lz(mem.u32((shiny and R.SHINY_PALETTES or R.PALETTES) + species * 8))
  return G.lz(mem.u32(R.FRONT_PICS + pic * 8)), pal:sub(1, 32)
end

-- A bar as the game builds it: two label tiles, `n` segments of 8 px each, and the right end.
local function bar(obj, tiles, pal, x, y, n, px)
  local function tile(i, at) obj:add(tiles:sub(i * 32 + 1, i * 32 + 32), pal, at, y, 8, 8) end
  tile(9, x)
  tile(10, x + 8)
  for i = 0, n - 1 do tile(math.max(0, math.min(8, px - i * 8)), x + 16 + i * 8) end
  tile(11, x + 16 + n * 8)
end

local function bars(obj, m, d)
  local hp = m.maxHp > 0 and m.hp * 48 // m.maxHp or 0
  if hp == 0 and m.hp > 0 then hp = 1 end
  local pal = hp > 24 and R.BAR_PAL or hp > 9 and R.HP_PAL_YELLOW or R.HP_PAL_RED
  bar(obj, G.lz(R.HP_BAR), G.rom(pal, 32), 168, 32, 6, hp)
  local exp = 64
  if d.expNext and d.expNext > d.expBase and d.exp >= d.expBase then
    exp = math.min(64, (d.exp - d.expBase) * 64 // (d.expNext - d.expBase))
  end
  bar(obj, G.lz(R.EXP_BAR), G.rom(R.BAR_PAL, 32), 152, 128, 8, exp)
end

local function sprites(page, selected, m, d)
  local obj = G.obj()
  if selected then
    -- the red frame around the chosen row
    local pal = G.rom(R.SUM_CURSOR_PAL, 32)
    local y = 18 + (selected - 1) * 28
    obj:add(G.lz(R.SUM_CURSOR_L):sub(1, 0x400), pal, 120, y, 64, 32)
    obj:add(G.lz(R.SUM_CURSOR_R):sub(1, 0x400), pal, 184, y, 64, 32)
    local tiles, iconPal = party.iconTiles(m.species)
    obj:add(tiles:sub(1, 512), iconPal, 8, 16, 32, 32)
    P.typeChip(obj, m.type1, 48, 35)
    if m.type2 ~= m.type1 then P.typeChip(obj, m.type2, 84, 35) end
  else
    local ail = D.ailment(m)
    if ail then
      obj:add(G.lz(R.AIL_TILES):sub(ail * 128 + 1, ail * 128 + 128), G.rom(R.AIL_PAL, 32), 0, 34, 32, 8)
    end
    obj:add(G.lz(R.SUM_BALL):sub(1, 128), G.rom(R.SUM_BALL_PAL, 32), 98, 80, 16, 16)
    local tiles, pal = frontPic(m, d)
    obj:add(tiles, pal, 28, 33, 64, 64, not d.noFlip)
  end
  if page == 0 then
    if m.egg then P.typeChip(obj, 9, 167, 51)
    else
      P.typeChip(obj, m.type1, 167, 51)
      if m.type2 ~= m.type1 then P.typeChip(obj, m.type2, 203, 51) end
    end
  elseif page == 1 then
    bars(obj, m, d)
  else
    for i = 1, 4 do
      local mv = d.moves[i]
      if mv then P.typeChip(obj, mv.type, 123, 21 + (i - 1) * 28) end
    end
  end
  return obj:image()
end

-- ---- the page -------------------------------------------------------------------------------------------------------


function P.load()
  for _, a in ipairs({ R.SUM_TILES, R.SUM_BG, R.SUM_BG_DETAIL, R.SUM_INFO, R.SUM_SKILLS, R.SUM_MOVES, R.SUM_DETAIL,
    R.HP_BAR, R.EXP_BAR }) do G.lz(a) end
  backPalette()
  textPalette()
  G.warm("small", "PAGECNLDTIKSWH ")
end

-- st: { slot = 0..5, page = 0..2, move = nil or 1..5 (5 is the CANCEL row), foe = bool, battle = bool }
function P.draw(st)
  local m = D.mon(st.slot, st.foe and D.ENEMY_PARTY or nil)
  local d = D.details(m)
  local page = m.egg and 0 or st.page
  local selected = page == 2 and st.move or nil
  if selected and selected < 5 and not d.moves[selected] then selected = nil end

  local out = {
    bg = backdrop(page, selected ~= nil),
    obj = sprites(page, selected, m, d),
    -- from the battle page the button goes back there
    back = page == 0 and not st.battle,
    fight = page == 0 and st.battle or false,
    pick = page == 2 and not selected,
    drop = selected ~= nil,
    list = page == 2,
    picture = not selected,
    tabs = not m.egg,
  }
  for i = 1, 4 do out["m" .. (i - 1)] = page == 2 and d.moves[i] ~= nil end

  local moveSig = {}
  for i = 1, 4 do
    local mv = d.moves[i]
    moveSig[i] = mv and (mv.id .. "." .. mv.pp .. "." .. mv.maxPp) or "-"
  end
  local sig = table.concat({ m.species, table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.item, m.atk, m.def,
    m.speed, m.spatk, m.spdef, m.otId, m.personality, d.exp, d.ability, d.metLocation, d.metLevel, d.friendship,
    D.national() and 1 or 0, page, selected or 0, table.concat(moveSig, ",") }, ";")

  out.txt = G.picture("sumText", sig, 240, 160, textPalette(), function(c)
    put(c, 4, 1, str(TITLES[page]), WHITE)
    hints(c, selected and HINTS.detail or HINTS[page])
    if not selected and not m.egg then put(c, 4, 18, join(G.enc("{LV}"), G.num(m.level)), WHITE) end
    put(c, 40, 18, m.nick, WHITE)
    if m.gender == "m" then put(c, 105, 18, G.enc("♂"), MALE)
    elseif m.gender == "f" then put(c, 105, 18, G.enc("♀"), FEMALE) end
    if page == 0 then paintInfo(c, m, d)
    elseif page == 1 then paintSkills(c, m, d)
    else paintMoves(c, d, selected) end
  end)

  out.win = ""
  if page == 2 then
    out.win = G.picture("sumPP", table.concat(moveSig, ","), 240, 160, G.rom(R.SUM_PAL_PP, 32),
      function(c) paintPP(c, d) end)
  end
  return out
end

return P
