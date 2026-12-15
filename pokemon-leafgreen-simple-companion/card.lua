-- The trainer card, drawn like the game's: front and back. Art found in the ROM and checked against the game's
-- screens (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

local ART = R.CARD
local BADGE_TILES, STAR_TILE = 16, 0x8F

local SB1_MONEY, SB1_FLAGS, SB1_STATS = 0x290, 0x0EE0, 0x1200
local FLAG_BADGE1, FLAG_POKEDEX = 0x820, 0x829
local STAT_HOF_TIME, STAT_HOF_ENTERED = 1, 10

local INK, SHADOW, RED, RED_SHADOW = 1, 2, 3, 4

local C = {}

local function flag(sb1, id)
  return (mem.u8(sb1 + SB1_FLAGS + id // 8) >> (id % 8)) & 1 == 1
end

local function read()
  local sb1, sb2 = mem.u32(R.SB1_PTR), mem.u32(R.SB2_PTR)
  local key = mem.u32(sb2 + 0xF20)
  local function stat(i) return mem.u32(sb1 + SB1_STATS + i * 4) ~ key end
  local own = mem.read(sb2 + 0x28, 52)
  local function owned(n) return (own:byte((n - 1) // 8 + 1) >> ((n - 1) % 8)) & 1 end
  local kanto, kantoBase, national = 0, true, 0
  for n = 1, 386 do
    local v = owned(n)
    national = national + v
    if n <= 151 then kanto = kanto + v end
    if n <= 150 and v == 0 then kantoBase = false end
  end

  local d = {
    name = G.str(sb2, 7),
    girl = mem.u8(sb2 + 0x08) == 1 and 1 or 0,
    id = mem.u16(sb2 + 0x0A),
    money = mem.u32(sb1 + SB1_MONEY) ~ key,
    hours = mem.u16(sb2 + 0x0E),
    minutes = mem.u8(sb2 + 0x10),
    dex = flag(sb1, FLAG_POKEDEX) and (D.national() and national or kanto) or nil,
    badges = {},
    hof = stat(STAT_HOF_ENTERED) ~= 0 and stat(STAT_HOF_TIME) or 0,
    stars = 0,
  }
  for i = 0, 7 do d.badges[i + 1] = flag(sb1, FLAG_BADGE1 + i) end
  -- two of the game's four stars: the Hall of Fame and every Kanto Pokemon; the other two are not counted
  if d.hof ~= 0 then d.stars = d.stars + 1 end
  if kantoBase then d.stars = d.stars + 1 end
  return d
end

local palettes = {}
local function palette(d)
  local k = d.stars * 2 + d.girl
  local p = palettes[k]
  if not p then
    local card = G.rom(ART.pals[d.stars + 1], 96)
    local stripes = d.girl == 1 and G.rom(ART.female, 32) or card:sub(33, 64)
    p = card:sub(1, 32) .. stripes .. card:sub(65, 96) .. G.rom(ART.badgePal, 32)
    palettes[k] = p
  end
  return p
end

local textPal
local function textPalette()
  if not textPal then
    local raw = mem.read(ART.textPal, 32)
    local function col(i) return string.unpack("<I2", raw, i * 2 + 1) end
    textPal = G.bank{ [INK] = col(2), [SHADOW] = col(3), [RED] = col(4), [RED_SHADOW] = col(5) }
  end
  return textPal
end

local function tilemap(map, d, opaque)
  return gfx.tilemap{ tiles = G.lz(ART.tiles), map = map, palette = palette(d), stride = 30, width = 240, height = 160,
    opaque = opaque }
end

local function sprites(d)
  local obj = G.obj()
  local at = d.girl * 8
  obj:add(G.lz(mem.u32(ART.pics + at)), G.lz(mem.u32(ART.picPals + at)):sub(1, 32), 165, 44, 64, 64)
  local sheet, pal = G.lz(ART.badges), G.rom(ART.badgePal, 32)
  for i = 0, 7 do
    if d.badges[i + 1] then
      local top, bottom = i * 2, BADGE_TILES + i * 2
      obj:add(sheet:sub(top * 32 + 1, top * 32 + 64) .. sheet:sub(bottom * 32 + 1, bottom * 32 + 64), pal,
        32 + i * 24, 128, 16, 16)
    end
  end
  local star = G.lz(ART.tiles):sub(STAR_TILE * 32 + 1, STAR_TILE * 32 + 32)
  for i = 0, d.stars - 1 do obj:add(star, G.rom(ART.starPal, 32), 120 + i * 8, 56, 8, 8) end
  return obj:image()
end

local function paintFront(c, d, colon)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function right(x, y, codes) put(x - G.width(codes, "normal"), y, codes) end
  put(150, 18, G.enc("IDNo."))
  put(179, 18, G.enc(string.format("%05d", d.id)))
  local x = put(28, 37, G.enc("NAME: "))
  put(x, 37, d.name)
  put(28, 64, G.enc("MONEY"))
  right(144, 64, G.enc("$" .. d.money))
  if d.dex then
    put(28, 80, G.enc("POKéDEX"))
    right(144, 80, G.enc(tostring(d.dex)))
  end
  put(28, 96, G.enc("TIME"))
  right(127, 96, G.enc(tostring(d.hours)))
  if colon then put(127, 96, G.enc(":")) end
  right(144, 96, G.enc(string.format("%02d", d.minutes)))
end

local function paintBack(c, d)
  local function put(x, y, codes, face, shadow) c:text(x, y, codes, "normal", face or INK, shadow or SHADOW) end
  put(146, 19, d.name)
  if d.hof ~= 0 then
    put(18, 43, G.enc("HALL OF FAME DEBUT"))
    local time = G.enc(string.format("%d:%02d:%02d", d.hof >> 16, (d.hof >> 8) & 0xFF, d.hof & 0xFF))
    put(224 - G.width(time, "normal"), 43, time, RED, RED_SHADOW)
  end
end

-- st: { back = bool, frame = 0|1 for the clock's colon }
function C.draw(st)
  local d = read()
  local out = { bg = tilemap(G.lz(ART.bgMap), d, true), box = tilemap(G.lz(st.back and ART.backMap or ART.frontMap), d),
    back = st.back }
  local sig = table.concat({ table.concat(d.name, "."), d.id, d.money, d.hours, d.minutes, d.dex or "-", d.hof,
    st.back and "b" or "f", st.frame }, ",")
  out.txt = G.picture("cardText", sig, 240, 160, textPalette(), function(c)
    if st.back then paintBack(c, d) else paintFront(c, d, st.frame == 0) end
  end)
  if not st.back then out.obj = sprites(d) end
  return out
end

function C.load()
  for _, a in ipairs({ ART.tiles, ART.frontMap, ART.backMap, ART.bgMap, ART.badges }) do G.lz(a) end
  for girl = 0, 1 do G.lz(mem.u32(ART.pics + girl * 8)) end
  G.warm("normal", "IDNo.NAME: MONEY$POKéDEXTIME0123456789:HALLOFFAMEDEBUT")
end

return C
