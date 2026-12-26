-- What the pack reads from the running game (Pokemon Monomyth, MONE). RAM layout: an Emerald-based hack with its own
-- addresses, found in the harness (see NOTES.md); the ROM tables were found by matching names and structs.

local G = pack.require("gfx")

local D = {}

local PARTY_COUNT, PARTY, MON_SIZE = 0x02025905, 0x02025908, 0x64
local SB1_PTR, SB2_PTR = 0x03001240, 0x03001244
local PLAYER_OBJECT, MAP_HEADER = 0x02038280, 0x02038210
local REG_DISPCNT = 0x04000000

local SPECIES_NAMES, BASE_STATS = 0x084E8BBC, 0x084F6DBC
D.SPECIES_COUNT = 405
D.PARTY, D.SB1_PTR, D.SB2_PTR = PARTY, SB1_PTR, SB2_PTR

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

-- Walking around: the overworld's screen set-up (all four backgrounds, both windows). The party screen, bag, card and
-- battle each set up the display differently, so none of them passes. The only time the pack writes.
function D.onField()
  return mem.u16(REG_DISPCNT) & 0x7F07 == 0x7F00
end

function D.partyCount()
  local n = mem.u8(PARTY_COUNT)
  return n <= 6 and n or 0
end

function D.speciesName(id)
  return G.str(SPECIES_NAMES + id * 11, 11)
end

-- The four 12-byte blocks of a Pokemon are stored in one of 24 orders. Monomyth does not XOR them with
-- personality ~ trainer id: the key is mixed from both (the routine at ROM 0x08056C8E).
local ORDERS = {
  [0] = "GAEM", "GAME", "GEAM", "GEMA", "GMAE", "GMEA", "AGEM", "AGME", "AEGM", "AEMG", "AMGE", "AMEG",
  "EGAM", "EGMA", "EAGM", "EAMG", "EMGA", "EMAG", "MGAE", "MGEA", "MAGE", "MAEG", "MEGA", "MEAG",
}
local MASK = 0xFFFFFFFF
local function ror(x, n) n = n % 32; return ((x >> n) | (x << (32 - n))) & MASK end
local function monKey(p, o)
  local r5 = (o + ror(0x690 ~ p, 7)) & MASK
  r5 = (r5 + ror(p, 11)) & MASK
  local r0 = 0x5A000000 ~ o
  r5 = ror(r5, 13)
  r0 = ror(r0 ~ r5, 17)
  r5 = (p + r0) & MASK
  return r5 ~ ror(o, 5)
end

-- the opposing side's party, the same 100-byte records
D.ENEMY_PARTY = 0x02025B60

-- `party` defaults to the player's
function D.mon(i, party)
  local base = (party or PARTY) + i * MON_SIZE
  local personality, otId = mem.u32(base), mem.u32(base + 4)
  local key = monKey(personality, otId)
  local order = ORDERS[personality % 24]
  local sub = {}
  for slot = 0, 3 do
    local words = {}
    for w = 0, 2 do words[w] = mem.u32(base + 0x20 + slot * 12 + w * 4) ~ key end
    sub[order:sub(slot + 1, slot + 1)] = words
  end
  local species = sub.G[0] & 0xFFFF
  if species > D.SPECIES_COUNT then species = 0 end
  local egg = sub.M[1] & 0x40000000 ~= 0
  local stats = BASE_STATS + species * 24
  local ratio = mem.u8(stats + 9)
  local gender = nil
  if ratio == 254 then gender = "f"
  elseif ratio == 0 then gender = "m"
  elseif ratio ~= 255 then gender = (personality & 0xFF) < ratio and "f" or "m" end
  return {
    base = base,
    species = species,
    egg = egg,
    personality = personality,
    otId = otId,
    sub = sub,
    nick = egg and G.enc("EGG") or G.str(base + 8, 10),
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

-- ---- what the summary screen shows ------------------------------------------------------------------------------------

local DEX_NUMBERS, MOVE_NAMES, ABILITY_NAMES, ABILITY_DESCS = 0x084F4848, 0x084E9D23, 0x084EE603, 0x084EF0C8
local BATTLE_MOVES, ITEMS, SECTION_NAMES = 0x084F17E1, 0x089F15D2, 0x08A166B0
local PERSONALITY_TEXT, CONTEST_MOVES = 0x08AC16B4, 0x089FC760

local strings = {}
local function romString(addr, max)
  local s = strings[addr]
  if not s then s = G.str(addr, max); strings[addr] = s end
  return s
end
local function romPointer(table, index, max)
  local p = mem.u32(table + index * 4)
  if p < 0x08000000 or p >= 0x0A000000 then return {} end
  return romString(p, max)
end

local function cat(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    for _, c in ipairs(part) do out[#out + 1] = c end
  end
  return out
end

-- Monomyth does not use the 25 natures: each Pokemon's adjective is a 32-bit hash of its personality, % 250 (the game's
-- routine at 0x0805B214), the adjective itself one of 250 strings.
local function personalityIndex(p)
  local x = (p ~ (p >> 16)) & MASK
  x = (x * 0x7FEB352D) & MASK
  x = x ~ (x >> 15)
  x = (x * 0x846CA68B) & MASK
  x = x ~ (x >> 16)
  return x % 250
end

-- Total EXP to reach level n for each growth rate. Monomyth numbers the rates in its own order (2 and 3 swapped).
local GROWTH = { [0] = 0, 1, 3, 2, 4, 5 }
local function expAt(rate, n)
  rate = GROWTH[rate] or 0
  if n <= 1 then return 0 end
  local n3 = n * n * n
  if rate == 1 then
    if n <= 50 then return n3 * (100 - n) // 50 end
    if n <= 68 then return n3 * (150 - n) // 100 end
    if n <= 98 then return n3 * ((1911 - 10 * n) // 3) // 500 end
    return n3 * (160 - n) // 100
  elseif rate == 2 then
    if n <= 15 then return n3 * ((n + 1) // 3 + 24) // 50 end
    if n <= 36 then return n3 * (n + 14) // 50 end
    return n3 * (n // 2 + 32) // 50
  elseif rate == 3 then
    return math.max(0, 6 * n3 // 5 - 15 * n * n + 100 * n - 140)
  elseif rate == 4 then
    return 4 * n3 // 5
  elseif rate == 5 then
    return 5 * n3 // 4
  end
  return n3
end

function D.moveName(id) return romString(MOVE_NAMES + id * 13, 12) end
function D.abilityName(id) return romString(ABILITY_NAMES + id * 13, 12) end
function D.itemName(id) return romString(ITEMS + id * 32, 14) end

-- 0..4: COOL BEAUTY CUTE SMART TOUGH (types 19..23 in the chip sheet)
function D.contestType(move) return 19 + mem.u8(CONTEST_MOVES + move * 8 + 1) end

-- Everything the summary pages show about a Pokemon read by D.mon (nil for an empty slot).
function D.details(m)
  local sub = m.sub
  local stats = BASE_STATS + m.species * 24
  local d = { m = m }
  d.dex = mem.u16(DEX_NUMBERS + m.species * 2)
  d.species = D.speciesName(m.species)
  d.ot = G.str(m.base + 0x14, 7)
  d.id = m.otId & 0xFFFF
  d.item = m.item
  d.itemName = m.item ~= 0 and D.itemName(m.item) or G.enc("None")

  local ability = mem.u8(stats + 20 + ((sub.M[1] >> 31) & 1))
  if ability == 0 then ability = mem.u8(stats + 20) end
  d.ability = D.abilityName(ability)
  d.abilityText = romPointer(ABILITY_DESCS, ability, 80)

  local loc = (sub.M[0] >> 8) & 0xFF
  local level = (sub.M[0] >> 16) & 0x7F
  d.adjective = romPointer(PERSONALITY_TEXT, personalityIndex(m.personality), 24)
  d.metLevel, d.metPlace = level, loc
  local p = mem.u32(SECTION_NAMES + 8 * loc)
  local place = (p >= 0x08000000 and p < 0x0A000000) and romString(p, 24) or G.enc("a distant place")
  local line1, line2
  if loc >= 0xFD then
    line1, line2 = cat(d.adjective, G.enc(" nature,")), G.enc("obtained in a trade.")
  elseif level == 0 then
    line1, line2 = cat(d.adjective, G.enc(" nature,")), cat(G.enc("hatched at "), place, G.enc("."))
  else
    line1 = cat(d.adjective, G.enc(" nature, met at "), { 0x105 }, G.num(level), G.enc(","))
    line2 = cat(place, G.enc("."))
  end
  d.memo = { line1, line2 }

  d.exp = sub.G[1]
  local rate = mem.u8(stats + 12)
  d.toNext = m.level >= 100 and 0 or math.max(0, expAt(rate, m.level + 1) - d.exp)
  d.expFrom, d.expTo = expAt(rate, m.level), expAt(rate, math.min(100, m.level + 1))

  d.moves = {}
  local bonus = sub.G[2] & 0xFF
  for k = 0, 3 do
    local pair = k < 2 and sub.A[0] or sub.A[1]
    local id = (k % 2 == 0) and (pair & 0xFFFF) or ((pair >> 16) & 0xFFFF)
    if id ~= 0 then
      local data = BATTLE_MOVES + id * 16
      local max = mem.u8(data + 4)
      max = max + max * ((bonus >> (k * 2)) & 3) // 5
      d.moves[#d.moves + 1] = { id = id, name = D.moveName(id), kind = mem.u8(data + 2), pp = (sub.A[2] >> (k * 8)) & 0xFF,
        max = max, contest = D.contestType(id) }
    end
  end
  return d
end

return D
