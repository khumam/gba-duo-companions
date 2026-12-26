-- Pokemon Unbound (BPRE, CRC d8900587), GBADuo companion.
--
-- Unbound is a FireRed ROM hack built on CFRU: the live RAM (party, save blocks, map header, battle structs) keeps
-- FireRed's addresses, the ROM tables are repointed and the bag moved out of SaveBlock1. Names, moves, abilities,
-- items and map sections come from unbound_data.lua (art/extract-unbound.py reads them from the ROM); the base
-- stats are read live from the ROM. See NOTES.md for what was checked and how.
-- update() returns the shape the layout binds (see preview-data.json).

local game = pack.require("unbound_data")

-- ---- RAM ------------------------------------------------------------------------
-- gPlayerPartyCount / gPlayerParty: the live party (not SaveBlock1's copy).
local PARTY_COUNT_ADDR = 0x02024029
local PARTY_ADDR = 0x02024284
local POKEMON_SIZE = 0x64

local SAVEBLOCK1_PTR_ADDR = 0x03005008
local SAVEBLOCK2_PTR_ADDR = 0x0300500C

-- struct SaveBlock1
local MONEY_OFFSET = 0x0290      -- u32, XOR SaveBlock2's encryption key
-- Unbound's bag lives in EWRAM, not SaveBlock1 (gBagPockets, ROM 0xA6BA08: address + slot count). Slots are
-- { u16 item, u16 quantity } and the quantity is plain (no XOR key).
local BAG_POCKETS = {
  items = { 0x0203BB20, 450 }, keyItems = { 0x0203C228, 75 }, balls = { 0x0203C354, 50 },
  tmHm = { 0x0203C41C, 128 }, berries = { 0x0203C61C, 75 },
}
local BADGE_BYTE_OFFSET = 0x0FE4 -- flags FLAG_BADGE01..08, one bit each

-- struct SaveBlock2
local PLAYER_NAME_OFFSET, PLAYER_NAME_LEN = 0x00, 7
local TRAINER_ID_OFFSET = 0x0A
local PLAYTIME_HOURS_OFFSET = 0x0E
local PLAYTIME_MINUTES_OFFSET = 0x10
local ENCRYPTION_KEY_OFFSET = 0xF20

-- Where the player is: gMapHeader (its regionMapSectionId names the place, its
-- mapLayout gives the map's size) and the player's object event (object 0)
-- whose currentCoords carry a 7-tile border offset (MAP_OFFSET).
local MAP_HEADER_ADDR = 0x02036DFC
local MAPSEC_OFFSET = 0x14
local MAPTYPE_OFFSET = 0x17      -- MAP_TYPE_TOWN 1, MAP_TYPE_ROUTE 3 are outdoors
local PLAYER_OBJECT_ADDR = 0x02036E38
local COORDS_OFFSET = 0x10
local MAP_OFFSET = 7

-- gBaseStats in ROM: 0x1C bytes per species.
local BASE_STATS_ADDR = 0x099E0C9C   -- the pointer at ROM 0x1BC
local BASE_STATS_SIZE = 0x1C

-- ---- Pokemon substructs ---------------------------------------------------------
-- Unbound stores party Pokemon plain: the 48 bytes at +0x20 are not XOR-ed and not shuffled, always the four
-- 12-byte substructs in the order Growth, Attacks, EVs, Misc (checked against a saved game).
local ORDER = { "G", "A", "E", "M" }

-- Substruct words: sub.G[0..2], sub.A[...], sub.M[...].
local function substructs(base)
  local personality, otId = mem.u32(base), mem.u32(base + 0x04)
  local out = {}
  for slot = 0, 3 do
    local words = {}
    for w = 0, 2 do words[w] = mem.u32(base + 0x20 + slot * 12 + w * 4) end
    out[ORDER[slot + 1]] = words
  end
  return out, personality, otId
end

local lo16 = function(v) return v & 0xFFFF end
local hi16 = function(v) return (v >> 16) & 0xFFFF end
local byte = function(v, n) return (v >> (n * 8)) & 0xFF end

-- ---- Look-ups --------------------------------------------------------------------

local TYPES = { [0] = "normal", "fighting", "flying", "poison", "ground", "rock", "bug", "ghost", "steel",
  "unknown", "fire", "water", "grass", "electric", "psychic", "ice", "dragon", "dark", [23] = "fairy" }

-- Card colour as in the game's party screen: the light-blue slot, red once fainted.
-- (The type tints of the earlier look are gone; the type chip still shows the type.)
local TONE = {}
local DEFAULT_TONE = "#91D4EC"
local FAINTED_TONE = "#F2A8A0"
local INK = "#FFFFFF"

local NATURES = { [0] = "Hardy", "Lonely", "Brave", "Adamant", "Naughty", "Bold", "Docile", "Relaxed",
  "Impish", "Lax", "Timid", "Hasty", "Serious", "Jolly", "Naive", "Modest", "Mild", "Quiet", "Bashful",
  "Rash", "Calm", "Gentle", "Sassy", "Careful", "Quirky" }
-- Nature n raises stat n // 5 and lowers n % 5 (same stat = neutral), in this order:
local NATURE_STATS = { [0] = "ATK", "DEF", "SPE", "SP.A", "SP.D" }

local STATUS = { -- name, chip colour (the text is always INK)
  SLP = "#8C9AAE", PSN = "#A878D0", BRN = "#E8683C", FRZ = "#58B8E0", PAR = "#D8B020", TOX = "#A878D0",
  FNT = "#D05A4E",
}
local function statusTag(status)
  if status & 0x7 ~= 0 then return "SLP" end
  if status & 0x8 ~= 0 then return "PSN" end
  if status & 0x10 ~= 0 then return "BRN" end
  if status & 0x20 ~= 0 then return "FRZ" end
  if status & 0x40 ~= 0 then return "PAR" end
  if status & 0x80 ~= 0 then return "TOX" end
  return ""
end

local function speciesInfo(id)
  return game.species[id] or { name = "#" .. id, dex = 0 }
end

local function sprite(dex, back)
  if dex <= 0 then return "" end
  -- back sprites exist for the Gen 1-3 Pokemon only; the rest face the same way on both sides
  return "asset:pokemon/" .. ((back and dex <= 386) and "back/" or "") .. dex .. ".png"
end

local function typeList(t1, t2)
  local out = {}
  for _, t in ipairs(t1 == t2 and { t1 } or { t1, t2 }) do
    local key = TYPES[t] or "unknown"
    out[#out + 1] = { name = key:upper(), src = "asset:types/" .. key .. ".png" }
  end
  return out
end

local function itemName(id)
  return game.items[id] or ("ITEM #" .. id)
end

local function itemIcon(id)
  return "asset:items/" .. id .. ".png"
end

-- Total EXP to reach level n for each growth rate (pokemon.h GROWTH_*), the
-- formulas the game's experience tables are built from.
local function expAt(rate, n)
  if n <= 1 then return 0 end
  local n3 = n * n * n
  if rate == 1 then -- erratic
    if n <= 50 then return n3 * (100 - n) // 50 end
    if n <= 68 then return n3 * (150 - n) // 100 end
    if n <= 98 then return n3 * ((1911 - 10 * n) // 3) // 500 end
    return n3 * (160 - n) // 100
  elseif rate == 2 then -- fluctuating
    if n <= 15 then return n3 * ((n + 1) // 3 + 24) // 50 end
    if n <= 36 then return n3 * (n + 14) // 50 end
    return n3 * (n // 2 + 32) // 50
  elseif rate == 3 then -- medium slow
    return math.max(0, 6 * n3 // 5 - 15 * n * n + 100 * n - 140)
  elseif rate == 4 then -- fast
    return 4 * n3 // 5
  elseif rate == 5 then -- slow
    return 5 * n3 // 4
  end
  return n3 -- medium fast
end

local function hpBands(hp, maxHp)
  local pct = maxHp > 0 and hp / maxHp or 0
  return pct, pct > 0.5, pct <= 0.5 and pct > 0.2, pct <= 0.2
end

-- The colour, HP and status fields every card shares.
local function dress(mon, t1, statusBits)
  local key = TYPES[t1] or "normal"
  mon.hpPct, mon.hpHigh, mon.hpMid, mon.hpLow = hpBands(mon.hp, mon.maxHp)
  mon.fainted = mon.hp == 0
  local tag = mon.fainted and "FNT" or statusTag(statusBits)
  mon.status, mon.hasStatus = tag, tag ~= ""
  mon.statusColor = STATUS[tag] or "#8C9AAE"
  mon.statusInk = INK
  mon.tone = mon.fainted and FAINTED_TONE or (TONE[key] or DEFAULT_TONE)
  mon.ink = INK
  return mon
end

-- ---- Emerald redesign data model (ported from the Emerald pack; this pack keeps its own addresses and tables) -------
local ABILITY_DESCS = 0x0896DE04   -- pointer per ability (ROM)
local ITEMS_ADDR = 0x08876200     -- gItems: 44 bytes per item: name[14], id, price (u16 @16), description ptr @20
local BATTLE_MOVES_ADDR           -- set where the pack's battle section declares it
local readString, rom, romPtr     -- defined with the text helpers below
local ICONS = {}
for id in ("1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,88,89,90,91,92,93,94,95,96,97,98,99,100,101,102,103,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119,121,122,123,124,125,126,127,128,129,130,131,132,133,134,135,136,137,138,139,140,141,142,143,144,145,146,147,148,149,150,151,152,153,154,155,156,157,158,159,160,161,162,163,164,165,166,167,168,169,170,171,172,173,174,175,176,177,178,179,180,181,182,183,184,185,186,187,188,189,190,191,192,193,194,195,196,197,198,199,200,201,202,203,204,205,206,207,208,209,210,211,212,213,214,215,216,217,218,219,220,221,222,223,224,225,226,227,228,229,230,231,232,233,234,235,236,237,238,239,240,241,242,243,244,245,246,247,248,249,250,251,252,253,254,255,256,257,258,259,260,261,262,263,264,265,266,268,269,270,271,272,273,274,275,276,277,278,279,280,281,282,283,284,285,286,287,288,289,290,291,292,293,294,295,296,297,298,299,300,301,302,303,304,305,306,307,308,309,310,311,312,313,314,315,316,317,318,319,320,321,322,323,324,325,326,327,328,329,330,331,332,333,334,335,336,337,338,339,340,341,342,343,344,345,346,347,348,349,350,351,352,353,354,355,356,357,358,359,360,361,362,363,364,365,366,367,368,369,370,371,372,373,374,375,376,377,378,379,380,381,382,383,384,385,386,387,388,389,390,391,392,393,394,395,396,397,398,399,400,401,402,403,404,405,406,407,408,409,410,411,412,413,414,415,416,417,418,419,420,421,422,423,424,425,426,427,428,429,430,431,432,433,434,435,436,437,438,439,440,441,442,443,444,445,446,447,448,449,450,451,452,453,454,455,456,457,458,459,460,461,462,463,464,465,466,467,468,469,470,471,472,473,474,475,476,477,478,479,480,481,482,483,484,485,486,487,488,489,490,491,492,493,494,495,496,497,498,499,500,501,502,504,505,506,507,508,509,510,511,512,513,514,515,516,517,518,519,520,521,522,523,524,525,526,528,529,532,533,534,535,536,537,538,539,540,541,542,543,544,545,546,547,548,549,550,551,552,553,554,555,556,557,558,559,560,561,562,563,564,565,566,567,568,569,570,571,572,573,574,575,576,577,578,579,580,581,582,583,584,585,586,587,588,589,590,591,592,593,594,595,596,597,598,599,600,601,602,603,604,605,606,607,608,609,610,611,612,613,614,615,616,617,618,619,620,621,622,623,624,625,626,627,628,629,630,631,632,633,634,635,636,637,638,639,640,641,642,643,644,645,646,647,648,649,650,651,652,653,654,655,656,657,658,659,660,661,662,663,664,665,666,667,668,669,670,671,672,673,674,675,676,677,678,679,680,681,682,683,684,685,686,687,688,689,690,691,692,693,694,695,696,697,698,699,700,701,702,703,704,705,706,707,708,709,710,711,712,713,714,715,716,717,718,719,720,721,722,723,724,726,727"):gmatch("%d+") do ICONS[tonumber(id)] = true end
local function hasItemIcon(id) return ICONS[id] == true end
local CONTEST = { [0] = { "COOL", "#D85040" }, { "BEAUTY", "#5088C0" }, { "CUTE", "#D85868" },
  { "SMART", "#58A868" }, { "TOUGH", "#E8A050" } }
local STAT_FULL = { HP = "HP", ATK = "ATTACK", DEF = "DEFENSE", ["SP.A"] = "SP. ATK", ["SP.D"] = "SP. DEF", SPE = "SPEED" }
local function genderOf(personality, ratio)
  if ratio == 255 then return false, false end
  if ratio == 254 then return false, true end
  if ratio == 0 then return true, false end
  local female = (personality & 0xFF) < ratio
  return not female, female
end
-- Ribbons: five 3-bit contest ranks, then single-bit ribbons.
local function ribbonCount(bits)
  local n = 0
  for i = 0, 4 do if (bits >> (i * 3)) & 7 ~= 0 then n = n + 1 end end
  for i = 15, 26 do if (bits >> i) & 1 == 1 then n = n + 1 end end
  return n
end
local EMPTY_MOVE = { name = "-", type = "", power = "--", acc = "--", pp = "--", ppPct = 0, ppLow = false,
  has = false, desc = "", contest = "", contestColor = "#FFFFFF", cdesc = "", info = "" }
local MAP_KINDS = { [0] = "-", "TOWN", "CITY", "ROUTE", "UNDERGROUND", "UNDERWATER", "OCEAN", "-", "INDOORS", "SECRET BASE" }

local readName


-- The Pokemon page: the lead in its big window, the others in two columns; an odd one out fills the last row.
local function restOf(party)
  local rest = {}
  for i = 2, #party do party[i].wide = false; rest[#rest + 1] = party[i] end
  if #rest % 2 == 1 then rest[#rest].wide = true end
  return rest
end

local function readTeam(party)
  local hp, maxHp, levels = 0, 0, 0
  for _, m in ipairs(party) do hp, maxHp, levels = hp + m.hp, maxHp + m.maxHp, levels + m.level end
  local pct, high, mid, low = hpBands(hp, maxHp)
  return { hp = tostring(hp), maxHp = tostring(maxHp), hpPct = pct, hpHigh = high, hpMid = mid, hpLow = low,
    avg = tostring(#party > 0 and levels // #party or 0) }
end

-- ---- Party ----------------------------------------------------------------------------

local function decodeMonAt(base, isLead)
  local sub, personality, otId = substructs(base)
  local speciesId = lo16(sub.G[0])
  local info = speciesInfo(speciesId)
  local stats = BASE_STATS_ADDR + speciesId * BASE_STATS_SIZE
  local t1, t2 = mem.u8(stats + 6), mem.u8(stats + 7)
  local level = mem.u8(base + 0x54)
  local male, female = genderOf(personality, mem.u8(stats + 0x10))

  -- Growth: held item, EXP, PP Ups (2 bits per move), friendship
  local heldItem = hi16(sub.G[0])
  local exp = sub.G[1]
  local ppBonuses = byte(sub.G[2], 0)
  local friendship = byte(sub.G[2], 1)
  local rate = mem.u8(stats + 0x13)
  local floor, ceil = expAt(rate, level), expAt(rate, math.min(100, level + 1))
  local expPct = level >= 100 and 1 or math.max(0, math.min(1, (exp - floor) / math.max(1, ceil - floor)))

  -- Ability: the species' first or second, by bit 31 of Misc's IV word.
  local ability = mem.u8(stats + 0x16 + ((sub.M[1] >> 31) & 1))
  if ability == 0 then ability = mem.u8(stats + 0x16) end

  -- Misc: location caught at, level caught at, ribbons
  local metLocation = byte(sub.M[0], 1)
  local metLevel = (sub.M[0] >> 16) & 0x7F
  local metPlace = game.mapsecs[metLocation] or "A DISTANT PLACE"
  local ribbons = ribbonCount(sub.M[2])

  -- EVs and contest condition share a substruct.
  local ev = { byte(sub.E[0], 0), byte(sub.E[0], 1), byte(sub.E[0], 2), byte(sub.E[1], 0), byte(sub.E[1], 1), byte(sub.E[0], 3) }
  local cond = { byte(sub.E[1], 2), byte(sub.E[1], 3), byte(sub.E[2], 0), byte(sub.E[2], 1), byte(sub.E[2], 2) }
  local sheen = byte(sub.E[2], 3)

  -- Nature and stats
  local nature = personality % 25
  local up, down = NATURE_STATS[nature // 5], NATURE_STATS[nature % 5]
  if up == down then up, down = nil, nil end
  local hp, maxHp = mem.u16(base + 0x56), mem.u16(base + 0x58)
  local raw = {
    { "HP", maxHp }, { "ATK", mem.u16(base + 0x5A) }, { "DEF", mem.u16(base + 0x5C) },
    { "SP.A", mem.u16(base + 0x60) }, { "SP.D", mem.u16(base + 0x62) }, { "SPE", mem.u16(base + 0x5E) },
  }
  local top = 60
  for _, s in ipairs(raw) do top = math.max(top, s[2]) end
  local statRows = {}
  for i, s in ipairs(raw) do
    statRows[#statRows + 1] = {
      label = STAT_FULL[s[1]], value = tostring(s[2]), pct = s[2] / (top * 1.1), ev = "EV " .. ev[i],
      up = s[1] == up, down = s[1] == down,
    }
  end
  local condition = {}
  for i = 0, 4 do
    condition[#condition + 1] = { label = CONTEST[i][1], pct = cond[i + 1] / 255, value = tostring(cond[i + 1]), color = CONTEST[i][2] }
  end

  -- Attacks: moves and their PP (max = base PP + 20% per PP Up). This game has no move texts or contest data.
  local moves = {}
  for m = 0, 3 do
    local id = m < 2 and (m == 0 and lo16(sub.A[0]) or hi16(sub.A[0])) or (m == 2 and lo16(sub.A[1]) or hi16(sub.A[1]))
    if id ~= 0 then
      local move = game.moves[id] or { name = "MOVE #" .. id, type = "unknown", pp = 0 }
      local data = BATTLE_MOVES_ADDR + id * 12
      local power, acc = mem.u8(data + 1), mem.u8(data + 3)
      local ppMax = move.pp + move.pp * ((ppBonuses >> (m * 2)) & 3) // 5
      local ppNow = byte(sub.A[2], m)
      moves[#moves + 1] = {
        name = move.name,
        type = "asset:types/" .. move.type .. ".png",
        power = power > 0 and tostring(power) or "--", acc = acc > 0 and tostring(acc) or "--",
        pp = ppNow .. "/" .. ppMax, ppPct = ppMax > 0 and ppNow / ppMax or 0, ppLow = ppMax > 0 and ppNow / ppMax <= 0.25,
        has = true, desc = "", contest = "", contestColor = "#FFFFFF", cdesc = "",
      }
    end
  end
  while #moves < 4 do moves[#moves + 1] = EMPTY_MOVE end

  local icon, hasIcon = "", false
  if heldItem ~= 0 then icon, hasIcon = itemIcon(heldItem), hasItemIcon(heldItem) end
  local nick = readName(base + 0x08, 10)
  return dress({
    name = nick ~= "" and nick or info.name,
    dex = string.format("%03d", info.dex),
    sprite = sprite(info.dex),
    level = level,
    hp = hp,
    maxHp = maxHp,
    lead = isLead,
    male = male, female = female,
    types = typeList(t1, t2),
    ot = readName(base + 0x14, 7),
    id = string.format("%05d", otId & 0xFFFF),
    ability = game.abilities[ability] or "-",
    abilityText = romPtr(ABILITY_DESCS, ability, 60),
    nature = string.upper(NATURES[nature]),
    metLevel = metLevel,
    metPlace = metPlace,
    item = heldItem ~= 0 and itemName(heldItem) or "NONE",
    hasHeld = hasIcon, heldIcon = icon,
    ribbon = ribbons == 0 and "NONE" or (ribbons .. (ribbons == 1 and " RIBBON" or " RIBBONS")),
    friendship = tostring(friendship), friendPct = friendship / 255,
    statRows = statRows,
    exp = tostring(exp),
    toNext = tostring(level >= 100 and 0 or math.max(0, ceil - exp)),
    expPct = expPct,
    moves = moves,
    moveDesc = "",
    contestDesc = "",
    condition = condition, sheen = tostring(sheen), sheenPct = sheen / 255,
  }, t1, mem.u32(base + 0x50))
end

-- A Pokemon is decoded again only when its 100 bytes (or the lead flag) changed: the same table goes back to the
-- layout otherwise, so its card is not redrawn every tick.
local monCache = {}
local function readMonAt(base, isLead)
  local parts = { isLead and "L" or "-" }
  for off = 0, POKEMON_SIZE - 4, 4 do parts[#parts + 1] = mem.u32(base + off) end
  local sig = table.concat(parts, ",")
  local hit = monCache[base]
  if hit and hit.sig == sig then return hit.value end
  local value = decodeMonAt(base, isLead)
  monCache[base] = { sig = sig, value = value }
  return value
end

local function readMon(slot) return readMonAt(PARTY_ADDR + slot * POKEMON_SIZE, slot == 0) end

local function readParty(count)
  local party = {}
  for i = 0, count - 1 do party[#party + 1] = readMon(i) end
  return party
end

-- ---- Bag --------------------------------------------------------------------------------

-- A pocket can hold hundreds of stacks (Unbound's bag is huge); drawing them all makes every page slow, so the list
-- shows the first POCKET_ROWS and one "+N MORE" row. The count is of stacks.
local POCKET_ROWS = 60
local function readPocket(pocket, showCount)
  local base, slots = pocket[1], pocket[2]
  local list, total, stacks = {}, 0, 0
  for i = 0, slots - 1 do
    local addr = base + i * 4
    local id = mem.u16(addr)
    if id ~= 0 then
      local qty = mem.u16(addr + 2)
      stacks = stacks + 1
      total = total + qty
      if stacks <= POCKET_ROWS then
        list[#list + 1] = {
          name = itemName(id), count = showCount and ("x" .. qty) or "",
          icon = itemIcon(id), hasIcon = hasItemIcon(id),
          desc = romPtr(ITEMS_ADDR + id * 44 + 20, 0, 100),
          price = tostring(mem.u16(ITEMS_ADDR + id * 44 + 16)),
        }
      end
    end
  end
  if stacks > POCKET_ROWS then
    list[#list + 1] = { name = "+" .. (stacks - POCKET_ROWS) .. " MORE IN THE GAME", count = "", icon = "",
      hasIcon = false, desc = "", price = "" }
  end
  return list, stacks, total
end

-- ---- Battle -----------------------------------------------------------------------------
-- gBattleMons: struct BattlePokemon (0x58 bytes) per battler, with stat stages.
local BATTLE_MONS_ADDR = 0x02023BE4
local BATTLE_MON_SIZE = 0x58
local BATTLERS_COUNT_ADDR = 0x02023BCC
local BATTLE_OUTCOME_ADDR = 0x02023E8A     -- 0 while a battle is on
local BATTLE_MAIN_FUNC_ADDR = 0x03004F84
local RETURN_FROM_BATTLE_TO_OVERWORLD = 0x08015B59
local MAX_SPECIES = 1293

-- name, offset in BattlePokemon, index in statStages[] (6 = neutral)
local BATTLE_STATS = {
  { "ATK", 0x02, 1 }, { "DEF", 0x04, 2 }, { "SP.A", 0x08, 4 }, { "SP.D", 0x0A, 5 }, { "SPE", 0x06, 3 },
}

local function inBattle()
  if mem.u8(BATTLE_OUTCOME_ADDR) ~= 0 then return false end
  if mem.u8(BATTLERS_COUNT_ADDR) < 2 then return false end
  local mainFunc = mem.u32(BATTLE_MAIN_FUNC_ADDR)
  if mainFunc == 0 or mainFunc == RETURN_FROM_BATTLE_TO_OVERWORLD then return false end
  local species = mem.u16(BATTLE_MONS_ADDR)
  return species > 0 and species <= MAX_SPECIES
end

local function readBattleMon(battler)
  local base = BATTLE_MONS_ADDR + battler * BATTLE_MON_SIZE
  local info = speciesInfo(mem.u16(base))
  local t1, t2 = mem.u8(base + 0x21), mem.u8(base + 0x22)
  local bmale, bfemale = genderOf(mem.u32(base + 0x48), mem.u8(BASE_STATS_ADDR + mem.u16(base) * BASE_STATS_SIZE + 0x10))
  local stats = {}
  for _, s in ipairs(BATTLE_STATS) do
    local stage = mem.u8(base + 0x18 + s[3]) - 6
    stats[#stats + 1] = {
      name = s[1],
      value = string.format("%3d", mem.u16(base + s[2])),
      stage = stage > 0 and ("+" .. stage) or (stage < 0 and tostring(stage) or "±0"),
      up = stage > 0,
      down = stage < 0,
      flat = stage == 0,
    }
  end
  return dress({
    name = info.name,
    level = mem.u8(base + 0x2A),
    hp = mem.u16(base + 0x28),
    maxHp = mem.u16(base + 0x2C),
    lead = false,
    sprite = sprite(info.dex, battler == 0),
    types = typeList(t1, t2), t1 = t1, t2 = t2,
    male = bmale, female = bfemale,
    stats = stats,
  }, t1, mem.u32(base + 0x4C))
end

-- ---- Text ---------------------------------------------------------------------------------

local PUNCT = { [0xAB] = "!", [0xAC] = "?", [0xAD] = ".", [0xAE] = "-", [0xB4] = "'", [0xB8] = ",",
  [0xBA] = "/", [0x1B] = "é", [0xFE] = " ", [0xFA] = " ", [0xFB] = " " }
local function decodeChar(c)
  if c == 0x00 then return " " end
  if c >= 0xA1 and c <= 0xAA then return string.char(48 + c - 0xA1) end
  if c >= 0xBB and c <= 0xD4 then return string.char(65 + c - 0xBB) end
  if c >= 0xD5 and c <= 0xEE then return string.char(97 + c - 0xD5) end
  return PUNCT[c] or ""
end

function readName(addr, len)
  local out = {}
  for i = 0, len - 1 do
    local c = mem.u8(addr + i)
    if c == 0xFF then break end
    out[#out + 1] = decodeChar(c)
  end
  return table.concat(out)
end

-- Longer ROM text (Pokedex entries): a line break after a hyphen joins the word. ROM text never
-- changes, so each string is read once.
function readString(addr, maxLen)
  local out = {}
  for i = 0, maxLen - 1 do
    local c = mem.u8(addr + i)
    if c == 0xFF then break end
    if c == 0xFE and out[#out] == "-" then c = 0xFD end
    out[#out + 1] = decodeChar(c)
  end
  return table.concat(out)
end
local romText = {}
function rom(addr, maxLen)
  local s = romText[addr]
  if not s then s = readString(addr, maxLen); romText[addr] = s end
  return s
end
function romPtr(tableAddr, index, maxLen)
  local p = mem.u32(tableAddr + index * 4)
  if p < 0x08000000 or p >= 0x0A000000 then return "" end
  return rom(p, maxLen)
end

local function withCommas(n)
  local s = tostring(n)
  while true do
    local k
    s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
    if k == 0 then return s end
  end
end

actions = actions or {}

-- ---- Pokedex ----------------------------------------------------------------------------
-- struct PokedexEntry (0x24 bytes) per national no.: category[12], height (dm) @12, weight (hg) @14,
-- description ptr @16 (Unbound keeps FireRed's entry layout).
local DEX_ENTRIES = 0x09A357CC     -- ROM 0x1A357CC: entry n is at + n * 0x24 (found by its category text; entry 1 is Bulbasaur)
local DEX_ENTRY_SIZE = 0x24
local DEX_PAGE = 24
local DEX_TOTAL = 905            -- national numbers 1-905 (Gen 1-8)
-- Where the game keeps its seen / caught flags is not found yet (Unbound moved them out of SaveBlock2): until it is,
-- every Pokemon of the list shows as seen and the caught counts read "--".
local DEX_FLAGS = nil            -- { owned = addr, seen = addr } once known
local dexState = { start = 1, sel = 1 }

local internalOf
local function internalId(national)
  if not internalOf then
    internalOf = {}
    for internal = 1, #game.species do
      local s = game.species[internal]
      if s and s.dex > 0 and not internalOf[s.dex] then internalOf[s.dex] = internal end
    end
  end
  return internalOf[national] or 0
end
local function dexBit(addr, n) -- n = national number, 1-based
  return (mem.u8(addr + (n - 1) // 8) >> ((n - 1) % 8)) & 1 == 1
end
-- Without the flags every Pokemon counts as seen and none as caught.
local function seenBit(base, n) return not base or dexBit(base, n) end
local function ownBit(base, n) return base ~= nil and dexBit(base, n) end
local function tenths(v) return (v // 10) .. "." .. (v % 10) end

--- The pager's arrows: move the list a page, selecting its first entry.
function actions.dexPage(delta)
  local pages = (DEX_TOTAL + DEX_PAGE - 1) // DEX_PAGE
  local page = ((dexState.start - 1) // DEX_PAGE + (tonumber(delta) or 0)) % pages
  dexState.start = page * DEX_PAGE + 1
  dexState.sel = dexState.start
end
--- Tap a row: show its entry on the right.
function actions.dexSelect(n)
  n = tonumber(n)
  if n and n >= 1 and n <= DEX_TOTAL then dexState.sel = n end
end

-- The search box's text (the layout's `input` writes ui.dexQuery): trimmed and lower-cased.
local function normQuery(q)
  q = tostring(q or ""):lower()
  q = q:gsub("^%s+", "")
  q = q:gsub("%s+$", "")
  return q
end

local STAT_LABELS = { "HP", "ATTACK", "DEFENSE", "SP. ATK", "SP. DEF", "SPEED" }
local STAT_ORDER = { 0, 1, 2, 4, 5, 3 } -- base stat bytes are hp, atk, def, spe, spa, spd

local function readDex(sb2)
  local seenBase, ownBase = DEX_FLAGS and DEX_FLAGS.seen, DEX_FLAGS and DEX_FLAGS.owned
  local seen, caught, highest = 0, 0, 0
  for n = 1, DEX_TOTAL do
    if seenBit(seenBase, n) then seen = seen + 1 end
    if ownBit(ownBase, n) then caught, highest = caught + 1, n end
  end
  local name = "-"
  if highest > 0 then name = speciesInfo(internalId(highest)).name end

  -- the page of the list and the selected entry
  local entries = {}
  local first = dexState.start
  local last = math.min(DEX_TOTAL, first + DEX_PAGE - 1)
  for n = first, last do
    local s, o = seenBit(seenBase, n), ownBit(ownBase, n)
    entries[#entries + 1] = {
      num = n, no = string.format("%03d", n), name = s and speciesInfo(internalId(n)).name or "-----",
      sprite = s and sprite(n) or "", seen = s, unseen = not s, own = o, sel = n == dexState.sel,
    }
  end
  -- A search replaces the page with everything that matches: a name (seen Pokemon only, so nothing is spoiled) or a
  -- number ("25" finds No.025). The selection moves to the first match when it isn't one.
  local query = normQuery(ui and ui.dexQuery)
  local searching = query ~= ""
  local found = 0
  if searching then
    entries = {}
    local firstMatch, selIsMatch = nil, false
    for n = 1, DEX_TOTAL do
      local s, o = seenBit(seenBase, n), ownBit(ownBase, n)
      local nm = s and speciesInfo(internalId(n)).name or nil
      local hit = (nm and nm:lower():find(query, 1, true) ~= nil)
        or (query:match("^%d+$") ~= nil and tostring(n):sub(1, #query) == query)
      if hit and found < 40 then
        found = found + 1
        firstMatch = firstMatch or n
        if n == dexState.sel then selIsMatch = true end
        entries[#entries + 1] = {
          num = n, no = string.format("%03d", n), name = nm or "-----",
          sprite = s and sprite(n) or "", seen = s, unseen = not s, own = o, sel = false,
        }
      end
    end
    if firstMatch and not selIsMatch then dexState.sel = firstMatch end
    for _, e in ipairs(entries) do e.sel = e.num == dexState.sel end
  end
  local n = dexState.sel
  local s, o = seenBit(seenBase, n), ownBit(ownBase, n)
  local internal = internalId(n)
  local sel = {
    no = string.format("%03d", n), seen = s, unseen = not s, own = o,
    name = s and speciesInfo(internal).name or "-----", sprite = s and sprite(n) or "",
    state = o and "OWNED" or (s and "SEEN" or "NOT SEEN"),
    category = "", height = "--", weight = "--", abilities = "--", types = {}, stats = {},
    desc = s and "CATCH THIS POKéMON TO FILL IN ITS ENTRY." or "YOU HAVEN'T SEEN THIS POKéMON YET.",
  }
  if s then
    local base = BASE_STATS_ADDR + internal * BASE_STATS_SIZE
    sel.types = typeList(mem.u8(base + 6), mem.u8(base + 7))
    for i, idx in ipairs(STAT_ORDER) do
      local v = mem.u8(base + idx)
      sel.stats[i] = { label = STAT_LABELS[i], value = tostring(v), pct = math.min(1, v / 150) }
    end
    local a1, a2 = mem.u8(base + 0x16), mem.u8(base + 0x17)
    local n1, n2 = game.abilities[a1] or "-", game.abilities[a2] or "-"
    sel.abilities = (a2 == 0 or a2 == a1) and n1 or (n1 .. " / " .. n2)
  end
  if o or not DEX_FLAGS then
    local entry = DEX_ENTRIES + n * DEX_ENTRY_SIZE
    sel.category = rom(entry, 11) .. " POKéMON"
    sel.height, sel.weight = tenths(mem.u16(entry + 12)) .. "m", tenths(mem.u16(entry + 14)) .. "kg"
    sel.desc = romPtr(entry + 16, 0, 220)
  end
  local pages = (DEX_TOTAL + DEX_PAGE - 1) // DEX_PAGE
  return {
    seen = string.format("%03d", seen),
    caught = string.format("%03d", caught),
    total = tostring(DEX_TOTAL),
    seenPct = seen / DEX_TOTAL,
    caughtPct = caught / DEX_TOTAL,
    completion = math.floor(caught * 100 / DEX_TOTAL) .. "%",
    last = { name = name, no = string.format("%03d", highest), sprite = sprite(highest) },
    entries = entries, sel = sel,
    searching = searching, notSearching = not searching, noMatch = searching and found == 0,
    found = found .. (found == 1 and " MATCH" or " MATCHES"),
    range = string.format("%03d-%03d", first, last),
    page = ((first - 1) // DEX_PAGE + 1) .. "/" .. pages,
  }, caught
end

-- ---- Map ----------------------------------------------------------------------------------

-- ---- Wild Pokemon --------------------------------------------------------------------
-- gWildMonHeaders (ROM 0x08C230D8 in Unbound, found by walking the ROM: 165 records in FireRed's 20-byte layout): { mapGroup, mapNum, pad,
-- land, water, rockSmash, fishing } (pointers to { rate, pad, mons }), ended by
-- mapGroup 0xFF. Each mon is { minLevel, maxLevel, species u16 }. The slot chances are
-- wild_encounters.json's encounter_rates; fishing's 10 slots are three rods.
-- The player's map is gSaveBlock1 location (+4 group, +5 number).
local WILD_HEADERS_ADDR = 0x08C230D8
local LOCATION_OFFSET = 0x04
local WILD_METHODS = {
  { key = "land", label = "GRASS", field = 4, slots = { 20, 20, 10, 10, 10, 10, 5, 5, 4, 4, 1, 1 } },
  { key = "water", label = "SURF", field = 8, slots = { 60, 30, 5, 4, 1 } },
  { key = "rock", label = "ROCK", field = 12, slots = { 60, 30, 5, 4, 1 } },
  { key = "old", label = "OLD ROD", field = 16, slots = { 70, 30 } },
  { key = "good", label = "GOOD ROD", field = 16, first = 2, slots = { 60, 20, 20 } },
  { key = "super", label = "SUPER ROD", field = 16, first = 5, slots = { 40, 40, 15, 4, 1 } },
}

local wildHeaderCache = {}
local function wildHeader(group, num)
  local id = group * 256 + num
  if wildHeaderCache[id] == nil then
    wildHeaderCache[id] = false
    for i = 0, 255 do
      local e = WILD_HEADERS_ADDR + i * 20
      local g = mem.u8(e)
      if g == 0xFF then break end
      if g == group and mem.u8(e + 1) == num then wildHeaderCache[id] = e break end
    end
  end
  return wildHeaderCache[id] or nil
end

local wildChoice -- the method key the player picked (actions.nextWild)
local wildAvailable = {}

-- The current map's wild Pokemon for the picked method (or the first one it has). ROM data never changes, so the
-- list is built once per map and method and the same table is handed back every tick (a list rebuilt each tick
-- makes its rows redraw).
local wildCache = { key = nil, value = nil }
local function readWild(sb1)
  local group, num = mem.u8(sb1 + LOCATION_OFFSET), mem.u8(sb1 + LOCATION_OFFSET + 1)
  local header = wildHeader(group, num)
  wildAvailable = {}
  if not header then wildCache.key, wildCache.value = group * 256 + num, nil; return nil end
  for _, m in ipairs(WILD_METHODS) do
    local info = mem.u32(header + m.field)
    if info >= 0x08000000 and info < 0x0A000000 then wildAvailable[#wildAvailable + 1] = { m = m, info = info } end
  end
  if #wildAvailable == 0 then wildCache.key, wildCache.value = group * 256 + num, nil; return nil end
  local pick = wildAvailable[1]
  for _, a in ipairs(wildAvailable) do if a.m.key == wildChoice then pick = a end end
  local key = group * 256 + num .. ":" .. pick.m.key
  if wildCache.key == key then return wildCache.value end

  local mons = mem.u32(pick.info + 4)
  local bySpecies, order = {}, {}
  for i, chance in ipairs(pick.m.slots) do
    local e = mons + ((pick.m.first or 0) + i - 1) * 4
    local species = mem.u16(e + 2)
    local entry = bySpecies[species]
    if not entry then
      entry = { species = species, min = 255, max = 0, chance = 0 }
      bySpecies[species] = entry
      order[#order + 1] = entry
    end
    entry.min = math.min(entry.min, mem.u8(e))
    entry.max = math.max(entry.max, mem.u8(e + 1))
    entry.chance = entry.chance + chance
  end
  table.sort(order, function(a, b) return a.chance > b.chance end)
  local list = {}
  for _, e in ipairs(order) do
    local sp = game.species[e.species]
    list[#list + 1] = {
      sprite = sprite(sp and sp.dex or 0), name = sp and sp.name or "?",
      level = e.min == e.max and ("Lv" .. e.min) or ("Lv" .. e.min .. "-" .. e.max),
      chance = e.chance .. "%",
    }
  end
  wildCache.key, wildCache.value = key, { method = pick.m.label, mons = list }
  return wildCache.value
end

actions = actions or {}
--- The method tag: show the map's next encounter method.
function actions.nextWild()
  if #wildAvailable < 2 then return end
  local at = 1
  for i, a in ipairs(wildAvailable) do if a.m.key == wildChoice then at = i end end
  wildChoice = wildAvailable[at % #wildAvailable + 1].m.key
end


-- ---- Battle: moves, effectiveness and the controls ------------------------------------------
-- Addresses from pret's pokefirered / pokeleafgreen symbol files (v1.0): the controller buffers, the
-- busy flags, the menu cursors, gBattleMoves in ROM.
BATTLE_MOVES_ADDR = 0x08A769AF      -- the pointer at ROM 0x1CC; 12 bytes per move: effect, power, type, accuracy, pp, _, target
local BUFFER_A_ADDR = 0x02022BC4       -- gBattleBufferA[battler][0x200]: [0] = the command the controller is on
local BUFFER_B_ADDR = 0x020233C4       -- gBattleBufferB[battler][0x200]: what the controller answers the engine
local EXEC_FLAGS_ADDR = 0x02023BC8     -- gBattleControllerExecFlags: bit n = battler n's controller is busy
local CONTROLLER_FUNCS_ADDR = 0x03004FE0 -- gBattlerControllerFuncs[battler] (function pointers)
local PLAYER_RUN_COMMAND = 0x0802E3B5  -- PlayerBufferRunCommand (thumb); also learned from the game below
local ACTION_CURSOR_ADDR = 0x02023FF8  -- gActionSelectionCursor[battler]: 0 FIGHT, 1 BAG, 2 POKEMON, 3 RUN
local MOVE_CURSOR_ADDR = 0x02023FFC    -- gMoveSelectionCursor[battler]: move slot 0-3
local BATTLE_TYPE_FLAGS_ADDR = 0x02022B4C
local BATTLER_PARTY_INDEXES_ADDR = 0x02023BCE
local ENEMY_PARTY_ADDR = 0x0202402C
local BATTLE_TYPE_DOUBLE, BATTLE_TYPE_TRAINER = 0x01, 0x08
local CONTROLLER_CHOOSEACTION, CONTROLLER_CHOOSEMOVE, CONTROLLER_TWORETURNVALUES = 18, 20, 33
local B_ACTION_EXEC_SCRIPT = 10        -- "a move was chosen" reply of the move menu

-- Gen VI+ type chart (Unbound has Fairy, and Steel no longer resists Ghost / Dark): [attacking type] = { [defending type] = E2 (super effective), E1 (not very), 0 (immune) }
local E2, E1 = 4, 1
local CHART = {
  [0] = { [5] = E1, [8] = E1, [7] = 0 },
  [1] = { [0] = E2, [2] = E1, [3] = E1, [5] = E2, [6] = E1, [7] = 0, [8] = E2, [14] = E1, [15] = E2, [17] = E2, [23] = E1 },
  [2] = { [1] = E2, [5] = E1, [6] = E2, [8] = E1, [12] = E2, [13] = E1 },
  [3] = { [3] = E1, [4] = E1, [5] = E1, [7] = E1, [8] = 0, [12] = E2, [23] = E2 },
  [4] = { [2] = 0, [3] = E2, [5] = E2, [6] = E1, [8] = E2, [10] = E2, [12] = E1, [13] = E2 },
  [5] = { [1] = E1, [2] = E2, [4] = E1, [6] = E2, [8] = E1, [10] = E2, [15] = E2 },
  [6] = { [1] = E1, [2] = E1, [3] = E1, [7] = E1, [8] = E1, [10] = E1, [12] = E2, [14] = E2, [17] = E2, [23] = E1 },
  [7] = { [0] = 0, [7] = E2, [14] = E2, [17] = E1 },
  [8] = { [5] = E2, [8] = E1, [10] = E1, [11] = E1, [13] = E1, [15] = E2, [23] = E2 },
  [10] = { [5] = E1, [6] = E2, [8] = E2, [10] = E1, [11] = E1, [12] = E2, [15] = E2, [16] = E1 },
  [11] = { [4] = E2, [5] = E2, [10] = E2, [11] = E1, [12] = E1, [16] = E1 },
  [12] = { [2] = E1, [3] = E1, [4] = E2, [5] = E2, [6] = E1, [8] = E1, [10] = E1, [11] = E2, [12] = E1, [16] = E1 },
  [13] = { [2] = E2, [4] = 0, [11] = E2, [12] = E1, [13] = E1, [16] = E1 },
  [14] = { [1] = E2, [3] = E2, [8] = E1, [14] = E1, [17] = 0 },
  [15] = { [2] = E2, [4] = E2, [8] = E1, [10] = E1, [11] = E1, [12] = E2, [15] = E1, [16] = E2 },
  [16] = { [8] = E1, [16] = E2, [23] = 0 },
  [17] = { [1] = E1, [7] = E2, [14] = E2, [17] = E1, [23] = E1 },
  [23] = { [1] = E2, [3] = E1, [8] = E1, [10] = E1, [16] = E2, [17] = E2 },
}
-- the multiplier x4: neutral 4, super effective 8, double 16, half 2, quarter 1, immune 0
local function effectiveness(moveType, t1, t2)
  local row = CHART[moveType]
  local function one(def)
    local m = row and row[def]
    if m == nil then return 2 end
    if m == 0 then return 0 end
    return m == E2 and 4 or 1
  end
  local a = one(t1)
  local b = t2 ~= t1 and one(t2) or 2
  return a * b
end

local function battleMoveName(id) return (game.moves[id] or { name = "MOVE #" .. id }).name end

local function readBattleMoves(battler, foe)
  local base = BATTLE_MONS_ADDR + battler * BATTLE_MON_SIZE
  local out, best, bestScore, bestMove, bestShort = {}, nil, 0, nil, nil
  local cursor = mem.u8(MOVE_CURSOR_ADDR)
  for m = 0, 3 do
    local id = mem.u16(base + 0x0C + m * 2)
    if id ~= 0 then
      local data = BATTLE_MOVES_ADDR + id * 12
      local power, acc, mtype = mem.u8(data + 1), mem.u8(data + 3), mem.u8(data + 2)
      local eff = effectiveness(mtype, foe.t1, foe.t2)
      local label = power == 0 and "--" or (eff == 0 and "x0" or (eff == 4 and "x1" or (eff > 4 and ("x" .. (eff // 4)) or (eff == 2 and "x1/2" or "x1/4"))))
      local score = power * eff
      if score > bestScore then bestScore, best, bestMove, bestShort = score, battleMoveName(id) .. " " .. label, m, battleMoveName(id) end
      out[#out + 1] = {
        name = battleMoveName(id), pp = tostring(mem.u8(base + 0x24 + m)),
        type = "asset:types/" .. (TYPES[mtype] or "normal") .. ".png", has = true,
        info = "PWR " .. (power > 0 and power or "--") .. "  ACC " .. (acc > 0 and acc or "--"),
        eff = label, se = power > 0 and eff > 4, nve = power > 0 and eff < 4 and eff > 0, imm = power > 0 and eff == 0,
        sel = m == cursor, best = false,
      }
    else
      out[#out + 1] = { name = "-", pp = "--", type = "", has = false, info = "", eff = "", se = false, nve = false, imm = false, sel = false, best = false }
    end
  end
  for i, m in ipairs(out) do m.best = m.has and bestMove == i - 1 end
  return out, best and ("BEST: " .. best) or "PICK A MOVE", bestShort and ("BEST: " .. bestShort) or "PICK A MOVE"
end

-- Which menu the game is on: the player's controller (battler 0) is busy with a CHOOSEACTION or
-- CHOOSEMOVE command. This drives the page flow (action page -> move page -> back, every turn).
local function menuState()
  if mem.u32(EXEC_FLAGS_ADDR) & 1 == 0 then return "idle" end
  local cmd = mem.u8(BUFFER_A_ADDR)
  if cmd == CONTROLLER_CHOOSEACTION then return "action" end
  if cmd == CONTROLLER_CHOOSEMOVE then return "moves" end
  return "busy"
end

-- PlayerBufferRunCommand's address is also learned from the game: whenever the player's controller is
-- idle its function pointer is exactly that. Needed to hand control back after a faked A press.
local runSeen, runCmd = {}, PLAYER_RUN_COMMAND
local function learnRunCommand()
  if mem.u32(EXEC_FLAGS_ADDR) & 1 ~= 0 then return end
  local f = mem.u32(CONTROLLER_FUNCS_ADDR)
  if f >= 0x08000000 and f < 0x0A000000 and f & 1 == 1 then
    runSeen[f] = (runSeen[f] or 0) + 1
    if runSeen[f] >= 3 then runCmd = f end
  end
end

-- What pressing A does in the game's menus, done by hand: the controller answers the battle engine
-- (gBattleBufferB), hands control back to PlayerBufferRunCommand and clears its busy flag, exactly like
-- PlayerBufferExecCompleted. The engine then carries on as if A was pressed.
local function pressA(reply1, reply2, reply3)
  if not runCmd then return false, "THE GAME ISN'T READY YET, TRY AGAIN IN A MOMENT" end
  local flags = mem.u32(EXEC_FLAGS_ADDR)
  local ok, why = mem.write(BUFFER_B_ADDR, string.char(CONTROLLER_TWORETURNVALUES, reply1, reply2, reply3))
  if ok then ok, why = mem.write32(CONTROLLER_FUNCS_ADDR, runCmd) end
  if ok then ok, why = mem.write32(EXEC_FLAGS_ADDR, flags & ~1) end
  return ok, why
end

local ACTION_NAMES = { [0] = "FIGHT", "CUBE", "POKéMON", "RUN" }   -- Unbound's battle menu has a Cube where FireRed has the Bag
local function say(text) log("battle: " .. text) end

--- Tap an entry of the action menu (FIGHT / BAG / POKéMON / RUN): move the cursor, then press A.
function actions.setAction(index)
  if not inBattle() then return say("NOT IN A BATTLE") end
  index = tonumber(index) or 0
  local ok, why = mem.write8(ACTION_CURSOR_ADDR, index)
  if not ok then return say("CAN'T CHANGE THE GAME: " .. tostring(why)) end
  if menuState() ~= "action" or mem.u32(BATTLE_TYPE_FLAGS_ADDR) & BATTLE_TYPE_DOUBLE ~= 0 then
    return say("CURSOR ON " .. ACTION_NAMES[index] .. "  -  WAITING FOR YOUR TURN")
  end
  ok, why = pressA(index, 0, 0)
  if not ok then return say("CURSOR ON " .. ACTION_NAMES[index] .. "  -  PRESS A (" .. tostring(why) .. ")") end
  return say(ACTION_NAMES[index])
end

--- Tap a move: move the cursor to it, then press A (singles only; a move that needs a target is left
--- to the game).
function actions.setMove(index)
  if not inBattle() then return say("NOT IN A BATTLE") end
  index = tonumber(index) or 0
  local id = mem.u16(BATTLE_MONS_ADDR + 0x0C + index * 2)
  if id == 0 then return say("NO MOVE IN THAT SLOT") end
  local ok, why = mem.write8(MOVE_CURSOR_ADDR, index)
  if not ok then return say("CAN'T CHANGE THE GAME: " .. tostring(why)) end
  local target = mem.u8(BATTLE_MOVES_ADDR + id * 12 + 6)
  if menuState() ~= "moves" then
    return say("CURSOR ON " .. battleMoveName(id) .. "  -  WAITING FOR THE MOVE MENU")
  end
  if mem.u32(BATTLE_TYPE_FLAGS_ADDR) & BATTLE_TYPE_DOUBLE ~= 0 or target & 0x02 ~= 0 then
    return say("CURSOR ON " .. battleMoveName(id) .. "  -  PRESS A (IT NEEDS A TARGET)")
  end
  if mem.u8(BATTLE_MONS_ADDR + 0x24 + index) == 0 then return say(battleMoveName(id) .. " HAS NO PP LEFT") end
  -- the target is the user for self-targeting moves, the opposing battler otherwise
  ok, why = pressA(B_ACTION_EXEC_SCRIPT, index, (target & 0x10 ~= 0) and 0 or 1)
  if not ok then return say("CURSOR ON " .. battleMoveName(id) .. "  -  PRESS A (" .. tostring(why) .. ")") end
  return say(battleMoveName(id))
end

-- ---- Live area map: the TOWN view of the map page ----------------------------------------------
-- The area around the player, drawn from the game's own map data in RAM (gfx.layers). Drawing the picture is the
-- most expensive thing a script call can do (every pixel counts against the time limit, and a call that runs over
-- is cut off and the whole page goes blank), so the picture is drawn rarely and never bigger than the card:
-- the view keeps still while the player walks inside it, and only when they get near its edge is it redrawn,
-- centred on them again (the pin moves meanwhile). A call that is ever cut off shrinks the view a step.
local VMAP_ADDR = 0x03005040              -- VMap { s32 width; s32 height; u16 *map }
local GMAIN_ADDR = 0x030030F0             -- gMain; callback2 (+4) is CB2_Overworld while the player walks around
local CB2_OVERWORLD = 0x080565B5          -- CB2_Overworld (thumb)
local MAPGRID_UNDEFINED = 0x3FF
local NUM_METATILES_IN_PRIMARY = 640
local CARD_W, CARD_H = 280, 227           -- the card's inner size in dp
local MAP_VIEW_ASPECT = CARD_W / CARD_H
local MAP_VIEW_MIN_W, MAP_VIEW_MAX_W = 208, 256 -- world px the card shows across: a small map is zoomed in
local MAP_VIEW_FLOOR_W = 144
local MAP_SHRINK_STEP = 32
local RECENTER = 64                       -- redraw when the player is this close to the view's edge
local MAP_SETTLE_TICKS = 3                -- between the draws of a new area (its tiles load a little late)
local MAP_SETTLE_MAX = 4                  -- draws before a new area is shown whatever it looks like
local areaShot = { sig = nil, shown = nil, pending = nil, maxW = MAP_VIEW_MAX_W }

local function overworldOnScreen() return mem.u32(GMAIN_ADDR + 4) == CB2_OVERWORLD end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function areaPicture(draw)
  local layout = mem.u32(MAP_HEADER_ADDR)
  if layout < 0x08000000 or layout >= 0x0A000000 then return nil end
  local w, h = mem.u32(layout), mem.u32(layout + 4)
  local gridW, gridH, grid = mem.u32(VMAP_ADDR), mem.u32(VMAP_ADDR + 4), mem.u32(VMAP_ADDR + 8)
  local primary, secondary = mem.u32(layout + 0x10), mem.u32(layout + 0x14)
  if w < 1 or h < 1 or w > 256 or h > 256 or gridW < w or gridH < h or gridW > 1024 or gridH > 1024 then return nil end
  if grid < 0x02000000 or grid >= 0x02040000 or primary < 0x08000000 or secondary < 0x08000000 then return nil end

  local mapW, mapH = w * 16, h * 16
  local viewW = math.max(MAP_VIEW_FLOOR_W, math.min(clamp(mapW, MAP_VIEW_MIN_W, MAP_VIEW_MAX_W), areaShot.maxW))
  local viewH = math.floor(viewW / MAP_VIEW_ASPECT + 0.5)
  -- the player, in map pixels (the tile's middle)
  local px = mem.u16(PLAYER_OBJECT_ADDR + COORDS_OFFSET) * 16 + 8 - MAP_OFFSET * 16
  local py = mem.u16(PLAYER_OBJECT_ADDR + COORDS_OFFSET + 2) * 16 + 8 - MAP_OFFSET * 16

  local sig = layout .. ":" .. grid .. ":" .. w .. "x" .. h .. ":" .. viewW
  if sig ~= areaShot.sig then
    -- A new area: the picture on screen stays until the new one is ready, so nothing blinks while its tiles load.
    areaShot.sig, areaShot.pending, areaShot.cx, areaShot.cy = sig, { draws = 0, wait = MAP_SETTLE_TICKS, last = nil }, nil, nil
  end
  -- the view keeps its place while the player stays well inside it; a map smaller than the view is centred
  local function camera(p, view, size, cur)
    if size <= view then return (size - view) // 2 end
    if cur and p >= cur + RECENTER and p <= cur + view - RECENTER then return cur end
    return clamp(p - view // 2, 0, size - view)
  end
  local cx, cy = camera(px, viewW, mapW, areaShot.cx), camera(py, viewH, mapH, areaShot.cy)
  areaShot.cx, areaShot.cy = cx, cy
  local camSig = sig .. ":" .. cx .. ":" .. cy

  -- Draw it; nil when the call was cut off (then the view is made smaller for next time).
  local function render()
    local ok, key = pcall(gfx.layers, {
      x = MAP_OFFSET * 16 + cx, y = MAP_OFFSET * 16 + cy, width = viewW, height = viewH, scale = 1,
      grid = grid, gridW = gridW, gridH = gridH, idMask = 0x3FF,
      border = mem.u32(layout + 8), borderW = mem.u8(layout + 0x18), borderH = mem.u8(layout + 0x19),
      borderShift = MAP_OFFSET, undefinedId = MAPGRID_UNDEFINED,
      metatiles = mem.u32(primary + 0x0C), metatiles2 = mem.u32(secondary + 0x0C), split = NUM_METATILES_IN_PRIMARY,
      tiles = 0x06000000, palette = 0x05000000,
    })
    if ok then return key end
    if tostring(key):find("time limit") then areaShot.maxW = math.max(MAP_VIEW_FLOOR_W, viewW - MAP_SHRINK_STEP) end
    return nil
  end
  local function show(key)
    areaShot.shown = { image = key, sig = sig, camSig = camSig, cx = cx, cy = cy, viewW = viewW, viewH = viewH }
  end

  if draw then
    local pending = areaShot.pending
    if pending then
      pending.wait = pending.wait + 1
      if pending.wait >= MAP_SETTLE_TICKS then
        pending.wait = 0
        local key = render()
        if key then
          pending.draws = pending.draws + 1
          if key == pending.last or pending.draws >= MAP_SETTLE_MAX then show(key); areaShot.pending = nil
          else pending.last = key end
        end
      end
    elseif not areaShot.shown or areaShot.shown.camSig ~= camSig then
      local key = render()
      if key then show(key) end
    end
  end

  local shown = areaShot.shown
  if not shown then return nil end
  -- the pin sits on the picture on screen, only while that picture is this area
  local fx, fy = (px - shown.cx) / shown.viewW, (py - shown.cy) / shown.viewH
  local hasMe = shown.sig == sig and fx >= 0 and fx <= 1 and fy >= 0 and fy <= 1
  return { image = shown.image, hasMe = hasMe,
    x = string.format("%.2f%%", clamp(fx, 0, 1) * 100), y = string.format("%.2f%%", clamp(fy, 0, 1) * 100) }
end

local function readMap(sb1, draw)
  local mapsec = mem.u8(MAP_HEADER_ADDR + MAPSEC_OFFSET)
  local place = game.mapsecs[mapsec] or "UNBOUND"
  local wild = readWild(sb1)
  local out = {
    route = place, kind = MAP_KINDS[mem.u8(MAP_HEADER_ADDR + MAPTYPE_OFFSET)] or "-",
    showTown = true, showWorld = false, hasWorldView = false,
    wild = wild and wild.mons or {}, wildMethod = wild and wild.method or "",
    hasWild = wild ~= nil, noWild = wild == nil,
    live = false, off = true, hasMe = false, image = "", ratio = "1.0000", mx = "50%", my = "50%",
    worldImage = "", hasWorldMe = false, wx = "50%", wy = "50%",
  }
  local pic = areaPicture(draw and overworldOnScreen())
  if pic then
    out.live, out.off = true, false
    out.image, out.mx, out.my, out.hasMe = pic.image, pic.x, pic.y, pic.hasMe
  end
  return place, out
end

-- -----------------------------------------------------------------------------------------

local function inEwram(p) return p >= 0x02000000 and p < 0x02040000 end

local wasInBattle, lastState, pageBeforeBattle = false, "idle", "map"
local wasReady = false
local ballCountCache = 0
local bagCache, bagTotal, bagAge = nil, 0, 0
local dexOut, dexCaught, dexAge = nil, 0, 0
local lastDexQuery = nil

local function updateOnce(ui)
  local currentPage = ui and ui.page
  local sb1 = mem.u32(SAVEBLOCK1_PTR_ADDR)
  local sb2 = mem.u32(SAVEBLOCK2_PTR_ADDR)
  local partyCount = mem.u8(PARTY_COUNT_ADDR)
  -- In a game once the player's overworld object exists (gObjectEvents[0].active): not
  -- on the title screen or in Oak's intro, but from the bedroom on, Pokemon or not (a
  -- new game has none until Oak's lab).
  local inGame = mem.u8(PLAYER_OBJECT_ADDR) & 1 == 1
  if not (inEwram(sb1) and inEwram(sb2)) or not inGame or partyCount > 6 then
    wasInBattle, lastState, wasReady = false, "idle", false
    return { ready = false, waiting = true }
  end

  local money = mem.u32(sb1 + MONEY_OFFSET) ~ mem.u32(sb2 + ENCRYPTION_KEY_OFFSET)
  local hours = mem.u16(sb2 + PLAYTIME_HOURS_OFFSET)
  local minutes = mem.u8(sb2 + PLAYTIME_MINUTES_OFFSET)
  local playTime = string.format("%02d:%02d", hours, minutes)

  -- Unbound's eight badges, flags 0x820-0x827 in order (from the gym leaders' scripts in the ROM): Leaf (Mirskle),
  -- Vision (Vega), Wings (Alice), Fall (Mel), Battery (Galavan), Ring (Big Mo), Swamp (Tessy), Time (Benjamin);
  -- the order matches the Trainer Card icons checked in the harness.
  local BADGES = { "LEAF", "VISION", "WINGS", "FALL", "BATTERY", "RING", "SWAMP", "TIME" }
  local badgeByte = mem.u8(sb1 + BADGE_BYTE_OFFSET)
  local badgeCount, badges = 0, {}
    for b = 0, 7 do
    local earned = (badgeByte >> b) & 1 == 1
    if earned then badgeCount = badgeCount + 1 end
    badges[#badges + 1] = { name = BADGES[b + 1], earned = earned, locked = not earned, src = "asset:badges/" .. (b + 1) .. ".png" }
  end

  -- The bag is ~800 slots: read it every other tick while the Bag page is open, else about every 3 seconds.
  bagAge = bagAge + 1
  if not bagCache or (currentPage == "bag" and bagAge >= 2) or bagAge >= 12 then
    local bag, total, used, balls = {}, 0, 0, 0
    for pocket, spec in pairs(BAG_POCKETS) do
      local list, stacks, qty = readPocket(spec, pocket ~= "keyItems")
      bag[pocket] = list
      used = used + stacks
      if pocket == "balls" then balls = qty end
      if pocket ~= "keyItems" then total = total + qty end
    end
    local capacity = 0
    for _, spec in pairs(BAG_POCKETS) do capacity = capacity + spec[2] end
    bag.total, bag.used, bag.capacity = tostring(total), tostring(used), tostring(capacity)
    bag.slotsPct = used / math.max(1, capacity)
    bag.hasAny, bag.isEmpty = used > 0, used == 0
    bagCache, bagTotal, bagAge, ballCountCache = bag, total, 0, balls
  end
  local bag = bagCache
  local firstItem = bag.items[1]

  dexAge = dexAge + 1
  local dexQuery = normQuery(ui and ui.dexQuery)
  if not dexOut or currentPage == "dex" or dexAge >= 40 or dexQuery ~= lastDexQuery then
    dexOut, dexCaught = readDex(sb2); dexAge = 0; lastDexQuery = dexQuery
  end
  local dex, caught = dexOut, dexCaught
  local place, map = readMap(sb1, currentPage == "map")

  local battling = inBattle()
  if battling then learnRunCommand() end
  local state = battling and menuState() or "idle"
  local battle = { inBattle = battling, noBattle = not battling, bagText = bagTotal .. " ITEMS", best = "", bestName = "" }
  if battling then
    battle.you = readBattleMon(0)
    battle.foe = readBattleMon(1)
    -- the full Pokemon pages (stats, moves, ...) behind the two cards
    local yi, fi = mem.u16(BATTLER_PARTY_INDEXES_ADDR), mem.u16(BATTLER_PARTY_INDEXES_ADDR + 2)
    if yi < 6 then battle.youMon = readMonAt(PARTY_ADDR + yi * POKEMON_SIZE, yi == 0) end
    if fi < 6 then battle.foeMon = readMonAt(ENEMY_PARTY_ADDR + fi * POKEMON_SIZE, false) end
    battle.moves, battle.best, battle.bestName = readBattleMoves(0, battle.foe)
    battle.runText = (mem.u32(BATTLE_TYPE_FLAGS_ADDR) & BATTLE_TYPE_TRAINER ~= 0) and "NO" or "OK"
    local act = mem.u8(ACTION_CURSOR_ADDR)
    battle.actFight, battle.actBag, battle.actMon, battle.actRun = act == 0, act == 1, act == 2, act == 3
  end

  local out = {
    ready = true,
    waiting = false,
    location = place,
    time = playTime,
    money = withCommas(money),
    map = map,
    partyCount = tostring(partyCount),
    party = readParty(partyCount),
    bag = bag,
    dex = dex,
    trainer = {
      name = readName(sb2 + PLAYER_NAME_OFFSET, PLAYER_NAME_LEN),
      id = string.format("%05d", mem.u16(sb2 + TRAINER_ID_OFFSET)),
      money = withCommas(money),
      time = playTime,
      badges = badgeCount .. "/8",
      caught = DEX_FLAGS and string.format("%03d", caught) or "--",
      badgeList = badges,
    },
    battle = battle,
  }

  -- the Emerald pages' values
  do
    local party = out.party
    out.hasParty, out.lead, out.rest, out.team = #party > 0, party[1], restOf(party), readTeam(party)
    out.badges, out.badgeCount = badges, tostring(badgeCount)
    local seen = tonumber(dex.seen) or 0
    local total = DEX_TOTAL
    out.dexSeen, out.dexCaught = tostring(seen), tostring(caught)
    out.dexSeenPct, out.dexCaughtPct = seen / total, caught / total
    if not DEX_FLAGS then out.dexSeen, out.dexCaught, out.dexSeenPct, out.dexCaughtPct = "--", "--", 0, 0 end
    out.battle.balls = tostring(ballCountCache)
  end

  -- UI changes only on a transition, so the player can still tap away. The battle pages follow the
  -- game's own menus: the battle page when a fight starts and whenever the action menu (FIGHT / BAG /
  -- POKéMON / RUN) comes up, the moves page while the move menu is open; the page the player was on
  -- afterwards.
  local page
  if battling then
    if not wasInBattle then
      page = "battle"
      if currentPage and currentPage ~= "battle" and currentPage ~= "battle-detail" then pageBeforeBattle = currentPage end
    end
    if state ~= lastState then
      if state == "action" then page = "battle" elseif state == "moves" then page = "battle-detail" end
    end
  elseif wasInBattle then
    page = pageBeforeBattle
  end
  if not wasReady then
    local f = firstItem or { name = "", desc = "", icon = "", hasIcon = false, count = "", price = "" }
    out.ui = out.ui or {}
    out.ui.set = { selName = f.name, selDesc = f.desc, selIcon = f.icon, selHasIcon = f.hasIcon, selQty = f.count, selPrice = f.price }
  end
  if page then out.ui = out.ui or {}; out.ui.navigate = page end
  wasReady = true
  wasInBattle, lastState = battling, state
  return out
end

-- A tick that fails (an error, or a call that ran over the time limit) must not blank the page: the last good
-- values stay on screen and the next tick tries again.
local lastGood
local function navBase(ui)
  local ok, result = pcall(updateOnce, ui)
  if ok then lastGood = result; return result end
  log("update failed: " .. tostring(result))
  return lastGood or { ready = false, waiting = true }
end

-- >>> nav placement
-- where the page buttons sit: bottom (the ring bar), left, right or split (side docks). The settings row BUTTONS cycles it.
local NAV = { { "map", "MAP" }, { "party", "PARTY" }, { "bag", "BAG" }, { "dex", "DEX" }, { "trainer", "CARD" }, { "battle", "BATTLE" } }
local NAV_ALIAS = { detail = "party", ["battle-detail"] = "battle" }
local NAV_MODES = { "bottom", "left", "right", "split" }
local navMode = 1
actions = actions or {}
function actions.cycleNav() navMode = navMode % #NAV_MODES + 1 end
local function navState(ui)
  local pos = NAV_MODES[navMode]
  local cur = ui.page or NAV[1][1]
  cur = NAV_ALIAS[cur] or cur
  local out = { posBottom = (pos == "bottom"), posSplit = (pos == "split"), navLabel = string.upper(pos) }
  local half = (#NAV + 1) // 2
  local left, right = 0, 0
  for i, n in ipairs(NAV) do
    out["on" .. i] = (n[1] == cur)
    local l = (pos == "left") or (pos == "split" and i <= half)
    local r = (pos == "right") or (pos == "split" and i > half)
    out["L" .. i], out["R" .. i] = l, r
    if l then left = left + 1 end
    if r then right = right + 1 end
  end
  out.dockL, out.dockR = left > 0, right > 0
  return out
end
local navLastGood
function update(ui)
  local ok, r = pcall(navBase, ui)
  if ok then navLastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = navLastGood
  end
  if r and r.ready then for key, v in pairs(navState(ui or {})) do r[key] = v end end
  return r
end
-- <<< nav placement

-- ---- OPEN on the waiting screen ----------------------------------------------------------------------------------
-- The waiting screen's OPEN button sets ui.openEarly: the pages then open at once with no game values, so the
-- companion is never stuck waiting (title screen, no save yet). Nothing more is read from the game; as soon as
-- update() has the game's data the normal pages take over by themselves.
do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.waiting and ui and ui.openEarly == "1" then
      out.waiting, out.ready, out.notReady = false, true, true
    end
    return out
  end
end


-- ---- tab bar state (2026-11-30): the open page's tab is lit, the detail page lights the party tab; the battle pages open
-- by themselves in a fight, so they have no tab. --------------------------------------------------------------------------
do
  local realUpdate = update
  local TAB = { detail = "party" }
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" then
      local page = (ui and ui.page) or "map"
      out["nav_" .. (TAB[page] or page)] = true
      out.posBottom = true
    end
    return out
  end
end
