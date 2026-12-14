-- The trainer card, drawn like the game's: front and back. Art: pret/pokeemerald graphics/trainer_card, addresses
-- found in the ROM and checked against the game's screen.

local G = pack.require("gfx")

local TILES, FRONT_MAP, BACK_MAP, STRIPE_MAP = 0x08DD1AB8, 0x08DD2010, 0x08DD21B0, 0x08DD1F78
-- the card's colour by the number of stars (three banks each); the second bank is the striped backdrop's
local CARD_PALS = { [0] = 0x08DD1A58, 0x0856F1AC, 0x0856F26C, 0x0856F32C, 0x0856F3EC }
local STRIPES = { [0] = 0x0856F1CC, [1] = 0x0856F4AC } -- by the player's gender
local BADGE_PAL, STAR_PAL, BADGES = 0x0856F4EC, 0x0856F52C, 0x0856F5CC
local PICS = { [0] = { 0x08D6170C, 0x08D61A30 }, [1] = { 0x08D61A58, 0x08D61D58 } }
local TEXT_PAL = 0x0851017C
local STAR_TILE = 0x8F

local SB1_PTR, SB2_PTR = 0x03005D8C, 0x03005D90
local FLAGS, GAME_STATS = 0x1270, 0x159C
local FLAG_POKEDEX, FLAG_BADGE1 = 0x861, 0x867
local STAT_HOF_TIME, STAT_HOF_ENTERED = 1, 10

local INK, SHADOW, RED, RED_SHADOW = 1, 2, 3, 4

local C = {}

local hoennNat = {}

local function flag(sb1, id)
  return (mem.u8(sb1 + FLAGS + id // 8) >> (id % 8)) & 1 == 1
end

local function read()
  local sb1, sb2 = mem.u32(SB1_PTR), mem.u32(SB2_PTR)
  local key = mem.u32(sb2 + 0xAC)
  local function stat(i) return mem.u32(sb1 + GAME_STATS + i * 4) ~ key end
  local own = mem.read(sb2 + 0x28, 52)
  local function owned(n) return (own:byte((n - 1) // 8 + 1) >> ((n - 1) % 8)) & 1 end
  local hoenn, hoennBase, national = 0, true, 0
  for h = 1, 202 do
    local n = hoennNat[h]
    local v = n and owned(n) or 0
    hoenn = hoenn + v
    if h <= 200 and v == 0 then hoennBase = false end
  end
  for n = 1, 386 do national = national + owned(n) end

  local d = {
    name = G.str(sb2, 7),
    girl = mem.u8(sb2 + 0x08) == 1 and 1 or 0,
    id = mem.u16(sb2 + 0x0A),
    money = mem.u32(sb1 + 0x490) ~ key,
    hours = mem.u16(sb2 + 0x0E),
    minutes = mem.u8(sb2 + 0x10),
    dex = flag(sb1, FLAG_POKEDEX) and (mem.u8(sb2 + 0x1A) == 0xDA and national or hoenn) or nil,
    badges = {},
    hof = stat(STAT_HOF_ENTERED) ~= 0 and stat(STAT_HOF_TIME) or 0,
    stars = 0,
  }
  for i = 0, 7 do d.badges[i + 1] = flag(sb1, FLAG_BADGE1 + i) end
  -- the game's four stars: the Hall of Fame, every Hoenn Pokemon, and two the pack doesn't count (every museum
  -- painting, every Frontier symbol)
  if d.hof ~= 0 then d.stars = d.stars + 1 end
  if hoennBase then d.stars = d.stars + 1 end
  return d
end

local palettes = {}
local function palette(d)
  local k = d.stars * 2 + d.girl
  local p = palettes[k]
  if not p then
    local card = G.rom(CARD_PALS[d.stars], 96)
    p = card:sub(1, 32) .. G.rom(STRIPES[d.girl], 32) .. card:sub(65, 96) .. G.rom(BADGE_PAL, 32)
    palettes[k] = p
  end
  return p
end

local textPal
local function textPalette()
  if not textPal then
    local raw = mem.read(TEXT_PAL, 32)
    local function col(i) return string.unpack("<I2", raw, i * 2 + 1) end
    textPal = G.bank{ [INK] = col(2), [SHADOW] = col(3), [RED] = col(4), [RED_SHADOW] = col(5) }
  end
  return textPal
end

local function tilemap(map, d, opaque)
  return gfx.tilemap{ tiles = G.lz(TILES), map = map, palette = palette(d), stride = 30, width = 240, height = 160,
    opaque = opaque }
end

local function sprites(d)
  local obj = G.obj()
  local pic = PICS[d.girl]
  obj:add(G.lz(pic[1]), G.lz(pic[2]):sub(1, 32), 153, 40, 64, 64)
  local sheet, pal = G.lz(BADGES), G.rom(BADGE_PAL, 32)
  for i = 0, 7 do
    if d.badges[i + 1] then
      local top, bottom = i * 2, 16 + i * 2
      obj:add(sheet:sub(top * 32 + 1, top * 32 + 64) .. sheet:sub(bottom * 32 + 1, bottom * 32 + 64), pal,
        32 + i * 24, 120, 16, 16)
    end
  end
  local star = G.lz(TILES):sub(STAR_TILE * 32 + 1, STAR_TILE * 32 + 32)
  for i = 0, d.stars - 1 do obj:add(star, G.rom(STAR_PAL, 32), 120 + i * 8, 56, 8, 8) end
  return obj:image()
end

local function paintFront(c, d, colon)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function right(x, y, codes) put(x - G.width(codes, "normal"), y, codes) end
  put(147, 17, G.enc("IDNo."))
  put(174, 17, G.enc(string.format("%05d", d.id)))
  local x = put(24, 41, G.enc("NAME: "))
  put(x, 41, d.name)
  put(24, 65, G.enc("MONEY"))
  right(136, 65, G.enc("$" .. d.money))
  if d.dex then
    put(24, 81, G.enc("POKéDEX"))
    right(136, 81, G.enc(tostring(d.dex)))
  end
  put(24, 97, G.enc("TIME"))
  right(121, 97, G.enc(tostring(d.hours)))
  if colon then put(121, 97, G.enc(":")) end
  put(124, 97, G.enc(string.format("%02d", d.minutes)))
end

local function paintBack(c, d)
  local function put(x, y, codes, face, shadow) c:text(x, y, codes, "normal", face or INK, shadow or SHADOW) end
  local title = {}
  for _, code in ipairs(d.name) do title[#title + 1] = code end
  for _, code in ipairs(G.enc("'s TRAINER CARD")) do title[#title + 1] = code end
  put(224 - G.width(title, "normal"), 17, title)
  if d.hof ~= 0 then
    put(24, 41, G.enc("HALL OF FAME DEBUT"))
    local time = G.enc(string.format("%d:%02d:%02d", d.hof >> 16, (d.hof >> 8) & 0xFF, d.hof & 0xFF))
    put(224 - G.width(time, "normal"), 41, time, RED, RED_SHADOW)
  end
end

-- st: { back = bool, frame = 0|1 for the clock's colon }
function C.draw(st)
  local d = read()
  local out = { bg = tilemap(G.lz(STRIPE_MAP), d, true), box = tilemap(G.lz(st.back and BACK_MAP or FRONT_MAP), d),
    girl = d.girl == 1, back = st.back }
  local sig = table.concat({ table.concat(d.name, "."), d.id, d.money, d.hours, d.minutes, d.dex or "-", d.hof,
    st.back and "b" or "f", st.frame }, ",")
  out.txt = G.picture("cardText", sig, 240, 160, textPalette(), function(c)
    if st.back then paintBack(c, d) else paintFront(c, d, st.frame == 0) end
  end)
  if not st.back then out.obj = sprites(d) end
  return out
end

function C.load()
  local nat, hoenn = mem.read(0x0831DC82, 822), mem.read(0x0831D94C, 822)
  for s = 1, 411 do
    local n = string.unpack("<I2", nat, s * 2 - 1)
    local h = string.unpack("<I2", hoenn, s * 2 - 1)
    if n >= 1 and n <= 386 and h >= 1 and h <= 202 then hoennNat[h] = n end
  end
  for _, a in ipairs({ TILES, FRONT_MAP, BACK_MAP, STRIPE_MAP, BADGES, PICS[0][1], PICS[0][2], PICS[1][1], PICS[1][2] }) do
    G.lz(a)
  end
  G.warm("normal", "IDNo.NAME: MONEY$POKéDEXTIME0123456789:'sTRAINERCARDHALLOFFAMEDEBUT")
end

return C
