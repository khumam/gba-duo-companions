-- The summary screen (INFO, SKILLS, BATTLE MOVES, CONTEST MOVES), drawn like the game's: its own tilemaps with the
-- cells the game patches, its fonts and sprites. Positions were measured on the game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")

local TILES, PAL = 0x08D97D0C, 0x08D9853C
local MAPS = { [0] = 0x08D9862C, 0x08D987FC, 0x08D9898C, 0x08D98B28 } -- info, skills, battle moves, contest moves
local EGG_MAP = 0x08D98CC8 -- INFO with the egg's STATE box
local FIVE_MOVES = 0x08DC3CD4 -- 2 x 20 cells: the move list grown by the CANCEL row
-- the two-frame front pictures; the summary rests on the first frame
local FRONT_PICS, PALETTES, SHINY_PALETTES = 0x0830A18C, 0x08303678, 0x08304438
local CHIP_TILES, CHIP_PAL, CHIP_BANKS = 0x08D971B0, 0x08D97B84, 0x0861CFDC
local AIL_TILES, AIL_PAL = 0x08D96F90, 0x08D97188
local CURSOR_TILES, CURSOR_PAL = 0x08D97BEC, 0x08D97CF4
local MARK_TILES, MARK_PAL = 0x0859E67C, 0x0861D120
local BALL_SHEETS, BALL_PALS = 0x0832C400, 0x0832C460
local A_BUTTON = 0x0861CD53
-- item ids 1..12 (Master Ball first) -> the order of the ball picture tables
local BALL_OF = { 4, 3, 1, 0, 2, 5, 6, 7, 8, 9, 10, 11 }

-- the game's strings
local S = { OT = 0x085EA365, TYPE = 0x085EA378, EXP = 0x085EA39F, NEXT = 0x085EA3AB, RIBBONS = 0x085EA3B4,
  SWITCH = 0x085EA3C8, INFO = 0x085EA406, STATUS = 0x085EA398, POWER = 0x085EA37E, ACCURACY = 0x085EA384,
  APPEAL = 0x085EA38D, JAM = 0x085EA394 }
local TITLES = { [0] = 0x085EA3CF, 0x085EA3DC, 0x085EA3EB, 0x085EA3F8 }
local EGG_STATE = { 0x085EA4A2, 0x085EA475, 0x085EA442, 0x085EA40B } -- about to hatch .. a long time
local EGG_MEMO = { daycare = 0x085EA647, place = 0x085EA678, trade = 0x085EA6AB, springs = 0x085EA6D7,
  traveler = 0x085EA702 }
local MEMO = { met = 0x085EA4EC, hatched = 0x085EA516, traded = 0x085EA544, fateful = 0x085EA56A,
  probably = 0x085EA5A8, somewhere = 0x085EA5EB, hatchedSomewhere = 0x085EA617 }
local STATS = { { "HP", 0x085EA361, 101, 57 }, { "ATTACK", 0x085EA33C, 89, 73 }, { "DEFENSE", 0x085EA343, 86, 89 },
  { "SPATK", 0x085EA34B, 178, 57 }, { "SPDEF", 0x085EA353, 178, 73 }, { "SPEED", 0x085EA35B, 181, 89 } }

-- text colours: pairs of letter, shadow
local BLACK, WHITE, RED, MALE, FEMALE, OT, SHINY = { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 },
  { 13, 14 }
local function textPalette(otGender)
  local function c(s) return G.rgb(s) end
  return G.bank{ [1] = c("#000000"), [2] = c("#d6d6ce"), [3] = c("#ffffff"), [4] = c("#636363"), [5] = c("#e70808"),
    [6] = c("#ffbd73"), [7] = c("#42ceff"), [8] = c("#008cbd"), [9] = c("#ff9c94"), [10] = c("#bd5a52"),
    [11] = c(otGender == 1 and "#ffbdb5" or "#8cf7ff"), [12] = c(otGender == 1 and "#d6736b" or "#19a5d6"),
    [13] = c("#efefad"), [14] = c("#a5a563") }
end
-- PP colours by how much is left: 0 half gone, 1 nearly, 2 none, 3 fine
local PP_PAL = G.bank{ [1] = G.rgb("#d6c500"), [2] = G.rgb("#fff78c"), [3] = G.rgb("#ff8400"), [4] = G.rgb("#ffef73"),
  [5] = G.rgb("#e61900"), [6] = G.rgb("#f7de9c"), [7] = G.rgb("#4a4a4a"), [8] = G.rgb("#dedede") }
local BALL_BUTTON_PAL = G.bank{ [13] = G.rgb("#ff0000"), [14] = G.rgb("#a50000"), [15] = G.rgb("#ffffff") }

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

-- ---- tilemaps -------------------------------------------------------------------------------------------------------

-- a copy of a 32-wide map with the cells in `set` ([row * 32 + column] = entry) changed
local function patch(map, set)
  local keys = {}
  for k in pairs(set) do keys[#keys + 1] = k end
  table.sort(keys)
  local out, at = {}, 1
  for _, k in ipairs(keys) do
    out[#out + 1] = map:sub(at, k * 2)
    out[#out + 1] = string.pack("<I2", set[k])
    at = k * 2 + 3
  end
  out[#out + 1] = map:sub(at)
  return table.concat(out)
end

local maps = {}
local function layer(sig, build, opaque)
  local m = maps[sig]
  if not m then m = build(); maps[sig] = m end
  return gfx.tilemap{ tiles = G.lz(TILES), map = m, palette = G.lz(PAL), stride = 32, width = 240, height = 160,
    opaque = opaque }
end

-- the header with the page dots, the left panel and its STATUS box
local function backdrop(page, ailing, shiny, egg)
  return layer("base" .. page .. (ailing and "a" or "") .. (shiny and "s" or "") .. (egg and "e" or ""), function()
    local set = {}
    local function dot(col, top, bottom)
      set[col], set[col + 1] = top, top + 1
      set[32 + col], set[32 + col + 1] = bottom, bottom + 1
    end
    for i = 0, page - 1 do dot(11 + 2 * i, 0x4046, 0x4056) end
    if page < 3 then dot(11 + 2 * page, 0x4041, 0x4051) else dot(17, 0x404B, 0x405B) end
    if egg then
      -- one page only: the end of the header moves up to the first dot
      dot(11, 0x404B, 0x405B)
      for col = 13, 18 do set[col], set[32 + col] = 0x404A, 0x405A end
      local variant = G.lz(EGG_MAP)
      for row = 8, 12 do
        for col = 10, 29 do
          set[row * 32 + col] = string.unpack("<I2", variant, (row * 32 + col) * 2 + 1)
        end
      end
    end
    -- a shiny Pokemon's picture box has its own stripes
    if shiny then
      local info = G.lz(MAPS[0])
      for row = 4, 11 do
        for col = 1, 8 do
          set[row * 32 + col] = (string.unpack("<I2", info, (row * 32 + col) * 2 + 1) & 0x0FFF) | 0x5000
        end
      end
    end
    if not ailing then
      for row = 18, 19 do
        for col = 0, 9 do set[row * 32 + col] = 0x0001 end
      end
    end
    return patch(G.lz(MAPS[0]), set)
  end, true)
end

-- the page's own panel over it
local function panel(page, selected, ticks, hearts)
  if page == 0 then return "" end
  local sig = table.concat({ page, selected and 1 or 0, ticks or "-", hearts and hearts.appeal or "-",
    hearts and hearts.jam or "-" }, ":")
  return layer(sig, function()
    local set = {}
    if page == 1 then
      for i = 0, 7 do set[18 * 32 + 21 + i] = 0x2062 + math.max(0, math.min(8, ticks - i * 8)) end
    elseif not selected then
      for row = 13, 19 do
        for col = 0, 9 do set[row * 32 + col] = 0 end
      end
    else
      local extra = G.rom(FIVE_MOVES, 80)
      local bank = page == 2 and 0x3000 or 0x1000
      for i = 0, 19 do
        local a = string.unpack("<I2", extra, i * 2 + 1) + bank
        local b = string.unpack("<I2", extra, i * 2 + 41) + bank
        set[11 * 32 + 10 + i], set[12 * 32 + 10 + i], set[13 * 32 + 10 + i] = a, a, b
      end
      if page == 3 and hearts then
        for i = 0, 7 do
          local cell = (i // 4) * 32 + 6 + i % 4
          set[15 * 32 + cell] = i < hearts.appeal and 0x103A or 0x1039
          set[17 * 32 + cell] = i < hearts.jam and 0x103C or 0x103D
        end
      end
    end
    return patch(G.lz(MAPS[page]), set)
  end)
end

-- ---- text -----------------------------------------------------------------------------------------------------------

local function str(addr) return G.str(addr, 20) end

local function put(c, x, y, codes, colour, font)
  return c:text(x, y, codes, font or "normal", colour[1], colour[2])
end

-- ends at x
local function putRight(c, x, y, codes, colour)
  return put(c, x - G.width(codes, "normal"), y, codes, colour)
end

local function putCentre(c, x, y, codes, colour)
  return put(c, x - G.width(codes, "normal") // 2, y, codes, colour)
end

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
local function fraction(c, x, y, a, b, len, colour)
  local field = len * G.width(G.num(0), "normal")
  putRight(c, x, y, type(b) == "number" and G.num(b) or b, colour)
  local slash = G.enc("/")
  local at = x - field - G.width(slash, "normal")
  put(c, at, y, slash, colour)
  putRight(c, at, y, type(a) == "number" and G.num(a) or a, colour)
end

-- The trainer memo: the game's format string, with its colour and value placeholders filled in.
local function memo(c, addr, values)
  local raw = mem.read(addr, 80)
  local x, y, colour, i = 88, 113, BLACK, 1
  local function write(codes) x = put(c, x, y, codes, colour) end
  while i <= #raw do
    local b = raw:byte(i)
    if b == 0xFF then break end
    if b == 0xF7 then
      i = i + 1
      local k = raw:byte(i)
      if k == 0 then colour = RED elseif k == 1 then colour = BLACK elseif values[k] then write(values[k]) end
    elseif b == 0xF9 then
      i = i + 1
      write({ 0x100 + raw:byte(i) })
    elseif b == 0xFE then
      x, y = 88, y + 16
    else
      write({ b })
    end
    i = i + 1
  end
end

local function memoFor(m, d)
  local place = D.placeName(d.metLocation)
  local values = { [2] = D.natureName(d.nature), [3] = d.metLevel == 0 and G.num(5) or G.num(d.metLevel),
    [4] = place or {} }
  local kind
  if D.isMine(m, d) then
    if d.metLevel == 0 then kind = place and "hatched" or "hatchedSomewhere"
    else kind = place and "met" or "somewhere" end
  elseif d.metLocation == 0xFF then kind = "fateful"
  elseif d.metLocation ~= 0xFE and d.metGame >= 1 and d.metGame <= 5 then kind = place and "probably" or "traded"
  else kind = "traded" end
  return MEMO[kind], values
end

local function lines(c, x, y, text, colour)
  for i, line in ipairs(text) do put(c, x, y + (i - 1) * 16, line, colour) end
end

local function eggText(c, m, d)
  local f = d.friendship
  local state = f <= 5 and 1 or f <= 10 and 2 or f <= 40 and 3 or 4
  lines(c, 88, 73, G.lines(EGG_STATE[state], 90), BLACK)
  local kind = "daycare"
  if d.metLocation == 0xFF then kind = "place"
  elseif not D.isMine(m, d) then kind = "trade"
  elseif d.metLocation == 0xFD then kind = "traveler" end
  lines(c, 88, 113, G.lines(EGG_MEMO[kind], 90), BLACK)
end

local function paintInfo(c, m, d)
  put(c, 88, 33, str(S.OT), WHITE)
  local x = 88 + G.width(str(S.OT), "normal")
  if m.egg then
    put(c, x, 33, G.enc("?????"), WHITE)
    putRight(c, 232, 33, G.enc("{ID}{NO}?????"), WHITE)
  else
    put(c, x, 33, d.otName, OT)
    putRight(c, 232, 33, join(G.enc("{ID}{NO}"), digits(m.otId & 0xFFFF, 5)), WHITE)
  end
  put(c, 88, 49, str(S.TYPE), BLACK)
  if m.egg then return eggText(c, m, d) end
  put(c, 88, 73, D.abilityName(d.ability), WHITE)
  lines(c, 88, 89, D.abilityText(d.ability), BLACK)
  local addr, values = memoFor(m, d)
  memo(c, addr, values)
end

local function paintSkills(c, m, d)
  putCentre(c, 122, 33, m.item ~= 0 and D.itemName(m.item) or G.enc("NONE"), BLACK)
  local n = D.ribbonCount(d.ribbons)
  if n == 0 then
    putCentre(c, 201, 33, G.enc("NONE"), BLACK)
  else
    -- "RIBBONS: " and the count in a two-digit field
    local label, raw = {}, mem.read(S.RIBBONS, 16)
    for i = 1, #raw do
      local b = raw:byte(i)
      if b == 0xFD or b == 0xFF then break end
      label[#label + 1] = b
    end
    local total = G.width(label, "normal") + 2 * G.width(G.num(0), "normal")
    local x = 201 - total // 2
    put(c, x, 33, label, BLACK)
    putRight(c, x + total, 33, G.num(n), BLACK)
  end
  for _, s in ipairs(STATS) do put(c, s[3], s[4], str(s[2]), WHITE) end
  fraction(c, 174, 57, m.hp, m.maxHp, 3, BLACK)
  putRight(c, 174, 73, G.num(m.atk), BLACK)
  putRight(c, 174, 89, G.num(m.def), BLACK)
  putRight(c, 236, 57, G.num(m.spatk), BLACK)
  putRight(c, 236, 73, G.num(m.spdef), BLACK)
  putRight(c, 236, 89, G.num(m.speed), BLACK)
  put(c, 86, 113, str(S.EXP), WHITE)
  put(c, 86, 129, str(S.NEXT), WHITE)
  putRight(c, 236, 113, G.num(d.exp), BLACK)
  local left = d.expNext and d.expNext - d.exp or 0
  putRight(c, 236, 129, left >= 0 and G.num(left) or G.enc("????"), BLACK)
end

local function paintMoves(c, d, contest, selected)
  for i = 1, 4 do
    local mv = d.moves[i]
    put(c, 120, 33 + (i - 1) * 16, mv and D.moveName(mv.id) or G.enc("-"), WHITE)
  end
  if not selected then return end
  put(c, 120, 97, G.enc("CANCEL"), WHITE)
  put(c, 8, 121, str(contest and S.APPEAL or S.POWER), WHITE)
  put(c, 8, 137, str(contest and S.JAM or S.ACCURACY), WHITE)
  local mv = d.moves[selected]
  if not mv then return end
  if contest then
    lines(c, 86, 121, D.contest(mv.id).text, BLACK)
  else
    putRight(c, 79, 121, mv.power > 1 and G.num(mv.power) or G.enc("---"), BLACK)
    putRight(c, 79, 137, mv.accuracy > 0 and G.num(mv.accuracy) or G.enc("---"), BLACK)
    lines(c, 86, 121, D.moveText(mv.id), BLACK)
  end
end

local function paintPP(c, d)
  for i = 1, 4 do
    local mv = d.moves[i]
    local y = 33 + (i - 1) * 16
    local state = mv and ppState(mv.pp, mv.maxPp) or 3
    local colour = state == 3 and { 7, 8 } or { state * 2 + 1, state * 2 + 2 }
    put(c, 196, y + 1, G.enc("PP"), colour, "small")
    if mv then fraction(c, 236, y, mv.pp, mv.maxPp, 2, colour)
    else putRight(c, 236, y, G.enc("--"), colour) end
  end
end

-- ---- sprites --------------------------------------------------------------------------------------------------------

local function chip(obj, type, x, y)
  local bank = mem.u8(CHIP_BANKS + type) - 13
  local at = type * 0x100
  obj:add(G.lz(CHIP_TILES):sub(at + 1, at + 0x100), G.lz(CHIP_PAL):sub(bank * 32 + 1, bank * 32 + 32), x, y, 32, 16)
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
  local pal = G.lz(mem.u32((shiny and SHINY_PALETTES or PALETTES) + species * 8))
  return G.lz(mem.u32(FRONT_PICS + pic * 8)), pal:sub(1, 32)
end

local function sprites(st, m, d, prompt)
  local obj = G.obj()
  local page = st.page
  if prompt then
    obj:add(G.rom(A_BUTTON, 128), BALL_BUTTON_PAL, 238 - G.width(prompt, "normal") - 16, 0, 16, 16)
  end
  if st.move then
    local y = 32 + (st.move - 1) * 16
    local tiles, pal = G.lz(CURSOR_TILES), G.lz(CURSOR_PAL):sub(1, 32)
    local corner, middle = tiles:sub(0x200 + 1, 0x280), tiles:sub(0x280 + 1, 0x300)
    obj:add(corner, pal, 81, y, 16, 16)
    for i = 0, 7 do obj:add(middle, pal, 97 + i * 16, y, 16, 16) end
    obj:add(corner, pal, 225, y, 16, 16, true)
  end
  if page == 0 then
    if m.egg then chip(obj, 9, 120, 48)
    else
      chip(obj, m.type1, 120, 48)
      if m.type2 ~= m.type1 then chip(obj, m.type2, 160, 48) end
    end
  elseif page >= 2 then
    for i = 1, 4 do
      local mv = d.moves[i]
      if mv then
        chip(obj, page == 2 and mv.type or 18 + D.contest(mv.id).category, 85, 32 + (i - 1) * 16)
      end
    end
  end
  local ail = D.ailment(m)
  if ail then obj:add(G.lz(AIL_TILES):sub(ail * 128 + 1, ail * 128 + 128), G.lz(AIL_PAL):sub(1, 32), 48, 148, 32, 8) end
  obj:add(G.rom(MARK_TILES + d.markings * 128, 128), G.rom(MARK_PAL, 32), 44, 22, 32, 8)
  if not st.move then
    local ball = BALL_OF[d.ball] or 0
    obj:add(G.lz(mem.u32(BALL_SHEETS + ball * 8)):sub(1, 128), G.lz(mem.u32(BALL_PALS + ball * 8)):sub(1, 32),
      8, 128, 16, 16)
  end
  local tiles, pal = frontPic(m, d)
  obj:add(tiles, pal, 8, 32, 64, 64, m.egg or not d.noFlip)
  return obj:image()
end

-- ---- the page -------------------------------------------------------------------------------------------------------

local P = {}

function P.load()
  for _, a in ipairs({ TILES, PAL, MAPS[0], MAPS[1], MAPS[2], MAPS[3], CHIP_TILES, CHIP_PAL }) do G.lz(a) end
end

-- st: { slot = 0..5, page = 0..3, move = nil or 1..5 (5 is the CANCEL row) }
function P.draw(st)
  local m = D.mon(st.slot, st.foe and D.ENEMY_PARTY or nil)
  local d = D.details(m)
  local page = m.egg and 0 or st.page
  local selected = page >= 2 and st.move or nil
  if selected and selected < 5 and not d.moves[selected] then selected = nil end
  local contest = page == 3
  local ailing = D.ailment(m) ~= nil

  local ticks = 64
  if d.expNext and d.expNext > d.expBase then
    ticks = math.max(0, math.min(64, (d.exp - d.expBase) * 64 // (d.expNext - d.expBase)))
    if d.exp < d.expBase then ticks = 64 end
  end
  local hearts
  if contest and selected then
    local mv = d.moves[selected]
    hearts = mv and D.contest(mv.id) or { appeal = 0, jam = 0 }
  end

  -- the button at the top right: back to the party, pick a move, or drop the pick
  local prompt
  if selected then prompt = G.enc("CANCEL")
  elseif page >= 2 then prompt = str(S.INFO)
  else prompt = G.enc("CANCEL") end

  local out = {
    bg = backdrop(page, ailing, d.shiny and not m.egg, m.egg),
    box = panel(page, selected ~= nil, ticks, hearts),
    obj = sprites({ page = page, move = selected }, m, d, prompt),
    -- from the battle page the button goes back there
    back = page < 2 and not st.battle,
    fight = page < 2 and st.battle or false,
    own = not st.foe,
    pick = page >= 2 and not selected,
    drop = selected ~= nil,
    list = page >= 2,
    tabs = not m.egg,
  }
  for i = 1, 4 do out["m" .. (i - 1)] = page >= 2 and d.moves[i] ~= nil end

  local moveSig = {}
  for i = 1, 4 do
    local mv = d.moves[i]
    moveSig[i] = mv and (mv.id .. "." .. mv.pp .. "." .. mv.maxPp) or "-"
  end
  local sig = table.concat({ m.species, table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.item, m.atk, m.def,
    m.speed, m.spatk, m.spdef, m.otId, m.personality, d.exp, d.ability, d.metLocation, d.metLevel, d.ribbons,
    d.friendship, ailing and 1 or 0, page, selected or 0, table.concat(moveSig, ",") }, ";")

  out.txt = G.picture("sumText", sig, 240, 160, textPalette(d.otGender), function(c)
    put(c, 2, 1, str(TITLES[page]), WHITE)
    putRight(c, 238, 1, prompt, BLACK)
    local number = not m.egg and D.dexNumber(m.species)
    if number then
      local colour = d.shiny and SHINY or WHITE
      -- the game leaves a pixel between the No sign and the digits
      put(c, put(c, 8, 17, G.enc("{NO}"), colour) + 1, 17, digits(number, 3), colour)
    end
    put(c, 8, 97, m.nick, WHITE)
    if not selected then
      if not m.egg then
        put(c, 8, 113, join(G.enc("/"), D.speciesName(m.species)), WHITE)
        put(c, 32, 129, join(G.enc("{LV}"), G.num(m.level)), WHITE)
        if m.gender == "m" then put(c, 65, 129, G.enc("♂"), MALE)
        elseif m.gender == "f" then put(c, 65, 129, G.enc("♀"), FEMALE) end
      end
      if ailing then put(c, 2, 145, str(S.STATUS), WHITE) end
    end
    if page == 0 then paintInfo(c, m, d)
    elseif page == 1 then paintSkills(c, m, d)
    else paintMoves(c, d, contest, selected) end
  end)

  out.win = ""
  if page >= 2 then
    out.win = G.picture("sumPP", table.concat(moveSig, ","), 240, 160, PP_PAL, function(c) paintPP(c, d) end)
  end
  return out
end

return P
