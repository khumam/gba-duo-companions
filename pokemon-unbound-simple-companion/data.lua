-- What the pack reads from the running game (Pokemon Unbound). RAM keeps FireRed's layout; party Pokemon are stored
-- plain (no shuffle, no XOR) and the bag sits in EWRAM. ROM tables are in rom.lua.

local G = pack.require("gfx")
local R = pack.require("rom")

local D = {}

local PARTY_COUNT, PARTY, MON_SIZE = R.PARTY_COUNT, R.PARTY, 0x64
local SB1_PTR, SB2_PTR = R.SB1_PTR, R.SB2_PTR
local PLAYER_OBJECT, MAP_HEADER, MAIN = R.PLAYER_OBJECT, R.MAP_HEADER, R.MAIN
local CB2_OVERWORLD = R.CB2_OVERWORLD

local SPECIES_NAMES, BASE_STATS, NAT_DEX = R.SPECIES_NAMES, R.BASE_STATS, R.NAT_DEX
local EGG = 412
D.EGG = EGG
D.ENEMY_PARTY = R.ENEMY_PARTY
local LAST_SPECIES = 1293

local function ewram(a) return a >= 0x02000000 and a < 0x02040000 end

-- The save blocks, once the game is being played (not the title, not the intro). No save file is needed.
function D.blocks()
  local sb1, sb2 = mem.u32(SB1_PTR), mem.u32(SB2_PTR)
  if not (ewram(sb1) and ewram(sb2)) then return nil end
  if mem.u8(PLAYER_OBJECT) & 1 == 0 then return nil end
  local first = mem.u8(sb2)
  if first == 0 or first == 0xFF then return nil end
  local layout = mem.u32(MAP_HEADER)
  if layout < 0x08000000 or layout >= 0x0A000000 then return nil end
  if mem.u8(PARTY_COUNT) > 6 then return nil end
  return sb1, sb2
end

-- Walking around (no menu, battle or cutscene screen): the only time the pack writes.
function D.onField()
  return mem.u32(MAIN + 4) == CB2_OVERWORLD and mem.u8(MAIN + 0x439) & 2 == 0
end

function D.partyCount()
  local n = mem.u8(PARTY_COUNT)
  return n <= 6 and n or 0
end

local function species(id)
  return id >= 1 and id <= LAST_SPECIES and id or 0
end

function D.speciesName(id)
  return G.str(SPECIES_NAMES + species(id) * 11, 11)
end

function D.natNumber(id)
  id = species(id)
  if id == 0 then return 0 end
  return mem.u16(NAT_DEX + (id - 1) * 2)
end

-- the address of a species' base stats
function D.stats(id)
  return BASE_STATS + species(id) * 0x1C
end

-- `party` defaults to the player's
function D.mon(i, party)
  local base = (party or PARTY) + i * MON_SIZE
  local personality, otId = mem.u32(base), mem.u32(base + 4)
  local id = species(mem.u16(base + 0x20))
  local ivs = mem.u32(base + 0x48)
  local egg = ivs & 0x40000000 ~= 0
  local stats = D.stats(id)
  local ratio = mem.u8(stats + 0x10)
  local gender = nil
  if ratio == 254 then gender = "f"
  elseif ratio == 0 then gender = "m"
  elseif ratio ~= 255 then gender = (personality & 0xFF) < ratio and "f" or "m" end
  local nick = G.str(base + 8, 10)
  -- the game hides the sign for a Nidoran still called Nidoran
  if (id == 29 or id == 32) and table.concat(nick, ",") == table.concat(D.speciesName(id), ",") then
    gender = nil
  end
  return {
    base = base,
    species = id,
    egg = egg,
    personality = personality,
    otId = otId,
    ivs = ivs,
    nick = egg and G.enc("Egg") or nick,
    item = mem.u16(base + 0x22),
    gender = not egg and gender or nil,
    status = mem.u32(base + 0x50),
    level = mem.u8(base + 0x54),
    hp = mem.u16(base + 0x56),
    maxHp = mem.u16(base + 0x58),
    atk = mem.u16(base + 0x5A),
    def = mem.u16(base + 0x5C),
    speed = mem.u16(base + 0x5E),
    spatk = mem.u16(base + 0x60),
    spdef = mem.u16(base + 0x62),
    type1 = mem.u8(stats + 6),
    type2 = mem.u8(stats + 7),
  }
end

local ITEMS, MOVE_NAMES, BATTLE_MOVES, MOVE_DESCS = R.ITEMS, R.MOVE_NAMES, R.BATTLE_MOVES, R.MOVE_DESCS
local ABILITY_NAMES, ABILITY_DESCS, NATURES = R.ABILITY_NAMES, R.ABILITY_DESCS, R.NATURES
local MAPSEC_NAMES, FIRST_SECTION = R.MAPSEC_NAMES, 88
local EXP_TABLES = R.EXP_TABLES

-- A name longer than the 14 letters of the item's own field is kept elsewhere, with its address in the field.
function D.itemName(id)
  local at = ITEMS + id * 44
  local long = mem.u32(at)
  if long >= 0x08000000 and long < 0x0A000000 then return G.str(long, 24) end
  return G.str(at, 14)
end

-- The number the game prints for this species (nil: none, the screen shows ???).
function D.dexNumber(id)
  local n = D.natNumber(id)
  if n > 0 then return n end
end

-- The ability a Pokemon has: the hidden one when its flag is set, else by the personality's lowest bit.
function D.ability(m)
  local stats = D.stats(m.species)
  if m.ivs & 0x80000000 ~= 0 then
    local hidden = mem.u8(stats + 0x1A)
    if hidden ~= 0 then return hidden end
  end
  local a = mem.u8(stats + 0x16 + (m.personality & 1))
  if a == 0 then a = mem.u8(stats + 0x16) end
  return a
end

function D.move(id)
  local at = BATTLE_MOVES + id * 12
  return { power = mem.u8(at + 1), type = mem.u8(at + 2), accuracy = mem.u8(at + 3), pp = mem.u8(at + 4),
    category = mem.u8(at + 10) }
end

-- Everything the summary screen shows that the party menu doesn't.
function D.details(m)
  local base = m.base
  local stats = D.stats(m.species)
  local origin = mem.u16(base + 0x46)
  local ratio = m.otId ~ m.personality
  local ups = mem.u8(base + 0x28)
  local d = {
    otName = G.str(base + 0x14, 7),
    shiny = ((ratio >> 16) ~ (ratio & 0xFFFF)) < 16, -- Unbound's odds, twice vanilla's
    gmax = mem.u32(base + 0x44) & 0x08000000 ~= 0,
    pokerus = mem.u8(base + 0x44),
    exp = mem.u32(base + 0x24),
    friendship = mem.u8(base + 0x29),
    ball = mem.u8(base + 0x2A),
    metLocation = mem.u8(base + 0x45),
    metLevel = origin & 0x7F,
    otGender = origin >> 15,
    nature = m.personality % 25,
    ability = D.ability(m),
    noFlip = mem.u8(stats + 0x19) & 0x80 ~= 0,
    moves = {},
    ivs = {},
  }
  -- HP, Attack, Defense, Sp. Atk, Sp. Def, Speed: the order the skills page lists them
  for i, bit in ipairs({ 0, 5, 10, 20, 25, 15 }) do d.ivs[i] = (m.ivs >> bit) & 31 end
  for i = 0, 3 do
    local id = mem.u16(base + 0x2C + i * 2)
    if id ~= 0 then
      local mv = D.move(id)
      d.moves[i + 1] = { id = id, pp = mem.u8(base + 0x34 + i), maxPp = mv.pp + mv.pp * 20 // 100 * ((ups >> (2 * i)) & 3),
        power = mv.power, type = mv.type, accuracy = mv.accuracy, category = mv.category }
    end
  end
  -- experience: what this level started at and what the next one needs
  local table_ = EXP_TABLES + mem.u8(stats + 0x13) * 404
  local level = math.min(m.level, 100)
  d.expBase = mem.u32(table_ + level * 4)
  d.expNext = level < 100 and mem.u32(table_ + level * 4 + 4) or nil
  return d
end

-- Was this Pokemon first caught by the player? (The trainer memo depends on it.)
function D.isMine(m, d)
  local sb2 = mem.u32(SB2_PTR)
  if mem.u16(sb2 + 0x0A) ~= m.otId & 0xFFFF or mem.u8(sb2 + 0x08) ~= d.otGender then return false end
  local name = G.str(sb2, 7)
  return table.concat(name, ",") == table.concat(d.otName, ",")
end

function D.natureName(n)
  return G.str(mem.u32(NATURES + n * 4), 8)
end

function D.placeName(section)
  if section < FIRST_SECTION or section == 0xFF or section == 0xFE then return nil end
  local at = mem.u32(MAPSEC_NAMES + (section - FIRST_SECTION) * 4)
  if at < 0x08000000 or at >= 0x0A000000 then return nil end
  return G.str(at, 20)
end

function D.abilityName(a)
  return G.str(ABILITY_NAMES + a * 17, 17)
end

local function text(table_, index, width)
  local at = mem.u32(table_ + index * 4)
  if at < 0x08000000 or at >= 0x0A000000 then return {} end
  return G.lines(at, width)
end

function D.abilityText(a)
  return text(ABILITY_DESCS, a, 100)
end

function D.moveName(id)
  return G.str(MOVE_NAMES + id * 13, 13)
end

function D.moveText(id)
  return text(MOVE_DESCS, id - 1, 120)
end

-- The status picture the game shows: PSN 0, PAR 1, SLP 2, FRZ 3, BRN 4, FNT 6 (nil: none).
function D.ailment(mon)
  if mon.egg then return nil end
  if mon.hp == 0 then return 6 end
  local s = mon.status
  if s & 0x88 ~= 0 then return 0 end
  if s & 0x40 ~= 0 then return 1 end
  if s & 0x7 ~= 0 then return 2 end
  if s & 0x20 ~= 0 then return 3 end
  if s & 0x10 ~= 0 then return 4 end
  return nil
end

-- Swaps two party slots, as the game's Switch does. Returns true, or false and why.
function D.swap(a, b)
  if a == b or a < 0 or b < 0 or a >= D.partyCount() or b >= D.partyCount() then return false, "bad slot" end
  local pa, pb = PARTY + a * MON_SIZE, PARTY + b * MON_SIZE
  local da, db = mem.read(pa, MON_SIZE), mem.read(pb, MON_SIZE)
  for _, w in ipairs({ { pa, db }, { pb, da } }) do
    local addr, bytes = w[1], w[2]
    for off = 0, MON_SIZE - 1, 64 do
      local ok, why = mem.write(addr + off, bytes:sub(off + 1, off + 64))
      if not ok then return false, why end
    end
  end
  return true
end

-- ---- save flags and variables --------------------------------------------------------------------------------------
-- The game's own flags and vars sit in save block 1; the hack's extra ones (flags from 0x900, vars from 0x5000) in
-- fixed blocks of work RAM.

function D.flag(id)
  local at
  if id < 0x900 then at = mem.u32(R.SB1_PTR) + R.SB1_FLAGS + id // 8
  else at = R.FLAGS_EXT + (id - 0x900) // 8 end
  return (mem.u8(at) >> (id % 8)) & 1 == 1
end

local function varAt(id)
  if id >= 0x5000 then return R.VARS_EXT + (id - 0x5000) * 2 end
  return mem.u32(R.SB1_PTR) + R.SB1_VARS + (id - 0x4000) * 2
end

function D.var(id) return mem.u16(varAt(id)) end

local function flagAt(id)
  if id < 0x900 then return mem.u32(R.SB1_PTR) + R.SB1_FLAGS + id // 8 end
  return R.FLAGS_EXT + (id - 0x900) // 8
end

-- Writes (in an action only): true, or false and why.
function D.setFlag(id, on)
  local at = flagAt(id)
  local b, bit = mem.u8(at), 1 << (id % 8)
  return mem.write(at, string.char(on and (b | bit) or (b & ~bit)))
end

function D.setVar(id, value) return mem.write(varAt(id), string.pack("<I2", value)) end

-- A date the game keeps packed in two vars: century, year, month, day.
function D.date(id)
  local w = mem.u32(varAt(id))
  return (w >> 27 & 31) * 100 + (w >> 20 & 127), w >> 16 & 15, w >> 11 & 31
end

-- How many of the national numbers 1..809 are caught.
function D.caughtCount()
  local bits, n = mem.read(R.DEX_CAUGHT, 102), 0
  for i = 0, R.DEX_COUNT - 1 do n = n + (bits:byte(i // 8 + 1) >> (i % 8) & 1) end
  return n
end

return D
