-- Mario & Luigi: Superstar Saga (USA A88E, Europe A88P) companion.
-- Addresses found with a headless mGBA run on the real ROM and a save at Bowser's Castle; see NOTES.md.

-- Europe (A88P, En/Fr/De/Es/It): same RAM; the item / bean name tables and EXP tables sit 0x1994 further on, the
-- enemy table 0x19D0 (English names; found by their strings and bytes, 2026-11-30).
local GAMES  = { A88E = true, A88P = true }
local EU     = mem.read(0x080000AC, 4) == "A88P"
local SCREENS = pack.require("screens")   -- the pages, drawn from the ROM's own menu graphics
local ROWS   = SCREENS.ROWS
local DEBUG  = false       -- true logs the foe ids and the item uses (adb logcat -s GBADuoPack)
local MARIO  = 0x02004840      -- live stat block, Luigi's is 0x3C bytes later
local STRIDE = 0x3C
local COINS  = 0x020048E0
local ITEMS  = 0x020048E2      -- one quantity byte per item, in the menu's order
local BEANS  = 0x02004902      -- Woo, Hoo, Chuckle, Hee
local TIME   = 0x03000370      -- play time in frames (60 per second)
local ITAB   = EU and 0x083BD188 or 0x083BB7F4      -- item name / description pointers, 8 bytes each (ROM order)
local BTAB   = EU and 0x083BE668 or 0x083BCCD4      -- bean name / description pointers
-- level thresholds: 12-byte entries, the EXP in the first four bytes; Mario's table starts at level 2, Luigi's at level 1
local EXPT   = EU and { [0] = { 0x083BC846, 1 }, [1] = { 0x083BCCDE, 0 } } or { [0] = { 0x083BAEB2, 1 }, [1] = { 0x083BB34A, 0 } }

local ORDER = { "Mushrooms", "Super Mushrooms", "Ultra Mushrooms", "Max Mushrooms", "Nuts", "Super Nuts", "Ultra Nuts", "Max Nuts",
  "Syrup", "Super Syrup", "Ultra Syrup", "Max Syrup", "1-Up Mushrooms", "1-Up Supers", "Golden Mushrooms", "Refreshing Herbs",
  "Red Peppers", "Green Peppers", "Woohoo Blend", "Hoohoo Blend", "Chuckle Blend", "Teehee Blend", "Hoolumbian", "Chuckoccino",
  "Teeheespresso" }
local BEAN_NAMES = { "Woo Beans", "Hoo Beans", "Chuckle Beans", "Hee Beans" }

-- the little icon in front of each item row (an offset into the menu's sprite block); the Starbeans drinks have none
local ITEM_ICON = {}
for i, n in ipairs({ 4, 4, 4, 2, 1, 1, 1, 1 }) do
  local offset = 0x3580 + 0x20 * (i - 1)
  for _ = 1, n do ITEM_ICON[#ITEM_ICON + 1] = offset end
end

-- Gear the brothers wear: a byte each for badge, pants and accessory, 0xFF when nothing is worn. The names and
-- descriptions come from the ROM's own tables (8 bytes an entry); [row] turns the game's id into the table's row.
local GEAR = {
  { key = "pants", at = 0x4A, table = EU and 0x083BF548 or 0x083BDBB4,
    row = { 0,1,2,3,41,15,42,5,43,6,7,8,9,10,11,12,13,14,16,17,18,4,19,20,21,22,23,44,45,24,25,26,27,28,29,30,31,32,33,34,
      35,36,37,38,39,40 } },
  { key = "badge", at = 0x49, table = EU and 0x083BE788 or 0x083BCDF4,
    row = { 0,40,1,41,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,
      38,39,42,43 } },
  { key = "acc", at = 0x4B, table = EU and 0x083C03A8 or 0x083BEA14, row = { 0,2,6,1,4,5,3 } },
}

local cache = {}
local function str(p)
  if p < 0x08000000 or p >= 0x0A000000 then return "" end
  local s = cache[p]
  if s then return s end
  local t = {}
  for i = 0, 80 do
    local b = mem.u8(p + i)
    if b == 0 then break end
    t[#t + 1] = (b >= 32 and b < 127) and string.char(b) or " "
  end
  s = table.concat(t); cache[p] = s; return s
end

-- descriptions by item name, read once from the ROM table (names there are in their own order)
local desc
local function describe(name)
  if not desc then
    desc = {}
    for i = 0, 24 do desc[str(mem.u32(ITAB + 8 * i))] = str(mem.u32(ITAB + 8 * i + 4)) end
  end
  return desc[name] or ""
end

local function u16(a) return mem.u16(a) end
-- the level tables are not 4-byte aligned (0x...2); the device's mem.u32 reads the aligned word there, so read bytes
local function u32b(a) return mem.u8(a) | (mem.u8(a + 1) << 8) | (mem.u8(a + 2) << 16) | (mem.u8(a + 3) << 24) end
local function levelOf(who, exp)
  local base, shift = EXPT[who][1], EXPT[who][2]
  local count, nextAt = 0, 0
  for k = 0, 98 do
    local t = u32b(base + 12 * k)
    if t <= exp and (k == 0 or t > u32b(base + 12 * (k - 1)) or t == 0) then count = count + 1
    else nextAt = t; break end
  end
  return count + shift, nextAt
end

local function bro(who, name)
  local a = MARIO + STRIDE * who
  local exp = mem.u32(a + 0x1C) & 0xFFFFFF
  local lv, nextAt = levelOf(who, exp)
  local hp, maxHp, bp, maxBp = u16(a + 0x26), u16(a + 0x2A), u16(a + 0x2C), u16(a + 0x30)
  return {
    name = name, level = lv, hp = hp, maxHp = maxHp, bp = bp, maxBp = maxBp,
    hpPct = (maxHp > 0) and math.min(1, hp / maxHp) or 0, bpPct = (maxBp > 0) and math.min(1, bp / maxBp) or 0,
    pow = u16(a + 0x34), speed = u16(a + 0x38), def = u16(a + 0x3C), stache = u16(a + 0x40),
    exp = exp, next = (nextAt > exp) and (nextAt - exp) or 0,
  }
end

-- pants, badge, accessory in the order the game lists them; false for an empty slot
local function gearOf(who)
  local out = {}
  for i, g in ipairs(GEAR) do
    local id = mem.u8(MARIO + STRIDE * who + g.at)
    local row = g.row[id + 1]
    local entry = false
    if row then
      local name = str(mem.u32(g.table + 8 * row))
      if name ~= "" then entry = { name = name, desc = str(mem.u32(g.table + 8 * row + 4)) } end
    end
    out[i] = entry
  end
  return out
end

-- ---- Battle ---------------------------------------------------------------------------------------
-- IWRAM holds the EWRAM offset of the live battle array, or zero outside a fight.
-- The eight 0x130-byte records are enemies 0-5 and brothers 6-7. At +0xF4 the
-- low byte is the slot index and the high byte is the actor's level.
local BATTLE_BASE, BATTLER_SIZE = 0x03000FDC, 0x130
local wasBattle, pageBefore = false, nil
local function battleBase()
  local offset = mem.u16(BATTLE_BASE)
  if offset >= 0x100 and offset % 4 == 0 and offset + 8 * BATTLER_SIZE <= 0x10000 then
    return 0x02000000 + offset
  end
end

-- The previous ROM enemy record ends with a pointer to the English name's
-- language record. This also works for entry 0 and for the literal "????" names.
local ENEMY_TABLE, ENEMY_SIZE, ENEMY_COUNT = EU and 0x0850246C or 0x08500A9C, 44, 189
local nameCache = {}
local function foeName(id)
  if nameCache[id] ~= nil then return nameCache[id] or nil end
  local name
  if id < ENEMY_COUNT then
    local rec = mem.u32(ENEMY_TABLE + (id - 1) * ENEMY_SIZE + 40)
    if rec >= 0x08000000 and rec < 0x0A000000 then
      local slotPtr = mem.u32(rec)
      if slotPtr >= 0x08000000 and slotPtr < 0x0A000000 then
        local text = str(mem.u32(slotPtr))
        if text:match("^[ -~]+$") then name = text end
      end
    end
  end
  nameCache[id] = name or false
  return name
end

local function battler(base, slot)
  local addr = base + slot * BATTLER_SIZE
  local level = mem.u8(addr + 0xF5)
  local hp, maxHp = u16(addr + 0xF6), u16(addr + 0xF8)
  if mem.u8(addr + 0xF4) ~= slot or maxHp == 0 or maxHp > 30000 or hp > maxHp then return nil end
  return {
    slot = slot, addr = addr, level = level, hp = hp, maxHp = maxHp,
    def = u16(addr + 0x104), speed = u16(addr + 0x106),
  }
end

local function broSlot(base, slot)
  local bro = battler(base, slot)
  if not bro or bro.maxHp > 999 then return nil end
  local addr = bro.addr
  bro.bp, bro.maxBp = u16(addr + 0xFC), u16(addr + 0xFE)
  bro.pow, bro.stache = u16(addr + 0x102), u16(addr + 0x108)
  return bro
end

local function readBattle()
  local base = battleBase()
  if not base then return nil end
  local foes = {}
  for slot = 0, 5 do
    local foe = battler(base, slot)
    if foe then
      foe.id = u16(foe.addr + 0xEC)
      foes[#foes + 1] = foe
    end
  end
  return { mario = broSlot(base, 6), luigi = broSlot(base, 7), foes = foes }
end

-- ---- Using an item from the Items page (needs memory-write) -------------------------------------------------------
-- Tap an item to select it, then tap Mario or Luigi to use it on them. Only the plain recovery items are done: what they
-- do is written here by name (the ROM's descriptions say the same), and only the stat block's HP / BP and the item's
-- quantity are written, never the block's header. Not during a fight: the fight keeps its own copy of HP / BP and the
-- stat block only catches up afterwards.
local ALL = 9999
local EFFECTS = {
  ["Mushrooms"] = { hp = 25 }, ["Super Mushrooms"] = { hp = 50 }, ["Ultra Mushrooms"] = { hp = 120 }, ["Max Mushrooms"] = { hp = ALL },
  ["Nuts"] = { hp = 20, both = true }, ["Super Nuts"] = { hp = 40, both = true }, ["Ultra Nuts"] = { hp = 100, both = true },
  ["Max Nuts"] = { hp = ALL, both = true },
  ["Syrup"] = { bp = 20 }, ["Super Syrup"] = { bp = 40 }, ["Ultra Syrup"] = { bp = 100 }, ["Max Syrup"] = { bp = ALL },
  ["Golden Mushrooms"] = { hp = ALL, bp = ALL },
  ["1-Up Mushrooms"] = { revive = 2 }, ["1-Up Supers"] = { revive = 1 },
}
local selectedItem = nil          -- the Items-page selection (menu index), nil: nothing picked
local lastTab = "items"
local useMsg, useMsgAt = nil, 0   -- the last result, shown in the info bar for a few seconds

local function say(text)
  useMsg, useMsgAt = text, mem.u32(TIME)
  if DEBUG then log("item: " .. text) end
end

local function statsOf(who)
  local a = MARIO + STRIDE * who
  local hp, maxHp, bp, maxBp = u16(a + 0x26), u16(a + 0x2A), u16(a + 0x2C), u16(a + 0x30)
  if maxHp == 0 or maxHp > 999 or maxBp > 999 or hp > maxHp or bp > maxBp then return nil end
  return { a = a, hp = hp, maxHp = maxHp, bp = bp, maxBp = maxBp }
end

actions = actions or {}
-- Tap an item to pick it, tap it again to put it back; nothing is picked to start with.
function actions.pickItem(idx)
  idx = tonumber(idx)
  if idx == nil then return end
  if selectedItem == idx then selectedItem = nil else selectedItem = idx end
end

-- The list pages show ROWS rows at a time; rows are tapped by their place on screen.
local scroll, shownRows, shownFoes, foePick = 0, {}, {}, nil
function actions.pickRow(k)
  local r = shownRows[tonumber(k) or 0]
  if r then actions.pickItem(r.idx) end
end
function actions.pickFoe(k)
  local r = shownFoes[tonumber(k) or 0]
  if r then foePick = r.idx end
end
function actions.scrollList(dir)
  scroll = math.max(0, scroll + (tonumber(dir) or 0))
end

function actions.useItem(whoName)
  local who = (whoName == "luigi") and 1 or 0
  local label = (who == 1) and "Luigi" or "Mario"
  if battleBase() then return say("Not during a battle") end
  if selectedItem == nil then return say("Pick an item first") end
  if selectedItem < 0 or selectedItem >= #ORDER then return say("Beans can't be used from here") end
  local name = ORDER[selectedItem + 1]
  local fx = EFFECTS[name]
  if not fx then return say(name .. " can't be used from here") end
  local qty = mem.u8(ITEMS + selectedItem)
  if qty < 1 or qty > 99 then return say("None left") end
  local targets = fx.both and { 0, 1 } or { who }
  local writes, parts = {}, {}
  for _, t in ipairs(targets) do
    local st = statsOf(t)
    if not st then return say("Stats not readable right now") end
    local who_ = (t == 1) and "Luigi" or "Mario"
    local hp, bp = st.hp, st.bp
    if fx.revive then
      if st.hp ~= 0 then return say(who_ .. " is not knocked out") end
      hp = (fx.revive == 1) and st.maxHp or math.max(1, st.maxHp // 2)
    else
      if st.hp == 0 and fx.hp then return say(who_ .. " is knocked out") end
      if fx.hp then hp = math.min(st.maxHp, st.hp + fx.hp) end
      if fx.bp then bp = math.min(st.maxBp, st.bp + fx.bp) end
    end
    if hp ~= st.hp then writes[#writes + 1] = { st.a + 0x26, hp }; parts[#parts + 1] = string.format("%s +%d HP", who_, hp - st.hp) end
    if bp ~= st.bp then writes[#writes + 1] = { st.a + 0x2C, bp }; parts[#parts + 1] = string.format("%s +%d BP", who_, bp - st.bp) end
  end
  if #writes == 0 then return say(label .. " is already full") end
  for _, w in ipairs(writes) do
    local ok, why = mem.write16(w[1], w[2])
    if not ok then return say("Can't change the game: " .. tostring(why)) end
  end
  local ok, why = mem.write8(ITEMS + selectedItem, qty - 1)    -- the item is used up last, once the rest went through
  if not ok then return say("Can't change the game: " .. tostring(why)) end
  return say(name .. ": " .. table.concat(parts, ", "))
end

function init()
  local ok, why = pcall(pack.require("art").warm)
  if not ok then log("art: " .. tostring(why)) end
end

-- every page's pictures, kept so a page shows its last ones the moment it is opened again
local view = {}

local function draw(page, data)
  local fn = SCREENS[page] or SCREENS.pass
  local ok, result = pcall(fn, data)
  if ok then view[page] = result; return nil end
  log("draw " .. page .. ": " .. tostring(result))
  return "This screen needs GBA Duo 1.0.5 or newer."
end

local function waitingView()
  local err = draw("waiting", {})
  return { ready = false, waiting = true, v = view, drawError = err }
end

function update(ui)
  if not GAMES[mem.read(0x080000AC, 4)] then return { ready = false, waiting = true } end
  local mario, luigi = bro(0, "Mario"), bro(1, "Luigi")
  -- Solo encounters can start while the other brother has no valid field stats.
  local battle = readBattle()
  if not battle and (mario.maxHp == 0 or mario.maxHp > 999 or luigi.maxHp == 0 or luigi.maxHp > 999) then
    local closedBattle = wasBattle and ui.page == "battle" and pageBefore
    wasBattle, pageBefore = false, nil
    if tostring(ui.openEarly) ~= "1" then
      local out = waitingView()
      out.ui = closedBattle and { navigate = closedBattle } or nil
      return out
    end
    -- OPEN was tapped with no game data yet: the pages show, holding nothing
    for _, b in ipairs({ mario, luigi }) do
      b.level, b.hp, b.maxHp, b.bp, b.maxBp, b.pow, b.speed, b.def, b.stache, b.exp, b.next = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    end
  end

  local foeRows, foeText = {}, "No battle right now."
  if battle then
    for who, b in pairs({ [mario] = battle.mario, [luigi] = battle.luigi }) do
      who.hp, who.maxHp, who.bp, who.maxBp = b.hp, b.maxHp, b.bp, b.maxBp
      who.pow, who.def, who.speed, who.stache = b.pow, b.def, b.speed, b.stache
    end
    if not wasBattle then foePick = nil end
    local pick
    for k, f in ipairs(battle.foes) do
      local name = foeName(f.id) or ("Enemy #" .. f.id)
      if #battle.foes > 1 then name = name .. " " .. string.char(64 + k) end
      foeRows[k] = { idx = f.slot, name = name, value = f.hp .. "/" .. f.maxHp, foe = f }
      if foePick == f.slot or (not pick and f.hp > 0) then
        if not (pick and pick.idx == foePick) then pick = foeRows[k] end
      end
    end
    pick = pick or foeRows[1]
    if pick then
      pick.sel = true
      local f = pick.foe
      foeText = string.format("LV %d   HP %d/%d   DEF %d   SPEED %d", f.level, f.hp, f.maxHp, f.def, f.speed)
    end
  end
  if #foeRows == 0 then
    foeRows = { { name = "No foes right now." }, false, { name = "A fight opens this" }, { name = "page by itself and" },
      { name = "lists them with HP." } }
  end
  shownFoes = foeRows

  local frames = mem.u32(TIME)
  local items = {}
  for i = 0, #ORDER - 1 do
    local q = mem.u8(ITEMS + i)
    if q >= 1 and q <= 99 then items[#items + 1] = { idx = i, name = ORDER[i + 1], qty = q, icon = ITEM_ICON[i + 1] } end
  end
  local beans = {}
  for i = 0, 3 do
    local q = mem.u8(BEANS + i)
    if q >= 1 and q <= 99 then beans[#beans + 1] = { idx = 100 + i, name = BEAN_NAMES[i + 1], qty = q, icon = 0x36A0 + 0x20 * i } end
  end
  local tab = ui.tab or "items"
  local list = (tab == "beans") and beans or items
  if tab ~= lastTab then selectedItem, scroll = nil, 0; lastTab = tab end   -- the other tab starts with nothing picked
  local sel
  for _, it in ipairs(list) do if it.idx == selectedItem then sel = it end end
  if not sel then selectedItem = nil end                            -- a used-up item drops out of the list
  local text = (#list > 0) and "Tap an item to pick it." or ""
  if sel then
    if tab == "beans" then
      for i = 0, 7 do
        if str(mem.u32(BTAB + 8 * i)) == sel.name then text = str(mem.u32(BTAB + 8 * i + 4)) end
      end
    else
      text = describe(sel.name)
      if EFFECTS[sel.name] then          -- the bar is one line: the hint only when it fits
        if #text <= 22 then text = text .. "  Tap a brother."
        end
      end
    end
  end
  if useMsg and frames >= useMsgAt and frames - useMsgAt < 300 then text = useMsg end   -- the last use, for 5 seconds

  scroll = math.min(scroll, math.max(0, #list - ROWS))
  shownRows = {}
  for i = 1, ROWS do
    local it = list[scroll + i]
    if it then
      shownRows[i] = { idx = it.idx, name = it.name, value = tostring(it.qty), icon = it.icon,
        sel = sel ~= nil and it.idx == sel.idx }
    end
  end
  if #list == 0 then shownRows[1] = { name = (tab == "beans") and "No beans yet." or "No items yet." } end

  local who = (ui.bro == "luigi") and "luigi" or "mario"
  local seconds = frames // 60
  local out = {
    ready = true, waiting = false, v = view, isMario = who == "mario", isLuigi = who == "luigi",
    itemsTab = tab ~= "beans", beansTab = tab == "beans",
  }
  local page = ui.page or "pass"
  local message
  if useMsg and frames >= useMsgAt and frames - useMsgAt < 300 then message = useMsg end
  out.drawError = draw(page, {
    mario = mario, luigi = luigi, who = who, coins = u16(COINS), seconds = seconds,
    gear = { mario = gearOf(0), luigi = gearOf(1) }, eq = tonumber(ui.eq),
    rows = shownRows, tab = tab, more = { up = scroll > 0, down = scroll + ROWS < #list },
    message = page == "items" and text or message, foeRows = foeRows, foeText = foeText,
  })
  -- the battle page opens by itself when a fight starts, and the page you were on comes back when it ends
  if battle and not wasBattle then
    pageBefore = ui.page ~= "battle" and (ui.page or "pass") or nil
    if pageBefore then out.ui = { navigate = "battle" } end
  elseif wasBattle and not battle then
    if pageBefore and ui.page == "battle" then out.ui = { navigate = pageBefore } end
    pageBefore = nil
  end
  wasBattle = battle ~= nil
  return out
end

-- ---- probe(): can this pack read this ROM? ------------------------------------------------------------------------
-- The app asks once when the game starts (app versions without it never call this) and, on a no, shows the
-- reason instead of wrong numbers. The bytes below are what this pack's ROM tables hold in the dump it was made
-- from (Mario & Luigi - Superstar Saga (USA) (Virtual Console), A88E v0, CRC32 F87EA3C3); another revision, region or a patched ROM that moved them is turned down.
local PROBE_BYTES = {
  ["A88E"] = {
    { 0x083BB7F4, "802F2008942F2008" },
    { 0x083BCCD4, "7C70200890702008" },
    { 0x08500A9C, "02000400FCB84F08" },
    { 0x08A57A88, "BF4101FF088010C0" },   -- the menu's sprite block
  },
  -- Europe (CRC32 170CC574)
  ["A88P"] = {
    { 0x083BD188, "5040200864402008" },
    { 0x083BE668, "4C81200860812008" },
    { 0x0850246C, "02000400CCD24F08" },
    { 0x08A59458, "BF4101FF088010C0" },   -- the menu's sprite block
  },
}
local PROBE_TRUSTED = { }

function probe()
  local checks = PROBE_BYTES[game.code]
  if not checks then
    if PROBE_TRUSTED[game.code] then return true end
    return false, "This pack is made for Mario & Luigi: Superstar Saga (USA or Europe). This ROM is " .. game.code .. "."
  end
  for _, c in ipairs(checks) do
    local want = c[2]:gsub("..", function(h) return string.char(tonumber(h, 16)) end)
    if mem.read(c[1], #want) ~= want then
      return false, "This copy of the game isn't the one the pack was made for (Mario & Luigi: Superstar Saga (USA or Europe)): it may be another "
        .. "revision, a translation or a romhack."
    end
  end
  return true
end
