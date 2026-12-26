-- Tales of Phantasia (GBA, USA / Australia AN8E) companion. The party and bag live in the game's save mirror in IWRAM
-- (a copy of the save file, see NOTES.md). Item names and the four party sprites are read from the player's own ROM.

local GAMES = { AN8E = true }

local REC0, STRIDE, RECS = 0x03000A6C, 0xA4, 7     -- record k: name at REC0 + k * STRIDE; every field below is relative to the name
local BAG = 0x03000F9C                              -- 4-bit counts, item index k at nibble k - 1 (up to 15 of each)
local PARTY = 0x03000F80                         -- u16 x 4: the party in the game's order, record number + 1, 0 = empty slot
local COOK = 0x03001638                          -- recipe flags, bit r of byte r // 8 = recipe r known (25 recipes)
local MSGSPD, FRAME, WINCOL = 0x03001654, 0x03001678, 0x03001668 -- Custom: message speed 1..5, window frame 0 / 1, window colour R G B (0..31)
local STRAT_AT = 0x0824C5D3                      -- ROM: the 12 strategy names in a row
local SKILL_OFFS = 0x0824D31C                    -- ROM: 113 u16 text offsets (skill id = table index), the text after them
local COOK_AT = 0x0825716E                       -- ROM: the 25 recipe names in a row
local SKILLS_N, COOK_N = 112, 25
local ORDER = 0x0300109C                            -- u16 x 402: item index - 1 in the order the bag got them (the game's list order)
local ITEMS_N = 402
local ITEM_OFFS, ITEM_TEXT = 0x0825726A, 0x08257590 -- ROM: 403 u16 text offsets (item index = table index), the text after them

-- party sprites: LZ77 tile block in the ROM, first tile of the 16 x 32 standing frame, palette bank, canvas
local SPRITES = {
  Cress = { block = 0x083B6724, tile = 8,  pal = 0x0823DA30, w = 16 },
  Mint  = { block = 0x083BCE14, tile = 8,  pal = 0x0823DB70, w = 16 },
  Arche = { block = 0x083B0C94, tile = 16, pal = 0x0823D8B0, w = 32 },
  Claus = { block = 0x083B95B0, tile = 8,  pal = 0x0823DAD0, w = 16 },
  Chester = { block = 0x083B394C, tile = 8, pal = 0x0823D990, w = 16 },
  Suzu  = { block = 0x083BFF24, tile = 8,  pal = 0x0823DC70, w = 16 },
  Rhea  = { block = 0x083DC88C, tile = 8,  pal = 0x083A72AE, w = 16 },
}
local SLOTS = { "Wpn", "Body", "Shld", "Head", "Arm", "Acc1", "Acc2" }
local EQL = {   -- item ids the game offers per character record (0..5) and slot (Wpn, Body, Shld, Head, Arm, Acc), in its own order
  [0] = { "187,196,186,203,185,252,184,188,189,195,182,181,180,207,183,205,194,178,179,175,176,202,174,193,173,197,172,177,206,171,192,204,201,170,200,191,169,199,167,198,168,166,165,163,164,162", "264,263,262,261,260,259,258,270,257,256,255,254,253", "285,284,283,282,281,280,279,278,277,276", "293,294,292,291,290,289,288,287", "313,312,311,310,309,308,307", "328,340,339,341,342,338,337,319,320,321,322,323,324,325,326,327,331,332,333,334,336,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,380,381,383,384,385,386,387" },  -- Cress
  [1] = { "228,227,226,225,224,223,222,221", "269,268,270,267,266,265", "286", "299,298,297,296,295", "316,318,315", "328,340,382,330,329,339,341,342,338,337,319,320,321,322,323,324,325,326,327,332,334,335,336,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,379,380,381,384,385,386,387" },  -- Mint
  [2] = { "245,244,243,242,241,246,240", "269,271,270,267,266,265", "286", "306,305,304,303,302", "316,317,315", "328,340,330,329,339,341,342,338,337,319,320,321,322,323,324,325,326,327,332,334,335,336,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,379,380,381,384,385,386,387" },  -- Arche
  [3] = { "230,239,238,237,236,235,234,233,232,231,229", "269,262,268,270,267,266,265,253", "286", "299,298,297,296,295", "", "328,340,351,349,339,341,342,338,337,319,320,321,322,323,324,325,326,327,331,332,333,334,336,343,344,345,346,347,348,350,352,353,354,355,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,379,380,381,384,385,386,387" },  -- Claus
  [4] = { "220,219,218,217,216,212,213,214,215,211,210,209,208", "263,262,261,260,259,270,257,256,255,254,253", "286", "299,298,297,296,295", "312,311,310,309,308,307", "328,340,339,341,342,338,337,319,320,321,322,323,324,325,326,327,331,332,333,334,336,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,380,381,383,384,385,386,387" },  -- Chester
  [5] = { "251,250,249,248,247", "275,274,273,272", "286", "301,300", "316,314,315", "328,340,330,329,339,341,342,338,337,319,320,321,322,323,324,325,326,327,331,332,334,335,336,356,357,358,359,360,361,362,363,365,366,367,368,369,370,371,372,373,374,375,376,377,378,380,381,383,384,385,386,387" },  -- Suzu
}
local VISIBLE = 6
local SK_VISIBLE, CK_VISIBLE, EQ_VISIBLE = 5, 7, 7
-- strategy lists: names are 1-based into the ROM row; the byte at record + 0x40 is the position in the character's list
local STRAT_LISTS = {
  Mint = { 6, 7, 8, 9, 5 },
  Arche = { 10, 11, 12, 9, 5 }, Claus = { 10, 11, 12, 9, 5 },
}
local STRAT_DEFAULT = { 1, 2, 3, 4, 5 }
local AP = 2.168

local view = { who = 1, itemSel = nil, itemTop = 0, msg = "", skTop = 0, skSel = 1, ckTop = 0, ckSel = 1, eqSlot = nil, eqTop = 0 }
local prev = nil
local msgAt, ticks = 0, 0
local names = {}
actions = actions or {}

local function say(s) view.msg = s; msgAt = ticks end

local function itemName(idx)
  if idx < 1 or idx > ITEMS_N then return "" end
  if names[idx] then return names[idx] end
  local off = mem.u16(ITEM_OFFS + idx * 2)
  local s = mem.read(ITEM_TEXT + off, 24):match("^[^%z]*") or ""
  s = s:gsub("[^\32-\126]", "")
  names[idx] = s
  return s
end

local function count(idx)
  local b = mem.u8(BAG + (idx - 1) // 2)
  if (idx - 1) % 2 == 0 then return b & 15 end
  return b >> 4
end

local function setCount(idx, q)
  local at = BAG + (idx - 1) // 2
  local b = mem.u8(at)
  if (idx - 1) % 2 == 0 then b = (b & 0xF0) | q else b = (b & 0x0F) | (q << 4) end
  return mem.write8(at, b)
end
-- the game keeps the bag's items in the order they were got: a u16 list (item index - 1), zero ends it
local function orderRead()
  local out = {}
  for i = 0, ITEMS_N - 1 do
    local v = mem.u16(ORDER + i * 2)
    if v == 0 then break end
    out[#out + 1] = v
  end
  return out
end
local function orderWrite(list, from)
  for i = from, #list + 1 do mem.write16(ORDER + (i - 1) * 2, list[i] or 0) end
end
local function orderRemove(id)
  local l = orderRead()
  for i, v in ipairs(l) do
    if v == id then table.remove(l, i); orderWrite(l, i); return end
  end
end
local function orderAdd(id)
  local l = orderRead()
  for _, v in ipairs(l) do if v == id then return end end
  l[#l + 1] = id
  orderWrite(l, #l)
end

-- the party, in the game's order: a name, a level, a max HP that make sense
local function roster()
  local out = {}
  for slot = 0, 3 do
    local k = mem.u16(PARTY + slot * 2) - 1
    if k >= 0 and k < RECS then
      local n = REC0 + k * STRIDE
      local name = mem.read(n, 8):match("^%a[%w%.']*") or ""
      local lv, maxHp = mem.u8(n - 0x0A), mem.u16(n + 0x0A)
      if #name >= 3 and lv >= 1 and lv <= 99 and maxHp >= 1 and maxHp <= 9999 then
        out[#out + 1] = { k = k, n = n, name = name, lv = lv, slot = slot }
      end
    end
  end
  return out
end

local strats, dishes = nil, nil
local function rowOfNames(at, want)
  local blob = mem.read(at, 64) .. mem.read(at + 64, 64) .. mem.read(at + 128, 64)
  local out = {}
  for w in blob:gmatch("([^%z]+)") do
    out[#out + 1] = (w:gsub("[^\32-\126]", ""))
    if #out == want then break end
  end
  return out
end
local function stratName(i) strats = strats or rowOfNames(STRAT_AT, 12); return strats[i] or "?" end
local function stratList(c) return STRAT_LISTS[c.name] or STRAT_DEFAULT end
local function dishName(i) dishes = dishes or rowOfNames(COOK_AT, COOK_N); return dishes[i] or "" end
local function dishKnown(i) return (mem.u8(COOK + (i - 1) // 8) >> ((i - 1) % 8)) & 1 == 1 end

local skillNames = {}
local function skillName(id)
  if id < 1 or id > SKILLS_N then return "" end
  if skillNames[id] then return skillNames[id] end
  local off = mem.u16(SKILL_OFFS + id * 2)
  local s = mem.read(SKILL_OFFS + (SKILLS_N + 1) * 2 + off, 28):match("^[^%z]*") or ""
  s = s:gsub("[^\32-\126]", "")
  skillNames[id] = s
  return s
end
-- the skills a character has learned, in the game's list order (a sparse byte array of skill ids)
local function skillsOf(c)
  local out = {}
  for i = 0, 35 do
    local id = mem.u8(c.n + 0x44 + i)
    if id >= 1 and id <= SKILLS_N then out[#out + 1] = id end
  end
  return out
end

local tiles, tick = {}, {}
local function sprite(name)
  local s = SPRITES[name]
  if not s then return "asset:ui/nosprite.png" end
  if tick[name] then return tick[name] end      -- once per update: the same picture is asked for on several pages
  tiles[name] = tiles[name] or lz77(s.block)    -- the 4 KB block is unpacked once per session
  local ok, img = pcall(gfx.sprite, {
    tiles = tiles[name], palette = s.pal, width = 32, height = 32,
    parts = { { x = (32 - s.w) // 2, y = 0, w = s.w, h = 32, tile = s.tile, bank = 0 } },
  })
  tick[name] = (ok and img) or "asset:ui/nosprite.png"
  return tick[name]
end

function actions.pickChar(i) view.who = tonumber(i); view.eqTop = 0 end
function actions.nextChar() view.who = view.who + 1; view.eqTop = 0 end
function actions.pickItem(i) view.itemSel = tonumber(i) end
function actions.scrollItems(d) view.itemTop = math.max(0, view.itemTop + d * 2) end

function actions.scrollSkills(d) view.skTop = math.max(0, view.skTop + d) end
function actions.pickSkill(i) view.skSel = tonumber(i) end
function actions.scrollCook(d) view.ckTop = math.max(0, view.ckTop + d) end
function actions.pickDish(i) view.ckSel = tonumber(i) end

local function current()
  local list = roster()
  return list[view.who] or list[1]
end

function actions.setStrat(i)
  local c = current()
  if not c then return end
  if not mem.write8(c.n + 0x40, tonumber(i) - 1) then return say("Allow GAME CHANGES in OPTIONS first.") end
  say(c.name .. ": " .. stratName(stratList(c)[tonumber(i)]))
end

function actions.setMsgSpeed(v)
  if not mem.write8(MSGSPD, tonumber(v)) then return say("Allow GAME CHANGES in OPTIONS first.") end
  say("Message speed " .. v)
end

function actions.setFrame(v)
  if not mem.write8(FRAME, tonumber(v)) then return say("Allow GAME CHANGES in OPTIONS first.") end
  say(tonumber(v) == 0 and "Window frame A" or "Window frame B")
end

function actions.winColor(ch, d)
  local at = WINCOL + tonumber(ch)
  local v = math.max(0, math.min(31, mem.u8(at) + tonumber(d)))
  if not mem.write8(at, v) then return say("Allow GAME CHANGES in OPTIONS first.") end
end

function actions.allRecipes()
  for i, b in ipairs({ 0xFF, 0xFF, 0xFF, 0x01 }) do
    if not mem.write8(COOK + i - 1, b) then return say("Allow GAME CHANGES in OPTIONS first.") end
  end
  say("All recipes learned.")
end

-- The game recomputes SLA / THR / DEF / ACC / EVA (N+0x26..0x2E) only when it equips something itself. Each item is a
-- 32-byte ROM record (id * 32 from ITEM_REC): +12 / +14 u16 slash / thrust attack, +16 DEF, +20 EVA, +21 ACC.
-- Checked against all 7 records of five dumps, incl. states the game equipped itself.
local ITEM_REC = 0x08000000 + 0x2078B8
local function recompute(n)
  local str, size, agi = mem.u16(n + 0x14), mem.u16(n + 0x18), mem.u16(n + 0x1C)
  local sla, thr, def, acc, eva = 0, 0, size, agi + 100, agi + 30
  for slot = 1, 7 do
    local id = mem.u16(n + 0x30 + (slot - 1) * 2)
    if id > 0 then
      local r = ITEM_REC + id * 32
      if slot == 1 then sla, thr = str + mem.u16(r + 12), str + mem.u16(r + 14) else def = def + mem.u8(r + 16) end
      acc, eva = acc + mem.u8(r + 21), eva + mem.u8(r + 20)
    end
  end
  if mem.u16(n + 0x30) == 0 then sla, thr = str, str end
  local function cap(v) return math.min(v, 9999) end
  mem.write16(n + 0x26, cap(sla)); mem.write16(n + 0x28, cap(thr)); mem.write16(n + 0x2A, cap(def))
  mem.write16(n + 0x2C, cap(acc)); mem.write16(n + 0x2E, cap(eva))
end

-- EQUIP pick list: what the game offers this character in this slot, from what the bag holds, in the game's own order
local function pickList(c, slot)
  local out = {}
  local row = EQL[c.k]
  local str = row and row[math.min(slot, 6)]
  if not str then return out end
  for w in str:gmatch("%d+") do
    local id = tonumber(w)
    if count(id + 1) > 0 then out[#out + 1] = id end
  end
  return out
end
function actions.pickSlot(k) view.eqSlot = tonumber(k); view.eqTop = 0 end
function actions.closePick() view.eqSlot = nil; view.eqTop = 0 end
function actions.scrollEq(d) view.eqTop = math.max(0, view.eqTop + d) end
function actions.equipPick(n)
  local list0 = roster()
  local c = #list0 > 0 and list0[(view.who - 1) % #list0 + 1]
  local slot = view.eqSlot
  if not c or not slot then return end
  n = tonumber(n)
  local cur = mem.u16(c.n + 0x30 + (slot - 1) * 2)
  local list = pickList(c, slot)
  local first = cur > 0 and 1 or 0        -- row 1 is "Remove" while the slot is filled
  local id = 0
  if n > first then id = list[n - first] end
  if not id then return end
  if id == cur then return end
  if cur > 0 and count(cur + 1) >= 15 then return say("The bag already holds 15 of that.") end
  if not mem.write16(c.n + 0x30 + (slot - 1) * 2, id) then return say("Allow GAME CHANGES in OPTIONS first.") end
  if id > 0 then
    local q = count(id + 1) - 1
    setCount(id + 1, q)
    if q == 0 then orderRemove(id) end
  end
  if cur > 0 then
    local q = count(cur + 1)
    setCount(cur + 1, q + 1)
    if q == 0 then orderAdd(cur) end
  end
  recompute(c.n)
  say(id > 0 and (c.name .. ": " .. itemName(id + 1)) or (c.name .. ": " .. SLOTS[slot] .. " removed"))
end

function actions.healParty()
  local list = roster()
  if #list == 0 then return say("No party yet.") end
  for _, c in ipairs(list) do
    local ok = mem.write16(c.n + 0x0C, mem.u16(c.n + 0x0A))
    if not ok then return say("Allow GAME CHANGES in OPTIONS first.") end
    mem.write16(c.n + 0x12, mem.u16(c.n + 0x10))
  end
  say("Party healed.")
end

local function num(v) return tostring(v) end

function update(ui)
  ticks = ticks + 1
  tick = {}
  ui = ui or {}
  if ui.eqPick then view.eqSlot = tonumber(ui.eqPick) end   -- preview kit: open a pick list without a tap
  if not GAMES[mem.read(0x080000AC, 4)] then return { ready = false, waiting = true } end
  local list = roster()
  if #list == 0 then return { ready = false, waiting = true } end
  if view.msg ~= "" and ticks - msgAt > 20 then view.msg = "" end
  if view.who > #list or view.who < 1 then view.who = 1 end

  local page = ui.page or "party"
  local out = {
    ready = true, waiting = false, msg = view.msg,
    onParty = page ~= "status" and page ~= "equip" and page ~= "items" and page ~= "options",
    onStatus = page == "status", onEquip = page == "equip", onItems = page == "items", onOptions = page == "options",
  }

  -- PARTY: the first four, as the game's field menu shows them
  local rows = {}
  for i = 1, math.min(4, #list) do
    local c = list[i]
    local n = c.n
    rows[i] = {
      n = i, name = c.name, lv = num(c.lv), hp = num(mem.u16(n + 0x0C)), maxHp = "/" .. mem.u16(n + 0x0A),
      tp = num(mem.u16(n + 0x12)), maxTp = "/" .. mem.u16(n + 0x10), next = num(mem.u32(n - 4)),
      sprite = sprite(c.name), sel = view.who == i,
    }
  end
  out.party = rows

  -- roster column of EQUIP
  local rr = {}
  for i, c in ipairs(list) do rr[i] = { n = i, name = c.name, sel = view.who == i } end
  out.roster = rr

  -- the chosen character, for STATUS and EQUIP
  local c = list[view.who]
  local n = c.n
  out.sName = c.name
  out.sLv = num(c.lv)
  out.sHp = mem.u16(n + 0x0C) .. "/" .. mem.u16(n + 0x0A)
  out.sTp = mem.u16(n + 0x12) .. "/" .. mem.u16(n + 0x10)
  out.sExp = num(mem.u32(n - 8))
  out.sNext = num(mem.u32(n - 4))
  out.sStr, out.sSze, out.sAgi, out.sLck = num(mem.u16(n + 0x14)), num(mem.u16(n + 0x18)), num(mem.u16(n + 0x1C)), num(mem.u16(n + 0x22))
  local melee = c.name == "Cress"
  out.sAtkLabel = melee and "SLA" or "ATT"
  out.sAtk = num(mem.u16(n + 0x26))
  out.hasThr = melee
  out.sThr = melee and num(mem.u16(n + 0x28)) or ""
  out.sDef, out.sAcc, out.sEva = num(mem.u16(n + 0x2A)), num(mem.u16(n + 0x2C)), num(mem.u16(n + 0x2E))
  out.sSprite = sprite(c.name)
  for k = 1, 7 do
    local v = mem.u16(n + 0x30 + (k - 1) * 2)
    out["eq" .. k] = v > 0 and itemName(v + 1) or ""
  end

  -- EQUIP: the slot being filled, and what the game would offer for it
  out.picking, out.notPicking = view.eqSlot ~= nil, view.eqSlot == nil
  out.eqUp, out.eqDown = false, false
  if view.eqSlot then
    local slot = view.eqSlot
    local cur = mem.u16(n + 0x30 + (slot - 1) * 2)
    local pl = pickList(c, slot)
    local prow = {}
    if cur > 0 then prow[1] = { name = "- Remove -", count = "" } end
    for i, id in ipairs(pl) do prow[#prow + 1] = { name = itemName(id + 1), count = num(count(id + 1)) } end
    view.eqTop = math.max(0, math.min(view.eqTop, #prow - EQ_VISIBLE))
    local rows = {}
    for i = 1, EQ_VISIBLE do
      local r = prow[view.eqTop + i]
      if r then rows[i] = { n = view.eqTop + i, name = r.name, count = r.count, rm = r.count == "" } end
    end
    out.eqRows = rows
    out.eqUp, out.eqDown = view.eqTop > 0, view.eqTop + EQ_VISIBLE < #prow
    out.eqTitle = SLOTS[slot] .. "  " .. #pl
  end

  -- ITEMS: everything the bag holds, in the order the game lists it
  local items, seen = {}, {}
  local function add(idx)
    if idx < 1 or idx > ITEMS_N or seen[idx] then return end
    local q = count(idx)
    if q > 0 then
      local nm = itemName(idx)
      if nm ~= "" and nm:sub(1, 2) ~= "? " then seen[idx] = true; items[#items + 1] = { idx = idx, q = q } end
    end
  end
  for i = 0, ITEMS_N - 1 do add(mem.u16(ORDER + i * 2) + 1) end   -- the game's own order (newest last)
  for idx = 1, ITEMS_N do add(idx) end                              -- anything the order list misses
  view.itemTop = math.min(view.itemTop, math.max(0, #items - VISIBLE))
  if view.itemSel and view.itemSel > #items then view.itemSel = nil end
  if not view.itemSel and #items > 0 then view.itemSel = 1 end
  local irows = {}
  for i = 1, VISIBLE do
    local it = items[view.itemTop + i]
    if it then irows[i] = { n = view.itemTop + i, name = itemName(it.idx), count = num(it.q), sel = view.itemSel == view.itemTop + i } end
  end
  out.itemRows = irows
  out.itemTotal = #items .. "/" .. ITEMS_N
  local curItem = view.itemSel and items[view.itemSel]
  out.itemTitle = curItem and itemName(curItem.idx) or "No items yet"
  out.itemNote = curItem and string.format("No. %d     x%d", curItem.idx, curItem.q) or ""

  -- SKILL: what the chosen character has learned (a sub-page of the field menu), with the four shortcut slots
  local skills = skillsOf(c)
  view.skTop = math.max(0, math.min(view.skTop, #skills - SK_VISIBLE))
  if view.skSel > #skills then view.skSel = 1 end
  local sc = {}
  for i = 0, 3 do sc[mem.u8(n + 0x68 + i)] = i + 1 end
  local srows = {}
  for i = 1, SK_VISIBLE do
    local id = skills[view.skTop + i]
    if id then
      srows[i] = { n = view.skTop + i, name = skillName(id), tag = sc[id] and ("SC" .. sc[id]) or "", sel = view.skSel == view.skTop + i }
    end
  end
  out.skRows = srows
  out.skCount = #skills .. " skills"
  out.skUp, out.skDown = view.skTop > 0, view.skTop + SK_VISIBLE < #skills

  -- STRAT: each character's strategy, and the options of the chosen one
  local lst = stratList(c)
  local cur = mem.u8(n + 0x40) + 1
  for i = 1, 5 do
    out["so" .. i] = stratName(lst[i])
    out["so" .. i .. "on"] = cur == i
  end
  for i = 1, 4 do
    local m = list[i]
    out["st" .. i .. "on"] = m ~= nil
    if m then
      local pos = mem.u8(m.n + 0x40) + 1
      out["st" .. i .. "name"] = m.name
      out["st" .. i .. "mode"] = stratName(stratList(m)[pos] or 0)
      out["st" .. i .. "spr"] = sprite(m.name)
    end
  end

  -- FORM: where each party member stands (the byte at record + 0x41 is the x position)
  for i = 1, 4 do
    local m = list[i]
    out["f" .. i .. "on"] = m ~= nil
    if m then
      local x = mem.u8(m.n + 0x41) + 26 - 16
      out["f" .. i .. "x"] = string.format("%.2fpx", (4 + x) * AP)
      out["f" .. i .. "spr"] = sprite(m.name)
      out["f" .. i .. "lv"] = num(m.lv)
      out["f" .. i .. "hp"] = num(mem.u16(m.n + 0x0C))
      out["f" .. i .. "tp"] = num(mem.u16(m.n + 0x12))
    end
  end

  -- COOKING: the 25 recipes, the ones not cooked yet as ????????
  local known = 0
  for i = 1, COOK_N do if dishKnown(i) then known = known + 1 end end
  view.ckTop = math.max(0, math.min(view.ckTop, COOK_N - CK_VISIBLE))
  local crows = {}
  for i = 1, CK_VISIBLE do
    local r = view.ckTop + i
    crows[i] = { n = r, name = dishKnown(r) and dishName(r) or "????????", sel = view.ckSel == r }
  end
  out.ckRows = crows
  out.ckCount = view.ckSel .. "/" .. COOK_N
  out.ckKnown = known .. " cooked"
  out.ckUp, out.ckDown = view.ckTop > 0, view.ckTop + CK_VISIBLE < COOK_N

  -- CUSTOM: message speed, window frame and colour
  local ms = mem.u8(MSGSPD)
  for i = 1, 5 do out["ms" .. i] = ms == i end
  local fr = mem.u8(FRAME)
  out.frA, out.frB = fr == 0, fr == 1
  local rgb = {}
  for i = 0, 2 do rgb[i] = math.min(31, mem.u8(WINCOL + i)) end
  out.wcR, out.wcG, out.wcB = num(rgb[0]), num(rgb[1]), num(rgb[2])
  out.wcHex = string.format("#%02x%02x%02x", rgb[0] * 255 // 31, rgb[1] * 255 // 31, rgb[2] * 255 // 31)

  -- live alerts: a level, a new skill, a new dish (small steps only, a loaded save is a big jump)
  local now = { dishes = known, skills = {}, lv = {} }
  for _, m in ipairs(list) do now.lv[m.name] = m.lv; now.skills[m.name] = #skillsOf(m) end
  if prev then
    for _, m in ipairs(list) do
      local dl = m.lv - (prev.lv[m.name] or m.lv)
      local ds = #skillsOf(m) - (prev.skills[m.name] or #skillsOf(m))
      if dl >= 1 and dl <= 2 then say(m.name .. " reached LV " .. m.lv .. "!")
      elseif ds >= 1 and ds <= 2 then say(m.name .. " learned a skill!") end
    end
    local dd = known - prev.dishes
    if dd >= 1 and dd <= 2 then say("New recipe!") end
  end
  prev = now

  out.region = "USA / AUSTRALIA"
  return out
end

function probe()
  if not GAMES[game.code] then
    return false, "This pack reads Tales of Phantasia (USA / Australia). This ROM is " .. game.code .. "."
  end
  if mem.read(0x0825118D, 5) ~= "Cress" then
    return false, "This copy of Tales of Phantasia is not the one the pack was made for."
  end
  return true
end
