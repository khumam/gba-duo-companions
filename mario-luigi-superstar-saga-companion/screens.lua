-- screens.lua: the pages, laid out as the game's suitcase menu draws them. Coordinates are game pixels on a
-- 240 x 216 canvas; sprite positions come from the game's own OAM (see NOTES.md). A part is
-- { x, y, w, h, block, offset, palette, flip }.

local A = pack.require("art")
local S = {}

local function add(list, parts, dy)
  for _, q in ipairs(parts) do
    list[#list + 1] = { q[1], q[2] + (dy or 0), q[3], q[4], q[5], q[6], q[7], q[8], q[9] }
  end
  return list
end

-- the game's number sprites: 8 x 16, [step] apart. align "center" (x = middle), "right" (x = right end) or "left".
local function number(list, value, align, x, y, step, base, pal)
  local s = tostring(value)
  local n = #s
  step = step or 8
  local x0 = x
  if align == "center" then x0 = x - (step * n) // 2
  elseif align == "right" then x0 = x - 8 - step * (n - 1) end
  for i = 1, n do
    list[#list + 1] = { x0 + (i - 1) * step, y, 8, 16, "ui", (base or 0x20) + 0x40 * (s:byte(i) - 48), pal or 0 }
  end
end
local function slash(x, y) return { x, y, 8, 8, "ui", 0x520, 0 } end

local function pictures(out, field, name, sig, build)
  local keys = A.sprites(name, sig, build)
  out[field .. "1"], out[field .. "2"] = keys[1] or "", keys[2] or ""
end

-- ---- the tab bar: the game's cream slot for the open page, its blue bar for the others ------------------------------
local TABS = { { "pass", "Menu" }, { "info", "Bros." }, { "items", "Items" }, { "battle", "Battle" }, { "settings", "Setup" } }
local function tabBar(out, c, page)
  local spans = {}
  for i, t in ipairs(TABS) do
    local on = t[1] == page
    spans[i] = { (i - 1) * 6, 6, on }
    out["tab" .. i] = A.text(t[2], on and "dark" or "white", 48, "center")
  end
  A.tabs(c, spans)
end

-- the open suitcase behind every page; [first] is the tilemap row at the top of the canvas
local function case(first)
  local c = A.canvas()
  for r = 0, 26 do A.rows(c, r, "case", (first + r) % 32, 1) end
  return A.picture(c)
end

local DOLLS = {   -- the brothers standing in their passport photos (mario part, luigi part)
  m = { { 0, 0, 8, 8, "mraw", 0, 12 }, { 8, 0, 8, 8, "mraw", 0, 12, 1 }, { 0, 8, 16, 8, "mdoll", 0x20, 12 },
    { 0, 16, 8, 16, "mdoll", 0x60, 12 }, { 8, 16, 8, 16, "mdoll", 0x60, 12, 1 } },
  l = { { 0, 0, 8, 8, "lraw", 0, 13 }, { 8, 0, 8, 8, "lraw", 0, 13, 1 }, { 0, 8, 16, 16, "ldoll", 0x20, 13 },
    { 0, 24, 8, 16, "ldoll", 0xA0, 13 }, { 8, 24, 8, 16, "ldoll", 0xA0, 13, 1 } },
}
local function doll(list, who, x, y)
  for _, q in ipairs(DOLLS[who]) do
    list[#list + 1] = { x + q[1], y + q[2], q[3], q[4], q[5], q[6], q[7], q[8] }
  end
end
local function photo(list, x, y)
  list[#list + 1] = { x, y, 32, 32, "ui", 0x4E00, 7 }
  list[#list + 1] = { x, y + 32, 32, 8, "frame", 0xC00, 7 }
end

-- ---- Menu: the two passports -----------------------------------------------------------------------------------
local ROOT = {
  { 8, 20, 32, 32, "ui", 0xC00, 2 },
  { 96, 0, 64, 32, "ui", 0x1C00, 1 }, { 160, 0, 32, 32, "ui", 0x2000, 1 },          -- coin tin, watch
  { 32, 0, 64, 32, "ui", 0x2800, 4 }, { 192, 0, 32, 32, "ui", 0x2C80, 4 }, { 176, 16, 16, 16, "ui", 0x2C00, 4 },
  { 114, 103, 32, 32, "ui", 0x2E80, 4 }, { 114, 135, 32, 8, "ui", 0x3080, 4 },
  { 8, 96, 32, 32, "ui", 0x1200, 3 }, { 16, 112, 16, 16, "ui", 0x900, 5 },
  { 8, 72, 32, 32, "ui", 0x1000, 3 }, { 16, 88, 16, 16, "ui", 0x900, 5 },
  { 8, 48, 32, 32, "ui", 0xE00, 3 }, { 16, 64, 16, 16, "ui", 0x900, 5 }, { 16, 40, 16, 16, "ui", 0x900, 5 },
}
local ROOT_LABELS = {
  { 128, 80, 32, 16, "ui", 0x1400, 2 }, { 128, 104, 32, 16, "ui", 0x1500, 2 },
  { 32, 80, 32, 16, "ui", 0x1400, 2 }, { 32, 104, 32, 16, "ui", 0x1500, 2 },
  slash(185, 88), slash(185, 112), slash(89, 88), slash(89, 112),
}
local T = 32     -- the root screen sits this far down, the suitcase lid above it

local function passports(out, d, tab)
  out.bg = case(8)
  pictures(out, "back", "rootBack", "", function()
    local l = {}
    doll(l, "m", 196, 48 + T); doll(l, "l", 100, 40 + T)
    photo(l, 188, 44 + T); photo(l, 92, 44 + T)
    return l
  end)
  local c = A.canvas()
  A.rows(c, T // 8, "passports", 0, 17)
  tab(c)
  out.win = A.picture(c)
end

function S.pass(d)
  local out = {}
  passports(out, d, function(c) tabBar(out, c, "pass") end)
  pictures(out, "s", "root", "", function() return add(add({}, ROOT, T), ROOT_LABELS, T) end)
  local m, l, sec = d.mario, d.luigi, d.seconds
  local sig = table.concat({ m.level, m.hp, m.maxHp, m.bp, m.maxBp, l.level, l.hp, l.maxHp, l.bp, l.maxBp,
    d.coins, sec // 60 }, ",")
  pictures(out, "n", "rootNums", sig, function()
    local n = {}
    number(n, m.level, "center", 176, 56 + T); number(n, l.level, "center", 80, 56 + T)
    number(n, m.hp, "center", 172, 80 + T); number(n, m.maxHp, "center", 204, 84 + T)
    number(n, m.bp, "center", 172, 104 + T); number(n, m.maxBp, "center", 204, 108 + T)
    number(n, l.hp, "center", 76, 80 + T); number(n, l.maxHp, "center", 108, 84 + T)
    number(n, l.bp, "center", 76, 104 + T); number(n, l.maxBp, "center", 108, 108 + T)
    number(n, d.coins, "right", 137, 8 + T, 7)
    local hours, minutes = sec // 3600, (sec // 60) % 60          -- the watch's own digit set
    number(n, hours, "right", 172, 8 + T, 6, 0x5C0, 1)
    n[#n + 1] = { 169, 8 + T, 8, 16, "ui", 0x540, 1 }
    number(n, string.format("%02d", minutes), "left", 172, 8 + T, 6, 0x5C0, 1)
    return n
  end)
  out.desc = A.text(d.message or "Tap a passport for Bros. Info.", "white", 224)
  return out
end

-- ---- Bros. Info --------------------------------------------------------------------------------------------------
local PORTRAIT = {
  mario = { { 8, 15, 64, 64, "portraits", 0x2400, 10 }, { 53, 39, 16, 32, "portraits", 0x1800, 11 },
    { 48, 6, 32, 64, "portraits", 0x2000, 11 }, { 16, 14, 64, 64, "portraits", 0, 10 },
    { 16, 62, 32, 16, "portraits", 0x800, 10 }, { 48, 54, 32, 32, "portraits", 0x900, 10 },
    { 8, 14, 64, 64, "portraits", 0x3000, 10 } },
  luigi = { { 8, 15, 64, 64, "portraits", 0x2400, 10 }, { 25, 29, 32, 16, "portraits", 0x1A00, 11 },
    { 17, 5, 64, 64, "portraits", 0xC00, 11 }, { 28, 60, 32, 16, "portraits", 0x1400, 11 },
    { 39, 29, 32, 32, "portraits", 0x2C00, 11 }, { 8, 36, 32, 32, "portraits", 0x1C00, 10 },
    { 8, 68, 32, 16, "portraits", 0x1E00, 10 }, { 8, 14, 64, 64, "portraits", 0x3000, 10 } },
}
for _, parts in pairs(PORTRAIT) do                  -- all of them show through the round window
  for _, q in ipairs(parts) do q[9] = true end
end
local INFO_LABELS = {
  { 72, 40, 32, 16, "ui", 0x1400, 2 }, { 72, 64, 32, 16, "ui", 0x1500, 2 },
  { 168, 24, 32, 16, "ui", 0x1600, 2 }, { 168, 40, 32, 16, "ui", 0x1700, 2 }, { 168, 56, 32, 16, "ui", 0x1800, 2 },
  { 168, 72, 32, 16, "stache", 0x500, 2 }, slash(128, 50), slash(128, 74),
}

function S.info(d)
  local out = {}
  local who = d.who
  local b = (who == "luigi") and d.luigi or d.mario
  local gear = d.gear[who]
  out.bg = case(0)
  local under = A.canvas()
  if who == "luigi" then
    A.rows(under, 0, "notes", 0, 2); A.rows(under, 2, "notesL", 2, 18)
  else
    A.rows(under, 0, "notes", 0, 20)
  end
  A.rows(under, 20, "strip", 17, 3)
  tabBar(out, under, "info")
  local over = A.canvas()
  A.rows(over, 0, who == "luigi" and "infoL" or "infoM", 0, 17)
  out.win = A.picture(under, over)
  out.back1, out.back2 = "", ""

  pictures(out, "s", "info", who .. (gear[1] and "p" or "") .. (gear[2] and "b" or "") .. (gear[3] and "a" or ""), function()
    local l = add(add({}, PORTRAIT[who]), INFO_LABELS)
    if gear[1] then l[#l + 1] = { 13, 97, 8, 8, "ui", who == "luigi" and 0x3780 or 0x37A0, 2 } end
    if gear[2] then l[#l + 1] = { 13, 108, 8, 8, "ui", 0x3740, 2 } end
    if gear[3] then l[#l + 1] = { 13, 119, 8, 8, "ui", 0x37C0, 2 } end
    return l
  end)
  local sig = table.concat({ who, b.level, b.hp, b.maxHp, b.bp, b.maxBp, b.pow, b.def, b.speed, b.stache, b.exp, b.next }, ",")
  pictures(out, "n", "infoNums", sig, function()
    local n = {}
    number(n, b.level, "center", 152, 24)
    number(n, b.hp, "center", 116, 40); number(n, b.maxHp, "center", 148, 44)
    number(n, b.bp, "center", 116, 64); number(n, b.maxBp, "center", 148, 68)
    number(n, b.pow, "center", 212, 24); number(n, b.def, "center", 212, 40)
    number(n, b.speed, "center", 212, 56); number(n, b.stache, "center", 212, 72)
    number(n, b.exp, "right", 224, 104); number(n, b.next, "right", 224, 128)
    return n
  end)
  for i = 1, 3 do
    out["eq" .. i] = A.text(gear[i] and A.fit(gear[i].name, 100) or "-----", "dark", 104)
  end
  local pickd = d.eq and gear[d.eq]
  out.desc = A.text(A.fit(pickd and pickd.desc or "Tap a piece of gear to read about it.", 220), "white", 224)
  return out
end

-- ---- the list pages (Items / Beans, Battle, Setup): the game's Items screen with a longer panel --------------------
local ROWS = 8
S.ROWS = ROWS
local STRIP_DY = 24      -- the brothers' strip sits this much lower than in the game, to give the list two more rows

local STRIP = {
  { 136, 100, 32, 16, "ui", 0x1400, 2 }, { 136, 116, 32, 16, "ui", 0x1500, 2 },
  { 24, 100, 32, 16, "ui", 0x1400, 2 }, { 24, 116, 32, 16, "ui", 0x1500, 2 },
  slash(194, 108), slash(194, 124), slash(82, 108), slash(82, 124),
}

local function listPage(out, d, page)
  out.bg = case(0)
  pictures(out, "back", "stripBack", "", function()
    local l = {}
    doll(l, "m", 124, 92 + STRIP_DY); doll(l, "l", 12, 84 + STRIP_DY)
    photo(l, 120, 88 + STRIP_DY); photo(l, 8, 88 + STRIP_DY)
    return l
  end)
  local c = A.canvas()
  A.rows(c, 0, "list", 0, 7)
  A.rows(c, 7, "list", 4, 3)
  A.rows(c, 10, "list", 7, 3)
  A.rows(c, 13, "strip", 10, 10)
  tabBar(out, c, page)
  out.win = A.picture(c)

  local m, l = d.mario, d.luigi
  local sig = table.concat({ m.hp, m.maxHp, m.bp, m.maxBp, l.hp, l.maxHp, l.bp, l.maxBp }, ",")
  pictures(out, "n", "stripNums", sig, function()
    local n = {}
    local y = 100 + STRIP_DY
    number(n, m.hp, "right", 192, y); number(n, m.maxHp, "left", 200, y)
    number(n, m.bp, "right", 192, y + 16); number(n, m.maxBp, "left", 200, y + 16)
    number(n, l.hp, "right", 80, y); number(n, l.maxHp, "left", 88, y)
    number(n, l.bp, "right", 80, y + 16); number(n, l.maxBp, "left", 88, y + 16)
    return n
  end)
end

-- d.rows: up to 8 of { name, value, sel, dim, icon = tile offset or nil }
local function fillRows(out, rows, nameW)
  for i = 1, ROWS do
    local r = rows[i]
    out["r" .. i] = r and A.text(A.fit(r.name, r.value and nameW or 108), r.sel and "white" or "grey", 112) or ""
    out["q" .. i] = r and r.value and A.text(r.value, r.sel and "white" or "grey", 64, "right") or ""
  end
end

local function listSprites(out, sig, build)
  pictures(out, "s", "list", sig, function()
    local l = add({}, STRIP, STRIP_DY)
    build(l)
    return l
  end)
end

local function rowSig(rows)
  local t = {}
  for i = 1, ROWS do
    local r = rows[i]
    t[#t + 1] = r and ((r.icon or "-") .. (r.sel and "*" or "")) or ""
  end
  return table.concat(t, ",")
end

local function rowMarks(l, rows)
  for i = 1, ROWS do
    local r = rows[i]
    if r then
      if r.sel then l[#l + 1] = { 57, 4 + 11 * (i - 1), 16, 16, "cursor", 0, 0 } end
      if r.icon then l[#l + 1] = { 70, 9 + 11 * (i - 1), 8, 8, "ui", r.icon, 2 } end
    end
  end
end

function S.items(d)
  local out = {}
  listPage(out, d, "items")
  fillRows(out, d.rows, 92)
  local up, down, beans = d.more.up, d.more.down, d.tab == "beans"
  listSprites(out, "items," .. rowSig(d.rows) .. tostring(up) .. tostring(down) .. tostring(beans), function(l)
    rowMarks(l, d.rows)
    l[#l + 1] = { 32, 4, 32, 32, "ui", beans and 0x4400 or 0x4000, 2 }          -- toad head / bean
    l[#l + 1] = { 8, 48, 16, 16, "ui", 0x4600, 2 }                              -- pouch marks: items, beans
    l[#l + 1] = { 0, 40, 32, 32, "ui", 0xA00, 0 }
    l[#l + 1] = { 32, 48, 16, 16, "ui", 0x4700, 2 }
    l[#l + 1] = { 24, 40, 32, 32, "ui", 0xA00, 0 }
    if up then l[#l + 1] = { 124, 0, 8, 8, "ui", 0x8E0, 2 } end
    if down then l[#l + 1] = { 124, 97, 8, 8, "ui", 0x8E0, 2, 2 } end
  end)
  out.desc = A.text(A.fit(d.message, 220), "white", 224)
  return out
end

function S.battle(d)
  local out = {}
  listPage(out, d, "battle")
  fillRows(out, d.foeRows, 72)
  listSprites(out, "battle," .. rowSig(d.foeRows), function(l)
    rowMarks(l, d.foeRows)
    l[#l + 1] = { 32, 4, 32, 32, "ui", 0x4000, 2 }
  end)
  out.desc = A.text(A.fit(d.foeText, 220), "white", 224)
  return out
end

function S.settings(d)
  local out = {}
  listPage(out, d, "settings")
  fillRows(out, { { name = "Game Changes", sel = true }, false, { name = "On: tap a mushroom," },
    { name = "then a brother, and" }, { name = "the pack uses it." } }, 120)
  out.on = A.text("On", "white", 32, "right")
  out.off = A.text("Off", "grey", 32, "right")
  listSprites(out, "settings", function(l)
    l[#l + 1] = { 57, 4, 16, 16, "cursor", 0, 0 }
    l[#l + 1] = { 32, 4, 32, 32, "ui", 0x4000, 2 }
  end)
  out.desc = A.text("Tap Game Changes to choose on or off.", "white", 224)
  return out
end

-- ---- waiting: the closed passports --------------------------------------------------------------------------------
function S.waiting(d)
  local out = {}
  passports(out, d, function(c)
    A.tabs(c, { { 12, 6, true } })
  end)
  pictures(out, "s", "waitingArt", "", function() return add({}, ROOT, T) end)
  out.desc = A.text("Waiting for the game...", "white", 224)
  out.open = A.text("Open", "dark", 48, "center")
  return out
end

return S
