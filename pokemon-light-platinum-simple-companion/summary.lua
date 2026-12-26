-- The summary screen (INFO, SKILLS, BATTLE MOVES, CONTEST MOVES), drawn like the game's: its own tilemaps with the
-- cells the game patches, its fonts and sprites. Positions were measured on the game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local S = R.STR

-- item ids 1..12 (Master Ball first) -> the order of the ball picture tables
local BALL_OF = { 4, 3, 1, 0, 2, 5, 6, 7, 8, 9, 10, 11 }

-- text colours: pairs of letter, shadow
local BLACK, WHITE, RED, MALE, FEMALE, SHINY = { 1, 2 }, { 3, 4 }, { 5, 2 }, { 7, 8 }, { 9, 10 }, { 12, 13 }
local PP = { 11, 2 }
local TEXT_PAL = G.bank{ [1] = G.rgb("#000000"), [2] = G.rgb("#d6d6ce"), [3] = G.rgb("#ffffff"),
  [4] = G.rgb("#737b84"), [5] = G.rgb("#ff0000"), [7] = G.rgb("#42ceff"), [8] = G.rgb("#008cbd"),
  [9] = G.rgb("#ffbdb5"), [10] = G.rgb("#d6736b"), [11] = G.rgb("#4a4a4a"), [12] = G.rgb("#efefad"),
  [13] = G.rgb("#a5a563") }
local A_PAL = G.bank{ [2] = G.rgb("#ff0000"), [14] = G.rgb("#7bbde7"), [15] = G.rgb("#ffffff") }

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

local function sourceMap(page)
  if page == 0 then return G.rom(R.SUM_INFO, 0x800) end
  if page == 1 then return G.lz(R.SUM_SKILLS) end
  return G.rom(page == 2 and R.SUM_BATTLE or R.SUM_CONTEST, 0x800)
end

local maps = {}
local function layer(sig, build, opaque)
  local m = maps[sig]
  if not m then m = build(); maps[sig] = m end
  return gfx.tilemap{ tiles = G.lz(R.SUM_TILES), map = m, palette = G.lz(R.SUM_PAL), stride = 32, width = 240,
    height = 160, opaque = opaque }
end

-- the header with the page dots, the left panel and its STATUS box; an egg has its own whole page
local function backdrop(page, ailing, egg)
  if egg then return layer("egg", function() return G.lz(R.SUM_EGG) end, true) end
  return layer("base" .. page .. (ailing and "a" or ""), function()
    local set = {}
    local function dot(col, top, bottom)
      set[col], set[col + 1] = top, top + 1
      set[32 + col], set[32 + col + 1] = bottom, bottom + 1
    end
    for i = 0, page - 1 do dot(11 + 2 * i, 0x4046, 0x4056) end
    if page < 3 then dot(11 + 2 * page, 0x4041, 0x4051) else dot(17, 0x404B, 0x405B) end
    if not ailing then
      for row = 18, 19 do
        for col = 0, 9 do set[row * 32 + col] = 0x0001 end
      end
    end
    return patch(sourceMap(0), set)
  end, true)
end

-- a row of the move list's frame, columns 10..29
local function listRow(left, edge, middle, right)
  local out = { left }
  for i = 1, 4 do out[1 + i] = edge end
  for i = 1, 9 do out[5 + i] = middle end
  for i = 1, 5 do out[14 + i] = edge end
  out[20] = right
  return out
end
local LIST_ROW, LIST_END = listRow(0x26, 0x27, 0x34, 0x28), listRow(0x36, 0x37, 0x824, 0x38)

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
      -- the list grows by the CANCEL row
      local bank = page == 2 and 0x3000 or 0x1000
      for i = 1, 20 do
        set[11 * 32 + 9 + i], set[12 * 32 + 9 + i] = bank + LIST_ROW[i], bank + LIST_ROW[i]
        set[13 * 32 + 9 + i] = bank + LIST_END[i]
      end
      if page == 3 and hearts then
        for i = 0, 7 do
          local cell = (i // 4) * 32 + 6 + i % 4
          set[15 * 32 + cell] = i < hearts.appeal and 0x103A or 0x1039
          set[17 * 32 + cell] = i < hearts.jam and 0x103C or 0x103D
        end
      end
    end
    return patch(sourceMap(page), set)
  end)
end

-- ---- text -----------------------------------------------------------------------------------------------------------

local function str(addr) return G.str(addr, 24) end

local function put(c, x, y, codes, colour)
  return c:text(x, y, codes, "normal", colour[1], colour[2])
end

-- ends at x
local function putRight(c, x, y, codes, colour)
  return put(c, x - G.width(codes, "normal"), y, codes, colour)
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

local function lines(c, x, y, text, colour)
  for i, line in ipairs(text) do put(c, x, y + (i - 1) * 16, line, colour) end
end

-- "ID No" and "No", drawn from the game's own little signs
local function idNo(c, x, y)
  c:sign(x, y, R.SIGN_ID, WHITE[1], WHITE[2])
  c:sign(x + 8, y, R.SIGN_NO, WHITE[1], WHITE[2])
end

-- "BOLD nature, LV5," over "PLACE (met)."
local function memo(c, m, d)
  local x = put(c, 88, 112, D.natureName(d.nature), RED)
  x = put(c, x, 112, str(S.NATURE), BLACK)
  local place = D.placeName(d.metLocation)
  if place then
    x = put(c, x, 112, G.enc("{LV}"), BLACK)
    x = put(c, x, 112, G.num(d.metLevel == 0 and 5 or d.metLevel), RED)
    put(c, x, 112, G.enc(","), BLACK)
    x = put(c, 88, 128, place, RED)
    put(c, x, 128, str(d.metLevel == 0 and S.EGG_MET or S.MET), BLACK)
  else
    put(c, 88, 128, str(d.metLocation == 0xFF and S.FATEFUL or S.TRADED), BLACK)
  end
end

local function paintEgg(c, m, d)
  put(c, put(c, 88, 32, str(S.OT), WHITE), 32, G.enc("?????"), WHITE)
  idNo(c, 176, 32)
  put(c, 193, 32, G.enc("?????"), WHITE)
  put(c, 88, 48, str(S.TYPE), BLACK)
  local f = d.friendship
  local state = f <= 5 and 1 or f <= 10 and 2 or f <= 40 and 3 or 4
  lines(c, 88, 72, G.lines(S.EGG_STATE[state], 90), BLACK)
  local kind = S.EGG_DAYCARE
  if d.metLocation == 0xFF then kind = S.EGG_PLACE
  elseif not D.isMine(m, d) then kind = S.EGG_TRADE
  elseif d.metLocation == 0xFD then kind = S.EGG_SPRINGS end
  lines(c, 88, 112, G.lines(kind, 90), BLACK)
  put(c, 24, 128, m.nick, WHITE)
end

local function paintInfo(c, m, d)
  local x = put(c, 88, 32, str(S.OT), WHITE)
  put(c, x, 32, d.otName, d.otGender == 1 and FEMALE or MALE)
  idNo(c, 176, 32)
  put(c, 193, 32, digits(m.otId & 0xFFFF, 5), WHITE)
  put(c, 88, 48, str(S.TYPE), BLACK)
  put(c, 88, 72, D.abilityName(d.ability), WHITE)
  lines(c, 88, 88, D.abilityText(d.ability), BLACK)
  memo(c, m, d)
end

local STATS = { { "HP", 103, 56 }, { "ATTACK", 91, 72 }, { "DEFENSE", 88, 88 }, { "SPATK", 176, 56 },
  { "SPDEF", 176, 72 }, { "SPEED", 179, 88 } }

local function paintSkills(c, m, d)
  put(c, 88, 32, m.item ~= 0 and D.itemName(m.item) or G.enc("NONE"), BLACK)
  local n = D.ribbonCount(d.ribbons)
  if n == 0 then
    put(c, 168, 32, G.enc("NONE"), BLACK)
  else
    -- "RIBBONS: " and the count in a two-digit field
    local label = {}
    for _, b in ipairs(str(S.RIBBONS)) do
      if b >= 0xA1 and b <= 0xAA then break end
      label[#label + 1] = b
    end
    local x = put(c, 168, 32, label, BLACK)
    putRight(c, x + 2 * G.width(G.num(0), "normal"), 32, G.num(n), BLACK)
  end
  for _, s in ipairs(STATS) do put(c, s[2], s[3], str(S[s[1]]), WHITE) end
  fraction(c, 174, 56, m.hp, m.maxHp, 3, BLACK)
  putRight(c, 162, 72, G.num(m.atk), BLACK)
  putRight(c, 162, 88, G.num(m.def), BLACK)
  putRight(c, 234, 56, G.num(m.spatk), BLACK)
  putRight(c, 234, 72, G.num(m.spdef), BLACK)
  putRight(c, 234, 88, G.num(m.speed), BLACK)
  put(c, 88, 112, str(S.EXP), WHITE)
  put(c, 88, 128, str(S.NEXT), WHITE)
  putRight(c, 232, 112, G.num(d.exp), BLACK)
  local left = d.expNext and math.max(0, d.expNext - d.exp) or 0
  putRight(c, 232, 128, G.num(left), BLACK)
end

local function paintMoves(c, d, contest, selected)
  for i = 1, 4 do
    local mv = d.moves[i]
    local y = 32 + (i - 1) * 16
    put(c, 120, y, mv and D.moveName(mv.id) or G.enc("-"), WHITE)
    -- the sign's letters are its dark value, its shadow the light one
    c:sign(192, y, R.SIGN_PP, PP[2], PP[1])
    if mv then fraction(c, 232, y, mv.pp, mv.maxPp, 2, BLACK)
    else putRight(c, 232, y, G.enc("--"), BLACK) end
  end
  if not selected then return end
  put(c, 120, 96, G.enc("CANCEL"), WHITE)
  put(c, 8, 120, str(contest and S.APPEAL or S.POWER), WHITE)
  put(c, 8, 136, str(contest and S.JAM or S.ACCURACY), WHITE)
  local mv = d.moves[selected]
  if not mv then return end
  if contest then
    lines(c, 88, 120, D.contest(mv.id).text, BLACK)
  else
    putRight(c, 77, 120, mv.power > 1 and G.num(mv.power) or G.enc("---"), BLACK)
    putRight(c, 77, 136, mv.accuracy > 0 and G.num(mv.accuracy) or G.enc("---"), BLACK)
    lines(c, 88, 120, D.moveText(mv.id), BLACK)
  end
end

-- ---- sprites --------------------------------------------------------------------------------------------------------

local function chip(obj, type, x, y)
  local bank = mem.u8(R.CHIP_BANKS + type) - 13
  local at = type * 0x100
  obj:add(G.lz(R.CHIP_TILES):sub(at + 1, at + 0x100), G.lz(R.CHIP_PAL):sub(bank * 32 + 1, bank * 32 + 32), x, y,
    32, 16)
end

-- the A button's four tiles come top to bottom, left then right
local function aButton()
  local raw = G.rom(R.A_BUTTON, 128)
  return raw:sub(1, 32) .. raw:sub(65, 96) .. raw:sub(33, 64) .. raw:sub(97, 128)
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

local function sprites(page, m, d, selected)
  local obj = G.obj()
  obj:add(aButton(), A_PAL, 184, 0, 16, 16)
  if selected then
    local y = 32 + (selected - 1) * 16
    local tiles, pal = G.lz(R.SUM_CURSOR_TILES), G.lz(R.SUM_CURSOR_PAL):sub(1, 32)
    local corner, middle = tiles:sub(0x200 + 1, 0x280), tiles:sub(0x280 + 1, 0x300)
    obj:add(corner, pal, 80, y, 16, 16)
    for i = 0, 7 do obj:add(middle, pal, 96 + i * 16, y, 16, 16) end
    obj:add(corner, pal, 224, y, 16, 16, true)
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
        chip(obj, page == 2 and mv.type or 18 + D.contest(mv.id).category, 87, 32 + (i - 1) * 16)
      end
    end
  end
  obj:add(G.rom(R.MARK_TILES + d.markings * 128, 128), G.rom(R.MARK_PAL, 32), 44, 22, 32, 8)
  if not selected then
    local ail = D.ailment(m)
    if ail then
      obj:add(G.lz(R.AIL_TILES):sub(ail * 128 + 1, ail * 128 + 128), G.lz(R.AIL_PAL):sub(1, 32), 48, 148, 32, 8)
    end
    local ball = BALL_OF[d.ball] or 0
    obj:add(G.lz(mem.u32(R.BALL_SHEETS + ball * 8)):sub(1, 128), G.lz(mem.u32(R.BALL_PALS + ball * 8)):sub(1, 32),
      -2, 128, 16, 16)
  end
  local tiles, pal = frontPic(m, d)
  obj:add(tiles, pal, 8, 32, 64, 64, m.egg or not d.noFlip)
  return obj:image()
end

-- ---- the page -------------------------------------------------------------------------------------------------------

local P = {}

function P.load()
  for _, a in ipairs({ R.SUM_TILES, R.SUM_PAL, R.SUM_SKILLS, R.SUM_EGG, R.CHIP_TILES, R.CHIP_PAL }) do G.lz(a) end
  for _, page in ipairs({ 0, 2, 3 }) do sourceMap(page) end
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

  -- the EXP bar stays empty at level 100
  local ticks = 0
  if d.expNext and d.expNext > d.expBase then
    ticks = math.max(0, math.min(64, (d.exp - d.expBase) * 64 // (d.expNext - d.expBase)))
  end
  local hearts
  if contest and selected then
    local mv = d.moves[selected]
    hearts = mv and D.contest(mv.id) or { appeal = 0, jam = 0 }
  end

  -- the button at the top right: back to the party, pick a move, or drop the pick
  local prompt = (page >= 2 and not selected) and str(S.INFO) or G.enc("CANCEL")

  local out = {
    bg = backdrop(page, ailing, m.egg),
    box = panel(page, selected ~= nil, ticks, hearts),
    obj = sprites(page, m, d, selected),
    -- from the battle page the button goes back there
    back = page < 2 and not st.battle,
    fight = page < 2 and st.battle or false,
    own = not st.foe,
    pick = page >= 2 and not selected,
    drop = selected ~= nil,
    list = page >= 2,
    tabs = not m.egg,
    win = "",
  }
  for i = 1, 4 do out["m" .. (i - 1)] = page >= 2 and d.moves[i] ~= nil end

  local moveSig = {}
  for i = 1, 4 do
    local mv = d.moves[i]
    moveSig[i] = mv and (mv.id .. "." .. mv.pp .. "." .. mv.maxPp) or "-"
  end
  local number = not m.egg and D.dexNumber(m.species) or nil
  local sig = table.concat({ m.species, table.concat(m.nick, "."), m.egg and 1 or 0, m.level, m.hp, m.maxHp,
    m.item, m.atk, m.def, m.speed, m.spatk, m.spdef, m.otId, m.personality, d.exp, d.ability, d.metLocation,
    d.metLevel, d.ribbons, d.friendship, number or 0, D.isMine(m, d) and 1 or 0, ailing and 1 or 0, page,
    selected or 0, table.concat(moveSig, ",") }, ";")

  out.txt = G.picture("sumText", sig, 240, 160, TEXT_PAL, function(c)
    put(c, 2, 0, str(S.TITLES[page]), WHITE)
    put(c, 200, 0, prompt, WHITE)
    if m.egg then return paintEgg(c, m, d) end
    if number then
      local colour = d.shiny and SHINY or WHITE
      c:sign(8, 16, R.SIGN_NO, colour[1], colour[2])
      put(c, 17, 16, digits(number, 3), colour)
    end
    put(c, 8, 96, m.nick, WHITE)
    if not selected then
      put(c, 7, 112, join(G.enc("/"), D.speciesName(m.species)), WHITE)
      put(c, 24, 128, join(G.enc("{LV}"), G.num(m.level)), WHITE)
      if m.gender == "m" then put(c, 56, 128, G.enc("♂"), MALE)
      elseif m.gender == "f" then put(c, 56, 128, G.enc("♀"), FEMALE) end
      if ailing then put(c, 8, 144, str(S.STATUS), WHITE) end
    end
    if page == 0 then paintInfo(c, m, d)
    elseif page == 1 then paintSkills(c, m, d)
    else paintMoves(c, d, contest, selected) end
  end)

  return out
end

return P
