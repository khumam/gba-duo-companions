-- The battle page: a command screen laid out like a DS game's, drawn with the game's own windows, fonts and
-- sprites from the player's ROM. On top a card for each side (HP, types, ability, stats and stat stages), under it
-- the commands. What the game keeps to itself (the foe's HP, its stats, stages, what a move does to it) is written
-- on the cards and the move list. See NOTES.md for where each piece comes from.

local G = pack.require("gfx")
local D = pack.require("data")
local party = pack.require("party")
local bag = pack.require("bag")
local R = pack.require("rom")
local W = pack.require("window")

-- RAM (pret/pokeruby)
local MONS, MON_SIZE = 0x02024A80, 0x58 -- gBattleMons
local COUNT, TYPE_FLAGS, PARTY_INDEXES = 0x02024A68, 0x020239F8, 0x02024A6A
local MESSAGE = 0x020238CC -- gDisplayedStringBattle
local BUFFER_A, BUFFER_B, EXEC_FLAGS = 0x02023A60, 0x02024260, 0x02024A64
local CONTROLLER_FUNCS, ACTION_CURSOR, MOVE_CURSOR = 0x03004330, 0x02024E60, 0x02024E64
local IN_BATTLE = R.MAIN + 0x43D -- gMain.inBattle (bit 1)
local BAG_POCKET = 0x02038559 -- where the bag opens
local MENU_CURSORS, SPRITES = 0x0203A3D0, 0x02020004 -- the menu cursor's two sprites, gSprites

local TRAINER, DOUBLE, LINK, SAFARI, WALLY = 0x08, 0x01, 0x02, 0x80, 0x200
local CHOOSE_ACTION, CHOOSE_MOVE, TWO_VALUES, EXEC_SCRIPT = 18, 20, 33, 10
local USE_BAG, BALLS_POCKET = 1, 1
local POKE_BALL = 4 -- item id

-- ROM (rom.lua has the addresses)
local BOX_TILES, BOX_PAL = R.BOX_TILES, R.BOX_PAL
local BOX_COLOURS, ELEMENT_COLOURS, ELEMENTS = R.BOX_COLOURS, R.ELEMENT_COLOURS, R.ELEMENTS
local STATUS_COLOURS, TYPE_CHART = R.STATUS_COLOURS, R.TYPE_CHART
local CHIP_TILES, CHIP_PAL, CHIP_BANKS = R.CHIP_TILES, R.CHIP_PAL, R.CHIP_BANKS
local BASE_STATS, BATTLE_MOVES = R.BASE_STATS, R.BATTLE_MOVES
local OBJECT_INFO, OBJECT_PALETTES, OBJECT_PALETTE_COUNT = R.OBJECT_INFO, R.OBJECT_PALETTES, 40 -- at most
local PARTY_BALLS = ELEMENTS + 66 * 32 -- the trainer's row of balls: fine, none, ailing, fainted
local RUNNER = { [0] = 0, 89 } -- the player's object graphics, by gender; frames 16 and 17 are the run

local LEVITATE, VOLT_ABSORB, WATER_ABSORB, FLASH_FIRE = 26, 10, 11, 18
local ABSORBS = { [LEVITATE] = 4, [VOLT_ABSORB] = 13, [WATER_ABSORB] = 11, [FLASH_FIRE] = 10 }
local STAGES = { { "ATK", 1 }, { "DEF", 2 }, { "SPA", 4 }, { "SPD", 5 }, { "SPE", 3 }, { "ACC", 6 }, { "EVA", 7 } }
-- the five figures on a card: label and where gBattleMons keeps it
local STATS = { { "ATK", 0x02 }, { "DEF", 0x04 }, { "SPA", 0x08 }, { "SPD", 0x0A }, { "SPE", 0x06 } }

local B = {}

-- ---- state ----------------------------------------------------------------------------------------------------------

-- The Safari Zone and Wally's lesson have menus of their own: no battle page there.
function B.active()
  if (mem.u8(IN_BATTLE) >> 1) & 1 == 0 then return false end
  if mem.u32(TYPE_FLAGS) & (SAFARI | WALLY) ~= 0 then return false end
  if mem.u8(COUNT) < 2 then return false end
  local species = mem.u16(MONS)
  return species > 0 and species <= 411
end

local function double()
  return mem.u32(TYPE_FLAGS) & DOUBLE ~= 0
end

-- The battler the player is choosing for, and which menu: "action", "moves" or "idle" (the game is busy).
function B.menu()
  local flags = mem.u32(EXEC_FLAGS)
  for _, b in ipairs(double() and { 0, 2 } or { 0 }) do
    if flags & (1 << b) ~= 0 then
      local cmd = mem.u8(BUFFER_A + b * 0x200)
      if cmd == CHOOSE_ACTION then return "action", b end
      if cmd == CHOOSE_MOVE then return "moves", b end
    end
  end
  return "idle", 0
end

function B.partyIndex(battler)
  local i = mem.u16(PARTY_INDEXES + battler * 2)
  return i < 6 and i or 0
end

-- PlayerBufferRunCommand hands control back after a tap stands in for the A button. It is where the US / European
-- ROM has it (checked: a push, and its literal pointing at the player's command table); for a ROM that moved it,
-- the address is learned: whenever the player's controller is idle its function pointer is exactly that.
local RUN_COMMAND, RUN_LITERAL, PLAYER_COMMANDS = R.RUN_COMMAND, R.RUN_LITERAL, R.PLAYER_COMMANDS
local seen, runCommand = {}, nil

local function handBack()
  if mem.u16(RUN_COMMAND) == 0xB500 and mem.u32(RUN_LITERAL) == PLAYER_COMMANDS then return RUN_COMMAND + 1 end
  return runCommand
end
function B.learn()
  if mem.u32(EXEC_FLAGS) & 1 ~= 0 then return end
  local f = mem.u32(CONTROLLER_FUNCS)
  if f >= 0x08000000 and f < 0x0A000000 and f & 1 == 1 then
    seen[f] = (seen[f] or 0) + 1
    if seen[f] >= 3 then runCommand = f end
  end
end

local function mon(b)
  local base = MONS + b * MON_SIZE
  local species = mem.u16(base)
  if species < 1 or species > 411 then return nil end
  local personality = mem.u32(base + 0x48)
  local ratio = mem.u8(BASE_STATS + species * 0x1C + 0x10)
  local gender
  if ratio == 254 then gender = "f"
  elseif ratio == 0 then gender = "m"
  elseif ratio ~= 255 then gender = (personality & 0xFF) < ratio and "f" or "m" end
  local nick = G.str(base + 0x30, 11)
  if (species == 29 or species == 32) and table.concat(nick, ",") == table.concat(D.speciesName(species), ",") then
    gender = nil
  end
  local stages = {}
  for _, s in ipairs(STAGES) do
    local v = mem.u8(base + 0x18 + s[2]) - 6
    if v ~= 0 and v >= -6 and v <= 6 then stages[s[1]] = v end
  end
  local stats = {}
  for i, s in ipairs(STATS) do stats[i] = mem.u16(base + s[2]) end
  return {
    b = b, species = species, nick = nick, gender = gender,
    level = mem.u8(base + 0x2A), hp = mem.u16(base + 0x28), maxHp = mem.u16(base + 0x2C),
    ability = mem.u8(base + 0x20), type1 = mem.u8(base + 0x21), type2 = mem.u8(base + 0x22),
    item = mem.u16(base + 0x2E), status = mem.u32(base + 0x4C), stages = stages, stats = stats,
  }
end

local function moves(b)
  local base = MONS + b * MON_SIZE
  local out = {}
  local ups = mem.u8(base + 0x3B)
  for i = 0, 3 do
    local id = mem.u16(base + 0x0C + i * 2)
    if id ~= 0 then
      local at = BATTLE_MOVES + id * 12
      local basePp = mem.u8(at + 4)
      out[i + 1] = { id = id, power = mem.u8(at + 1), type = mem.u8(at + 2),
        pp = mem.u8(base + 0x24 + i), maxPp = basePp + basePp * 20 // 100 * ((ups >> (2 * i)) & 3) }
    end
  end
  return out
end

-- What a move of `type` does to `foe`, times 4 (4 = as usual), by the game's own chart and the abilities that
-- shrug a type off.
local function effect(type, foe)
  if ABSORBS[foe.ability] == type then return 0 end
  local out = 4
  for at = TYPE_CHART, TYPE_CHART + 3 * 130, 3 do
    local atk, def, times = mem.u8(at), mem.u8(at + 1), mem.u8(at + 2)
    if atk == 0xFF then break end
    if atk == type and (def == foe.type1 or (def == foe.type2 and foe.type2 ~= foe.type1)) then
      out = out * times // 10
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
-- The battle screen's two frames at any size. The message box is rebuilt from the game's textbox tiles (three rows of
-- edge, next to edge, middle, next to edge, edge); the white windows are the frame picked in OPTION, as in the game.

local WHITE_BOX, RED_BOX = "white", { { 0x03, 0x04, 0x05, 0x06, 0x07 }, { 0x08, 0x09, 0x0A, 0x0B, 0x0C },
  { 0x0D, 0x0E, 0x0F, 0x10, 0x11 } }

local CARDS = { { WHITE_BOX, 0, 0, 15, 13 }, { WHITE_BOX, 15, 0, 15, 13 } }
local VIEWS = {
  action = { { RED_BOX, 0, 13, 22, 4 }, { WHITE_BOX, 22, 13, 8, 4 }, { WHITE_BOX, 0, 17, 10, 5 },
    { WHITE_BOX, 10, 17, 10, 5 }, { WHITE_BOX, 20, 17, 10, 5 } },
  moves = { { WHITE_BOX, 0, 13, 25, 9 }, { WHITE_BOX, 25, 13, 5, 9 } },
  idle = { { RED_BOX, 0, 13, 30, 9 } },
}

local maps = {}
local function redBoxes(state)
  local map = maps[state]
  if not map then
    local cells = {}
    for _, w in ipairs(VIEWS[state]) do
      local kind, tx, ty, tw, th = w[1], w[2], w[3], w[4], w[5]
      if kind == RED_BOX then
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
  return gfx.tilemap{ tiles = G.lz(BOX_TILES), map = map, palette = G.lz(BOX_PAL), stride = 32, width = 240,
    height = 176 }
end

local function whiteBoxes(state)
  return G.picture("battleWindows", state .. W.frameType(), 240, 176, W.palette(), function(c)
    for _, list in ipairs({ CARDS, VIEWS[state] }) do
      for _, w in ipairs(list) do
        if w[1] == WHITE_BOX then W.frame(c, w[2], w[3], w[4], w[5]) end
      end
    end
  end)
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
    -- colour 12 is the badge; colour 2, the healthbox's cream, becomes the card's white
    p = base:sub(1, 4) .. string.pack("<I2", 0x7FFF) .. base:sub(7, 24) .. G.rom(STATUS_COLOURS + k * 2, 2) .. base:sub(27)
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

local function caught(species)
  local n = D.natNumber(species)
  if n == 0 then return false end
  return (mem.u8(R.SB2 + 0x28 + (n - 1) // 8) >> ((n - 1) % 8)) & 1 == 1
end

local function expFill(m)
  local p = D.mon(B.partyIndex(m.b))
  local d = D.details(p)
  if not d.expNext or d.expNext <= d.expBase or d.exp < d.expBase then return 0 end
  return math.min(48, (d.exp - d.expBase) * 48 // (d.expNext - d.expBase))
end

local function chip(obj, type, x, y)
  local bank = mem.u8(CHIP_BANKS + type) - 13
  local at = type * 0x100
  obj:add(G.lz(CHIP_TILES):sub(at + 1, at + 0x100), G.lz(CHIP_PAL):sub(bank * 32 + 1, bank * 32 + 32), x, y, 32, 16)
end

-- the player running, for RUN
local runners = {}
local function runner(obj, frame, x, y)
  local sb2 = R.SB2
  local gender = mem.u8(sb2 + 8) == 1 and 1 or 0
  local key = gender * 2 + frame
  local art = runners[key]
  if art == nil then
    art = false
    local info = mem.u32(OBJECT_INFO + RUNNER[gender] * 4)
    local tag, images = mem.u16(info + 2), mem.u32(info + 0x1C)
    for i = 0, OBJECT_PALETTE_COUNT - 1 do
      local at = OBJECT_PALETTES + i * 8
      if mem.u32(at) == 0 then break end
      if mem.u16(at + 4) == tag then
        art = { tiles = mem.read(mem.u32(images + (16 + frame) * 8), 256), pal = mem.read(mem.u32(at), 32) }
        break
      end
    end
    runners[key] = art
  end
  if art then obj:add(art.tiles, art.pal, x, y, 16, 32) end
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

local INK, CURSOR, WHITE = { 1, 2 }, 3, { 4, 10 }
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
    for i, c in ipairs({ "#4a4a4a", "#d6d6ce", "#ff635a", "#ffffff", "#e61900", "#f7de9c", "#3068c8", "#bcd4f4",
      "#848484", "#424a7b", "#d6c500", "#fff78c", "#ff8400", "#ffef73", "#506858" }) do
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

-- the game's menu cursor: a red outline with its corners left out
local function outline(c, x, y, w, h)
  c:rect(x + 1, y, w - 2, 1, CURSOR)
  c:rect(x + 1, y + h - 1, w - 2, 1, CURSOR)
  c:rect(x, y + 1, 1, h - 2, CURSOR)
  c:rect(x + w - 1, y + 1, 1, h - 2, CURSOR)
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
local function cardText(c, m, x, own, exp)
  nameLine(c, m, x + 38, x + 111, 8)
  barEnd(c, x + 8, 40)
  if own then
    expTag(c, x + 11, 47)
    c:rect(x + 24, 49, 48, 2, RULE)
    if exp > 0 then c:rect(x + 24, 49, exp, 2, EXP) end
  end
  putRight(c, x + 111, 37, hpText(m), INK, "small")

  -- the ability, and beside it what else is changed (accuracy, evasion) or the item held
  local after = put(c, x + 9, 52, D.abilityName(m.ability), INK, "small")
  local more = {}
  for _, k in ipairs({ "ACC", "EVA" }) do
    if m.stages[k] then more[#more + 1] = k end
  end
  local right = x + 111
  if #more > 0 then
    for i = #more, 1, -1 do
      local codes = G.enc(more[i] .. stageText(m.stages[more[i]]))
      putRight(c, right, 52, codes, stageColour(m.stages[more[i]]), "small")
      right = right - G.width(codes, "small") - 4
    end
  elseif own and m.item > 0 then
    local codes = D.itemName(m.item)
    if right - G.width(codes, "small") > after + 4 then putRight(c, right, 52, codes, GREY, "small") end
  end

  c:rect(x + 9, 65, 102, 1, RULE)
  for i, s in ipairs(STATS) do
    local mid = x + 18 + (i - 1) * 21
    local v = m.stages[s[1]]
    putMid(c, mid, 65, G.enc(s[1]), GREY, "small")
    putMid(c, mid, 74, G.num(m.stats[i]), v and stageColour(v) or INK, "small")
    if v then putMid(c, mid, 84, G.enc(stageText(v)), stageColour(v), "small") end
  end
end

-- a double battle: each side's card holds two, one above the other
local function halfText(c, m, x, y)
  nameLine(c, m, x + 38, x + 111, y + 8)
  barEnd(c, x + 40, y + 23)
  put(c, x + 40, y + 27, hpText(m), INK, "small")
  local right = x + 111
  for i = #STAGES, 1, -1 do
    local name = STAGES[i][1]
    local v = m.stages[name]
    if v then
      local codes = G.enc(name .. stageText(v))
      if right - G.width(codes, "small") < x + 9 then break end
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

local ARROW_LEFT = 0x7B

-- the four moves, two by two, and BACK; the canvas starts at the commands' top. A cell is the name, then PP and
-- what it does to the foe, with the type beside that second line.
local function moveText(c, list, cursor, foe)
  for i = 1, 4 do
    local mv = list[i]
    local x, y = (i % 2 == 1) and 8 or 100, i <= 2 and 6 or 35
    if cursor == i - 1 then outline(c, x + 1, y, 88, 15) end
    if mv then
      put(c, x + 4, y, D.moveName(mv.id), INK, "narrow")
      local at = put(c, x + 4, y + 15, G.enc(mv.pp .. "/" .. mv.maxPp), PP[ppState(mv.pp, mv.maxPp)], "small") + 4
      local e = (foe and mv.power > 0) and effect(mv.type, foe) or 4
      if e == 0 then
        put(c, at, y + 15, G.enc("NO EFF."), RED, "small")
      else
        if e ~= 4 and mv.power > 1 then
          local word = e >= 16 and "×4" or e >= 8 and "×2" or e >= 2 and "×1/2" or "×1/4"
          at = put(c, at, y + 15, G.enc(word), e > 4 and RED or BLUE, "small") + 3
        end
        -- the power, when there is room left of the type
        local power = G.enc("P" .. mv.power)
        if mv.power > 1 and at + G.width(power, "small") <= x + 60 then put(c, at, y + 15, power, GREY, "small") end
      end
    else
      put(c, x + 4, y, G.enc("-"), INK, "narrow")
    end
  end
  putMid(c, 220, 20, { ARROW_LEFT }, INK)
  putMid(c, 220, 37, G.enc("BACK"), INK, "small")
end

local function actionText(c, cursor, ball, throw)
  local function mark(i, x, y, w, h)
    if cursor == i then outline(c, x, y, w, h or 16) end
  end
  local fight = G.enc("FIGHT")
  local w = 2 * G.width(fight, "normal")
  c:big(88 - w // 2, 0, fight, "normal", WHITE[1], WHITE[2])
  mark(0, 88 - w // 2 - 6, 3, w + 12, 26)

  putRight(c, 232, 8, G.enc(ball and ("×" .. ball.qty) or "×0"), throw and INK or GREY)

  local function command(i, label, mid, y)
    local codes = G.enc(label)
    local width = G.width(codes, "normal")
    put(c, mid - width // 2, y, codes, INK)
    mark(i, mid - width // 2 - 4, y, width + 8)
  end
  command(1, "BAG", 40, 44)
  command(2, "POKéMON", 120, 47)
  command(3, "RUN", 208, 44)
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

local function signature(mons, exp)
  local out = { tostring(exp) }
  for b = 0, 3 do
    local m = mons[b]
    if m then
      out[#out + 1] = table.concat({ b, table.concat(m.nick, "."), m.gender or "", m.level, m.hp, m.maxHp, m.ability,
        m.item, table.concat(m.stats, ".") }, ",")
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
      local y = b >= 2 and 48 or 0
      local tiles, pal = party.iconTiles(m.species)
      icons:add(tiles:sub(frame * 512 + 1, frame * 512 + 512), pal, x + 5, y + (two and 2 or 1), 32, 32)
      if two then
        hpBar(bits, m, x + 40, y + 23)
        badge(bits, m, x + 8, y + 34)
      else
        hpBar(bits, m, x + 8, 40)
        badge(bits, m, x + 8, 30)
        chip(bits, m.type1, x + 38, 21)
        if m.type2 ~= m.type1 then chip(bits, m.type2, x + 71, 21) end
        if b == 1 and mem.u32(TYPE_FLAGS) & TRAINER == 0 and caught(m.species) then
          bits:add(element(66), G.rom(ELEMENT_COLOURS, 32), x + 105, 23, 8, 8)
        end
      end
    end
  end
  return icons:image(240, 104), bits:image(240, 104)
end

-- the pictures on the commands (positions within the commands' area)
local function actionSprites(ball, throw, frame)
  local obj = G.obj()
  if ball then
    -- the thrown ball's first frame (the games draw no item icons)
    local tiles, pal = G.lz(mem.u32(R.BALL_SHEETS)):sub(1, 128), G.lz(mem.u32(R.BALL_PALS)):sub(1, 32)
    obj:add(tiles, throw and pal or greyed(pal), 186, 8, 16, 16)
  end
  local art, colours = G.rom(PARTY_BALLS, 128), G.rom(ELEMENT_COLOURS, 32)
  for i = 0, 5 do
    local state = 1
    if i < D.partyCount() then
      local m = D.mon(i)
      if not m.egg then state = m.hp == 0 and 3 or m.status ~= 0 and 2 or 0 end
    end
    obj:add(art:sub(state * 32 + 1, state * 32 + 32), colours, 91 + i * 10, 39, 8, 8)
  end
  runner(obj, frame, 172, 33)
  return obj:image(240, 72)
end

local function moveSprites(list)
  local obj = G.obj()
  for i = 1, 4 do
    local mv = list[i]
    if mv then chip(obj, mv.type, (i % 2 == 1) and 68 or 160, i <= 2 and 18 or 47) end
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
    canBall = state == "action" and throw, frame = redBoxes(state), windows = whiteBoxes(state) }
  out.mons, out.bits = cardSprites(mons, two, st.frame or 0)

  local own = mons[0]
  local exp = (own and not two) and expFill(own) or 0
  out.cards = G.picture("battleCards", (two and "d;" or "s;") .. signature(mons, exp), 240, 104, windowPalette(),
    function(c)
      if two then
        for b = 0, 3 do
          if mons[b] then halfText(c, mons[b], (b % 2 == 1) and 0 or 120, b >= 2 and 48 or 0) end
        end
        c:rect(9, 51, 102, 1, RULE)
        c:rect(129, 51, 102, 1, RULE)
      else
        if foe then cardText(c, foe, 0, false, 0) end
        if own then cardText(c, own, 120, true, exp) end
      end
    end)

  local sig, paint
  if state == "moves" and mons[chooser] then
    local list, cursor = moves(chooser), mem.u8(MOVE_CURSOR + chooser) & 3
    local parts = { "m", cursor, foe and table.concat({ foe.type1, foe.type2, foe.ability }, ".") or "" }
    for i = 1, 4 do parts[#parts + 1] = list[i] and (list[i].id .. ":" .. list[i].pp .. "/" .. list[i].maxPp) or "-" end
    sig = table.concat(parts, ",")
    paint = function(c) moveText(c, list, cursor, foe) end
    out.icons = moveSprites(list)
  elseif state == "action" then
    local cursor = mem.u8(ACTION_CURSOR + chooser) & 3
    sig = table.concat({ "a", cursor, ball and ball.qty or 0, tostring(throw) }, ",")
    paint = function(c) actionText(c, cursor, ball, throw) end
    out.icons = actionSprites(ball, throw, st.frame or 0)
  else
    sig = "i," .. mem.read(MESSAGE, 60)
    paint = message
    out.icons = ""
  end
  out.cmd = G.picture("battleCommands", sig, 240, 72, windowPalette(), paint)
  return out
end

-- ---- taps -----------------------------------------------------------------------------------------------------------

-- The game takes its menu cursor away when A is pressed (DestroyMenuCursor): free the two sprites the same way.
local function dropCursor()
  for i = 0, 1 do
    local id = mem.u8(MENU_CURSORS + i)
    if id < 64 then
      mem.write8(SPRITES + id * 0x44 + 0x3E, 0)
      mem.write8(MENU_CURSORS + i, 64)
    end
  end
end

-- What pressing A does in the game's menus, done by hand: the controller answers the battle engine
-- (gBattleBufferB), hands control back to PlayerBufferRunCommand and clears its busy flag, exactly like
-- PlayerBufferExecCompleted. The engine then carries on as if A had been pressed.
local function pressA(r1, r2, r3)
  local run = handBack()
  if not run then return false, "the game is not ready yet" end
  if mem.u32(TYPE_FLAGS) & LINK ~= 0 then return false, "link battle" end
  local flags = mem.u32(EXEC_FLAGS)
  local ok, why = mem.write(BUFFER_B, string.char(TWO_VALUES, r1, r2, r3))
  if ok then ok, why = mem.write32(CONTROLLER_FUNCS, run) end
  if ok then ok, why = mem.write32(EXEC_FLAGS, flags & ~1) end
  if ok then dropCursor() end
  return ok, why
end

-- A tap on FIGHT, BAG, POKéMON or RUN: the cursor goes there; in singles, on the player's turn, A is pressed too.
-- Returns false and why when nothing could be written.
function B.action(i)
  if not B.active() then return false, "not in a battle" end
  local state, b = B.menu()
  if state ~= "action" then return false, "not the player's turn" end
  local ok, why = mem.write8(ACTION_CURSOR + b, i)
  if not ok then return false, why end
  if double() then return true end
  return pressA(i, 0, 0)
end

-- A tap on a move: the same. A move that asks for a target is left to the game (the cursor goes on it).
function B.move(i)
  if not B.active() then return false, "not in a battle" end
  local state, b = B.menu()
  local id = mem.u16(MONS + b * MON_SIZE + 0x0C + i * 2)
  if state ~= "moves" or id == 0 then return false, "not the move menu" end
  local ok, why = mem.write8(MOVE_CURSOR + b, i)
  if not ok then return false, why end
  local target = mem.u8(BATTLE_MOVES + id * 12 + 6)
  if double() or target & 0x02 ~= 0 then return true end
  if mem.u8(MONS + 0x24 + i) == 0 then return false, "no PP left" end
  -- the target is the user for self-targeting moves, the opposing battler otherwise
  return pressA(EXEC_SCRIPT, i, (target & 0x10 ~= 0) and 0 or 1)
end

-- BACK from the game's move menu: the answer its B button gives.
function B.back()
  if not B.active() then return false, "not in a battle" end
  if B.menu() ~= "moves" or double() then return false, "not the move menu" end
  return pressA(EXEC_SCRIPT, 0xFF, 0xFF)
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
  for _, a in ipairs({ BOX_TILES, BOX_PAL, CHIP_TILES, CHIP_PAL }) do G.lz(a) end
  G.warm("small", "0123456789/+-×ABCDEFGHIJKLMNOPQRSTUVWXYZé.{LV}♂♀ ")
  G.warm("narrow", "0123456789▶-")
  G.warm("normal", "FIGHTBAGPOKéMONRUN▶")
end

return B
