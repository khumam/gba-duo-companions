-- screens.lua: turns what main.lua read into the game's menu windows, one picture per window on a 248 x 216 game
-- pixel screen (art/layout.py places them). Same file in Golden Sun and The Lost Age.
local S = {}
local A = pack.require("art")
local C = A.C

local floor = math.floor

local function key(...)
  local t = { ... }
  for i = 1, select("#", ...) do t[i] = tostring(t[i]) end
  return table.concat(t, "|")
end

-- game pixels -> layout px (5 device px on the Thor)
local function px(n) return string.format("%.3fpx", n * 2.168) end

local NAV = { { "party", "Party", 0, 72 }, { "djinn", "Djinn", 72, 64 }, { "maps", "Map", 136, 56 },
              { "options", "Options", 192, 56 } }

local function nav(page)
  return A.picture("nav|" .. page, 248, 24, function(c)
    for _, t in ipairs(NAV) do
      local x, w = t[3], t[4]
      c:window(x, 0, w, 24)
      if t[1] == page then c:fill(x + 5, 7, w - 10, 10, C.sel) end
      c:text(t[2], x + w // 2, 8, C.white, "center")
    end
  end)
end

local function window(w, h)
  return A.picture(key("win", w, h), w, h, function(c) c:window(0, 0, w, h) end)
end

local function line(text)
  return A.picture(key("line", text), 248, 24, function(c)
    c:window(0, 0, 248, 24)
    c:text(A.fit(text, 232), 8, 8)
  end)
end

-- ---- PARTY ----------------------------------------------------------------------------------------------------------
-- the field menu's HP / PP window, four members across
local function selector(model)
  local group, sel, members = model.group, model.sel, model.members
  local parts = { "sel", group, sel, #members }
  for i = group * 4 + 1, group * 4 + 4 do
    local m = members[i]
    if m then parts[#parts + 1] = key(m.name, m.hp, m.maxHp, m.pp, m.maxPp) end
  end
  return A.picture(table.concat(parts, "|"), 248, 40, function(c)
    c:window(0, 0, 248, 40)
    for k = 0, 3 do
      local m = members[group * 4 + k + 1]
      if m then
        local x = 8 + k * 56
        if group * 4 + k == sel then c:fill(x, 6, 54, 28, C.sel) end
        c:text(A.fit(m.name, 50), x + 2, 8, m.hp == 0 and C.dim or C.white)
        c:text("HP", x + 2, 16)
        c:text(m.hp, x + 52, 16, m.hp == 0 and C.red or m.hp * 4 <= m.maxHp and C.yellow or C.white, "right")
        c:bar(x + 2, 23, 50, m.hp, m.maxHp)
        c:text("PP", x + 2, 24)
        c:text(m.pp, x + 52, 24, C.white, "right")
        c:bar(x + 2, 31, 50, m.pp, m.maxPp)
      end
    end
    if #members > 4 then c:text(group == 0 and ">" or "<", 236, 16, C.yellow, "center") end
  end)
end

local function subtabs(ptab)
  return A.picture("tabs|" .. ptab, 248, 24, function(c)
    c:window(0, 0, 248, 24)
    for i, t in ipairs({ { "status", "Status" }, { "items", "Item" }, { "psy", "Psynergy" } }) do
      local x = 8 + (i - 1) * 78
      if t[1] == ptab then c:fill(x, 7, 76, 10, C.sel) end
      c:text(t[2], x + 38, 8, C.white, "center")
    end
  end)
end

-- the Status screen, as the game lays it out
local ORB_X = { 138, 166, 194, 222 }
local function status(model)
  local m = model.m
  local parts = { "status", m.name, m.level, m.exp, m.hp, m.maxHp, m.pp, m.maxPp, m.atk, m.def, m.agi, m.lck,
                  m.class, model.coins, m.portrait ~= nil }
  for _, e in ipairs(m.elements) do parts[#parts + 1] = key(e.lv, e.power, e.resist, e.set, e.held) end
  return A.picture(key(table.unpack(parts)), 248, 128, function(c)
    c:window(0, 0, 248, 128)
    if not m.portrait then -- the pack has no face for this one: a plate with the initial
      c:fill(8, 8, 32, 32, C.sel)
      c:text(m.name:sub(1, 1), 24, 20, C.white, "center")
    end
    c:text(m.name, 48, 8)
    c:text("Lv", 108, 8)
    c:text(m.level, 136, 8, C.white, "right")
    c:text("Exp", 48, 16)
    c:text(m.exp, 136, 16, C.white, "right")
    for i, g in ipairs({ { "HP", m.hp, m.maxHp }, { "PP", m.pp, m.maxPp } }) do
      local y = 16 + i * 8
      local low = i == 1 and (g[2] == 0 and C.red or g[2] * 4 <= g[3] and C.yellow) or C.white
      c:text(g[1], 48, y)
      c:text(g[2], 100, y, low, "right")
      c:text("/", 101, y)
      c:text(g[3], 136, y, C.white, "right")
    end
    for i, s in ipairs({ { "Attack", m.atk }, { "Defense", m.def }, { "Agility", m.agi }, { "Luck", m.lck } }) do
      c:text(s[1], 152, i * 8)
      c:text(s[2], 236, i * 8, C.white, "right")
    end
    c:text(m.class, 8, 42)
    c:text(m.hp == 0 and "Downed" or "Normal", 8, 50, m.hp == 0 and C.red or C.white)
    for i, label in ipairs({ "Djinn", "Lv", "Power", "Resist" }) do c:text(label, 72, 64 + i * 8) end
    for i, e in ipairs(m.elements) do
      local right = ORB_X[i] + 12
      c:text(e.set .. "/" .. e.held, right, 72, C.white, "right")
      c:text(e.lv, right, 80, C.white, "right")
      c:text(e.power, right, 88, C.white, "right")
      c:text(e.resist, right, 96, C.white, "right")
    end
    c:text(model.coins .. "  Coins", 8, 110)
  end)
end

-- two columns of rows 16 px high, in a picture as wide as the window's inside; the hand points from the left
local function cell(i) return 8 + (i % 2) * 112, (i // 2) * 16 end

local function itemList(list, sel)
  local rows = math.max(1, (#list + 1) // 2)
  local parts = { "items", sel }
  for _, it in ipairs(list) do parts[#parts + 1] = key(it.name, it.broken) end
  return A.picture(table.concat(parts, "|"), 232, rows * 16, function(c)
    for i, it in ipairs(list) do
      local x, y = cell(i - 1)
      if i - 1 == sel then c:fill(x + 16, y + 3, 96, 10, C.sel) end
      c:text(A.fit(it.name, 94), x + 18, y + 4, it.broken and C.red or C.white)
    end
  end), rows * 16
end

local function spellList(list, sel)
  local rows = math.max(1, (#list + 1) // 2)
  local parts = { "spells", sel }
  for _, s in ipairs(list) do parts[#parts + 1] = key(s.name, s.pp) end
  return A.picture(table.concat(parts, "|"), 232, rows * 16, function(c)
    for i, s in ipairs(list) do
      local x, y = cell(i - 1)
      if i - 1 == sel then c:fill(x + 16, y + 3, 96, 10, C.sel) end
      c:text(A.fit(s.name, 72), x + 18, y + 4)
      c:text(s.pp, x + 110, y + 4, C.white, "right")
    end
  end), rows * 16
end

local function quantity(n)
  return A.picture("qty|" .. n, 16, 8, function(c) c:text(n, 16, 0, C.white, "right") end)
end

local function hand(v, sel, count)
  v.hand = A.hand()
  v.hasHand = v.hand ~= nil and count > 0
  local x, y = cell(sel)
  v.handX, v.handY = px(x - 11), px(y + 3)
end

local function party(v, model)
  v.sel = selector(model)
  local group = model.group
  for k = 0, 3 do
    v["has" .. k] = model.members[group * 4 + k + 1] ~= nil
    v["pick" .. k] = group * 4 + k
  end
  v.hasMore = #model.members > 4
  v.otherFirst = (1 - group) * 4
  v.tabs = subtabs(model.ptab)
  if model.ptab == "status" then
    v.body = status(model)
    v.portrait = model.m.portrait
    v.hasPortrait = model.m.portrait ~= nil
    v.orb1, v.orb2, v.orb3, v.orb4 = A.orb(1), A.orb(2), A.orb(3), A.orb(4)
    return
  end
  v.box = window(248, 104)
  local height, text
  if model.ptab == "items" then
    local list, sel = model.items, model.itemSel
    v.list, height = itemList(list, sel)
    for i = 0, 15 do
      local it, slot = list[i + 1], {}
      if it then
        slot = { on = true, icon = it.icon, hasIcon = it.hasIcon, equipped = it.equipped }
        if it.equipped then slot.mark = A.equipped() end
        if it.qty > 1 then slot.stacked, slot.qty = true, quantity(it.qty) end
      end
      v["it" .. i] = slot
    end
    local it = list[sel + 1]
    text = it and ((it.broken and "(Broken) " or "") .. (it.desc or it.name)) or "Nothing carried."
    hand(v, sel, #list)
  else
    local list, sel = model.spells, model.spellSel
    v.list, height = spellList(list, sel)
    for i = 0, 31 do
      local s = list[i + 1]
      v["sp" .. i] = s and { on = true, icon = s.icon, hasIcon = s.hasIcon } or {}
    end
    local s = list[sel + 1]
    text = s and (s.desc or s.name) or "No usable Psynergy."
    hand(v, sel, #list)
  end
  v.listH = px(height)
  v.desc = line(text)
end

-- ---- DJINN ----------------------------------------------------------------------------------------------------------
-- a column an element under its orb and count; 16 px rows, scrolling when they do not fit (The Lost Age has 18 each)
local HIDDEN = "?????????" -- a Djinni not found yet keeps its name to itself
local function djinn(v, model)
  local per, cols, sel = model.perElement, model.djinn, model.djinnSel
  local total = #cols * per
  local found, set, standby = 0, 0, 0
  local counts, parts = {}, { "djinn", sel }
  for e, col in ipairs(cols) do
    local n = 0
    for _, d in ipairs(col.djinn) do
      parts[#parts + 1] = key(d.locked, d.standby, d.name)
      if not d.locked then
        n, found = n + 1, found + 1
        if d.standby then standby = standby + 1 else set = set + 1 end
      end
    end
    counts[e] = n .. "/" .. per
  end
  v.body = A.picture("djinnwin|" .. table.concat(counts, "|"), 248, 160, function(c)
    c:window(0, 0, 248, 160)
    for e, count in ipairs(counts) do c:text(count, 8 + (e - 1) * 58 + 14, 9) end
    c:fill(8, 18, 232, 1, C.black)
  end)
  v.orb1, v.orb2, v.orb3, v.orb4 = A.orb(1), A.orb(2), A.orb(3), A.orb(4)
  -- pictures are 256 px tall at most, so nine rows a piece
  local rowsKey = table.concat(parts, "|")
  for piece = 0, (per - 1) // 9 do
    local first, rows = piece * 9, math.min(9, per - piece * 9)
    local height = (rows * 16 + 7) // 8 * 8
    v["list" .. piece] = A.picture(piece .. "|" .. rowsKey, 232, height, function(c)
      for e, col in ipairs(cols) do
        local x = (e - 1) * 58
        for r = 1, rows do
          local i = first + r
          local d, y = col.djinn[i], (r - 1) * 16
          if d then
            if sel == (e - 1) * 32 + i then c:fill(x, y + 3, 56, 10, C.sel) end
            local color = d.locked and C.dim or d.standby and C.yellow or C.white
            c:text(A.fit(d.locked and HIDDEN or d.name, 54), x + 2, y + 4, color)
          end
        end
      end
    end)
    v["list" .. piece .. "H"] = px(height)
  end
  local e, i = (sel - 1) // 32 + 1, (sel - 1) % 32 + 1
  local d = sel > 0 and cols[e] and cols[e].djinn[i]
  local first, second
  if d then
    first = d.locked and (HIDDEN .. " - not found yet") or
        (d.name .. " - " .. d.owner .. (d.standby and ", on Standby" or ", Set"))
    second = d.locked and "" or (model.djinnDesc or "")
  else
    first = found .. " of " .. total .. " Djinn found"
    second = "Set " .. set .. "   Standby " .. standby .. "   Tap a Djinni."
  end
  v.desc = A.picture(key("two", first, second), 248, 32, function(c)
    c:window(0, 0, 248, 32)
    c:text(A.fit(first, 232), 8, 8, C.yellow)
    c:text(A.fit(second, 232), 8, 16)
  end)
end

-- ---- MAP, OPTIONS, WAITING ------------------------------------------------------------------------------------------
local function map(v, model)
  v.frame = window(248, 192)
  if not model.mapOn then
    v.frame = A.picture("nomap", 248, 192, function(c)
      c:window(0, 0, 248, 192)
      c:text("No map here.", 124, 76, C.white, "center")
      c:text("The area map shows in towns,", 124, 96, C.dim, "center")
      c:text("dungeons and on the world map.", 124, 106, C.dim, "center")
    end)
  end
  for name, sign in pairs({ zoomOut = "-", zoomIn = "+" }) do
    v[name] = A.picture("zoom|" .. sign, 24, 24, function(c)
      c:window(0, 0, 24, 24)
      c:text(sign, 12, 8, C.white, "center")
    end)
  end
end

local function options(v)
  v.frame = A.picture("options", 248, 192, function(c)
    c:window(0, 0, 248, 192)
    c:text("Options", 124, 10, C.white, "center")
    c:fill(8, 22, 232, 1, C.black)
    c:text("Wide view", 16, 38)
    c:text("Paints the world beyond the frame.", 16, 50, C.dim)
    c:text("Tap again for extra wide.", 16, 60, C.dim)
    c:text("Color ambient", 16, 88)
    c:text("Soft shadows, sunlit edges,", 16, 100, C.dim)
    c:text("drifting clouds.", 16, 110, C.dim)
  end)
end

function S.waiting(title)
  return A.picture("waiting|" .. title, 176, 64, function(c)
    c:window(0, 0, 176, 64)
    c:text("Golden Sun", 88, 10, C.white, "center")
    c:text(title, 88, 22, C.yellow, "center")
    c:text("Waiting for your adventure.", 88, 44, C.white, "center")
  end), { A.orb(1), A.orb(2), A.orb(3), A.orb(4) }
end

-- fills [v] with the pictures and flags the layout binds for the page in [model]
function S.draw(v, model)
  local page = model.page
  v.nav = nav(page)
  if page == "party" then party(v, model)
  elseif page == "djinn" then djinn(v, model)
  elseif page == "maps" then map(v, model)
  elseif page == "options" then options(v)
  end
end

return S
