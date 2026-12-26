-- Final Fantasy Tactics Advance (USA AFXE, Europe AFXP) companion: the clan roster.
-- Addresses found with a headless mGBA run on the real ROM and a save state; see NOTES.md.

local GAME     = "AFXE"
-- Europe (AFXP, En/Fr/De/Es/It): same RAM; the tables moved and the English name tables are their own (2026-11-30).
local GAMES    = { AFXE = true, AFXP = true }
local EU       = mem.read(0x080000AC, 4) == "AFXP"
local SAVE_BLOCK = 0x02000000   -- the save file in RAM: magic "FFTEX000" once a file is loaded
local CLAN_NAME  = 0x0200001A   -- the clan's name (2-byte glyphs) in a loaded file's save block
local PROGRESS   = 0x02001F6C   -- story progress: 0 title, 1 prologue, 2 once the clan forms, 111 in a late save (2026-11-30)
local ROSTER   = 0x02000098     -- clan roster: 20 records of 0x108 bytes, the first field is the HP
local STRIDE   = 0x108
local COUNT    = 20
local JOBS     = EU and 0x086E5464 or 0x08521A14     -- job table in the ROM: 52 bytes per job id; byte 0 is the name number, byte 4 the race
local JOB_SIZE = 52
local NAMES    = EU and 0x08724C34 or 0x08526680     -- pointers to the names (jobs, items, ...), by name number
local ITEMS    = EU and 0x086E0BE0 or 0x0851D190     -- item table in the ROM: 32 bytes per item id; bytes 0-4 are the Atk, Def, Pow, Res and Speed it adds
local ITEM_SIZE = 32
local JOB_MOVE = 40            -- in a job's 52 bytes: Move, Jump, Evade (the items add to them: item bytes 6, 7, 5)
local NAMES2   = EU and 0x08720D40 or 0x085567F0     -- the second name table (767 entries): skill sets, abilities, combos
local SKILLSETS = EU and 0x086E6DBC or 0x08527244    -- skill set id -> 4 bytes: u16 name number (in NAMES2), u16 other
local ABILITIES = EU and 0x086DF5B4 or 0x0851BB64    -- ability id -> 8 bytes: u16 name number, ..., byte 6 the kind (1 action, 2 reaction, 3 support, 5 combo), byte 7 the AP cost
local ABIL_BASE = { 0, 142, 219, 314, 399 }   -- a unit's reaction/support/combo byte is relative to its race's block in the ability table (Hume, Bangaa, Nu Mou, Viera, Moogle)
local EQUIP_SETS, EQUIP_REACT, EQUIP_SUPPORT, EQUIP_COMBO = { 0x1D, 0x1E }, 0x22, 0x23, 0x24   -- in a unit's record: what the Abilities screen shows
local LAWS = EU and 0x086E8AA8 or 0x08528F30        -- law table: 16 bytes per law id, byte 5 is the paired (Recommend) law; the name of law N is name number 625 + N
local LAW_NAME, LAW_MAX = 625, 82
local BATTLE_LAWS = 0x02003C34  -- the day's three laws: u16 law ids (Forbidden row, with its pair beside it)
local FOES = 0x02002FDC         -- every unit of a battle: records like the clan roster's, same 0x108 size, ended by an empty one
local FOE_COUNT = 16           -- records scanned at most (the prologue's snowball fight has 9: 4 a side and the referee)
local SIDE_OFF = 0x11          -- in a battle record: bit 0x80 the other team (prologue, 2026-11-30; see battleInfo)
local DEPLOYED = 0x10          -- in a roster record: bit 0x80 while that clan member fights in the battle running now
local JP_OFF = 0xBE            -- in a unit's record: the u16 behind the JP on the status screen (shows the last two digits, a star from 100)
local ITEM_NAME = 123           -- the name number of an item is its id + 123
local ITEM_MAX  = 422           -- the highest item id that is equipment (the ids above it are other data)
local SLOTS     = 5             -- equipment slots in a unit's record (u16 item ids from +0x12; 0 is empty)

local RACES = { "Hume", "Bangaa", "Nu Mou", "Viera", "Moogle" }
local RACE_COLOR = { "#f2c14e", "#e2724a", "#9a8cf0", "#7fe08a", "#ff9fb8" }

-- The game's text: names start with 0x01 and use A = 0xB1, a = 0xCB; job names in the other font have no prefix and
-- use A = 0xB0, a = 0xCA, with 0x40 0x73 for the space. A 0 ends the text.
local function text(p)
  local first = mem.u8(p)
  local alt = first ~= 1
  local capA, smallA = alt and 0xB0 or 0xB1, alt and 0xCA or 0xCB
  local t, i = {}, (first == 1) and 1 or 0
  for _ = 1, 48 do        -- an ability name takes two bytes a letter
    local b = mem.u8(p + i)
    if b == 0 then break end
    if b >= smallA and b < smallA + 26 then t[#t + 1] = string.char(97 + b - smallA)
    elseif b >= capA and b < capA + 26 then t[#t + 1] = string.char(65 + b - capA)
    elseif b == 0xAF and not alt then t[#t + 1] = " "
    elseif b == 0x40 and mem.u8(p + i + 1) == 0x73 then t[#t + 1] = " "; i = i + 1
    elseif b == 0x40 and mem.u8(p + i + 1) == 0x3E then t[#t + 1] = " "; i = i + 2
    elseif b == (alt and 0xE4 or 0xE5) then t[#t + 1] = "."   -- the full stop of each font ("Mr. Leslaie", "D.J.")
    elseif alt and b == 0xF4 then t[#t + 1] = "'"   -- "Kain's Lance"
    elseif b == 0xEE then t[#t + 1] = ":"
    elseif b == 0xFD then t[#t + 1] = "+"
    elseif b == 0xF1 then t[#t + 1] = "/"
    elseif b >= 0xA6 and (b <= 0xAE or (alt and b == 0xAF)) then t[#t + 1] = string.char(48 + b - 0xA6)
    elseif b == 0x81 then local n = mem.u8(p + i + 1); t[#t + 1] = (n == 3) and ">" or ((n == 2) and "<" or "?"); i = i + 1
    elseif b == 0xFF then t[#t + 1] = "-"
    elseif b == 0x80 then -- a prefix before a letter, skipped
    else t[#t + 1] = "?" end
    i = i + 1
  end
  return table.concat(t)
end

local function readable(p) return (p >= 0x02000000 and p < 0x02040000) or (p >= 0x08000000 and p < 0x0A000000) end

local jobCache = {}
local function job(id)
  local j = jobCache[id]
  if j then return j end
  local rec = JOBS + JOB_SIZE * id
  local p = mem.u32(NAMES + 4 * mem.u8(rec))
  local race = mem.u8(rec + 4)
  j = { name = (p >= 0x08000000 and p < 0x0A000000) and text(p) or "", race = race,
        move = mem.u8(rec + JOB_MOVE), jump = mem.u8(rec + JOB_MOVE + 1), evade = mem.u8(rec + JOB_MOVE + 2) }
  if j.name ~= "" then jobCache[id] = j end
  return j
end

-- a unit's equipment: { name, id } per filled slot, and what the items add to Atk, Def, Pow, Res and Speed
local itemNames = {}
local function itemName(id)
  local n = itemNames[id]
  if n then return n end
  local p = mem.u32(NAMES + 4 * (id + ITEM_NAME))
  n = (p >= 0x08000000 and p < 0x0A000000) and text(p) or ""
  if n ~= "" then itemNames[id] = n end
  return n
end

-- what a unit has equipped: two skill sets, a reaction, a support and a combo ability (0 = empty)
local abilNames = {}
local function nameAt(n)
  local p = mem.u32(NAMES2 + 4 * n)
  return (p >= 0x08000000 and p < 0x0A000000) and text(p) or ""
end
local function setName(id)
  local k = "s" .. id
  if abilNames[k] == nil then abilNames[k] = (id ~= 0) and nameAt(mem.u16(SKILLSETS + 4 * id)) or "" end
  return abilNames[k]
end
local function abilityName(id)
  local k = "a" .. id
  if abilNames[k] == nil then abilNames[k] = (id ~= 0) and nameAt(mem.u16(ABILITIES + 8 * id)) or "" end
  return abilNames[k]
end
local KIND_LABEL = { "SKILLS", "SKILLS", "REACTION", "SUPPORT", "COMBO" }
local function abilitiesOf(a, race)
  local list = {}
  for i, off in ipairs(EQUIP_SETS) do
    local id = mem.u8(a + off)
    list[#list + 1] = { kind = KIND_LABEL[i], name = setName(id), ap = "", has = id ~= 0 }
  end
  for i, off in ipairs({ EQUIP_REACT, EQUIP_SUPPORT, EQUIP_COMBO }) do
    local byte = mem.u8(a + off)
    local id = (byte ~= 0) and (byte + (ABIL_BASE[race] or 0)) or 0
    local ap = (id ~= 0) and mem.u8(ABILITIES + 8 * id + 7) or 0
    list[#list + 1] = { kind = KIND_LABEL[i + 2], name = abilityName(id), ap = (ap > 0) and (ap .. " AP") or "", has = id ~= 0 }
  end
  for _, e in ipairs(list) do if e.name == "" then e.name = "-" end end
  return list
end

local function gearOf(a)
  local add, list = { 0, 0, 0, 0, 0, 0, 0, 0 }, {}
  for k = 0, SLOTS - 1 do
    local id = mem.u16(a + 0x12 + 2 * k)
    if id ~= 0 and id <= ITEM_MAX then
      local rec = ITEMS + ITEM_SIZE * id
      for f = 1, 8 do add[f] = add[f] + mem.u8(rec + f - 1) end     -- 6 evade, 7 move, 8 jump
      list[#list + 1] = { name = itemName(id), id = id }
    end
  end
  return add, list
end

local function unitAt(a, i)
  local hp, maxHp, mp, maxMp = mem.u16(a), mem.u16(a + 2), mem.u16(a + 4), mem.u16(a + 6)
  local level = mem.u8(a - 0x0F)
  if maxHp == 0 or maxHp > 999 or hp > maxHp or maxMp > 999 or mp > maxMp or level < 1 or level > 99 then return nil end
  local np = mem.u32(a - 0x18)
  local name = readable(np) and text(np) or ""
  if name == "" then name = "Unit " .. (i + 1) end
  local jb = job(mem.u8(a - 0x11))
  local race = RACES[jb.race] or ""   -- story units (the prologue's referee) have none
  local add, gear = gearOf(a)
  local function total(v, extra) return math.min(999, v + extra) end   -- the game shows at most 999
  return {
    idx = i, name = name, job = (jb.name ~= "") and jb.name or "?", race = race, raceColor = RACE_COLOR[jb.race] or "#cccccc",
    level = level, exp = mem.u8(a - 0x0E),
    hp = hp, maxHp = maxHp, hpPct = hp / maxHp, mp = mp, maxMp = maxMp, mpPct = (maxMp > 0) and (mp / maxMp) or 0,
    atk = total(mem.u16(a + 8), add[1]), def = total(mem.u16(a + 10), add[2]), pow = total(mem.u16(a + 12), add[3]), res = total(mem.u16(a + 14), add[4]),
    speed = total(mem.u16(a + 0xBA), add[5]), gear = gear,
    abil = abilitiesOf(a, jb.race),
    move = jb.move + add[7], jump = jb.jump + add[8], evade = jb.evade + add[6],
    jp = mem.u16(a + JP_OFF) % 100, jpText = string.format("%d%s", mem.u16(a + JP_OFF) % 100, (mem.u16(a + JP_OFF) >= 100) and " *" or ""), hasGear = #gear > 0, gearCount = #gear,
  }
end

local function unit(i) return unitAt(ROSTER + STRIDE * i, i) end

-- a law's name; 0 and the ids past the last law are empty
local function lawName(id)
  if id < 1 or id > LAW_MAX then return "-" end
  local p = mem.u32(NAMES + 4 * (LAW_NAME + id))
  local n = (p >= 0x08000000 and p < 0x0A000000) and text(p) or ""
  return (n ~= "") and n or "-"
end

-- the battle: its units (the player's side first, then the foes) and the day's laws; empty when no battle is running
-- the battle page's card lines for a unit
local function card(u)
  u.statLine = string.format("Atk %d  Def %d  Pow %d  Res %d  Spd %d", u.atk, u.def, u.pow, u.res, u.speed)
  u.moveLine = string.format("Mv %d  Jp %d  Ev %d", u.move, u.jump, u.evade)
  u.hpText = string.format("%d / %d", u.hp, u.maxHp)
  u.mpText = string.format("%d / %d", u.mp, u.maxMp)
  return u
end

local function battleInfo()
  local allies, foes, others = {}, {}, {}
  -- clan members fight from their roster record (the table below holds the foes, guests and the referee): the ones
  -- deployed now have bit 0x80 at +0x10 (Marche in the prologue's first Ivalice battle, read on the Thor 2026-11-30)
  for i = 0, COUNT - 1 do
    local a = ROSTER + STRIDE * i
    if (mem.u8(a + DEPLOYED) & 0x80) ~= 0 then
      local u = unitAt(a, i)
      if u then u.isAlly, u.isFoe, u.side = true, false, "ALLY"; allies[#allies + 1] = card(u) end
    end
  end
  for i = 0, FOE_COUNT - 1 do
    local a = FOES + STRIDE * i
    if mem.u16(a + 2) == 0 and mem.u32(a - 0x18) == 0 then break end   -- the first empty record ends the table
    local u = unitAt(a, i)
    if u then
      -- the side: bit 0x80 the other team; a unit with no race is the referee (the Judge, Mr. Leslaie); everyone else
      -- is on the player's side (0x00 for the party, a guest like the prologue's Montblanc has another value)
      local side = mem.u8(a + SIDE_OFF)
      u.isFoe = (side & 0x80) ~= 0
      u.isAlly = not u.isFoe and u.race ~= ""
      u.side = u.isAlly and "ALLY" or (u.isFoe and "FOE" or "")
      card(u)
      u.fromTable = true
      local into = u.isAlly and allies or (u.isFoe and foes or others)
      into[#into + 1] = u
    end
  end
  -- the roster's deployed bit stays set after a battle (Marche 0x81 on the world map): no table units, no battle
  if #foes + #others == 0 and #allies > 0 then
    local guests = false
    for _, u in ipairs(allies) do if u.fromTable then guests = true end end
    if not guests then allies = {} end
  end
  local units = {}
  for _, l in ipairs({ allies, foes, others }) do for _, u in ipairs(l) do units[#units + 1] = u end end
  local laws = {}
  for k = 0, 2 do
    local id = mem.u16(BATTLE_LAWS + 2 * k)
    if id >= 1 and id <= LAW_MAX then
      local pair = mem.u8(LAWS + 16 * id + 5)
      laws[#laws + 1] = { forbid = lawName(id), rec = lawName(pair), id = id }
    end
  end
  return units, laws, #allies, #foes
end

local function battleNoteOf(nAlly, nFoe, n)
  if n == 0 then return "no battle running" end
  if nAlly > 0 then return string.format("%d %s, %d %s", nAlly, nAlly == 1 and "ally" or "allies", nFoe, nFoe == 1 and "foe" or "foes") end
  return string.format("%d foes", nFoe)
end

local SORTS = { { key = "lv", label = "Level" }, { key = "hp", label = "HP" }, { key = "mp", label = "MP" }, { key = "name", label = "Name" } }
local sortMode = 1
actions = actions or {}
function actions.cycleSort() sortMode = sortMode % #SORTS + 1 end

local function pct(v) return math.min(1, v / 700) end

-- the player jobs in the ROM's job table (race 1..5), by job id
local jobList
local function allJobs()
  if jobList then return jobList end
  jobList = {}
  for id = 2, 60 do
    local rec = JOBS + JOB_SIZE * id
    local race = mem.u8(rec + 4)
    if race >= 1 and race <= 5 then
      local j = job(id)
      if j.name ~= "" then jobList[#jobList + 1] = { id = id, name = j.name, race = RACES[race], raceNo = race, raceColor = RACE_COLOR[race] } end
    end
  end
  return jobList
end

local function baseUpdate(ui)
  if not GAMES[mem.read(0x080000AC, 4)] then return { ready = false, waiting = true } end
  -- The game writes its starting clan into the roster at boot, so a full roster alone doesn't mean a game is on:
  -- wait until the save block holds a loaded file (magic "FFTEX000", both regions) or the story is past the
  -- prologue. All zero on the title screen (checked in the harness, USA + Europe, 2026-11-30).
  -- A new game's save block stays empty until its first save, so the story counter tells too (EU, read on the Thor).
  if mem.read(SAVE_BLOCK, 8) ~= "FFTEX000" and mem.u16(CLAN_NAME) == 0 and mem.u16(PROGRESS) < 2 then
    -- No clan yet. The prologue's battles (the snowball fight) still have units: show them on the battle page, and
    -- "no clan yet" on the clan pages. Before and between those battles it is the waiting screen.
    local foes, laws, nAlly, nFoe = battleInfo()
    if #foes == 0 then return { ready = false, waiting = true } end
    return {
      ready = true, waiting = false, prologue = true, foes = foes, laws = laws, inBattle = true, noBattle = false,
      hasLaws = #laws > 0, battleNote = battleNoteOf(nAlly, nFoe, #foes),
      units = {}, count = 0, total = 0, tabs = {}, jobs = {}, avgLevel = "-", sortLabel = SORTS[sortMode].label,
      onClan = (ui.page == nil or ui.page == "clan"), onUnit = (ui.page == "unit"), onJobs = (ui.page == "jobs"),
      onTop = (ui.page == "top"), onCmp = (ui.page == "compare"), onStats = (ui.page == "stats"), onBattle = (ui.page == "battle"),
    }
  end
  local all = {}
  for i = 0, COUNT - 1 do
    local u = unit(i)
    if u then all[#all + 1] = u end
  end
  if #all == 0 then return { ready = false, waiting = true } end

  -- the clan summary and the race filter
  local raceCount, lvSum = { 0, 0, 0, 0, 0 }, 0
  for _, u in ipairs(all) do
    lvSum = lvSum + u.level
    for r = 1, 5 do if RACES[r] == u.race then raceCount[r] = raceCount[r] + 1 end end
  end
  local filter = tonumber(ui.race) or 0
  local tabs = { { r = 0, name = "All", short = "All", n = #all, color = "#ffffef", on = (filter == 0) } }
  for r = 1, 5 do
    if raceCount[r] > 0 then tabs[#tabs + 1] = { r = r, name = RACES[r], short = (RACES[r] == "Nu Mou") and "Nu" or string.sub(RACES[r], 1, 3), n = raceCount[r], color = RACE_COLOR[r], on = (filter == r) } end
  end
  local units = {}
  for _, u in ipairs(all) do
    if filter == 0 or RACES[filter] == u.race then units[#units + 1] = u end
  end
  if #units == 0 then units = all; filter = 0 end
  local key = SORTS[sortMode].key
  table.sort(units, function(a, b)
    if key == "name" then return a.name < b.name end
    local av, bv = (key == "lv") and a.level or ((key == "hp") and a.maxHp or a.maxMp), (key == "lv") and b.level or ((key == "hp") and b.maxHp or b.maxMp)
    if av ~= bv then return av > bv end
    return a.idx < b.idx
  end)

  local chosen = tonumber(ui.unit) or units[1].idx
  local pos = 1
  for k, u in ipairs(units) do if u.idx == chosen then pos = k end end
  local sel = units[pos]
  for _, u in ipairs(units) do u.on = (u.idx == sel.idx) end
  sel.atkPct, sel.defPct, sel.powPct, sel.resPct, sel.spdPct = pct(sel.atk), pct(sel.def), pct(sel.pow), pct(sel.res), pct(sel.speed)

  -- the jobs: how many of the clan have each, and who
  local jobs, pickJob = {}, tonumber(ui.job)
  local owners = {}
  for _, u in ipairs(all) do local k = u.job .. "|" .. u.race; owners[k] = owners[k] or {}; table.insert(owners[k], u.name) end
  for _, j in ipairs(allJobs()) do
    local who = owners[j.name .. "|" .. j.race]
    jobs[#jobs + 1] = { id = j.id, name = j.name, race = j.race, raceColor = j.raceColor, n = who and #who or 0, has = who ~= nil,
      who = who and table.concat(who, ", ") or "nobody yet", on = (j.id == pickJob) }
  end
  local jsel = jobs[1]
  for _, j in ipairs(jobs) do if j.on then jsel = j end end
  jsel.on = true

  -- top: the clan ranked by one stat
  local STATS = { { k = "atk", n = "Atk" }, { k = "def", n = "Def" }, { k = "pow", n = "Pow" }, { k = "res", n = "Res" }, { k = "speed", n = "Spd" }, { k = "maxHp", n = "HP" }, { k = "maxMp", n = "MP" } }
  local statKey = ui.stat or "atk"
  local statTabs = {}
  for _, d in ipairs(STATS) do statTabs[#statTabs + 1] = { k = d.k, name = d.n, on = (d.k == statKey) } end
  local ranked = {}
  for _, u in ipairs(all) do ranked[#ranked + 1] = u end
  table.sort(ranked, function(a, b) if a[statKey] ~= b[statKey] then return a[statKey] > b[statKey] end return a.idx < b.idx end)
  local top, topMax = {}, ranked[1][statKey]
  for r = 1, math.min(8, #ranked) do
    local u = ranked[r]
    top[#top + 1] = { idx = u.idx, rank = r, first = (r == 1), name = u.name, job = u.job, race = u.race, raceColor = u.raceColor, value = u[statKey], pct = u[statKey] / topMax }
  end

  -- compare: two units side by side
  local function byIdx(i) for _, u in ipairs(all) do if u.idx == i then return u end end return all[1] end
  local ia, ib = tonumber(ui.cmpA) or all[1].idx, tonumber(ui.cmpB) or (all[2] or all[1]).idx
  local A, B = byIdx(ia), byIdx(ib)
  local function step(i, d) local p = 1 for k, u in ipairs(all) do if u.idx == i then p = k end end return all[(p - 1 + d) % #all + 1].idx end
  local rows = {}
  for _, d in ipairs({ { "Level", "level" }, { "HP", "maxHp" }, { "MP", "maxMp" }, { "Weapon Atk", "atk" }, { "Def", "def" }, { "Magic Pow", "pow" }, { "Res", "res" }, { "Speed", "speed" }, { "Move", "move" }, { "Jump", "jump" }, { "Evade", "evade" } }) do
    local a, b = A[d[2]], B[d[2]]
    rows[#rows + 1] = { label = d[1], a = a, b = b, aWin = a > b, bWin = b > a, diff = (a == b) and "=" or string.format("%+d", a - b) }
  end

  -- stats: the clan by race and by level
  local raceBars, levelBars = {}, {}
  for r = 1, 5 do
    if raceCount[r] > 0 then raceBars[#raceBars + 1] = { name = RACES[r], n = raceCount[r], pct = raceCount[r] / #all, color = RACE_COLOR[r] } end
  end
  local buckets, lo, hi = {}, 99, 0
  for _, u in ipairs(all) do buckets[u.level] = (buckets[u.level] or 0) + 1; lo = math.min(lo, u.level); hi = math.max(hi, u.level) end
  local most = 1
  for _, c in pairs(buckets) do most = math.max(most, c) end
  for lv = lo, hi do levelBars[#levelBars + 1] = { name = "Lv " .. lv, n = buckets[lv] or 0, pct = (buckets[lv] or 0) / most } end
  local sums = { atk = 0, def = 0, pow = 0, res = 0, speed = 0, maxHp = 0, maxMp = 0 }
  for _, u in ipairs(all) do for k in pairs(sums) do sums[k] = sums[k] + u[k] end end
  local avg = {}
  for _, d in ipairs(STATS) do avg[#avg + 1] = { name = d.n, v = sums[d.k] // #all, pct = pct(sums[d.k] // #all) } end

  local foes, laws, nAlly, nFoe = battleInfo()
  local inBattle = #foes > 0
  return {
    foes = foes, laws = laws, inBattle = inBattle, noBattle = not inBattle, hasLaws = #laws > 0,
    battleNote = battleNoteOf(nAlly, nFoe, #foes),
    statTabs = statTabs, top = top, topName = ({ atk = "Weapon Atk", def = "Defence", pow = "Magic Pow", res = "Resistance", speed = "Speed", maxHp = "Max HP", maxMp = "Max MP" })[statKey],
    A = A, B = B, cmp = rows, prevA = step(A.idx, -1), nextA = step(A.idx, 1), prevB = step(B.idx, -1), nextB = step(B.idx, 1),
    raceBars = raceBars, levelBars = levelBars, avg = avg,
    onTop = (ui.page == "top"), onCmp = (ui.page == "compare"), onStats = (ui.page == "stats"), onBattle = (ui.page == "battle"),
    ready = true, waiting = false, units = units, count = #units, sel = sel, tabs = tabs, total = #all,
    sortLabel = SORTS[sortMode].label, avgLevel = string.format("%.1f", lvSum / #all),
    prevIdx = units[(pos - 2) % #units + 1].idx, nextIdx = units[pos % #units + 1].idx,
    place = string.format("%d / %d", pos, #units), jobs = jobs, jsel = jsel,
    onClan = (ui.page == nil or ui.page == "clan"), onUnit = (ui.page == "unit"), onJobs = (ui.page == "jobs"),
  }
end

-- the navigation: the tab bar (ui-principle 2026-12-01). The open page's tab is lit; Ranks, VS and Clan light More.
local TAB = { top = "more", compare = "more", stats = "more" }
local function navState(ui)
  local cur = ui.page or "clan"
  return { ["nav_" .. (TAB[cur] or cur)] = true }
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end       -- keep showing the last good screen instead of going blank
    r = lastGood
  end
  if r and r.ready then for k, v in pairs(navState(ui)) do r[k] = v end end
  return r
end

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
