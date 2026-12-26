-- The summary screen (Pokemon Info, Pokemon Skills, Known Moves and a move's detail), drawn like Unbound's: its page
-- background with the header dots, its page tilemaps, fonts, type pictures, IV grades, bars and cursor. Every
-- position was measured on the game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local party = pack.require("party")

local STR = R.STR
local P = {}
local TITLES = { [0] = STR.info, STR.skills, STR.moves }

-- the game draws a 32x12 picture per type: its first tile in the menu info sheet (16 tiles wide)
local TYPE_AT = { [0] = 0x20, 0x64, 0x60, 0x80, 0x48, 0x44, 0x6C, 0x68, 0x88, 0xA4, 0x24, 0x28, 0x2C, 0x40, 0x84,
  0x4C, 0xA0, 0x8C, [23] = 0x100 }

-- the header's cells for the page dots (rows 0 and 1, from column 13), per screen
local DOTS = {
  [0] = { { 0x016A, 0x0169, 0x016B, 0x016D, 0x016B, 0x016E }, { 0x017A, 0x0179, 0x017B, 0x017D, 0x017B, 0x017E } },
  [1] = { { 0x018A, 0x015A, 0x016A, 0x0169, 0x016B, 0x016E }, { 0x019A, 0x016C, 0x017A, 0x0179, 0x017B, 0x017E } },
  [2] = { { 0x018A, 0x015A, 0x018A, 0x015A, 0x016A, 0x0189 }, { 0x019A, 0x016C, 0x019A, 0x016C, 0x017A, 0x0199 } },
  detail = { { 0x018A, 0x015A, 0x018A, 0x015A, 0x018B, 0x0189 }, { 0x019A, 0x016C, 0x019A, 0x016C, 0x019B, 0x0199 } },
  egg = { { 0x016A, 0x0189, 0x015B, 0x015B, 0x015B, 0x015B }, { 0x017A, 0x0199, 0x015B, 0x015B, 0x015B, 0x015B } },
}

-- the buttons at the top right: button pictures (tiles of the keypad sheet) and words
local A, LEFTRIGHT, RIGHT, UPDOWN, BOTH = 0, 14, 15, 32, 33
local HINTS = {
  [0] = { RIGHT, "Page ", A, "Cancel" },
  { BOTH, "Page" },
  { LEFTRIGHT, "Page ", A, "Detail" },
  detail = { UPDOWN, "Pick ", A, "Switch" },
  egg = { A, "Cancel" },
}

-- ---- palettes -------------------------------------------------------------------------------------------------------

local function colour(addr, i) return mem.u16(addr + i * 2) end

local bgPal
local function backPalette()
  if not bgPal then
    local none = string.rep("\0", 32)
    bgPal = G.rom(R.SUM_PAL, 160) .. none .. G.rom(R.SUM_PAL_INFO, 32) .. G.rom(R.SUM_PAL_TEXT, 32)
      .. G.rom(R.SUM_PAL_PP, 32) .. string.rep(none, 7)
  end
  return bgPal
end

-- text colours, taken from the game's own palettes: pairs of letter, shadow
local WHITE, INK, MOVE, NAME, MALE, FEMALE, RED, BLUE = { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 },
  { 13, 4 }, { 14, 4 }
local txtPal
local function textPalette()
  if not txtPal then
    local ink, box, move = R.SUM_PAL_INFO, R.SUM_PAL, R.SUM_PAL_PP
    txtPal = G.bank{
      [1] = colour(move, 1), [2] = colour(move, 2), -- titles (bank 8)
      [3] = colour(ink, 14), [4] = colour(ink, 10), -- values (bank 6)
      [5] = colour(move, 7), [6] = colour(move, 8), -- moves (bank 8)
      [7] = colour(box + 96, 1), [8] = colour(box + 96, 2), -- the name box (bank 3)
      [9] = colour(box + 96, 9), [10] = colour(box + 96, 8), -- male
      [11] = colour(box + 96, 5), [12] = colour(box + 96, 4), -- female
      [13] = colour(ink, 1), [14] = colour(ink, 7), -- a nature's raised and lowered stat
    }
  end
  return txtPal
end

local ppPal
local function ppPalette()
  if not ppPal then ppPal = G.rom(R.SUM_PAL_PP, 32) end
  return ppPal
end

-- ---- the background: page background, page map, and the detail box over it -------------------------------------------

local function withDots(map, dots)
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
local function backdrop(key)
  local layers = back[key]
  if not layers then
    local maps
    if key == "detail" then
      maps = { withDots(G.lz(R.SUM_BG_DETAIL), DOTS.detail), G.lz(R.SUM_MOVES), G.lz(R.SUM_DETAIL) }
    else
      local own = ({ [0] = R.SUM_INFO, R.SUM_SKILLS, R.SUM_MOVES, egg = R.SUM_EGG })[key]
      maps = { withDots(G.lz(R.SUM_BG), DOTS[key]), G.lz(own) }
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
  return G.enc(string.rep("0", math.max(0, len - #s)) .. s)
end

-- one button picture: the keypad sheet's 8x8 cut of the icon
local function keyIcon(c, x, y, tile)
  local at = R.KEYPAD + tile * 32
  c:blit(x, y, G.rom(at, 16) .. G.rom(at + 0x1F0, 16), 0, 1, 1, { [1] = 1, [2] = 2, [4] = 4 })
end

-- The hints use their own little palette (bank 8): 1, 2 the letters, 4 the arrows' lit side.
local function paintHints(c, list)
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
      x = c:text(x, 0, G.enc(part), "small", 1, 2)
    end
  end
end

-- The trainer memo: the game's own sentence, with its value placeholders filled in.
local function memo(c, addr, values)
  local raw = mem.read(addr, 100)
  local x, y, i = 20, 108, 1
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
      x, y = 20, y + 12
    elseif b == 0xFC then
      i = i + 2 -- a colour change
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
  if m.egg then
    put(c, 68, 36, m.nick, INK)
    -- how close it is to hatching (for an egg the friendship byte counts the cycles left)
    local f = d.friendship
    local addr = f <= 5 and STR.eggAlmost or f <= 10 and STR.eggSoon or f <= 40 and STR.eggSome or STR.eggLong
    for i, line in ipairs(G.lines(addr, 100)) do put(c, 4, 38 + i * 14, line, INK) end
    memo(c, STR.memoEgg, {})
    return
  end
  local number = D.dexNumber(m.species)
  put(c, 68, 24, number and digits(number, 3) or G.enc("???"), INK)
  put(c, 68, 36, D.speciesName(m.species), INK)
  put(c, 68, 60, d.otName, d.otGender == 1 and RED or BLUE)
  put(c, 68, 72, digits(m.otId & 0xFFFF, 5), INK)
  put(c, 68, 84, m.item ~= 0 and D.itemName(m.item) or G.enc("None"), INK)
  local addr, values = memoFor(m, d)
  memo(c, addr, values)
end

-- the stat a nature raises and lowers, in the order the page lists them
local ROW_OF_STAT = { [0] = 1, 2, 5, 3, 4 } -- attack, defense, speed, sp. atk, sp. def

local function paintSkills(c, m, d)
  put(c, 81, 16, join(G.num(m.hp), G.enc("/"), G.num(m.maxHp)), INK)
  local stats = { m.atk, m.def, m.spatk, m.spdef, m.speed }
  local up, down = d.nature // 5, d.nature % 5
  for i, v in ipairs(stats) do
    local col = INK
    if up ~= down then
      if ROW_OF_STAT[up] == i then col = RED elseif ROW_OF_STAT[down] == i then col = BLUE end
    end
    putRight(c, 111, 24 + i * 12, G.num(v), col)
  end
  putRight(c, 89, 108, G.num(d.exp), INK)
  local left = d.expNext and d.expNext - d.exp or 0
  putRight(c, 145, 108, left >= 0 and G.num(left) or G.enc("????"), INK)
  put(c, 28, 122, D.abilityName(d.ability), INK)
  for i, line in ipairs(D.abilityText(d.ability)) do put(c, 28, 122 + i * 14, line, INK) end
end

local function paintMoves(c, d, selected)
  for i = 1, 4 do
    local mv = d.moves[i]
    put(c, 43, 21 + (i - 1) * 28, mv and D.moveName(mv.id) or G.enc("-"), MOVE)
  end
  if not selected then return end
  put(c, 43, 133, G.enc("Cancel"), MOVE)
  local mv = d.moves[selected]
  if not mv then return end
  putRight(c, 204, 60, mv.power > 1 and G.num(mv.power) or G.enc("---"), INK)
  putRight(c, 204, 72, mv.accuracy > 0 and G.num(mv.accuracy) or G.enc("---"), INK)
  for i, line in ipairs(D.moveText(mv.id)) do put(c, 122, 74 + i * 12, line, INK) end
end

-- PP, each number in a field of two digits as the game pads them (Unbound doesn't colour a low count)
local function paintPP(c, d)
  local field = 2 * G.width(G.num(0), "normal")
  local slash = G.enc("/")
  for i = 1, 4 do
    local mv = d.moves[i]
    local y = 32 + (i - 1) * 28
    c:text(66, y, G.enc("PP"), "small", 7, 8)
    if mv then
      local max = G.num(mv.maxPp)
      c:text(108 - G.width(max, "normal"), y, max, "normal", 7, 8)
      local at = 108 - field - G.width(slash, "normal")
      c:text(at, y, slash, "normal", 7, 8)
      local pp = G.num(mv.pp)
      c:text(at - G.width(pp, "normal"), y, pp, "normal", 7, 8)
    else
      local none = G.enc("--")
      c:text(108 - G.width(none, "normal"), y, none, "normal", 7, 8)
    end
  end
end

-- ---- sprites --------------------------------------------------------------------------------------------------------

function P.typeChip(obj, type, x, y)
  local at = R.MENU_INFO + (TYPE_AT[type] or TYPE_AT[9]) * 32
  obj:add(G.rom(at, 128) .. G.rom(at + 16 * 32, 128), G.rom(R.SUM_PAL_INFO, 32), x, y, 32, 16)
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

-- the ball the Pokemon was caught in
local function ballPicture(ball)
  if ball > 27 then ball = 3 end
  return G.lz(mem.u32(R.BALL_SHEETS + ball * 8)):sub(1, 128), G.lz(mem.u32(R.BALL_PALS + ball * 8)):sub(1, 32)
end

-- the friendship heart: empty below 80, full only at 255
local function heartFrame(f)
  if f < 80 then return nil end
  if f < 130 then return 4 elseif f < 180 then return 3 elseif f < 220 then return 2 elseif f < 255 then return 1 end
  return 0
end

-- The sheet holds the cursor's left half; the game mirrors its end for the right one.
local rightHalf
local function cursorRight()
  if not rightHalf then
    local sheet = G.lz(R.SUM_CURSOR)
    local rows = {}
    for r = 0, 3 do
      local first = sheet:sub(r * 256 + 1, r * 256 + 32)
      local flipped = {}
      for y = 0, 7 do
        for x = 4, 1, -1 do
          local b = first:byte(y * 4 + x)
          flipped[#flipped + 1] = string.char(((b << 4) | (b >> 4)) & 255)
        end
      end
      rows[#rows + 1] = sheet:sub(r * 256 + 33, r * 256 + 64):rep(6) .. table.concat(flipped) .. string.rep("\0", 32)
    end
    rightHalf = table.concat(rows)
  end
  return rightHalf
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
  bar(obj, G.lz(R.HP_BAR), G.rom(pal, 32), 66, 29, 6, hp)
  local exp = 0 -- level 100 shows an empty bar
  if d.expNext and d.expNext > d.expBase and d.exp >= d.expBase then
    exp = math.min(64, (d.exp - d.expBase) * 64 // (d.expNext - d.expBase))
  end
  bar(obj, G.lz(R.EXP_BAR), G.rom(R.BAR_PAL, 32), 135, 120, 8, exp)
end

-- the marks around the name box and the big picture
local function curedDot(obj, d)
  if d.pokerus ~= 0 and d.pokerus & 0x0F == 0 then
    obj:add(G.lz(R.CURED):sub(1, 32), G.rom(R.CURED_PAL, 32), 234, 26, 8, 8)
  end
end

local function marks(obj, m, d)
  local ail = D.ailment(m)
  if d.pokerus & 0x0F ~= 0 and not ail then ail = 5 end
  if ail then obj:add(G.lz(R.AIL_TILES):sub(ail * 128 + 1, ail * 128 + 128), G.rom(R.AIL_PAL, 32), 201, 34, 32, 8) end
  curedDot(obj, d)
  local f = heartFrame(d.friendship) -- an egg's byte counts its cycles, and the game draws it the same
  if f then obj:add(G.lz(R.HEART):sub(f * 32 + 1, f * 32 + 32), G.rom(R.HEART_PAL, 32), 151, 22, 8, 8) end
  if not m.egg then
    if d.shiny then obj:add(G.lz(R.SHINY_STAR):sub(1, 32), G.rom(R.SHINY_STAR_PAL, 32), 162, 44, 8, 8) end
    if d.gmax then obj:add(G.lz(R.GMAX):sub(1, 128), G.rom(R.GMAX_PAL, 32), 193, 30, 16, 16) end
  end
  local tiles, pal = ballPicture(d.ball)
  obj:add(tiles, pal, 225, 30, 16, 16)
end

local function sprites(page, selected, m, d)
  local obj = G.obj()
  if selected then
    curedDot(obj, d)
    -- the frame around the chosen row
    local pal = G.rom(R.SUM_CURSOR_PAL, 32)
    local y = 18 + (selected - 1) * 28
    local cursor = G.lz(R.SUM_CURSOR)
    obj:add(cursor:sub(1, 0x400), pal, 0, y, 64, 32)
    obj:add(cursorRight(), pal, 64, y, 64, 32)
    local tiles, iconPal = party.iconTiles(m.species)
    obj:add(tiles:sub(1, 512), iconPal, 124, 12, 32, 32)
    P.typeChip(obj, m.type1, 176, 32)
    if m.type2 ~= m.type1 then P.typeChip(obj, m.type2, 208, 32) end
    local mv = d.moves[selected]
    if mv then
      -- 3 x 2 tiles, and sprites are only 8, 16, 32 or 64 wide
      local art, inks = G.rom(R.CATEGORY + math.min(mv.category, 2) * 192, 192), G.rom(R.SUM_PAL_INFO, 32)
      obj:add(art:sub(1, 64) .. art:sub(97, 160), inks, 208, 48, 16, 16)
      obj:add(art:sub(65, 96) .. art:sub(161, 192), inks, 224, 48, 8, 16)
    end
  else
    marks(obj, m, d)
    local tiles, pal = frontPic(m, d)
    obj:add(tiles, pal, 172, 44, 64, 64)
  end
  if page == 0 then
    if not m.egg then
      P.typeChip(obj, m.type1, 67, 49)
      if m.type2 ~= m.type1 then P.typeChip(obj, m.type2, 101, 49) end
    end
  elseif page == 1 then
    -- the IV grade before each number
    for i, y in ipairs({ 18, 38, 50, 62, 74, 86 }) do
      local grade = d.ivs[i] // 2
      obj:add(G.rom(R.GRADES + grade * 64, 64), G.rom(R.SUM_PAL_INFO, 32), 65, y, 16, 8)
    end
    bars(obj, m, d)
  else
    for i = 1, 4 do
      local mv = d.moves[i]
      if mv then P.typeChip(obj, mv.type, 8, 19 + (i - 1) * 28) end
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
  G.warm("small", "PageCanclDtikSwh ")
end

-- st: { slot = 0..5, page = 0..2, move = nil or 1..5 (5 is the Cancel row), foe = bool, battle = bool }
function P.draw(st)
  local m = D.mon(st.slot, st.foe and D.ENEMY_PARTY or nil)
  local d = D.details(m)
  local page = m.egg and 0 or st.page
  local selected = page == 2 and st.move or nil
  if selected and selected < 5 and not d.moves[selected] then selected = nil end

  local out = {
    bg = backdrop(selected and "detail" or m.egg and "egg" or page),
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
    m.egg and 1 or 0, page, selected or 0, table.concat(moveSig, ",") }, ";")

  out.txt = G.picture("sumText", sig, 240, 160, textPalette(), function(c)
    put(c, 4, 1, str(TITLES[page]), WHITE)
    if not selected and not m.egg then put(c, 164, 30, join(G.enc("{LV}"), G.num(m.level)), NAME) end
    if not m.egg then
      put(c, 164, 18, m.nick, NAME)
      if m.gender == "m" then put(c, 231, 18, G.enc("♂"), MALE)
      elseif m.gender == "f" then put(c, 231, 18, G.enc("♀"), FEMALE) end
    end
    if page == 0 then paintInfo(c, m, d)
    elseif page == 1 then paintSkills(c, m, d)
    else paintMoves(c, d, selected) end
  end)

  -- the header hints and the PP numbers use the header's own palette
  local hints = selected and "detail" or m.egg and "egg" or page
  out.win = G.picture("sumWin", hints .. ";" .. (page == 2 and table.concat(moveSig, ",") or ""), 240, 160,
    ppPalette(), function(c)
      paintHints(c, HINTS[hints])
      if page == 2 then paintPP(c, d) end
    end)
  return out
end

return P
