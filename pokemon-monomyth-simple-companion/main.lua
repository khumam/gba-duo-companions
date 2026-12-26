-- Pokemon Monomyth, game menu companion: the second screen shows the game's own menus, drawn from the player's ROM.

local G = pack.require("gfx")
local D = pack.require("data")
local win = pack.require("window")
local party = pack.require("party")
local summary = pack.require("summary")
local option = pack.require("option")
local bag = pack.require("bag")
local card = pack.require("card")
local battle = pack.require("battle")

function probe()
  if mem.u32(0x080000AC) ~= 0x454E4F4D then
    return false, "This pack reads Pokemon Monomyth (MONE) only."
  end
  return true
end

function init()
  -- the app runs init() before probe(): a ROM the pack cannot read is left alone, so probe() gets to say why
  if not probe() then return end
  party.load()
  summary.load()
  option.load()
  bag.load()
  card.load()
  battle.load()
end

-- The tab row: one game window, the open page marked with the game's cursor. layout.py uses the same cells.
local NAV = {
  { page = "party", label = "POKéMON", x = 9, w = 43 },
  { page = "bag", label = "BAG", x = 57, w = 23 },
  { page = "card", label = "CARD", x = 85, w = 28 },
  { page = "option", label = "OPTION", x = 118, w = 37 },
}
-- during a battle a fifth tab shows
local BATTLE_NAV = { NAV[1], NAV[2], NAV[3], NAV[4], { page = "battle", label = "BATTLE", x = 160, w = 48 } }
local TAB_OF = { summary = "party" }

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
  return { cursor = cursor, menu = ui.menu == "1", mcur = number(ui.mcur) or 0, swap = swap and swap >= 0 and swap or nil,
    note = ui.note ~= "" and ui.note or nil, frame = tick % 2 }
end

local function summaryState(ui, battling)
  local slot = number(ui.sel) or 0
  if slot >= D.partyCount() then slot = 0 end
  local page = number(ui.tab) or 0
  return { slot = slot, page = math.max(0, math.min(4, page)), battle = battling and ui.from == "battle" or false }
end

function update(ui)
  ui = ui or {}
  tick = tick + 1
  local playing = D.blocks()
  if not playing and ui.openEarly ~= "1" then return { ready = false, waiting = true, wait = win.wait() } end

  local page = ui.page or "party"
  local battling = playing ~= nil and battle.active()
  local go, menuChanged = follow(page, battling)
  if go then page = go end
  -- a Pokemon's summary needs a Pokemon
  if page == "summary" and (not playing or D.partyCount() == 0) then page = "party" end
  if (page == "option" or page == "bag" or page == "card") and not playing then page = "party" end
  local out = { ready = true, waiting = false, nav = navbar(page, battling, ui.from), onParty = page == "party",
    inBattle = battling, noBattle = not battling, onBattle = page == "battle",
    onSummary = page == "summary", onOption = page == "option", onBag = page == "bag", onCard = page == "card" }
  local set
  if menuChanged and ui.fight == "1" then set = { fight = "" } end
  if go or set then out.ui = { navigate = go, set = set } end
  if page == "battle" then
    out.battle = battle.draw{ fight = ui.fight == "1" and not menuChanged, frame = tick % 2 }
  elseif page == "party" then
    local st = partyState(ui)
    st.empty = not playing
    out.party = party.draw(st)
  elseif page == "summary" then
    out.summary = summary.draw(summaryState(ui, battling))
  elseif page == "bag" then
    out.bag = bag.draw({ pocket = number(ui.pocket) or 0, row = number(ui.row) or 0, top = number(ui.top) or 0 })
  elseif page == "card" then
    out.card = card.draw{ back = ui.flip == "1", frame = (tick // 2) % 2 }
    out.onGirl = out.card.girl
  elseif page == "option" then
    out.option = option.draw({ sel = number(ui.opt) or 0, top = number(ui.top) or 0 })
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
  return { set = { sel = i, menu = "1", mcur = 0, note = "" } }
end

function actions.switch(sel)
  local from = tonumber(sel) or 0
  if D.partyCount() < 2 or not D.onField() then return { set = { menu = "", note = "cant" } } end
  return { set = { swap = from, menu = "", note = "" } }
end

-- The arrows beside the pocket's name.
function actions.pocket(step, pocket)
  return { set = { pocket = ((tonumber(pocket) or 0) + tonumber(step)) % 8, row = 0, top = 0 } }
end

-- A row of the list: the cursor goes there; CLOSE BAG goes back to the party.
function actions.bagRow(i, pocket, top)
  pocket, top = tonumber(pocket) or 0, tonumber(top) or 0
  local index, count = top + tonumber(i), bag.count(pocket)
  if index < count then return { set = { row = index } } end
  if index == count then return { set = { row = 0, top = 0 }, navigate = "party" } end
end

-- The arrows over and under the list move a page, the cursor with it.
function actions.bagScroll(step, pocket, row, top)
  local rows = bag.count(tonumber(pocket) or 0) + 1
  top = math.max(0, math.min(math.max(0, rows - 8), (tonumber(top) or 0) + tonumber(step) * 7))
  row = math.max(top, math.min(top + 7, tonumber(row) or 0))
  return { set = { top = top, row = math.min(row, rows - 1) } }
end

-- A row of OPTION: the cursor goes there; a tap on a value's zone writes it. When the app refuses the write, the cursor
-- drops to GAME CHANGES. `top` is the first row shown.
function actions.option(top, slot, zone)
  top = tonumber(top) == 6 and 6 or 0
  local row = top + (tonumber(slot) or 0)
  local z = tonumber(zone)
  if z then
    local ok, why = option.pick(row, z)
    if ok == false then
      log("option refused: " .. tostring(why))
      return { set = { opt = 10, top = 6 } }
    end
  end
  return { set = { opt = row, top = top } }
end

-- The arrows of OPTION: the other six rows. The cursor follows when it was on a row that goes away.
function actions.optpage(to, opt)
  to = tonumber(to) == 6 and 6 or 0
  opt = tonumber(opt) or 0
  if opt < to or opt >= to + 6 then opt = to end
  return { set = { top = to, opt = opt } }
end

-- The card turns over, as the game's A does.
function actions.flip(flip)
  return { set = { flip = flip == "1" and "" or "1" } }
end

-- The picture on the summary screen: on to the next Pokemon, as the game's up and down do.
function actions.next(sel)
  local count = D.partyCount()
  if count == 0 then return end
  return { set = { sel = ((tonumber(sel) or 0) + 1) % count } }
end

-- ---- the battle page ------------------------------------------------------------------------------------------------

-- FIGHT, BAG, POKéMON, RUN. When nothing can be written FIGHT still shows the moves.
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

-- A tap on the player's own card in the battle: that Pokemon's summary (the foe's has no page: the game
-- keeps what it is to itself).
function actions.peek()
  if not battle.active() then return end
  local slot = battle.slot(0)
  if not slot then return end
  return { set = { sel = slot, from = "battle", tab = "0", menu = "" }, navigate = "summary" }
end
