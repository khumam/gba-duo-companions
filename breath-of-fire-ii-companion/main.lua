-- Breath of Fire II companion (USA AB2E). Addresses and how each was checked: NOTES.md.
-- Party records, bag, zenny and formation are read live from EWRAM; names, descriptions, spell AP costs, portraits and
-- icons are read from the player's ROM.

local CODE = game and game.code or ""
-- Europe (AB2P): same RAM, same tables, every ROM address used here sits 0x100 later
local SHIFT = CODE == "AB2P" and 0x100 or 0
local KNOWN = CODE == "AB2E" or CODE == "AB2P"

-- ---- RAM (USA) -------------------------------------------------------------------------------------------------------
local REC    = 0x02006A00     -- record k at REC + 0x38 * k (party order, first 4 are the active party); name = 4 bytes at REC - 4 + 0x38 * k
local STRIDE = 0x38
local ZENNY  = 0x02006870     -- u32
local ORDER  = 0x02006876     -- 4 character ids in party order, 0xFF = empty slot (0xFF-filled while naming a new game)
local ORDER2 = 0x0200687A     -- the game's second copy of the order; a swap in its FORM menu changes both
local MODE   = 0x02006875     -- formation: 0 NORMAL, 1 SCRAMBLE, 2 DEFENSE, 3 PARALLEL
local LOOP   = 0x030012B0     -- u32 code pointer: FIELD outside battle, something else from the first battle frame to the end
local FIELD  = 0x08001029
local BAG    = 0x0200687E     -- 48 slots of (item id, qty), stacks of at most 9, id 0 = empty
local BAGN   = 48
local SPELLS = 0x02006BF4     -- 0x20 bytes of spell ids per CHARACTER id (not per slot), 0 ends the list

-- ---- ROM text ---------------------------------------------------------------------------------------------------------
local ITEMS = 0x0813BD6C + SHIFT      -- 256 zero-terminated names, item id = index
local SPELLN = 0x0813CCE4 + SHIFT     -- spell names, spell id = index
local SPREC  = 0x08196B68 + SHIFT     -- 16-byte spell records: name 8, AP cost u8 at +8, description index u8 at +10
local ITREC  = 0x082846E8 + SHIFT     -- 16-byte item records: description index u8 at +10
local DESCP  = 0x0818BCB4 + SHIFT     -- u32 pointers to the description strings

local function u8(a) return mem.u8(a) end
local function u16(a) return mem.u8(a) | (mem.u8(a + 1) << 8) end
local function u32(a) return u16(a) | (u16(a + 2) << 16) end

local function ch(b)
  if b >= 0x2A and b <= 0x43 then return string.char(65 + b - 0x2A) end
  if b >= 0x48 and b <= 0x61 then return string.char(97 + b - 0x48) end
  if b >= 0x20 and b <= 0x29 then return string.char(48 + b - 0x20) end
  if b == 0x02 then return " " end
  if b == 0xEF or b == 0x45 then return "." end
  if b == 0xF0 then return "-" end
  if b == 0x62 then return "'" end
  if b == 0x63 then return "," end
  if b == 0x46 then return "?" end
  return ""
end

local function text(a, max)
  local t = {}
  for i = 0, (max or 12) - 1 do
    local b = u8(a + i)
    if b == 0 then break end
    t[#t + 1] = ch(b)
  end
  return table.concat(t)
end

-- index of the zero-terminated strings starting at base (built once)
local function index(base, n)
  local idx, a = {}, base
  for i = 0, n - 1 do
    idx[i] = a
    while u8(a) ~= 0 do a = a + 1 end
    a = a + 1
  end
  return idx
end
local itemIdx, spellIdx
local function itemName(id)
  itemIdx = itemIdx or index(ITEMS, 256)
  return itemIdx[id] and text(itemIdx[id]) or ""
end
local function spellName(id)
  spellIdx = spellIdx or index(SPELLN, 80)
  return spellIdx[id] and text(spellIdx[id]) or ""
end

local function inBattle() return mem.u32(LOOP) ~= FIELD end   -- anything unexpected counts as battle: no writes

-- the name of a character id, from its party record (the player names Ryu)
local function charName(id)
  for k = 0, 8 do
    local b = REC + STRIDE * k
    if u8(b + 2) == id then return text(b - 4, 4) end
  end
  return ""
end

-- a ROM description: 0x03 = line break, 0x06 nn = character nn's name, other control bytes are skipped
local function descAt(index)
  local a = u32(DESCP + 4 * index)
  if a < 0x08000000 or a >= 0x08400000 then return "" end
  local t, i = {}, 0
  while i < 60 do
    local b = u8(a + i)
    if b == 0 then break end
    if b == 0x06 then t[#t + 1] = charName(u8(a + i + 1)); i = i + 1
    elseif b == 0x03 then t[#t + 1] = " "
    else t[#t + 1] = ch(b) end
    i = i + 1
  end
  return table.concat(t)
end
local function itemDesc(id) return descAt(u8(ITREC + 16 * id + 10)) end
local function spellDesc(id) return descAt(u8(SPREC + 16 * id + 10)) end
local function spellCost(id) return u8(SPREC + 16 * id + 8) end
local function dragon(id) return id >= 48 and id <= 54 end   -- dragon forms spend all AP (record says 0; 55 and 79 show 0 in game too)

local function commas(n)
  local s = tostring(n)
  local r = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (r:gsub("^,", ""))
end

-- ---- art (preview crops: REPLACE with ROM graphics) -------------------------------------------------------------------
local BLANK = "asset:ui/blank.png"
-- portraits: 32x32 raw 4bpp tiles in the ROM (USA), by character id; the 16-colour palettes are built by the game at run time,
-- so they are kept here (9 x 32 bytes).
local POR = {
  [0] = { 0x08384DB0, "\x00\x00\x12\x47\xff\x7f\x24\x02\xca\x18\xbf\x53\x1d\x3f\x9e\x32\xf8\x25\x94\x1d\x71\x7f\x0d\x7f\x88\x7e\x09\x72\x8c\x51\x49\x35" },
  [4] = { 0x08386BB0, "\x00\x00\x2b\x45\xb8\x10\x91\x51\x94\x31\xd7\x59\xd8\x31\xfc\x14\x5c\x3a\x98\x66\xdf\x42\x3f\x4f\x56\x7b\x7f\x5b\xde\x7b\x3a\x2e" },
  [3] = { 0x08386DB0, "\x00\x00\xc8\x4a\xae\x02\xf5\x19\xd8\x2a\xfd\x2a\x7f\x07\xff\x6b\x6f\x35\xb1\x45\x33\x4e\x75\x5e\xb7\x5e\xfa\x72\x96\x7b\xde\x7b" },
  [8] = { 0x08385DB0, "\x00\x00\xff\x7f\xbf\x56\xcd\x65\x1a\x32\x9f\x3e\x1f\x4b\x9f\x57\x92\x18\x58\x19\xbf\x01\x0b\x31\x4e\x49\xd3\x51\x19\x72\x98\x7e" },
  [1] = { 0x08384FB0, "\x00\x00\x11\x47\xd0\x41\x7d\x1e\x40\x62\x4e\x41\x54\x4a\x0c\x11\x50\x11\x94\x09\xd8\x09\x2b\x16\xde\x2a\x1e\x43\x5e\x4b\xff\x7f" },
  [2] = { 0x083851B0, "\x00\x00\x89\x25\xab\x25\xef\x35\x91\x3e\xf5\x3a\x7a\x4b\xbd\x77\x50\x15\xb6\x09\x3b\x0a\x9f\x2a\x3f\x3f\x00\x3c\x76\x7f\xd9\x4a" },
  [5] = { 0x083857B0, "\x00\x00\x1c\x01\xd0\x41\xd8\x5a\xdf\x7f\x8e\x10\x96\x18\x4e\x1a\x92\x1a\x16\x1b\x59\x23\xde\x2a\x5e\x33\xcc\x21\x9e\x4b\xd4\x69" },
  [6] = { 0x083859B0, "\x00\x00\x16\x5a\x00\x00\x00\x00\x8a\x08\x10\x09\xd8\x19\xbe\x1a\xbf\x5f\xc8\x28\x2b\x76\x1f\x00\x9f\x03\x12\x42\xd8\x5a\xff\x7f" },
  [7] = { 0x08385BB0, "\x00\x00\xbf\x02\x71\x14\xb3\x1c\xf7\x24\x5b\x2d\x4f\x25\xb1\x2d\xb7\x25\x57\x3e\x3b\x2e\xbc\x42\x3d\x53\x7f\x6b\xff\x7f\xd6\x76" },
  [9] = { 0x08385FB0, "\x00\x00\xd8\x6d\x06\x23\x93\x76\xc6\x28\x08\x39\x48\x45\xeb\x69\xdf\x64\x18\x63\x94\x21\xd8\x29\x5a\x32\xde\x36\x5d\x43\xde\x7b" },   -- young Ryu (prologue)
  [10] = { 0x083861B0, "\x00\x00\x11\x47\xd0\x41\x7d\x1e\x40\x62\x4e\x41\x54\x4a\x0c\x11\x50\x11\x94\x09\xd8\x09\x2b\x16\xde\x2a\x1e\x43\x5e\x4b\xff\x7f" },   -- young Bow, same palette as Bow
}
local porCache = {}
local function portrait(id)
  local e = POR[id]
  if not e then return BLANK end
  if not porCache[id] then
    local ok, img = pcall(gfx.decode, { tiles = e[1] + SHIFT, palette = e[2], width = 32, height = 32 })
    porCache[id] = ok and img or BLANK
  end
  return porCache[id]
end
-- icons: 8x8 OBJ tiles; the menu copies a compact ROM sheet at 0x0837B570 into OBJ tiles 913.., 944.., 976.. (USA), one shared 16-colour palette (OBJ bank 8, built at run time, kept here).
-- id -> tile found by writing each id into a gear slot / spell list and reading the tile the menu drew (913 = plain bag icon).
local ICON_BASE, ICON_PAL = 0x0837B570, "\x00\x00\xde\x7b\x96\x5a\x98\x2e\xd2\x21\x1e\x00\xff\x23\x20\x71\xc0\x7e\x1f\x02\x80\x02\xe0\x0b\x0d\x15\x4a\x39\x5e\x2f\x84\x10"
local ITEM_TILE = {[63]=983,[64]=980,[65]=983,[66]=983,[67]=983,[68]=983,[69]=983,[70]=983,[71]=983,[72]=983,[73]=983,[74]=983,[75]=983,[76]=983,[77]=983,[78]=983,[80]=983,[92]=914,[93]=921,[94]=914,[95]=921,[96]=924,[97]=924,[98]=922,[99]=925,[100]=916,[101]=923,[102]=914,[103]=915,[104]=914,[105]=914,[106]=921,[107]=921,[108]=924,[109]=924,[110]=922,[111]=922,[112]=923,[113]=923,[114]=916,[115]=916,[116]=916,[117]=915,[118]=915,[119]=914,[120]=914,[121]=914,[122]=914,[123]=914,[124]=916,[125]=914,[126]=914,[127]=915,[128]=921,[129]=921,[130]=921,[131]=921,[132]=921,[133]=915,[134]=924,[135]=924,[136]=924,[137]=924,[138]=924,[139]=924,[140]=922,[141]=922,[142]=922,[143]=922,[144]=923,[145]=923,[146]=923,[147]=923,[148]=916,[149]=916,[150]=916,[151]=916,[152]=916,[153]=916,[154]=915,[155]=915,[156]=915,[157]=925,[158]=925,[159]=925,[160]=925,[161]=925,[162]=915,[163]=924,[164]=915,[165]=915,[166]=914,[167]=916,[168]=914,[169]=922,[170]=923,[171]=923,[172]=914,[173]=914,[174]=925,[175]=915,[176]=922,[177]=923,[178]=926,[179]=0,[180]=0,[181]=0,[182]=926,[183]=0,[184]=927,[185]=927,[186]=927,[187]=944,[188]=944,[189]=944,[190]=944,[191]=944,[192]=0,[193]=944,[194]=944,[195]=944,[196]=927,[197]=927,[198]=927,[199]=927,[200]=927,[201]=927,[202]=927,[203]=926,[204]=926,[205]=0,[206]=926,[207]=0,[208]=926,[209]=0,[210]=926,[211]=926,[212]=926,[213]=0,[214]=926,[215]=926,[216]=927,[217]=926,[218]=0,[219]=926,[220]=0,[221]=926,[222]=926,[223]=0,[224]=0,[225]=0,[226]=926,[227]=926,[228]=0,[229]=0,[230]=944,[231]=944,[232]=944,[233]=944,[234]=944,[235]=944,[236]=944,[237]=944,[238]=944,[239]=944,[240]=944,[241]=927,[242]=927,[243]=927,[244]=927,[245]=927,[246]=0,[247]=926,[248]=944,[249]=944,[250]=944,[251]=926,[252]=926,[253]=944}
local SPELL_TILE = {[1]=953,[2]=948,[3]=953,[4]=953,[5]=951,[6]=952,[7]=946,[10]=946,[11]=953,[12]=953,[13]=953,[14]=953,[15]=953,[17]=982,[18]=954,[19]=954,[20]=954,[21]=954,[22]=958,[23]=956,[24]=956,[25]=955,[26]=955,[27]=955,[28]=952,[29]=982,[30]=982,[31]=982,[32]=957,[33]=981,[34]=946,[35]=947,[36]=947,[37]=947,[38]=948,[39]=948,[40]=951,[41]=950,[42]=950,[43]=949,[45]=953,[46]=952,[47]=953,[48]=945,[49]=945,[50]=945,[51]=945,[52]=945,[53]=945,[54]=945,[55]=945,[56]=958,[57]=958,[58]=958,[59]=958,[60]=958,[61]=958,[62]=958,[63]=958,[64]=958,[65]=958,[66]=958,[67]=958,[68]=958,[69]=958,[70]=958,[71]=958,[72]=958,[73]=958,[74]=958,[75]=958,[76]=958,[77]=958,[78]=958,[79]=945}
local icoCache = {}
local function tileIcon(tile)
  if tile == 0 then return BLANK end
  if not icoCache[tile] then
    local ok, img = pcall(gfx.decode, { tiles = ICON_BASE + SHIFT + 32 * (tile <= 927 and tile - 913 or tile <= 959 and tile - 929 or tile - 945), palette = ICON_PAL, width = 8, height = 8 })
    icoCache[tile] = ok and img or BLANK
  end
  return icoCache[tile]
end
local function itemIcon(id) return tileIcon(ITEM_TILE[id] or 913) end
local function spellIcon(id) return tileIcon(SPELL_TILE[id] or 913) end
local SLOT = {
  { k = "wpn", tag = "WPN", icon = "i-sword" }, { k = "shd", tag = "SHD", icon = "i-shield" },
  { k = "arm", tag = "ARM", icon = "i-armor" }, { k = "hlm", tag = "HLM", icon = "i-helm" },
  { k = "etc1", tag = "ETC", icon = "i-shoe" }, { k = "etc2", tag = "ETC", icon = "i-ring" },
}
local function navIcons()
  return { party = portrait(0), status = tileIcon(914), items = tileIcon(913), spells = tileIcon(953), form = tileIcon(944) }
end

-- ---- party ----------------------------------------------------------------------------------------------------------------
local function rec(k)
  local b = REC + STRIDE * k
  local r = { base = b, id = u8(b + 2), lv = u8(b + 3), hp = u16(b + 4), maxHp = u16(b + 6), ap = u16(b + 8), maxAp = u16(b + 10) }
  r.name = text(b - 4, 4)
  return r
end

local function valid(r)
  return r.lv >= 1 and r.lv <= 99 and r.maxHp >= 1 and r.maxHp <= 9999 and r.hp <= r.maxHp and r.maxAp <= 9999 and r.ap <= r.maxAp
end

local function pct(a, b) return string.format("%d%%", b > 0 and math.floor(100 * a / b + 0.5) or 0) end

local function member(k, r, sel, swap)
  local base = REC + STRIDE * k
  return {
    slot = k, id = r.id, name = r.name, lv = r.lv, hp = r.hp, maxHp = r.maxHp, ap = r.ap, maxAp = r.maxAp,
    hpPct = pct(r.hp, r.maxHp), apPct = pct(r.ap, r.maxAp), exp = commas(u32(base + 0x2C)),
    por = portrait(r.id), low = r.hp > 0 and r.hp * 4 < r.maxHp, ko = r.hp == 0,
    sel = sel or false, swapSel = swap or false, pos = k + 1,
  }
end

local function cond(v)
  if v >= 0xC0 then return "EXCLNT" elseif v >= 0x80 then return "GOOD" elseif v >= 0x40 then return "OK" end
  return "POOR"
end

-- items the pack can use for the game: HP restored (-1 = all)
local USE = { [1] = 40, [2] = 100, [3] = -1 }

-- ---- alerts ---------------------------------------------------------------------------------------------------------------
local lastLv, lastHp, alert, alertTicks = nil, nil, nil, 0
local function watch(party)
  local lv, hp = {}, {}
  for _, p in ipairs(party) do lv[p.id], hp[p.id] = p.lv, p.hp end   -- by character, so an order swap is silent
  if lastLv then
    local n = 0
    for _, p in ipairs(party) do
      if lastLv[p.id] and p.lv == lastLv[p.id] + 1 then alert, alertTicks = p.name .. " reached Lv " .. p.lv, 28; n = n + 1
      elseif lastHp[p.id] and lastHp[p.id] > 0 and p.hp == 0 then alert, alertTicks = p.name .. " was knocked out", 28; n = n + 1 end
    end
    if n > 2 then alert = nil end
  end
  lastLv, lastHp = lv, hp
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update -----------------------------------------------------------------------------------------------------------------
local PAGES = { "party", "status", "items", "spells", "form", "settings" }
local function clamp(v, lo, hi) v = tonumber(v) or lo; if v < lo then return lo elseif v > hi then return hi end return v end

function update(ui)
  local r = { waiting = true, ready = false, ico = navIcons() }
  if not KNOWN then return r end
  local recs, party = {}, {}
  for k = 0, 3 do
    recs[k] = rec(k)
    if u8(ORDER + k) == recs[k].id and valid(recs[k]) then party[#party + 1] = k else break end
  end
  -- the title screen leaves the ROM's default roster in RAM (Ryu Lv 1, HP 20/24, no zenny); a real new game starts at 24/24
  if #party == 1 and recs[0].id == 0 and recs[0].lv == 1 and recs[0].hp == 20 and recs[0].maxHp == 24 and u32(ZENNY) == 0 then party = {} end
  if #party == 0 then
    lastLv = nil
    return r
  end
  r.waiting, r.ready = false, true
  local n = #party

  local who = clamp(ui.who, 0, n - 1)
  local plist = {}
  for _, k in ipairs(party) do plist[#plist + 1] = member(k, recs[k], k == who) end
  local swap = tonumber(ui.swap)
  local olist = {}
  for _, k in ipairs(party) do olist[#olist + 1] = member(k, recs[k], false, swap == k) end

  watch(plist)
  r.hasAlert, r.alertText = alert ~= nil, alert or ""

  r.zenny = commas(u32(ZENNY))
  r.partyN = n
  r.party, r.order = plist, olist
  r.solo, r.many, r.lead = n == 1, n > 1, plist[1]
  r.swap = (swap and swap >= 0 and swap < n) and tostring(swap) or ""
  local battle = inBattle()
  local page = ui.page or "party"
  for _, p in ipairs(PAGES) do r["nav_" .. p] = (p == page) end

  -- STATUS
  local s = recs[who]
  local b = s.base
  r.sel = member(who, s, true)
  r.prevWho, r.nextWho = (who + n - 1) % n, (who + 1) % n
  r.stats = {
    { l = "STRNGTH", v = u8(b + 0x0D) }, { l = "STAMINA", v = u8(b + 0x0E) }, { l = "AGILITY", v = u16(b + 0x10) },
    { l = "WISDOM", v = u8(b + 0x26) }, { l = "LUCK", v = u8(b + 0x27) },
  }
  r.derived = {
    { l = "OFFENSE", v = u16(b + 0x20) }, { l = "DEFENSE", v = u16(b + 0x22) }, { l = "VIGOR", v = u16(b + 0x24) },
    { l = "COND", v = cond(u8(b + 0x12)) },
  }
  local guts = u8(b + 0x29) >> 5
  r.drops = {}
  for i = 1, 7 do r.drops[i] = { src = (i <= guts) and "asset:ui/drop.png" or "asset:ui/drop-off.png" } end

  -- gear: six u16, low byte = item id. Read only: tapping a slot shows the ROM's description.
  local pick = ui.pick
  r.equip = {}
  r.picking = false
  for i, sl in ipairs(SLOT) do
    local id = u16(b + 0x14 + 2 * (i - 1)) & 0xFF
    local nm = id ~= 0 and itemName(id) or ""
    r.equip[i] = { k = sl.k, tag = sl.tag, name = nm ~= "" and nm or "- none -", icon = id ~= 0 and itemIcon(id) or BLANK,
                   empty = id == 0, sel = pick == sl.k }
    if pick == sl.k then
      r.picking = true
      r.pickTag = sl.tag
      r.pickName = nm ~= "" and nm or "Nothing worn"
      r.pickIcon = id ~= 0 and itemIcon(id) or BLANK
      r.pickDesc = id ~= 0 and itemDesc(id) or "Equip something from the game's EQIP menu."
    end
  end
  r.noPick = not r.picking

  -- ITEMS: bag stacks merged per item id
  local qty, order = {}, {}
  local used = 0
  for i = 0, BAGN - 1 do
    local id, q = u8(BAG + 2 * i), u8(BAG + 2 * i + 1)
    if id ~= 0 and q > 0 then
      used = used + 1
      if not qty[id] then qty[id] = 0; order[#order + 1] = id end
      qty[id] = qty[id] + q
    end
  end
  local want = tonumber(ui.item)
  if not (want and qty[want]) then want = order[1] end
  r.itemCount = string.format("%d / %d", used, BAGN)
  r.items = {}
  for _, id in ipairs(order) do
    r.items[#r.items + 1] = { key = id, name = itemName(id), qtyTxt = "x" .. qty[id], icon = itemIcon(id), sel = id == want }
  end
  r.selItem = want and { key = want, name = itemName(want), qty = qty[want], icon = itemIcon(want), desc = itemDesc(want) }
                or { key = 0, name = "", qty = 0, icon = BLANK, desc = "The bag is empty." }
  local heals = want ~= nil and USE[want] ~= nil
  r.useChip = battle and "IN BATTLE" or heals and "USE ON" or "USE IN GAME"
  r.targets = {}
  for i, p in ipairs(plist) do
    r.targets[i] = { slot = p.slot, por = p.por, hp = p.hp, low = p.low, ko = p.ko,
                     off = battle or not heals or p.ko or p.hp >= p.maxHp }
  end

  -- SPELLS of the selected member (the list is per character id)
  local list = SPELLS + 0x20 * s.id
  local spSel = tonumber(ui.spell) or -1
  r.spells = {}
  for i = 0, s.id <= 8 and 31 or -1 do   -- the table holds the 9 characters; the prologue children (9, 10) have none
    local id = u8(list + i)
    if id == 0 then break end
    local nm = spellName(id)
    if nm == "" then goto continue end
    local cost = spellCost(id)
    local all = dragon(id)
    r.spells[#r.spells + 1] = { k = i, name = nm, icon = spellIcon(id), apCost = all and "ALL" or cost,
                                cant = (all and s.ap == 0) or cost > s.ap, locked = false, sel = i == spSel, id = id }
    ::continue::
  end
  r.selAp = string.format("%d/%d", s.ap, s.maxAp)
  local cur = r.spells[spSel + 1]
  r.spInfo = cur and { name = cur.name, icon = cur.icon, apCost = cur.apCost, desc = spellDesc(cur.id) }
      or { name = "", icon = BLANK, apCost = "-", desc = #r.spells == 0 and "No spells yet." or "Tap a spell." }

  -- FORM: the formation byte and the marching order
  local mode = u8(MODE)
  r.modes = {}
  for k, nm in ipairs({ "NORMAL", "SCRAMBLE", "DEFENSE", "PARALLEL" }) do
    r.modes[k] = { k = k - 1, name = nm, on = mode == k - 1 and "ON" or "", sel = mode == k - 1 }
  end
  r.modeDesc = battle and "In battle. Change the formation and order after the fight."
      or "Tap a mode to switch. Field sprites update after the game menu."
  return r
end

-- ---- taps that change the game (memory-write) -------------------------------------------------------------------------------
-- Each write copies what the game's own menu does (NOTES.md "Writes"). None of them runs during a battle: the game keeps its
-- own copy of HP there and the change would be lost.
actions = {}

function actions.use(key, slot)
  key, slot = tonumber(key), tonumber(slot)
  local heal = USE[key or -1]
  if inBattle() or not heal or not slot or slot < 0 or slot > 3 or u8(ORDER + slot) == 0xFF then return end
  local r = rec(slot)
  if not valid(r) or r.hp == 0 or r.hp >= r.maxHp then return end
  local at                                -- the last (highest) stack of that item
  for i = 0, BAGN - 1 do
    if u8(BAG + 2 * i) == key and u8(BAG + 2 * i + 1) > 0 then at = i end
  end
  if not at then return end
  local v = heal < 0 and r.maxHp or math.min(r.maxHp, r.hp + heal)
  mem.write8(r.base + 4, v & 0xFF); mem.write8(r.base + 5, v >> 8)
  local q = u8(BAG + 2 * at + 1)
  mem.write8(BAG + 2 * at + 1, q - 1)
  if q == 1 then mem.write8(BAG + 2 * at, 0) end   -- the game leaves the slot empty, it doesn't close the gap
end

function actions.setFormation(k)
  k = tonumber(k)
  if inBattle() or not k or k < 0 or k > 3 or k % 1 ~= 0 then return end
  mem.write8(MODE, k)
end

-- first tap picks a member, the second swaps the two (same member again = cancel)
local function inParty(k) return k and k >= 0 and k <= 3 and k % 1 == 0 and u8(ORDER + k) == u8(REC + STRIDE * k + 2) and valid(rec(k)) end

function actions.pickOrder(slot, first)
  slot, first = tonumber(slot), tonumber(first)
  if inBattle() or not inParty(slot) then return { set = { swap = "" } } end
  if not inParty(first) then return { set = { swap = tostring(slot) } } end
  if first == slot then return { set = { swap = "" } } end
  local a, b = REC - 4 + STRIDE * first, REC - 4 + STRIDE * slot
  local ra, rb = {}, {}
  for i = 0, STRIDE - 1 do ra[i], rb[i] = u8(a + i), u8(b + i) end
  local order = { { ORDER + first, u8(ORDER + slot) }, { ORDER + slot, u8(ORDER + first) },
                  { ORDER2 + first, u8(ORDER2 + slot) }, { ORDER2 + slot, u8(ORDER2 + first) } }
  for i = 0, STRIDE - 1 do mem.write8(a + i, rb[i]); mem.write8(b + i, ra[i]) end
  for _, w in ipairs(order) do mem.write8(w[1], w[2]) end
  return { set = { swap = "" } }
end

function probe()
  if not KNOWN then
    return false, "The pack's addresses are only mapped for Breath of Fire II (USA and Europe). This ROM is " .. tostring(CODE) .. "."
  end
  if itemName(2) ~= "HelpBL" or spellName(32) ~= "TimeWarp" then
    return false, "This copy of Breath of Fire II isn't one the pack was made for."
  end
  return true
end
