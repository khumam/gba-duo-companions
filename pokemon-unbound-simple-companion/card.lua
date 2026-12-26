-- The trainer card, drawn like the game's: front and back. Art and the player's picture are read from the ROM, the
-- values from the save (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

local ART = R.CARD
local FLAG_BADGE1, FLAG_POKEDEX, FLAG_HOF, FLAG_MISSIONS = 0x820, 0x829, 0x82C, 0x2FB
local VAR_START, VAR_BIRTHDAY, VAR_MISSIONS = 0x5038, 0x5074, 0x501A
local STAT_HOF_TIME, STREAK = 1, 0x02028FC8
local INK, SHADOW = 14, 15
-- where the eight badges sit on the back, as the game places them
local BADGE_AT = { { 18, 23 }, { 74, 23 }, { 131, 23 }, { 187, 21 }, { 17, 60 }, { 74, 60 }, { 131, 60 }, { 187, 60 } }

local C = {}

-- The five stars, by the game's own rules.
local function stars()
  local n = 0
  if D.flag(FLAG_HOF) then n = n + 1 end
  if mem.u16(STREAK) > 99 then n = n + 1 end
  if D.flag(0x151A) and D.flag(0x151C) and D.flag(0x151E) and D.flag(0x1520) then n = n + 1 end
  if D.var(VAR_MISSIONS) >= (D.flag(0x16E6) and 84 or 75) then n = n + 1 end
  if not D.flag(0x16E4) and D.caughtCount() > 808 then n = n + 1 end
  return n
end

-- ---- the player's picture, in the skin, hair and clothes chosen for them --------------------------------------------

local function outfit(pic)
  if pic == 133 or pic == 134 then return 2 end
  if pic == 135 or pic == 136 then return 1 end
  if pic == 9 or pic == 10 then return 3 end
  return 0
end

-- Copies `n` colours, starting at colour `from`, of the ROM palette the table's entry `v` points at.
local function dye(cols, list, v, from, n)
  local raw = G.rom(mem.u32(list + v * 4) + from * 2, n * 2)
  for i = 0, n - 1 do cols[from + i + 1] = raw:sub(i * 2 + 1, i * 2 + 2) end
end

local function dyes(pic)
  local kind = outfit(pic)
  local t = { kind = kind, skin = D.var(0x5022), hair = D.var(0x5023), a = 0, b = 0 }
  if kind == 2 then t.a, t.b = D.var(0x5122), D.var(0x5123)
  elseif kind == 1 then t.a, t.b = D.var(0x5024), D.var(0x5025) end
  return t
end

-- The 16-colour palette `raw` in the colours chosen for the player; `t.kind` says which clothes the art wears.
function C.recolor(raw, t)
  local cols = {}
  for i = 1, 16 do cols[i] = raw:sub(i * 2 - 1, i * 2) end
  if t.kind ~= 0 then
    if t.skin >= 1 and t.skin <= 4 then dye(cols, ART.skin, t.skin, 1, 3) end
    if t.kind ~= 3 and t.hair >= 1 and t.hair <= 15 then dye(cols, ART.hair, t.hair, 4, 3) end
    if t.kind == 2 then
      if t.a >= 1 and t.a <= 13 then dye(cols, ART.cloth, t.a, 7, 3) end
      if t.b >= 1 and t.b <= 13 then dye(cols, ART.trim, t.b, 10, 2) end
    elseif t.kind == 1 then
      if t.a >= 1 and t.a <= 10 then dye(cols, ART.cloth2, t.a, 7, 2) end
      if t.b >= 1 and t.b <= 17 then dye(cols, ART.trim2, t.b, 9, 2) end
    end
  end
  return table.concat(cols)
end

local pics = {}
local function picture(pic, t)
  local key = table.concat({ pic, t.skin, t.hair, t.a, t.b }, ".")
  local p = pics[key]
  if p then return p[1], p[2] end
  p = { G.lz(mem.u32(ART.pics + pic * 8)):sub(1, 2048), C.recolor(G.lz(mem.u32(ART.picPals + pic * 8)), t) }
  pics = { [key] = p }
  return p[1], p[2]
end

-- ---- what the card says ---------------------------------------------------------------------------------------------

local function read()
  local sb1, sb2 = mem.u32(R.SB1_PTR), mem.u32(R.SB2_PTR)
  local key = mem.u32(sb2 + 0xF20)
  local gender = mem.u8(sb2 + 0x08) == 1 and 1 or 0
  local pic = D.var(0x4060 + gender)
  if pic == 0 then pic = 0x87 + gender end
  local d = {
    name = G.str(sb2, 7),
    id = mem.u16(sb2 + 0x0A),
    money = mem.u32(sb1 + R.SB1_MONEY) ~ key,
    hours = mem.u16(sb2 + 0x0E),
    minutes = mem.u8(sb2 + 0x10),
    dex = D.flag(FLAG_POKEDEX) and D.caughtCount() or nil,
    hof = D.flag(FLAG_HOF) and mem.u32(sb1 + R.SB1_STATS + STAT_HOF_TIME * 4) ~ key or nil,
    missions = D.flag(FLAG_MISSIONS) and D.var(VAR_MISSIONS) or nil,
    badges = {},
    stars = stars(),
    pic = pic,
  }
  if D.var(VAR_BIRTHDAY) ~= 0 then
    local y, m, day = D.date(VAR_BIRTHDAY)
    d.birthday = string.format("%d/%02d/%02d", y, m, day)
  end
  local y, m, day = D.date(VAR_START)
  if y ~= 0 and m ~= 0 and day ~= 0 then d.start = { y, m, day } end
  for i = 0, 7 do d.badges[i + 1] = D.flag(FLAG_BADGE1 + i) end
  return d
end

local function palette(n)
  return G.rom(n == 0 and ART.pal0 or mem.u32(ART.pals + (n - 1) * 4), 32)
end

local function month(m)
  return G.str(mem.u32(ART.months + m * 4), 8)
end

local function paintFront(c, d, colon)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function right(x, y, codes) put(x - G.width(codes, "normal"), y, codes) end
  local function row(y, label, value)
    put(9, y, G.enc(label))
    right(144, y, value)
  end
  put(162, 32, G.enc("IDNo."))
  put(191, 32, G.enc(string.format("%05d", d.id)))
  row(24, "Name", d.name)
  if d.birthday then row(40, "Birthday", G.enc(d.birthday)) end
  row(64, "Wallet", G.enc("$" .. d.money))
  if d.dex then row(88, "Pokédex", G.enc(tostring(d.dex))) end
  put(9, 112, G.enc("Time"))
  right(127, 112, G.enc(tostring(d.hours)))
  if colon then put(127, 112, G.enc(":")) end
  right(144, 112, G.enc(string.format("%02d", d.minutes)))
  if d.start then
    put(9, 136, G.enc("Adventure Started"))
    local x = put(162, 136, month(d.start[2]))
    put(x, 136, G.enc(string.format("%d, %d", d.start[3], d.start[1])))
  end
end

local function paintBack(c, d)
  local function row(y, label, value)
    c:text(9, y, G.enc(label), "normal", INK, SHADOW)
    c:text(232 - G.width(value, "normal"), y, value, "normal", INK, SHADOW)
  end
  if d.hof then
    row(112, "Hall of Fame Debut", G.enc(string.format("%d:%02d:%02d", d.hof >> 16, d.hof >> 8 & 0xFF, d.hof & 0xFF)))
  end
  if d.missions then row(136, "Missions Completed", G.enc(tostring(d.missions))) end
end

local function sprites(d, back)
  local obj = G.obj()
  if back then
    for i, b in ipairs(ART.badges) do
      if d.badges[i] then
        obj:add(G.lz(b[1]):sub(b[2] + 1, b[2] + 512), G.lz(b[3]):sub(1, 32), BADGE_AT[i][1], BADGE_AT[i][2], 32, 32)
      end
    end
  else
    local tiles, pal = picture(d.pic, dyes(d.pic))
    obj:add(tiles, pal, 160, 56, 64, 64)
    local star, starPal = G.lz(ART.star), G.lz(ART.starPal):sub(1, 32)
    for i = 0, d.stars - 1 do obj:add(star, starPal, 217 - i * 16, 13, 16, 16) end
  end
  return obj:image()
end

-- st: { back = bool, frame = 0|1 for the clock's colon }
function C.draw(st)
  local d = read()
  local pal = palette(d.stars)
  local out = { back = st.back }
  out.bg = gfx.tilemap{ tiles = G.lz(st.back and ART.backTiles or ART.tiles), map = G.lz(st.back and ART.back or ART.front),
    palette = pal, stride = 32, width = 240, height = 160, opaque = true }
  local sig = table.concat({ table.concat(d.name, "."), d.id, d.money, d.hours, d.minutes, d.dex or "-", d.birthday or "-",
    d.start and table.concat(d.start, ".") or "-", d.hof or "-", d.missions or "-", d.stars, st.back and "b" or "f",
    st.frame }, ",")
  out.txt = G.picture("cardText", sig, 240, 160, pal, function(c)
    if st.back then paintBack(c, d) else paintFront(c, d, st.frame == 0) end
  end)
  out.obj = sprites(d, st.back)
  return out
end

function C.load()
  for _, a in ipairs({ ART.tiles, ART.front, ART.backTiles, ART.back, ART.star, ART.starPal }) do G.lz(a) end
  G.warm("normal", "IDNo.NameBirthday/Wallet$PokédexTime0123456789:AdventureStarted, HallofFameDebutMissionsCompleted")
end

return C
