-- Pokemon LeafGreen, game menu companion: the second screen shows the game's own menus, drawn from the player's ROM.

local R = pack.require("rom")
local D = pack.require("data")
local win = pack.require("window")
local party = pack.require("party")
local summary = pack.require("summary")
local bag = pack.require("bag")
local case = pack.require("case")
local dex = pack.require("dex")
local card = pack.require("card")
local map = pack.require("map")
local option = pack.require("option")
local battle = pack.require("battle")

function probe()
  return R.check()
end

function init()
  -- the app runs init() before probe(): a ROM the pack cannot read is left alone, so probe() gets to say why
  if not R.check() then return end
  party.load()
  summary.load()
  bag.load()
  case.load()
  card.load()
  map.load()
  option.load()
  battle.load()
end

-- The tab row: one game window, the open page marked with the game's cursor. layout.py uses the same cells.
local NAV = {
  { page = "party", label = "POKéMON", x = 9, w = 43 },
  { page = "bag", label = "BAG", x = 57, w = 23 },
  { page = "dex", label = "POKéDEX", x = 85, w = 43 },
  { page = "card", label = "CARD", x = 133, w = 28 },
  { page = "map", label = "MAP", x = 166, w = 23 },
  { page = "option", label = "OPTION", x = 194, w = 37 },
}
-- during a battle CARD and MAP make room for BATTLE
local BATTLE_NAV = { NAV[1], NAV[2], NAV[3], { page = "battle", label = "BATTLE", x = 133, w = 56 }, NAV[6] }
local TAB_OF = { summary = "party", entry = "dex", case = "bag" }
local CASE_ROWS = { tm = 5, berry = 7 } -- rows the TM CASE and the BERRY POUCH show
local CASE_ITEMS = { [364] = "tm", [365] = "berry" }
local BAG_ROWS, KEY_POCKET = 6, 1

local function navbar(page, battling, from)
  local open = TAB_OF[page] or page
  if page == "summary" and from == "battle" then open = "battle" end
  return win.nav(battling and BATTLE_NAV or NAV, open)
end

-- The battle page follows the game: it opens when a fight starts and whenever the game asks the player again, and
-- the page from before comes back afterwards. Between those, the player is free to look elsewhere.
local was = { battle = false, state = "idle", before = "party" }
local function follow(page, battling)
  local state = battling and (battle.menu()) or "idle"
  local go
  if battling then
    if not was.battle then
      was.before = page ~= "battle" and page or "party"
      go = "battle"
    elseif state ~= was.state and state ~= "idle" then
      go = "battle"
    end
  elseif was.battle then
    go = was.before
  elseif page == "battle" then
    go = "party"
  end
  local changed = state ~= was.state
  was.battle, was.state = battling, state
  return go, changed
end

local tick = 0

local function number(v)
  return tonumber(v)
end

local function partyState(ui)
  local swap = number(ui.swap)
  local cursor = number(ui.sel) or 0
  if cursor >= D.partyCount() then cursor = 0 end
  return { cursor = cursor, menu = ui.menu == "1", swap = swap and swap >= 0 and swap or nil,
    note = ui.note ~= "" and ui.note or nil, frame = tick % 2 }
end

local function summaryState(ui, battling)
  local count = D.partyCount()
  local slot = number(ui.sel) or 0
  if slot >= count then slot = 0 end
  local foe = battling and ui.foe == "1" and not battle.veiled()
  if foe then slot = battle.partyIndex(1) end
  local move = number(ui.move)
  return { slot = slot, page = math.max(0, math.min(2, number(ui.tab) or 0)),
    move = move and move >= 1 and move <= 5 and move or nil, foe = foe or false,
    battle = battling and ui.from == "battle" or false }
end

local function bagState(ui)
  return { pocket = number(ui.pocket) or 0, row = number(ui.row) or 0, top = number(ui.top) or 0 }
end

function update(ui)
  ui = ui or {}
  tick = tick + 1
  local playing = D.blocks()
  if not playing and ui.openEarly ~= "1" then return { ready = false, waiting = true, wait = win.wait() } end

  local page = ui.page or "party"
  local battling = playing ~= nil and battle.active()
  if battling then battle.learn() end
  local go, menuChanged = follow(page, battling)
  if go then page = go end
  -- before there is a save block only the (empty) party can be shown
  if not playing then page = "party" end
  -- a Pokemon's summary needs a Pokemon
  if page == "summary" and D.partyCount() == 0 then page = "party" end
  local sel = number(ui.dex) or 0
  if page == "entry" and not dex.open(sel) then page = "dex" end

  local out = { ready = true, waiting = false, nav = navbar(page, battling, ui.from), inBattle = battling,
    noBattle = not battling, onParty = page == "party", onBattle = page == "battle", onSummary = page == "summary",
    onBag = page == "bag", onCase = page == "case", onDex = page == "dex", onEntry = page == "entry",
    onCard = page == "card", onMap = page == "map", onOption = page == "option" }
  local set
  if menuChanged and ui.fight == "1" then set = { fight = "" } end
  if go or set then out.ui = { navigate = go, set = set } end

  if page == "battle" then
    out.battle = battle.draw{ fight = ui.fight == "1" and not menuChanged, frame = tick % 2 }
  elseif page == "summary" then
    out.summary = summary.draw(summaryState(ui, battling))
  elseif page == "bag" then
    out.bag = bag.draw(bagState(ui))
  elseif page == "case" then
    out.case = case.draw{ kind = tostring(ui.kind), row = number(ui.row) or 0, top = number(ui.top) or 0 }
  elseif page == "dex" then
    out.dex = dex.list{ sel = sel, top = number(ui.dtop) or 0 }
  elseif page == "entry" then
    out.entry = dex.entry{ sel = sel }
  elseif page == "card" then
    out.card = card.draw{ back = ui.flip == "1", frame = (tick // 2) % 2 }
  elseif page == "map" then
    out.map = map.draw{ spot = number(ui.spot), frame = tick % 2 }
  elseif page == "option" then
    out.option = option.draw{ sel = number(ui.opt) or 0 }
  else
    local st = partyState(ui)
    st.empty = not playing
    out.party = party.draw(st)
  end
  return out
end

-- ---- taps -----------------------------------------------------------------------------------------------------------

actions = {}

-- A Pokemon's box: move the cursor there and open its menu, or finish a SWITCH.
function actions.slot(i, swap)
  i = tonumber(i)
  if not i or i >= D.partyCount() then return end
  local from = tonumber(swap)
  if from and from >= 0 then
    local set = { swap = -1, sel = i, menu = "", note = "" }
    if from ~= i then
      if not D.onField() then
        set.note = "cant"
      else
        local ok, why = D.swap(from, i)
        if not ok then
          log("switch refused: " .. tostring(why))
          set.note = "off"
        end
      end
    end
    return { set = set }
  end
  return { set = { sel = i, menu = "1", note = "" } }
end

function actions.switch(sel)
  local from = tonumber(sel) or 0
  if D.partyCount() < 2 or not D.onField() then return { set = { menu = "", note = "cant" } } end
  return { set = { swap = from, menu = "", note = "" } }
end

-- The picture on the summary screen: on to the next Pokemon, as the game's up and down do.
function actions.next(sel)
  local count = D.partyCount()
  if count == 0 then return end
  return { set = { sel = ((tonumber(sel) or 0) + 1) % count, move = "" } }
end

-- The arrows beside the pocket's name: the game's bag stops at both ends. The bag itself (step 0) goes round all three.
function actions.pocket(step, pocket)
  local p, by = tonumber(pocket) or 0, tonumber(step) or 0
  p = by == 0 and (p + 1) % 3 or math.max(0, math.min(2, p + by))
  return { set = { pocket = p, row = 0, top = 0 } }
end

-- A row of the bag: the cursor goes there; CANCEL goes back to the party. A second tap on the TM CASE or the
-- BERRY POUCH opens it.
function actions.bagRow(i, pocket, row, top)
  pocket, row, top = tonumber(pocket) or 0, tonumber(row) or 0, tonumber(top) or 0
  local items = bag.items(pocket)
  local index = top + (tonumber(i) or 0)
  if index == #items then return { set = { row = 0, top = 0 }, navigate = "party" } end
  local item = items[index + 1]
  if not item then return end
  local kind = pocket == KEY_POCKET and index == row and CASE_ITEMS[item.id]
  if kind then return { set = { kind = kind, row = 0, top = 0 }, navigate = "case" } end
  return { set = { row = index } }
end

-- The arrows over and under a list move it a page, the cursor with it.
local function scroll(rows, shown, step, row, top)
  top = math.max(0, math.min(math.max(0, rows - shown), (tonumber(top) or 0) + (tonumber(step) or 0) * (shown - 1)))
  row = math.max(top, math.min(top + shown - 1, tonumber(row) or 0))
  return { set = { top = top, row = math.min(row, rows - 1) } }
end

function actions.bagScroll(step, pocket, row, top)
  return scroll(bag.count(tonumber(pocket) or 0) + 1, BAG_ROWS, step, row, top)
end

function actions.caseScroll(step, kind, row, top)
  return scroll(case.count(tostring(kind)) + 1, CASE_ROWS[tostring(kind)] or 5, step, row, top)
end

-- A row of the TM CASE or the BERRY POUCH; CLOSE goes back to the key items.
function actions.caseRow(i, kind, top)
  local index, count = (tonumber(top) or 0) + (tonumber(i) or 0), case.count(tostring(kind))
  if index < count then return { set = { row = index } } end
  if index == count then return { set = { pocket = KEY_POCKET, row = 0, top = 0 }, navigate = "bag" } end
end

-- A place on the map: the cursor goes to the 2 x 2 cells tapped; an empty block brings it back to the player.
function actions.spot(x, y)
  local cell = map.spot(tonumber(x) or 0, tonumber(y) or 0)
  return { set = { spot = cell or "" } }
end

-- A row of OPTION: the cursor goes there; a tap on its value (`change`) moves to the next one. When the app refuses
-- the write, the cursor drops to GAME CHANGES.
function actions.option(row, change)
  row = tonumber(row) or 0
  if change == "1" then
    local ok, why = option.step(row)
    if ok == false then
      log("option refused: " .. tostring(why))
      return { set = { opt = 6 } }
    end
  end
  return { set = { opt = row } }
end

-- The card turns over, as the game's A does.
function actions.flip(flip)
  return { set = { flip = flip == "1" and "" or "1" } }
end

-- A row of the Pokedex, `k` rows down: the cursor goes there; on it, the entry opens.
function actions.dexRow(k, sel, top)
  k, sel, top = tonumber(k) or 0, tonumber(sel) or 0, tonumber(top) or 0
  local index, open = dex.row(k, sel, top)
  if not index then return end
  if open then return { set = { dex = index, dtop = top }, navigate = "entry" } end
  return { set = { dex = index, dtop = top } }
end

-- The list's arrows: a page on, as the game's left and right do.
function actions.dexJump(step, sel, top)
  local index, to = dex.jump(tonumber(step) or 0, tonumber(sel) or 0, tonumber(top) or 0)
  return { set = { dex = index, dtop = to } }
end

-- The picture of an entry: on to the next Pokemon seen, as the game's up and down do.
function actions.dexNext(sel)
  return { set = { dex = dex.next(tonumber(sel) or 0) } }
end

-- ---- the battle page --------------------------------------------------------------------------------------------

-- FIGHT, BAG, POKéMON, RUN. When nothing can be written (or in a double battle) FIGHT still shows the moves.
function actions.setAction(i)
  i = tonumber(i) or 0
  local ok, why = battle.action(i)
  if not ok then log("battle action: " .. tostring(why)) end
  if i == 0 and not ok and battle.menu() == "action" then return { set = { fight = "1" } } end
end

-- POKé BALL opens the game's bag on its balls; BACK leaves the moves.
function actions.ball()
  local ok, why = battle.ball()
  if not ok then log("battle ball: " .. tostring(why)) end
end

function actions.back()
  if battle.menu() == "moves" then
    local ok, why = battle.back()
    if not ok then log("battle back: " .. tostring(why)) end
  end
  return { set = { fight = "" } }
end

function actions.setMove(i)
  local ok, why = battle.move(tonumber(i) or 0)
  if not ok then log("battle move: " .. tostring(why)) end
end

-- A tap on a Pokemon in the battle: its summary. A ghost has none until the game reveals it.
function actions.peek(side)
  if not battle.active() then return end
  local foe = side == "foe"
  if foe and battle.veiled() then return end
  return { set = { sel = foe and 0 or battle.partyIndex(0), foe = foe and "1" or "", from = "battle", tab = "0",
    move = "", menu = "" }, navigate = "summary" }
end
