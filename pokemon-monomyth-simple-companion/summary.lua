-- The Pokemon summary screen, drawn like the game's: five pages (INFO, SKILLS, MOVES, CONTEST MOVES, RIBBONS) with the
-- game's backdrop and windows (recorded tilemaps, pixels read from the ROM). The pack paints what the game draws live
-- on top: names, numbers, the HP and EXP bars, the type chips. Positions are measured on the game's screen.

local G = pack.require("gfx")
local D = pack.require("data")
local S = pack.require("scene")
local SC = pack.require("scenes_summary")

local PAGES = { SC.s0, SC.s1, SC.s2, SC.s3, SC.s4 }

-- the type chips: 32x16 each (8 tiles) in one LZ sheet in type order, then the five contest categories; three
-- palettes shared by all of them, picked per chip from a table
local CHIPS, CHIP_PAL, CHIP_BANKS = 0x08D6E048, 0x08AC66B0, 0x08D6EA80
-- the HP and EXP bars: a tile per fill (0..8 pixels), then the two left caps and the right cap
local HP_BAR, EXP_BAR = 0x08AC54A8, 0x08AC53F0

-- text: dark letters with a light shadow on the white windows, white letters with a dark shadow on the backdrop
local TXT = G.bank{ [1] = G.rgb("#393142"), [2] = G.rgb("#c6ded6"), [3] = G.rgb("#ffffff"), [4] = G.rgb("#3152ce"),
  [5] = G.rgb("#a5c6f7"), [6] = G.rgb("#ce3152"), [7] = G.rgb("#f7a5c6"), [8] = G.rgb("#08ad9c"), [9] = G.rgb("#31e7bd") }
local DARK, LIGHT, WHITE = 1, 2, 3
local VALUE = "normal"

-- positions, in screen pixels (the text's top left)
local TOP = { lv = { 4, 0 }, name = { 40, 0 }, sex = { 104, 0 } }
local INFO = { no = { 58, 29 }, name = { 58, 46 }, ot = { 58, 81 }, id = { 58, 97 }, item = { 139, 111 },
  memo = { 8, 129 }, memoPitch = 14 }
local SKILLS = { atk = { 67, 30 }, pitch = 17, hp = { 212, 23 }, ability = { 15, 133 }, abilityText = { 6, 145 },
  exp = { 236, 118 }, next = { 236, 130 }, expLabel = { 100, 117 }, nextLabel = { 111, 130 } }
local MOVES = { name = { 8, 20 }, pp = { 126, 21 }, pitch = 20, ppDy = 1 }

local function right(c, xEnd, y, codes, font, face, shadow)
  c:text(xEnd - G.width(codes, font), y, codes, font, face, shadow)
end

local function levelCodes(level)
  local codes = { 0x105 }
  for _, k in ipairs(G.num(level)) do codes[#codes + 1] = k end
  return codes
end

local function paintTop(c, d)
  local m = d.m
  c:text(TOP.lv[1], TOP.lv[2], levelCodes(m.level), "normal", DARK, LIGHT)
  c:text(TOP.name[1], TOP.name[2], m.nick, "normal", DARK, LIGHT)
  if m.gender == "m" then c:text(TOP.sex[1], TOP.sex[2], { 0xB5 }, "normal", 4, 5)
  elseif m.gender == "f" then c:text(TOP.sex[1], TOP.sex[2], { 0xB6 }, "normal", 6, 7) end
end

local function paintInfo(c, d)
  local dex = string.format("%03d", d.dex)
  c:text(INFO.no[1], INFO.no[2], G.enc(dex), VALUE, WHITE, DARK)
  c:text(INFO.name[1], INFO.name[2], d.species, VALUE, WHITE, DARK)
  c:text(INFO.ot[1], INFO.ot[2], d.ot, VALUE, WHITE, DARK)
  c:text(INFO.id[1], INFO.id[2], G.enc(string.format("%05d", d.id)), "normal", WHITE, DARK)
  c:text(INFO.item[1], INFO.item[2], d.itemName, "normal", DARK, LIGHT)
  for i, line in ipairs(d.memo) do
    c:text(INFO.memo[1], INFO.memo[2] + (i - 1) * INFO.memoPitch, line, "normal", DARK, LIGHT)
  end
end

local function paintSkills(c, d)
  local m = d.m
  local stats = { m.atk, m.def, m.spatk, m.spdef, m.speed }
  for i, v in ipairs(stats) do
    right(c, SKILLS.atk[1] + 18, SKILLS.atk[2] + (i - 1) * SKILLS.pitch, G.num(v), "normal", WHITE, DARK)
  end
  right(c, SKILLS.hp[1], SKILLS.hp[2], G.enc(string.format("%2d/%3d", m.hp, m.maxHp)), "normal", DARK, LIGHT)
  c:text(SKILLS.ability[1], SKILLS.ability[2], d.ability, "normal", DARK, 9)
  c:text(SKILLS.abilityText[1], SKILLS.abilityText[2], d.abilityText, "normal", DARK, LIGHT)
  c:text(SKILLS.expLabel[1], SKILLS.expLabel[2], G.enc("Exp. Points"), "normal", WHITE, 9)
  c:text(SKILLS.nextLabel[1], SKILLS.nextLabel[2], G.enc("Next Lv."), "normal", WHITE, 9)
  right(c, SKILLS.exp[1], SKILLS.exp[2], G.num(d.exp), "normal", DARK, LIGHT)
  right(c, SKILLS.next[1], SKILLS.next[2], G.num(d.toNext), "normal", DARK, LIGHT)
end

local function paintMoves(c, d)
  for i = 1, 4 do
    local mv = d.moves[i]
    local y = MOVES.name[2] + (i - 1) * MOVES.pitch
    if mv then
      c:text(MOVES.name[1], y, mv.name, "normal", DARK, LIGHT)
      local x = c:text(MOVES.pp[1], y + MOVES.ppDy + 1, G.enc("PP"), "small", WHITE, 8)
      c:text(x, y + 1, G.enc(string.format("%d/%d", mv.pp, mv.max)), "normal", WHITE, 8)
    else
      c:text(MOVES.name[1], y, G.enc("-"), "normal", DARK, LIGHT)
      c:text(MOVES.pp[1] + 28, y + 1, G.enc("--"), "normal", WHITE, 8)
    end
  end
end

-- ---- sprites -----------------------------------------------------------------------------------------------------

local function chip(obj, kind, x, y)
  local sheet = G.lz(CHIPS)
  local bank = mem.u8(CHIP_PAL + kind)
  if bank < 13 or bank > 15 then bank = 13 end
  obj:add(sheet:sub(kind * 256 + 1, kind * 256 + 256), G.rom(CHIP_BANKS + (bank - 13) * 32, 32), x, y, 32, 16)
end

-- A bar of 8-pixel parts: two left caps, `n` fill parts, a right cap. `fill` is in pixels out of 8 * n.
local function bar(obj, sheet, pal, x, y, n, fill)
  local tiles = G.lz(sheet)
  local function part(i) return tiles:sub(i * 32 + 1, i * 32 + 32) end
  obj:add(part(9), pal, x, y, 8, 8)
  obj:add(part(10), pal, x + 8, y, 8, 8)
  for k = 0, n - 1 do
    local px = math.max(0, math.min(8, fill - 8 * k))
    obj:add(part(px), pal, x + 16 + 8 * k, y, 8, 8)
  end
  obj:add(part(11), pal, x + 16 + 8 * n, y, 8, 8)
end

-- The HP bar is green; the game turns it yellow at half and red at a fifth (colours 1 and 2 of its palette).
local function hpPalette(base, hp, maxHp)
  local pct = maxHp > 0 and hp / maxHp or 0
  local light, dark
  if pct <= 0.2 then light, dark = "\223\025", "\248\000"
  elseif pct <= 0.5 then light, dark = "\095\043", "\223\034" end
  if not light then return base end
  return base:sub(1, 2) .. light .. dark .. base:sub(7)
end

local function sprites(sc, page, d)
  local obj = G.obj()
  local pal3 = S.obank(sc, 3)
  if page == 0 then
    chip(obj, d.m.type1, 58, 64)
    if d.m.type2 ~= d.m.type1 then chip(obj, d.m.type2, 94, 64) end
  elseif page == 1 then
    local m = d.m
    local hp = 0
    if m.maxHp > 0 and m.hp > 0 then hp = math.max(1, math.min(48, m.hp * 48 // m.maxHp)) end
    bar(obj, HP_BAR, hpPalette(pal3, m.hp, m.maxHp), 172, 18, 6, hp)
    local span = math.max(1, d.expTo - d.expFrom)
    local fill = m.level >= 100 and 0 or math.max(0, math.min(64, (d.exp - d.expFrom) * 64 // span))
    bar(obj, EXP_BAR, pal3, 156, 111, 8, fill)
  elseif page == 2 or page == 3 then
    for i, mv in ipairs(d.moves) do
      chip(obj, page == 2 and mv.kind or mv.contest, 83, 20 * i)
    end
  end
  -- the chips and bars are the pack's own; the party ball stays
  S.sprites(sc, obj, function(s) return s.tile ~= 256 end)
  return obj:image()
end

local P = {}

function P.load()
  G.warm("normal", "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz é.?!'-,0123456789/")
  G.warm("small", "PP")
end

P.PAGES = #PAGES

-- st: { slot = 0..5, page = 0..4 }
function P.draw(st)
  local page = st.page or 0
  local sc = PAGES[page + 1]
  local m = D.mon(st.slot or 0)
  local d = D.details(m)
  local out = { bg = S.layer(sc, 2, { opaque = true }), box = S.layer(sc, 1), win = S.layer(sc, 0) }
  local key = table.concat({ page, table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.species, m.personality, m.item,
    d.exp }, ",")
  for _, mv in ipairs(d.moves) do key = key .. "," .. mv.id .. ":" .. mv.pp end
  out.txt = G.picture("summaryText", key, 240, 160, TXT, function(c)
    paintTop(c, d)
    if page == 0 then paintInfo(c, d)
    elseif page == 1 then paintSkills(c, d)
    elseif page == 2 or page == 3 then paintMoves(c, d) end
  end)
  out.obj = sprites(sc, page, d)
  out.mon = (m.species >= 1 and m.species <= 405) and ("asset:pokemon/" .. m.species .. ".png") or ""
  out.tabs = true
  -- from the battle page the name bar goes back there
  out.back = not st.battle
  out.fight = st.battle or false
  out.own = true
  return out
end

return P
