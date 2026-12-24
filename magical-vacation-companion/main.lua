-- Magical Vacation (Japan, AMVJ) companion. Live from RAM; names, portraits and digits are drawn from the player's ROM.
-- Addresses and how they were found: NOTES.md.

local STRUCT, FORM, FORM_MENU = 0x0202A060, 0x0202D7A0, 0x0203BB36
local MONEY, TIME = 0x0202D7AC, 0x0203BB5C
local ITEMS, SPIRITS, HERO = 0x0202D7B2, 0x0202D9B0, 0x0202D9D0
local MENU_PTR, MENU_STAT = 0x0203B6D0, 0x0203B6E8     -- filled by the game's START menu only

local FONT = 0x086035AB
local T_ITEM, T_SPELL, T_CHAR, T_SPIRIT = 0x0822731C, 0x08228454, 0x0822A1EC, 0x0822A454
local FACE, FACE_PAL = 0x086146AC, 0x08625E2C
local DIG_TOP, DIG_BOT = 0x0879AA14, 0x0879AE14

local BLACK = string.rep("\0", 32)
local DIG_PAL = string.char(0x7d, 0x63, 0xdf, 0xef, 0x9b, 0xef, 0x77, 0x6f, 0x33, 0x67, 0xaf, 0x5e, 0x2b, 0x5a,
  0x9c, 0x18, 0x5f, 0x29, 0x1f, 0xb2, 0x84, 0x63, 0xf6, 0x83, 0xdf, 0x59, 0x77, 0xfe, 0x76, 0xc2, 0x4c, 0x21)

local view = { pop = nil, qty = 1, note = nil, noteT = 0, who = 1, tab = 0, cat = 0, top = 0, item = nil, spirit = 0, cell = nil, msg = nil, msgT = 0 }

-- ------------------------------------------------------------------ strips
local cache = {}

local function strip(key, build)
  local t = cache[key]
  if not t then
    local tiles, w, pal = build()
    t = { tiles = tiles, palette = pal, width = w, height = 16 }
    cache[key] = t
  end
  return gfx.decode(t)
end

-- codes of the game's 12 x 16 font, black on nothing; n = the field's length in characters (even, at most 20)
local function nameImg(codes, n)
  if not codes or #codes == 0 then return "" end
  n = n or 8
  return strip("n" .. n .. ":" .. table.concat(codes, ","), function()
    local w, px = n * 12, {}
    for i = 1, math.min(#codes, n) do
      local g = mem.read(FONT + codes[i] * 32, 32)
      for y = 0, 15 do
        local bits = g:byte(y + 1) + g:byte(y + 17) * 256
        for x = 0, 11 do
          if bits >> x & 1 == 1 then px[y * w + (i - 1) * 12 + x] = 1 end
        end
      end
    end
    local out = {}
    for ty = 0, 1 do
      for tx = 0, w // 8 - 1 do
        for y = 0, 7 do
          local row = (ty * 8 + y) * w + tx * 8
          for x = 0, 6, 2 do
            out[#out + 1] = string.char((px[row + x] or 0) + (px[row + x + 1] or 0) * 16)
          end
        end
      end
    end
    return table.concat(out), w, BLACK
  end)
end

-- the pack's own words in the game's font: code of the first character of each run of the font sheet
local CODE = { [" "] = 0x20, ["ー"] = 0x5B, ["？"] = 0x3F, ["！"] = 0x21, ["っ"] = 0x5E, ["ッ"] = 0x5F }
do
  local function run(first, chars, step)
    local c = first
    for _, u in utf8.codes(chars) do CODE[utf8.char(u)] = c; c = c + step end
  end
  run(0x41, "ABCDEFGHIJKLMNOPQRSTUVWXYZ", 1)
  run(0x70, "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんゔがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ", 2)
  run(0x71, "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲンヴガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポ", 2)
  run(0x60, "ぁぃぅぇぉゃゅょ", 2)
  run(0x61, "ァィゥェォャュョ", 2)
end

local function textImg(s, n)
  local t = {}
  for _, u in utf8.codes(s) do t[#t + 1] = CODE[utf8.char(u)] or 0x20 end
  return nameImg(t, n)
end

local function codesAt(addr, n)
  local s, t = mem.read(addr, (n or 8) * 2), {}
  for i = 1, #s - 1, 2 do
    local c = s:byte(i) * 256 + s:byte(i + 1)
    if c == 0xFFFF then break end
    t[#t + 1] = c
  end
  return t
end

-- ':' and '/' have no tile next to the digits, so they are drawn here
local function mark(pts)
  local px = {}
  for _, p in ipairs(pts) do
    for dy = -1, 1 do
      for dx = -1, 1 do
        local i = (p[2] + dy) * 8 + p[1] + dx
        px[i] = px[i] or 14
      end
    end
  end
  for _, p in ipairs(pts) do px[p[2] * 8 + p[1]] = 2 end
  local t = {}
  for y = 0, 15 do
    for x = 0, 6, 2 do t[#t + 1] = string.char((px[y * 8 + x] or 0) + (px[y * 8 + x + 1] or 0) * 16) end
  end
  local s = table.concat(t)
  return { s:sub(1, 32), s:sub(33, 64) }
end
local MARKS = {
  [":"] = mark({ { 3, 8 }, { 4, 8 }, { 3, 12 }, { 4, 12 } }),
  ["/"] = mark({ { 6, 5 }, { 5, 6 }, { 5, 7 }, { 4, 8 }, { 3, 9 }, { 3, 10 }, { 2, 11 }, { 1, 12 }, { 1, 13 } }),
  [" "] = { string.rep("\0", 32), string.rep("\0", 32) },
  ["-"] = mark({ { 2, 9 }, { 3, 9 }, { 4, 9 }, { 5, 9 } }),
}

local function numImg(s)
  return strip("d" .. s, function()
    local top, bot = {}, {}
    for ch in s:gmatch(".") do
      local m = MARKS[ch]                          -- "[]" = the two halves of the money sign
      if ch == "[" then m = { mem.read(0x086299AC, 32), mem.read(0x086299EC, 32) } end
      if ch == "]" then m = { mem.read(0x086299CC, 32), mem.read(0x08629A0C, 32) } end
      if m then
        top[#top + 1], bot[#bot + 1] = m[1], m[2]
      else
        local d = tonumber(ch) or 0
        top[#top + 1] = mem.read(DIG_TOP + d * 32, 32)
        bot[#bot + 1] = mem.read(DIG_BOT + d * 32, 32)
      end
    end
    return table.concat(top) .. table.concat(bot), #s * 8, DIG_PAL
  end)
end

local function right(v, n) local s = tostring(v); return numImg(string.rep(" ", math.max(0, n - #s)) .. s) end


local function faceImg(id) return gfx.decode({ tiles = FACE + id * 0x200, palette = FACE_PAL + id * 0x20,
                                                width = 32, height = 32 }) end

-- ------------------------------------------------------------------ game state
local function formation()
  local cells = {}
  for i = 0, 5 do
    local v = mem.u16(FORM + i * 2)
    if v > 16 then return nil end
    cells[i] = v
  end
  return cells
end

local function member(id)
  local raw, v = mem.read(STRUCT + id * 0x110, 0x110), {}
  local function bits(off, w)
    local byte, sh = off // 8, off % 8
    local n = raw:byte(byte + 1) + raw:byte(byte + 2) * 256 + raw:byte(byte + 3) * 65536
    return n >> sh & ((1 << w) - 1)
  end
  v.id, v.lv = id, bits(45, 7)
  v.hp, v.maxHp, v.mp, v.maxMp = bits(55, 10), bits(69, 10), bits(83, 10), bits(97, 10)
  local function u16(off) return raw:byte(off + 1) + raw:byte(off + 2) * 256 end
  v.armor, v.magic, v.level = {}, {}, {}
  for i = 0, 4 do v.armor[i] = u16(0x20 + i * 2) end
  for i = 0, 7 do v.magic[i] = u16(0xCC + i * 2) end
  v.element = nil
  for e = 0, 15 do
    v.level[e] = u16(0x4C + e * 2)
    if v.level[e] > 0 and (not v.element or v.level[e] > v.level[v.element]) then v.element = e end
  end
  return v
end

-- members in the game's order (by character id), or nil while the game has no party yet
local function party()
  local cells = formation()
  if not cells then return nil end
  local ids, seen = {}, {}
  for i = 0, 5 do
    local v = cells[i]
    if v > 0 and not seen[v - 1] then seen[v - 1] = true; ids[#ids + 1] = v - 1 end
  end
  if #ids == 0 then return nil end
  table.sort(ids)
  local list = {}
  for _, id in ipairs(ids) do
    local m = member(id)
    if m.lv == 0 or m.maxHp == 0 or m.hp > m.maxHp then return nil end
    list[#list + 1] = m
  end
  return list, cells
end

local function charName(id)
  if id <= 1 then return codesAt(HERO) end
  return codesAt(T_CHAR + (id - 1) * 16)
end

-- derived stats: only the game's menu computes them; keep the last ones it showed for this party
local stats = {}
local function readStats(list)
  for k, m in ipairs(list) do
    if mem.u32(MENU_PTR + (k - 1) * 4) ~= STRUCT + m.id * 0x110 then return end
  end
  for k, m in ipairs(list) do
    local a = MENU_STAT + (k - 1) * 0x1C
    local s = { mem.u16(a), mem.u16(a + 2), mem.u16(a + 4), mem.u16(a + 6), mem.u16(a + 8) }
    local shown = table.concat(s, ",")
    local old = stats[m.id]
    if s[1] > 0 and s[1] < 1000 and s[5] <= 100 and (not old or old.shown ~= shown) then
      stats[m.id] = { s = s, shown = shown, lv = m.lv, armor = table.concat(m.armor, ",", 0, 4) }
    end
  end
end

local function category(i)
  if i >= 24 and i <= 33 then return 0 end                               -- gummies, tails
  if (i >= 50 and i <= 99) or (i >= 134 and i <= 208) then return 1 end   -- gear, seals
  if i >= 100 and i <= 133 then return 2 end                             -- shells, stones, fruit, kirara
  return 3
end

local ROWS = 7
local CATS = { "かいふくアイテム", "そうびアイテム", "MDパーツ", "そのたアイテム" }
local function bag(cat)
  local raw, list = mem.read(ITEMS, 510), {}
  for i = 0, 254 do
    local n = raw:byte(i * 2 + 1) + raw:byte(i * 2 + 2) * 256
    if n > 0 and n <= 999 and category(i) == cat then list[#list + 1] = { id = i, n = n } end
  end
  return list
end

-- the gummies the game lets you use from the field: what they restore (measured in the game)
local HEAL = { [24] = { "hp", 30 }, [25] = { "hp", 120 }, [26] = { "hp", 500 }, [27] = { "mp", 50 }, [28] = { "mp", 200 } }
local FIELD = { hp = { 55, 10, "maxHp" }, mp = { 83, 10, "maxMp" } }      -- bit offset, width in the struct
local KEYS = 24                                                            -- ids below are books, maps and keys

local function count(id) return mem.u16(ITEMS + id * 2) end

local function setBits(base, off, w, v)         -- rewrite a bit field, keeping its neighbours
  local first, sh = off // 8, off % 8
  local raw = mem.read(base + first, 3)
  local n = raw:byte(1) + raw:byte(2) * 256 + raw:byte(3) * 65536
  n = n & ~(((1 << w) - 1) << sh) | (v << sh)
  for i = 0, (sh + w - 1) // 8 do
    if not mem.write8(base + first + i, n >> (i * 8) & 255) then return false end
  end
  return true
end

-- ------------------------------------------------------------------ actions
local function say(s) view.msg, view.msgT = s, 12 end

actions = {}
function actions.pickChar(i) view.who = tonumber(i) + 1 end
function actions.pickTab(i) view.tab = tonumber(i) end
function actions.pickCat(i) view.cat, view.top, view.item, view.pop = tonumber(i), 0, nil, nil end
function actions.pickItem(i)
  view.item, view.qty, view.noteT = tonumber(i), 1, 0
  view.pop = view.item < KEYS and "info" or "menu"
end
function actions.closePop() view.pop = nil end
function actions.keepPop() end
function actions.popUse() if HEAL[view.item] then view.pop, view.noteT = "use", 0 end end
function actions.popDrop() if view.item and view.item >= KEYS then view.pop, view.qty = "drop", 1 end end
function actions.qtyStep(d)
  local n = view.item and count(view.item) or 0
  if n < 1 then return end
  view.qty = (view.qty - 1 + tonumber(d)) % n + 1          -- wraps like the game's counter
end

local function note(s) view.note, view.noteT = s, 12 end
local REFUSED = "せっていで ゆるす"

function actions.drop()
  local id = view.item
  if view.pop ~= "drop" or not id or id < KEYS then return end
  local n = count(id)
  if n < 1 then view.pop = nil; return end
  if not mem.write16(ITEMS + id * 2, n - math.min(view.qty, n)) then return note(REFUSED) end
  view.pop = nil
end

function actions.useOn(k)
  local id, heal = view.item, HEAL[view.item]
  local list = party()
  local m = list and list[tonumber(k) + 1]
  if view.pop ~= "use" or not heal or not m then return end
  local n = count(id)
  if n < 1 then view.pop = nil; return end
  local f = FIELD[heal[1]]
  local cur, max = m[heal[1]], m[f[3]]
  if m.hp == 0 then return note("つかえません") end
  if cur >= max then return note("まんたんです") end
  if not mem.write16(ITEMS + id * 2, n - 1) then return note(REFUSED) end
  setBits(STRUCT + m.id * 0x110, f[1], f[2], math.min(max, cur + heal[2]))
  note("かいふく！")
  if n == 1 then view.pop = nil end
end
function actions.scrollItems(d) view.top = math.max(0, view.top + tonumber(d) * ROWS) end
function actions.pickSpirit(i) view.spirit = tonumber(i) end
function actions.pickFace(k)                   -- a face under the board picks that member's cell
  local list, cells = party()
  local m = list and list[tonumber(k) + 1]
  if not m then return end
  for i = 0, 5 do if cells[i] == m.id + 1 then view.cell = i end end
end

-- formation: tap a member, then the cell to move to; the two cells trade places
function actions.pickCell(i)
  i = tonumber(i)
  local list, cells = party()
  if not list then return end
  if not view.cell then
    if cells[i] > 0 then view.cell = i end
    return
  end
  local a, b = view.cell, i
  view.cell = nil
  if a == b then return end
  local va, vb = cells[a], cells[b]
  local mirrored = true                       -- the menu's working copy, only while it matches the saved one
  for k = 0, 5 do if mem.u8(FORM_MENU + k) ~= cells[k] then mirrored = false end end
  if not (mem.write16(FORM + a * 2, vb) and mem.write16(FORM + b * 2, va)) then
    return say("せっていで ゆるす")
  end
  if mirrored then mem.write8(FORM_MENU + a, vb); mem.write8(FORM_MENU + b, va) end
  say("いれかえたよ")
end

-- ------------------------------------------------------------------ update
function update(ui)
  local list, cells = party()
  if not list then
    view.cell, view.item, view.pop = nil, nil, nil
    return { waiting = true, ready = false, w1 = textImg("MAGICAL VACATION", 16), w2 = textImg("ゲームを はじめてね", 10) }
  end
  readStats(list)
  local page = ui.page or "party"
  if ui.pvTab then view.tab = tonumber(ui.pvTab) end   -- preview kit: states without a tap
  if ui.pvCat then view.cat = tonumber(ui.pvCat) end
  if ui.pvItem then view.item = tonumber(ui.pvItem) end
  if ui.pvPop then view.pop = ui.pvPop end
  if page ~= "items" then view.pop = nil end
  if ui.pvCell then view.cell = tonumber(ui.pvCell) end
  if view.who > #list then view.who = 1 end
  local who = list[view.who]
  local d = { waiting = false, ready = true,
              navParty = page == "party" or page == "status", navItems = page == "items",
              navSpirits = page == "spirits", navForm = page == "form", navSet = page == "set" }

  if page == "party" then
    d.party = {}
    for k, m in ipairs(list) do
      d.party[k] = { n = k - 1, name = nameImg(charName(m.id)), face = faceImg(m.id),
                     lvN = right(m.lv, 3), hpN = right(m.hp, 4), mpN = right(m.mp, 4) }
    end
    local f = mem.u32(TIME)
    local t = string.format("%03d:%02d", math.min(999, f // 216000), f // 3600 % 60)
    d.timeN = numImg(t)
    d.moneyN = numImg("[]" .. string.format("%7d", math.min(9999999, mem.u32(MONEY))))

  elseif page == "status" then
    for k = 1, 6 do
      d["face" .. (k - 1)] = list[k] and faceImg(list[k].id) or false
      d["sel" .. (k - 1)] = k == view.who
    end
    d.sFace, d.sName, d.sLvN = faceImg(who.id), nameImg(charName(who.id)), right(who.lv, 3)
    d.sElem = who.element and ("asset:ui/sp" .. who.element .. ".png") or false
    d.tStat, d.tArm, d.tMag, d.tLv = view.tab == 0, view.tab == 1, view.tab == 2, view.tab == 3
    if view.tab == 0 then
      d.sHpN = numImg(string.format("%4d/%4d", who.hp, who.maxHp))
      d.sMpN = numImg(string.format("%4d/%4d", who.mp, who.maxMp))
      local st = stats[who.id]
      if st and (st.lv ~= who.lv or st.armor ~= table.concat(who.armor, ",", 0, 4)) then st = nil end
      local keys = { "sStr", "sDef", "sSpd", "sSpi", "sRec" }
      for i, key in ipairs(keys) do
        d[key] = st and right(st.s[i], 3) or numImg("  -")
      end
    elseif view.tab == 1 then
      for i = 0, 4 do
        local v = who.armor[i]
        d["armor" .. i] = (v > 0 and v <= 255) and nameImg(codesAt(T_ITEM + (v - 1) * 16)) or ""
      end
    elseif view.tab == 2 then
      for i = 0, 7 do
        local v = who.magic[i]
        d["magic" .. i] = (v > 0 and v <= 138) and nameImg(codesAt(T_SPELL + (v - 1) * 16)) or ""
      end
    else
      for e = 0, 15 do d["ml" .. e] = right(who.level[e], 3) end
    end

  elseif page == "items" then
    for c = 0, 3 do d["cat" .. c] = c == view.cat end
    local all = bag(view.cat)
    view.top = math.min(view.top, math.max(0, (#all - 1) // ROWS * ROWS))
    d.catName = textImg(CATS[view.cat + 1], 10)
    d.noText = textImg("なにも ありません", 10)
    d.items, d.noItems = {}, #all == 0
    for i = view.top + 1, math.min(#all, view.top + ROWS) do
      local it = all[i]
      d.items[#d.items + 1] = { id = it.id, name = nameImg(codesAt(T_ITEM + it.id * 16)),
                                countN = right(it.n, 3), on = it.id == view.item }
    end
    local id = view.item
    if id and count(id) < 1 then view.pop = nil end
    local pop = id and view.pop or nil
    d.popOn, d.popMenu, d.popUse = pop ~= nil, pop == "menu", pop == "use"
    d.popDrop, d.popInfo = pop == "drop", pop == "info"
    if view.noteT > 0 then view.noteT = view.noteT - 1 end
    local msg = view.noteT > 0 and view.note
    d.popNote = msg and textImg(msg, 10) or ""
    if pop then
      d.popName = nameImg(codesAt(T_ITEM + id * 16))
      d.canUse = pop == "menu" and HEAL[id] ~= nil
      d.wUse, d.wDrop, d.wWho = textImg("つかう", 4), textImg("すてる", 4), textImg("だれに つかう？", 8)
      d.wInfo = textImg("ゲームで つかってね", 10)
      if pop == "use" then
        for k = 1, 6 do
          local m = list[k]
          d["uFace" .. (k - 1)] = m and faceImg(m.id) or false
          d["uVal" .. (k - 1)] = m and right(m[HEAL[id][1]], 3) or ""
        end
        d.wUnit = "asset:ui/" .. HEAL[id][1] .. ".png"
      elseif pop == "drop" then
        view.qty = math.max(1, math.min(view.qty, count(id)))
        d.qtyN = numImg(string.format("%3d/%3d", view.qty, count(id)))
      end
    end
    d.pageN = #all > 0 and numImg(string.format("%2d/%2d", view.top // ROWS + 1, (#all - 1) // ROWS + 1)) or ""

  elseif page == "spirits" then
    local raw = mem.read(SPIRITS, 32)
    for e = 0, 15 do
      d["spN" .. e] = right(math.min(99, raw:byte(e * 2 + 1)), 2)
      d["spSel" .. e] = e == view.spirit
      d["spStar" .. e] = raw:byte(e * 2 + 1) >= 7
    end
    local e = view.spirit
    d.spBig, d.spVs = "asset:ui/spbig" .. e .. ".png", "asset:ui/vs" .. e .. ".png"
    d.spName = nameImg(codesAt(T_SPIRIT + e * 16))
    local k = 0
    for _, m in ipairs(list) do            -- who in the party can use this element
      if m.level[e] > 0 then
        d["uFace" .. k], d["uLv" .. k] = faceImg(m.id), right(m.level[e], 3)
        k = k + 1
      end
    end
    for i = k, 5 do d["uFace" .. i], d["uLv" .. i] = false, "" end

  elseif page == "set" then
    d.set1 = textImg("GAME CHANGES", 12)
    d.set2 = textImg("タップで きりかえ", 10)
    d.set3 = textImg("フォーメーションの いれかえに", 16)
    d.set4 = textImg("つかいます", 6)

  elseif page == "form" then
    local at = {}
    for _, m in ipairs(list) do at[m.id + 1] = m end
    local sel = view.cell and at[cells[view.cell]] or nil
    local m = sel or who
    for i = 0, 5 do
      d["spr" .. i] = cells[i] > 0 and ("asset:spr" .. (cells[i] - 1) .. ".png") or false
      d["fSel" .. i] = view.cell == i
    end
    d.fFace, d.fName, d.fLvN = faceImg(m.id), nameImg(charName(m.id)), right(m.lv, 3)
    d.fHpN = numImg(string.format("%4d/%4d", m.hp, m.maxHp))
    d.fMpN = numImg(string.format("%4d/%4d", m.mp, m.maxMp))
    if view.msgT > 0 then view.msgT = view.msgT - 1 end
    d.fMsg = textImg(view.msgT > 0 and view.msg or (view.cell and "ばしょを タップ" or "なかまを タップ"), 10)
    for k = 1, 6 do
      d["face" .. (k - 1)] = list[k] and faceImg(list[k].id) or false
      d["sel" .. (k - 1)] = sel ~= nil and list[k] == sel
    end
  end
  return d
end

function probe()
  -- the English patch keeps the code AMVJ but moves the text; check the font and the first item name
  if game.code ~= "AMVJ" then return false, "Made for the Japanese release (AMVJ)." end
  if mem.read(T_ITEM + 24 * 16, 8) ~= string.char(0x00, 0x02, 0x00, 0x7b, 0x00, 0x77, 0x00, 0xc1) then
    return false, "Made for the original Japanese ROM, not a patched one."
  end
  return true
end
