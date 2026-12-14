-- What the pack reads from the running game (US/Europe Emerald, BPEE). RAM layout from pret/pokeemerald, checked in
-- the harness; ROM tables found by matching names and structs against the ROM.

local G = pack.require("gfx")

local D = {}

local PARTY_COUNT, PARTY, MON_SIZE = 0x020244E9, 0x020244EC, 0x64
local SB1_PTR, SB2_PTR = 0x03005D8C, 0x03005D90
local PLAYER_OBJECT, MAP_HEADER, MAIN = 0x02037350, 0x02037318, 0x030022C0
local CB2_OVERWORLD = 0x08085E5D

local SPECIES_NAMES, BASE_STATS = 0x083185C8, 0x083203CC
local NAT_DEX = 0x0831DC82 -- u16 per internal species, from species 1
local EGG = 412
D.EGG = EGG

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

function D.speciesName(id)
  return G.str(SPECIES_NAMES + id * 11, 11)
end

function D.natNumber(species)
  if species < 1 or species > 411 then return 0 end
  return mem.u16(NAT_DEX + (species - 1) * 2)
end

-- The four 12-byte blocks of a Pokemon are stored in one of 24 orders and XOR-ed with personality ~ trainer id.
local ORDERS = {
  [0] = "GAEM", "GAME", "GEAM", "GEMA", "GMAE", "GMEA", "AGEM", "AGME", "AEGM", "AEMG", "AMGE", "AMEG",
  "EGAM", "EGMA", "EAGM", "EAMG", "EMGA", "EMAG", "MGAE", "MGEA", "MAGE", "MAEG", "MEGA", "MEAG",
}

-- the opposing side's party, the same 100-byte records
D.ENEMY_PARTY = 0x02024744

-- `party` defaults to the player's
function D.mon(i, party)
  local base = (party or PARTY) + i * MON_SIZE
  local personality, otId = mem.u32(base), mem.u32(base + 4)
  local key = personality ~ otId
  local order = ORDERS[personality % 24]
  local sub = {}
  for slot = 0, 3 do
    local words = {}
    for w = 0, 2 do words[w] = mem.u32(base + 0x20 + slot * 12 + w * 4) ~ key end
    sub[order:sub(slot + 1, slot + 1)] = words
  end
  local species = sub.G[0] & 0xFFFF
  local egg = sub.M[1] & 0x40000000 ~= 0
  local stats = BASE_STATS + species * 0x1C
  local ratio = mem.u8(stats + 0x10)
  local gender = nil
  if ratio == 254 then gender = "f"
  elseif ratio == 0 then gender = "m"
  elseif ratio ~= 255 then gender = (personality & 0xFF) < ratio and "f" or "m" end
  local nick = G.str(base + 8, 10)
  -- the game hides the sign for a Nidoran still called Nidoran
  if (species == 29 or species == 32) and table.concat(nick, ",") == table.concat(D.speciesName(species), ",") then
    gender = nil
  end
  return {
    base = base,
    species = species,
    egg = egg,
    personality = personality,
    otId = otId,
    sub = sub,
    nick = egg and G.enc("EGG") or nick,
    item = sub.G[0] >> 16,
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

-- ROM tables of the summary screen
local ITEMS, MOVE_NAMES, BATTLE_MOVES, MOVE_DESCS = 0x085839A0, 0x0831977C, 0x0831C898, 0x0861C524
local ABILITY_NAMES, ABILITY_DESCS, NATURES = 0x0831B6DB, 0x0831BAD4, 0x0861CB50
local REGION_ENTRIES, MAPSEC_NONE = 0x085A147C, 213
local CONTEST_MOVES, CONTEST_EFFECTS, CONTEST_DESCS = 0x0858C2B4, 0x0858CDCC, 0x08587C50
local EXP_TABLES, HOENN_DEX, HOENN_COUNT = 0x0831F72C, 0x0831D94C, 202

function D.itemName(id)
  return G.str(ITEMS + id * 44, 14)
end

-- The number the game prints for this species: national once the national dex is had, else Hoenn's (nil: none).
function D.dexNumber(species)
  local _, sb2 = mem.u32(SB1_PTR), mem.u32(SB2_PTR)
  if mem.u8(sb2 + 0x1A) == 0xDA then
    return D.natNumber(species)
  end
  local n = mem.u16(HOENN_DEX + (species - 1) * 2)
  if n <= HOENN_COUNT then return n end
end

-- Everything the summary screen shows that the party menu doesn't.
function D.details(m)
  local g, a, misc = m.sub.G, m.sub.A, m.sub.M
  local stats = BASE_STATS + m.species * 0x1C
  local origin = misc[0] >> 16
  local ratio = m.otId ~ m.personality
  local d = {
    otName = G.str(m.base + 0x14, 7),
    markings = mem.u8(m.base + 0x1B) & 15,
    shiny = ((ratio >> 16) ~ (ratio & 0xFFFF)) < 8,
    exp = g[1],
    friendship = (g[2] >> 8) & 0xFF,
    metLocation = (misc[0] >> 8) & 0xFF,
    metLevel = origin & 0x7F,
    metGame = (origin >> 7) & 15,
    ball = (origin >> 11) & 15,
    otGender = origin >> 15,
    ribbons = misc[2],
    nature = m.personality % 25,
    moves = {},
    noFlip = mem.u8(stats + 0x19) & 0x80 ~= 0,
  }
  local ability = mem.u8(stats + 0x16 + (misc[1] >> 31))
  if ability == 0 then ability = mem.u8(stats + 0x16) end
  d.ability = ability
  local ups = g[2] & 0xFF
  for i = 0, 3 do
    local id = (a[i >> 1] >> (16 * (i & 1))) & 0xFFFF
    if id ~= 0 then
      local at = BATTLE_MOVES + id * 12
      local basePp = mem.u8(at + 4)
      d.moves[i + 1] = { id = id, pp = (a[2] >> (8 * i)) & 0xFF,
        maxPp = basePp + basePp * 20 // 100 * ((ups >> (2 * i)) & 3), power = mem.u8(at + 1), type = mem.u8(at + 2),
        accuracy = mem.u8(at + 3) }
    end
  end
  -- experience: what this level started at and what the next one needs
  local table = EXP_TABLES + mem.u8(stats + 0x13) * 404
  local level = math.min(m.level, 100)
  d.expBase = mem.u32(table + level * 4)
  d.expNext = level < 100 and mem.u32(table + level * 4 + 4) or nil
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
  if section >= MAPSEC_NONE then return nil end
  return G.str(mem.u32(REGION_ENTRIES + section * 8 + 4), 20)
end

function D.abilityName(a)
  return G.str(ABILITY_NAMES + a * 13, 13)
end

function D.abilityText(a)
  return G.lines(mem.u32(ABILITY_DESCS + a * 4), 80)
end

function D.moveName(id)
  return G.str(MOVE_NAMES + id * 13, 13)
end

function D.moveText(id)
  return G.lines(mem.u32(MOVE_DESCS + (id - 1) * 4), 100)
end

-- contest: category (0 cool .. 4 tough), effect text and hearts
function D.contest(id)
  local effect = mem.u8(CONTEST_MOVES + id * 8)
  local at = CONTEST_EFFECTS + effect * 4
  local function hearts(v) return v == 0xFF and 0 or v // 10 end
  return { category = mem.u8(CONTEST_MOVES + id * 8 + 1) & 7, appeal = hearts(mem.u8(at + 1)),
    jam = hearts(mem.u8(at + 2)), text = G.lines(mem.u32(CONTEST_DESCS + effect * 4), 100) }
end

-- How many ribbons: five contest ranks (3 bits each) and twelve single ones.
function D.ribbonCount(r)
  local n = 0
  for i = 0, 4 do n = n + ((r >> (i * 3)) & 7) end
  for i = 15, 26 do n = n + ((r >> i) & 1) end
  return n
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

-- Swaps two party slots, as the game's SWITCH does. Returns true, or false and why.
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

return D
