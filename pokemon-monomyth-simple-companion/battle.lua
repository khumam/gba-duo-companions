-- The battle page: a command screen laid out like a DS game's, drawn with Monomyth's own battle windows, fonts and
-- sprites from the player's ROM. On top a card for each side (HP, types, ability, stats and stat stages), under it
-- the commands. What the game keeps to itself (the foe's HP, its stats, stages) is written on the cards.
-- See NOTES.md for where each piece comes from and what was only tried in one double battle.

local G = pack.require("gfx")
local D = pack.require("data")
local party = pack.require("party")
local bag = pack.require("bag")

-- RAM (found in the harness; the battle code is a rebuilt decomp with its own layout)
local MONS, MON_SIZE = 0x0202541C, 0x58 -- gBattleMons: PP[4], stages[8], then the species, ... (see mon())
local TYPE_FLAGS, RESOURCES = 0x0202297C, 0x0202581C -- gBattleTypeFlags; gBattleResources (0 outside a battle)
local MESSAGE = 0x020251B8 -- gDisplayedStringBattle
local EXEC_FLAGS, CONTROLLER_FUNCS = 0x020253F8, 0x020258EC
local ACTION_CURSOR, MOVE_CURSOR = 0x02025820, 0x02025824
local BUFFER_A, BUFFER_B = 0x280, 0xA80 -- from gBattleResources: u8[0x200] per battler
local BAG_POCKET = 0x0203D839 -- where the bag opens

local TRAINER, DOUBLE, LINK = 0x08, 0x01, 0x02
local CHOOSE_ACTION, CHOOSE_MOVE, TWO_VALUES, EXEC_SCRIPT = 0x12, 0x14, 0x21, 10
local USE_BAG, BALLS_POCKET = 1, 2
local POKE_BALL = 4 -- item id
local BAG_ICON = 271 -- an item that looks like a backpack

-- ROM
local BOX_SHEET, BOX_PAL, WHITE_PAL = 0x08C689B4, 0x08C68B58, 0x08943B50 -- the message box (LZ), its colours (LZ), the white windows' colours
local BOX_COLOURS, ELEMENT_COLOURS, ELEMENTS = 0x08C8A19C, 0x08C8A1BC, 0x08C8A1DC
local STATUS_COLOURS = 0x08509E80
local PARTY_BALLS = 0x08C8AA1C -- the trainer's row of balls: fine, none, ailing, fainted
local CHIPS, CHIP_PAL, CHIP_BANKS = 0x08D6E048, 0x08AC66B0, 0x08D6EA80
local BASE_STATS, BATTLE_MOVES, DEX_NUMBERS = 0x084F6DBC, 0x084F17E1, 0x084F4848

-- The white windows' frame: nine tiles the game builds itself at run time (VRAM tiles 0x12..0x1A), so they are not
-- in the ROM as a picture. They are copied here, 4 bits a pixel, in the game's colours (palette bank 1).
local WHITE_TILES = ((
  "ffff11ff2232441352654614527763162f7763162f7763112f7711772f777777" ..
  "ffffffff22222222555555557777777777777777777777777777777777777777" ..
  "ffffffff222222f2555555157777771777777717777777177777771777777717" ..
  "2f7777772f7777772f7777772f7777772f7777772f7777772f7777772f777777" ..
  "7777777777777777777777777777777777777777777777777777777777777777" ..
  "7777771777777717777777177777771777777717777777177777771777777717" ..
  "2f7777772f5555552f7777772f555555825555558188888811111111ffffffff" ..
  "77777777555555557777777755555555555555558888888811111111ffffffff" ..
  "777777175555551577777717555555155555551588888818111111f1ffffffff"):gsub("%x%x", function(x)
    return string.char(tonumber(x, 16))
  end))

local STAGES = { { "ATK", 1 }, { "DEF", 2 }, { "SPA", 4 }, { "SPD", 5 }, { "SPE", 3 }, { "ACC", 6 }, { "EVA", 7 } }
-- the five figures on a card: label and where a battler keeps it (u16)
local STATS = { { "ATK", 0x22 }, { "DEF", 0x24 }, { "SPA", 0x28 }, { "SPD", 0x2A }, { "SPE", 0x26 } }

local B = {}

-- ---- state ----------------------------------------------------------------------------------------------------------

local function resources()
  local r = mem.u32(RESOURCES)
  if r >= 0x02000000 and r < 0x02040000 then return r end
end

-- The game sets its battle resources when a fight starts and clears them when it ends.
function B.active()
  if not resources() then return false end
  local species = mem.u16(MONS + 0x0C)
  return species > 0 and species <= D.SPECIES_COUNT
end

local function double()
  return mem.u32(TYPE_FLAGS) & DOUBLE ~= 0
end

-- The battler the player is choosing for, and which menu: "action", "moves" or "idle" (the game is busy).
function B.menu()
  local res = resources()
  if not res then return "idle", 0 end
  local flags = mem.u32(EXEC_FLAGS)
  for _, b in ipairs(double() and { 0, 2 } or { 0 }) do
    if flags & (1 << b) ~= 0 then
      local cmd = mem.u8(res + BUFFER_A + b * 0x200)
      if cmd == CHOOSE_ACTION then return "action", b end
      if cmd == CHOOSE_MOVE then return "moves", b end
    end
  end
  return "idle", 0
end

-- Which of the player's party a battler is (nil for the partner's and the foes' Pokémon): the personality and
-- trainer id of the battle copy are the party's.
local function slotOf(b)
  local at = MONS + b * MON_SIZE
  local personality, otId = mem.u32(at + 0x40), mem.u32(at + 0x38)
  for i = 0, D.partyCount() - 1 do
    local p = D.PARTY + i * 0x64
    if mem.u32(p) == personality and mem.u32(p + 4) == otId then return i end
  end
end

function B.slot(b)
  return slotOf(b)
end

-- one battler: nil when nobody stands there (a foe that has fainted has left the field)
local function mon(b)
  local base = MONS + b * MON_SIZE
  local species = mem.u16(base + 0x0C)
  if species < 1 or species > D.SPECIES_COUNT then return nil end
  local hp = mem.u16(base + 0x2C)
  if b % 2 == 1 and hp == 0 then return nil end
  local personality = mem.u32(base + 0x40)
  local ratio = mem.u8(BASE_STATS + species * 24 + 9)
  local gender
  if ratio == 254 then gender = "f"
  elseif ratio == 0 then gender = "m"
  elseif ratio ~= 255 then gender = (personality & 0xFF) < ratio and "f" or "m" end
  local stages = {}
  for _, s in ipairs(STAGES) do
    local v = mem.u8(base + 4 + s[2]) - 6
    if v ~= 0 and v >= -6 and v <= 6 then stages[s[1]] = v end
  end
  local stats = {}
  for i, s in ipairs(STATS) do stats[i] = mem.u16(base + s[2]) end
  return {
    b = b, species = species, nick = G.str(base + 0x4C, 11), gender = gender,
    level = mem.u8(base + 0x12), hp = hp, maxHp = mem.u16(base + 0x2E),
    ability = mem.u8(base + 0x0E), type1 = mem.u8(base + 0x0F), type2 = mem.u8(base + 0x10),
    status = mem.u32(base + 0x30), stages = stages, stats = stats,
    slot = b % 2 == 0 and slotOf(b) or nil,
  }
end

local function moves(b, m)
  local base = MONS + b * MON_SIZE
  local out = {}
  local ups = 0
  if m and m.slot then ups = D.mon(m.slot).sub.G[2] & 0xFF end
  for i = 0, 3 do
    local id = mem.u16(base + 0x18 + i * 2)
    if id ~= 0 then
      local at = BATTLE_MOVES + id * 16
      local basePp = mem.u8(at + 4)
      out[i + 1] = { id = id, power = mem.u8(at + 1), type = mem.u8(at + 2), target = mem.u8(at + 6),
        pp = mem.u8(base + i), maxPp = basePp + basePp * ((ups >> (2 * i)) & 3) // 5 }
    end
  end
  return out
end

-- the balls in the bag, all kinds counted under the plain POKé BALL (the button opens the pocket, so it
-- names no kind), and whether one can be thrown now
local function balls()
  local n = 0
  for _, it in ipairs(bag.items(BALLS_POCKET)) do n = n + it.qty end
  return n > 0 and { id = POKE_BALL, qty = n } or nil
end

local function canThrow(ball)
  return ball ~= nil and not double() and mem.u32(TYPE_FLAGS) & (TRAINER | LINK) == 0
end

-- ---- windows --------------------------------------------------------------------------------------------------------
-- The battle screen's two frames, rebuilt at any size from the game's own tiles: the white command window and
-- the purple message box. Each is three rows of (edge, next to edge, middle, next to edge, edge).

local WHITE_BOX = { { 0x1012, 0x1013, 0x1013, 0x1013, 0x1014 }, { 0x1015, 0x1016, 0x1016, 0x1016, 0x1017 },
  { 0x1018, 0x1019, 0x1019, 0x1019, 0x101A } }
local PURPLE_BOX = { { 0x03, 0x04, 0x05, 0x06, 0x07 }, { 0x08, 0x09, 0x0A, 0x0B, 0x0C }, { 0x0D, 0x0E, 0x0F, 0x10, 0x11 } }

local CARDS = { { WHITE_BOX, 0, 0, 15, 13 }, { WHITE_BOX, 15, 0, 15, 13 } }
local VIEWS = {
  action = { { PURPLE_BOX, 0, 13, 22, 5 }, { WHITE_BOX, 22, 13, 8, 5 }, { WHITE_BOX, 0, 18, 10, 4 },
    { WHITE_BOX, 10, 18, 10, 4 }, { WHITE_BOX, 20, 18, 10, 4 } },
  moves = { { WHITE_BOX, 0, 13, 26, 9 }, { WHITE_BOX, 26, 13, 4, 9 } },
  idle = { { PURPLE_BOX, 0, 13, 30, 9 } },
}

local maps = {}
local boxTiles, boxPalette
local function windows(state)
  local map = maps[state]
  if not map then
    local cells = {}
    for _, list in ipairs({ CARDS, VIEWS[state] }) do
      for _, w in ipairs(list) do
        local kind, tx, ty, tw, th = w[1], w[2], w[3], w[4], w[5]
        for y = 0, th - 1 do
          local row = kind[y == 0 and 1 or y == th - 1 and 3 or 2]
          for x = 0, tw - 1 do
            local col = x == 0 and 1 or x == tw - 1 and 5 or x == 1 and 2 or x == tw - 2 and 4 or 3
            cells[(ty + y) * 32 + tx + x] = row[col]
          end
        end
      end
    end
    local out = {}
    for k = 0, 32 * 22 - 1 do out[#out + 1] = string.pack("<I2", cells[k] or 0) end
    map = table.concat(out)
    maps[state] = map
  end
  if not boxTiles then
    -- tiles 0..0x11 are the message box's, 0x12..0x1A the white window's; colours bank 0 and bank 1
    boxTiles = G.lz(BOX_SHEET):sub(1, 0x12 * 32) .. WHITE_TILES
    boxPalette = G.lz(BOX_PAL):sub(1, 32) .. G.rom(WHITE_PAL, 32)
  end
  return gfx.tilemap{ tiles = boxTiles, map = map, palette = boxPalette, stride = 32, width = 240, height = 176 }
end

-- ---- pictures -------------------------------------------------------------------------------------------------------

local function element(i, n)
  return G.rom(ELEMENTS + i * 32, (n or 1) * 32)
end

local function statusOf(bits) -- element index and which of the game's five colours
  if bits & 0x88 ~= 0 then return 21, 0 end
  if bits & 0x40 ~= 0 then return 24, 1 end
  if bits & 0x7 ~= 0 then return 27, 2 end
  if bits & 0x20 ~= 0 then return 30, 3 end
  if bits & 0x10 ~= 0 then return 33, 4 end
end

local statusPals = {}
local function statusPalette(k)
  local p = statusPals[k]
  if not p then
    local base = G.rom(BOX_COLOURS, 32)
    -- colour 12 is the badge's
    p = base:sub(1, 24) .. G.rom(STATUS_COLOURS + k * 2, 2) .. base:sub(27)
    statusPals[k] = p
  end
  return p
end

local function hpFill(hp, maxHp)
  if maxHp == 0 then return 0 end
  local n = hp * 48 // maxHp
  if n == 0 and hp > 0 then n = 1 end
  return math.min(48, n)
end

-- the game's HP bar: the "HP" label and six cells of fill, 64 x 8
local function hpBar(obj, m, x, y)
  local filled = hpFill(m.hp, m.maxHp)
  local first = filled > 24 and 3 or filled > 9 and 47 or 56
  local bar = { element(1, 2) }
  for i = 0, 5 do bar[#bar + 1] = element(first + math.max(0, math.min(8, filled - i * 8))) end
  obj:add(table.concat(bar), G.rom(ELEMENT_COLOURS, 32), x, y, 64, 8)
end

local function badge(obj, m, x, y)
  local at, k = statusOf(m.status)
  if at then obj:add(element(at, 3) .. string.rep("\0", 32), statusPalette(k), x, y, 32, 8) end
end

-- is this species in the player's Pokédex as caught (the book is by the regional number)
local function caught(species)
  local sb1 = mem.u32(D.SB1_PTR)
  if sb1 < 0x02000000 or sb1 >= 0x02040000 then return false end
  local n = mem.u16(DEX_NUMBERS + species * 2)
  if n == 0 or n > 408 then return false end
  return (mem.u8(sb1 + 0x3827 + (n - 1) // 8) >> ((n - 1) % 8)) & 1 == 1
end

local function expFill(p)
  local d = D.details(p)
  if not d.expTo or d.expTo <= d.expFrom or d.exp < d.expFrom then return 0 end
  return math.min(48, (d.exp - d.expFrom) * 48 // (d.expTo - d.expFrom))
end

local function chip(obj, kind, x, y)
  local bank = mem.u8(CHIP_PAL + kind)
  if bank < 13 or bank > 15 then bank = 13 end
  local at = kind * 256
  obj:add(G.lz(CHIPS):sub(at + 1, at + 256), G.rom(CHIP_BANKS + (bank - 13) * 32, 32), x, y, 32, 16)
end

local greys = {}
local function greyed(pal)
  local g = greys[pal]
  if not g then
    local cols = {}
    for i = 0, 15 do
      local c = string.unpack("<I2", pal, i * 2 + 1)
      local v = ((c & 31) * 3 + ((c >> 5) & 31) * 6 + ((c >> 10) & 31)) // 10
      v = math.min(31, v // 2 + 14)
      cols[i] = v | (v << 5) | (v << 10)
    end
    g = G.bank(cols)
    greys[pal] = g
  end
  return g
end

-- ---- text -----------------------------------------------------------------------------------------------------------

local INK, CURSOR, WHITE = { 1, 2 }, { 3, 2 }, { 4, 10 }
local RED, BLUE, GREY = { 5, 6 }, { 7, 8 }, { 9, 2 }
local RULE, EXP = 2, 7
local BAR_EDGE, BAR_WHITE, GOLD = 15, 4, 11
-- "EXP" in 3 x 5 letters: the healthbox's label, too small for a font
local EXP_TAG = { "### #.# ###", "#.. #.# #.#", "##. .#. ###", "#.. #.# #..", "### #.# #.." }

-- the right end of an HP bar, which the game keeps in the healthbox picture; bx, by = the bar's corner
local function barEnd(c, bx, by)
  c:rect(bx + 64, by + 1, 1, 6, BAR_EDGE)
  c:rect(bx + 64, by + 2, 1, 4, BAR_WHITE)
  c:rect(bx + 65, by + 2, 1, 4, BAR_EDGE)
end

local function expTag(c, x, y)
  for row, line in ipairs(EXP_TAG) do
    for col = 1, #line do
      if line:sub(col, col) == "#" then c:rect(x + col - 1, y + row - 1, 1, 1, GOLD) end
    end
  end
end
local PP = { [0] = { 11, 12 }, { 13, 14 }, { 5, 6 }, { 1, 2 } } -- half gone, nearly, none, fine
local windowPal
local function windowPalette()
  if not windowPal then
    local cols = { [0] = 0 }
    for i, c in ipairs({ "#4a4a4a", "#dedede", "#4a4252", "#ffffff", "#e61900", "#f7de9c", "#3068c8", "#bcd4f4",
      "#848484", "#6b5a73", "#d6c500", "#fff78c", "#ff8400", "#ffef73", "#506858" }) do
      cols[i] = G.rgb(c)
    end
    windowPal = G.bank(cols)
  end
  return windowPal
end

local function put(c, x, y, codes, colour, font)
  return c:text(x, y, codes, font or "normal", colour[1], colour[2])
end

local function putRight(c, x, y, codes, colour, font)
  return put(c, x - G.width(codes, font or "normal"), y, codes, colour, font)
end

local function putMid(c, x, y, codes, colour, font)
  return put(c, x - G.width(codes, font or "normal") // 2, y, codes, colour, font)
end

local function hpText(m)
  return G.enc(m.hp .. "/" .. m.maxHp)
end

local function stageText(v)
  return (v > 0 and "+" or "-") .. math.abs(v)
end

local function stageColour(v)
  return v > 0 and RED or BLUE
end

local function nameLine(c, m, x, right, y)
  local at = put(c, x, y, m.nick, INK, "small")
  if m.gender then
    put(c, at, y, G.enc(m.gender == "f" and "♀" or "♂"), m.gender == "f" and RED or BLUE, "small")
  end
  local lv = { 0x34 }
  for _, code in ipairs(G.num(m.level)) do lv[#lv + 1] = code end
  putRight(c, right, y, lv, INK, "small")
end

-- the card of the one battler on a side; `x` is the card's left edge
local function cardText(c, m, x, own, exp, item)
  nameLine(c, m, x + 38, x + 113, 6)
  barEnd(c, x + 8, 41)
  if own then
    expTag(c, x + 11, 48)
    c:rect(x + 24, 50, 48, 2, RULE)
    if exp > 0 then c:rect(x + 24, 50, exp, 2, EXP) end
  end
  putRight(c, x + 113, 38, hpText(m), INK, "small")

  -- the ability, and beside it what else is changed (accuracy, evasion) or the item held
  local after = put(c, x + 7, 53, D.abilityName(m.ability), INK, "small")
  local more = {}
  for _, k in ipairs({ "ACC", "EVA" }) do
    if m.stages[k] then more[#more + 1] = k end
  end
  local right = x + 113
  if #more > 0 then
    for i = #more, 1, -1 do
      local codes = G.enc(more[i] .. stageText(m.stages[more[i]]))
      putRight(c, right, 53, codes, stageColour(m.stages[more[i]]), "small")
      right = right - G.width(codes, "small") - 4
    end
  elseif own and item > 0 then
    local codes = D.itemName(item)
    if right - G.width(codes, "small") > after + 4 then putRight(c, right, 53, codes, GREY, "small") end
  end

  c:rect(x + 7, 66, 106, 1, RULE)
  for i, s in ipairs(STATS) do
    local mid = x + 17 + (i - 1) * 21
    local v = m.stages[s[1]]
    putMid(c, mid, 64, G.enc(s[1]), GREY, "small")
    putMid(c, mid, 73, G.num(m.stats[i]), v and stageColour(v) or INK, "small")
    if v then putMid(c, mid, 83, G.enc(stageText(v)), stageColour(v), "small") end
  end
end

-- a double battle: each side's card holds two, one above the other
local function halfText(c, m, x, y)
  nameLine(c, m, x + 38, x + 113, y + 5)
  barEnd(c, x + 40, y + 21)
  put(c, x + 40, y + 26, hpText(m), INK, "small")
  local right = x + 113
  for i = #STAGES, 1, -1 do
    local name = STAGES[i][1]
    local v = m.stages[name]
    if v then
      local codes = G.enc(name .. stageText(v))
      if right - G.width(codes, "small") < x + 8 then break end
      putRight(c, right, y + 37, codes, stageColour(v), "small")
      right = right - G.width(codes, "small") - 3
    end
  end
end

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

-- the arrow of BACK: a triangle pointing left, 9 rows high (the font has none)
local function backArrow(c, x, y)
  for k = 0, 8 do
    local w = math.min(k, 8 - k) + 1
    c:rect(x - w + 1, y + k, w, 1, INK[1])
  end
end

-- the four moves, two by two, and BACK; the canvas starts at the commands' top
local function moveText(c, list, cursor)
  for i = 1, 4 do
    local mv = list[i]
    local x, y = (i % 2 == 1) and 8 or 106, i <= 2 and 5 or 37
    if cursor == i - 1 then put(c, x, y, G.enc("▶"), CURSOR, "narrow") end
    if mv then
      put(c, x + 8, y, D.moveName(mv.id), INK, "narrow")
      local at = put(c, x + 8, y + 15, G.enc("PP "), GREY, "small")
      at = put(c, at, y + 15, G.enc(mv.pp .. "/" .. mv.maxPp), PP[ppState(mv.pp, mv.maxPp)], "small") + 6
      if mv.power > 1 then put(c, at, y + 15, G.enc("P" .. mv.power), GREY, "small") end
    else
      put(c, x + 8, y, G.enc("-"), INK, "narrow")
    end
  end
  backArrow(c, 226, 15)
  putMid(c, 224, 37, G.enc("BACK"), INK, "small")
end

local function actionText(c, cursor, ball, throw, nick)
  local function mark(i, x, y, colour)
    if cursor == i then put(c, x, y, G.enc("▶"), colour or CURSOR) end
  end
  local fight = G.enc("FIGHT")
  local w = 2 * G.width(fight, "normal")
  c:big(88 - w // 2, 4, fight, "normal", WHITE[1], WHITE[2])
  mark(0, 88 - w // 2 - 12, 12, WHITE)

  putMid(c, 208, 2, G.enc("POKé BALL"), throw and INK or GREY, "small")
  local count = ball and ("×" .. ball.qty) or "×0"
  putRight(c, 233, 21, G.enc(count), throw and INK or GREY, "small")

  put(c, 44, 48, G.enc("BAG"), INK)
  mark(1, 36, 48)
  local mons = G.enc("POKéMON")
  local at = 120 - G.width(mons, "normal") // 2
  put(c, at, 52, mons, INK)
  mark(2, at - 8, 52)
  put(c, 202, 48, G.enc("RUN"), INK)
  mark(3, 194, 48)
end

-- The game's own message while it is busy. Its control codes (colours, pauses) are left out.
local function message(c)
  local raw = mem.read(MESSAGE, 100)
  local x, y, i = 14, 20, 1
  local line = {}
  local function flush()
    put(c, x, y, line, WHITE)
    line, y = {}, y + 16
  end
  while i <= #raw and y <= 52 do
    local b = raw:byte(i)
    if b == 0xFF then break end
    if b == 0xFE or b == 0xFA or b == 0xFB then
      flush()
    elseif b == 0xFC then
      local code = raw:byte(i + 1) or 0
      i = i + ((code == 4) and 4 or (code == 0x0B or code == 0x10) and 3 or (code == 9 or code == 0x0A) and 1 or 2)
    elseif b == 0xF9 then
      i = i + 1
      line[#line + 1] = 0x100 + (raw:byte(i) or 0)
    else
      line[#line + 1] = b
    end
    i = i + 1
  end
  if y <= 52 then flush() end
end

-- ---- the page -------------------------------------------------------------------------------------------------------

local function signature(mons, exp, item)
  local out = { tostring(exp), tostring(item) }
  for b = 0, 3 do
    local m = mons[b]
    if m then
      out[#out + 1] = table.concat({ b, table.concat(m.nick, "."), m.gender or "", m.level, m.hp, m.maxHp, m.ability,
        table.concat(m.stats, ".") }, ",")
      for _, s in ipairs(STAGES) do out[#out + 1] = m.stages[s[1]] or 0 end
    end
  end
  return table.concat(out, ";")
end

-- the battlers' pictures: menu icons, type chips, HP bars, status badges, the caught ball
local function cardSprites(mons, two, frame)
  local icons, bits = G.obj(), G.obj()
  for b = 0, 3 do
    local m = mons[b]
    if m then
      local x = (b % 2 == 1) and 0 or 120
      local y = b >= 2 and 50 or 0
      local tiles, pal = party.icon(m.species)
      if tiles then icons:add(tiles, pal, x + 5, y + (two and 2 or 1) + frame, 32, 32) end
      if two then
        hpBar(bits, m, x + 40, y + 21)
        badge(bits, m, x + 8, y + 34)
      else
        hpBar(bits, m, x + 8, 41)
        badge(bits, m, x + 8, 30)
        chip(bits, m.type1, x + 38, 19)
        if m.type2 ~= m.type1 then chip(bits, m.type2, x + 71, 19) end
        if b == 1 and mem.u32(TYPE_FLAGS) & TRAINER == 0 and caught(m.species) then
          bits:add(element(66), G.rom(ELEMENT_COLOURS, 32), x + 105, 23, 8, 8)
        end
      end
    end
  end
  return icons:image(240, 104), bits:image(240, 104)
end

-- the pictures on the commands (positions within the commands' area)
local function actionSprites(ball, throw)
  local obj = G.obj()
  if ball then
    local tiles, pal = bag.icon(ball.id)
    obj:add(tiles, throw and pal or greyed(pal), 180, 13, 32, 32)
  end
  local tiles, pal = bag.icon(BAG_ICON)
  obj:add(tiles, pal, 8, 43, 32, 32)
  local art, colours = G.rom(PARTY_BALLS, 128), G.rom(ELEMENT_COLOURS, 32)
  for i = 0, 5 do
    local state = 1
    if i < D.partyCount() then
      local m = D.mon(i)
      if not m.egg then state = m.hp == 0 and 3 or m.status ~= 0 and 2 or 0 end
    end
    obj:add(art:sub(state * 32 + 1, state * 32 + 32), colours, 91 + i * 10, 45, 8, 8)
  end
  return obj:image(240, 72)
end

local function moveSprites(list)
  local obj = G.obj()
  for i = 1, 4 do
    local mv = list[i]
    if mv then chip(obj, mv.type, (i % 2 == 1) and 70 or 168, i <= 2 and 5 or 37) end
  end
  return obj:image(240, 72)
end

-- st: { fight = show the moves although the game is on the action menu, frame = 0 | 1 }
function B.draw(st)
  local two = double()
  local state, chooser = B.menu()
  if state == "action" and st.fight then state = "moves" end
  local mons = {}
  for b = 0, (two and 3 or 1) do mons[b] = mon(b) end
  local foe = mons[1]
  local ball = balls()
  local throw = canThrow(ball)

  local out = { action = state == "action", moves = state == "moves", busy = state == "idle",
    canBall = state == "action" and throw, frame = windows(state) }
  out.mons, out.bits = cardSprites(mons, two, st.frame or 0)

  local own = mons[0]
  -- the player's own Pokémon (the game keeps the foe's item and experience to itself)
  local exp, item = 0, 0
  if own and own.slot and not two then
    local p = D.mon(own.slot)
    exp, item = expFill(p), p.item
  end
  out.cards = G.picture("battleCards", (two and "d;" or "s;") .. signature(mons, exp, item), 240, 104, windowPalette(),
    function(c)
      if two then
        for b = 0, 3 do
          if mons[b] then halfText(c, mons[b], (b % 2 == 1) and 0 or 120, b >= 2 and 50 or 0) end
        end
        c:rect(8, 51, 104, 1, RULE)
        c:rect(128, 51, 104, 1, RULE)
      else
        if foe then cardText(c, foe, 0, false, 0, 0) end
        if own then cardText(c, own, 120, true, exp, item) end
      end
    end)

  local sig, paint
  local chosen = mons[chooser]
  if state == "moves" and chosen then
    local list, cursor = moves(chooser, chosen), mem.u8(MOVE_CURSOR + chooser) & 3
    local parts = { "m", cursor }
    for i = 1, 4 do parts[#parts + 1] = list[i] and (list[i].id .. ":" .. list[i].pp .. "/" .. list[i].maxPp) or "-" end
    sig = table.concat(parts, ",")
    paint = function(c) moveText(c, list, cursor) end
    out.icons = moveSprites(list)
  elseif state == "action" then
    local cursor = mem.u8(ACTION_CURSOR + chooser) & 3
    sig = table.concat({ "a", cursor, ball and ball.qty or 0, tostring(throw) }, ",")
    paint = function(c) actionText(c, cursor, ball, throw) end
    out.icons = actionSprites(ball, throw)
  else
    sig = "i," .. mem.read(MESSAGE, 60)
    paint = message
    out.icons = ""
  end
  out.cmd = G.picture("battleCommands", sig, 240, 72, windowPalette(), paint)
  return out
end

-- ---- taps -----------------------------------------------------------------------------------------------------------

-- PlayerBufferRunCommand, the game's handler of the commands its battle engine sends the player. It is where this
-- ROM has it (checked: it starts with a push).
local RUN_COMMAND = 0x080484C4

-- What pressing A does in the game's menus, done by hand: the controller answers the battle engine (its input
-- buffer), is handed back to PlayerBufferRunCommand and its busy flag is cleared, exactly like the game does after
-- the player's choice. The engine then carries on as if A had been pressed.
local function pressA(b, r1, r2, r3)
  if mem.u16(RUN_COMMAND) ~= 0xB500 then return false, "the game is not ready yet" end
  if mem.u32(TYPE_FLAGS) & LINK ~= 0 then return false, "link battle" end
  local res = resources()
  if not res then return false, "not in a battle" end
  local flags = mem.u32(EXEC_FLAGS)
  local ok, why = mem.write(res + BUFFER_B + b * 0x200, string.char(TWO_VALUES, r1, r2, r3))
  if ok then ok, why = mem.write32(CONTROLLER_FUNCS + b * 4, RUN_COMMAND + 1) end
  if ok then ok, why = mem.write32(EXEC_FLAGS, flags & ~(1 << b)) end
  return ok, why
end

-- A tap on FIGHT, BAG, POKéMON or RUN: the cursor goes there and A is pressed.
-- Returns false and why when nothing could be written.
function B.action(i)
  if not B.active() then return false, "not in a battle" end
  local state, b = B.menu()
  if state ~= "action" then return false, "not the player's turn" end
  local ok, why = mem.write8(ACTION_CURSOR + b, i)
  if not ok then return false, why end
  return pressA(b, i, 0, 0)
end

-- A tap on a move: the cursor goes there. In a single battle A is pressed too; in a double one the game asks for
-- the target, which is left to the player (the cursor is on the move).
function B.move(i)
  if not B.active() then return false, "not in a battle" end
  local state, b = B.menu()
  local base = MONS + b * MON_SIZE
  local id = mem.u16(base + 0x18 + i * 2)
  if state ~= "moves" or id == 0 then return false, "not the move menu" end
  local ok, why = mem.write8(MOVE_CURSOR + b, i)
  if not ok then return false, why end
  if double() then return true end
  if mem.u8(base + i) == 0 then return false, "no PP left" end
  -- the target is the user for the moves that act on the user, the opposing battler otherwise
  local target = mem.u8(BATTLE_MOVES + id * 16 + 6)
  return pressA(b, EXEC_SCRIPT, i, (target & 0x80 ~= 0) and 0 or 1)
end

-- BACK from the game's move menu: the answer its B button gives.
function B.back()
  if not B.active() then return false, "not in a battle" end
  local state, b = B.menu()
  if state ~= "moves" then return false, "not the move menu" end
  return pressA(b, EXEC_SCRIPT, 0xFF, 0xFF)
end

-- POKé BALL: BAG, opened on its POKé BALLS pocket. Nothing is thrown or taken: that is done in the game's bag.
function B.ball()
  if not B.active() then return false, "not in a battle" end
  if B.menu() ~= "action" or not canThrow(balls()) then return false, "no ball can be thrown now" end
  local ok, why = mem.write8(BAG_POCKET, BALLS_POCKET)
  if not ok then return false, why end
  return B.action(USE_BAG)
end

function B.load()
  for _, a in ipairs({ BOX_SHEET, BOX_PAL, CHIPS }) do G.lz(a) end
  G.warm("small", "0123456789/+-×ABCDEFGHIJKLMNOPQRSTUVWXYZé.{LV}♂♀ ")
  G.warm("narrow", "0123456789▶-")
  G.warm("normal", "FIGHTBAGPOKéMONRUN▶")
end

return B
