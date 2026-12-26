-- The trainer card, drawn like the game's: front and back, with the game's own art and words.

local R = pack.require("rom")
local G = pack.require("gfx")

local FLAGS, GAME_STATS = 0x1220, 0x1540
local FLAG_POKEDEX, FLAG_BADGE1 = 0x801, 0x807
local STAT_HOF_TIME, STAT_HOF_ENTERED, STAT_TRADES, STAT_WINS, STAT_LOSSES = 1, 10, 21, 23, 24
local STAT_POKEBLOCKS, STAT_CONTESTS = 34, 35
local TOWER_WINS, TOWER_STREAK = 0x570, 0x572 -- in the second save block
local STAR_TILE = 0x8F

local INK, SHADOW, RED, RED_SHADOW = 1, 2, 3, 4

local C = {}

local hoennNat = {}

local function flag(id)
  return (mem.u8(R.SB1 + FLAGS + id // 8) >> (id % 8)) & 1 == 1
end

local function read()
  local sb1, sb2 = R.SB1, R.SB2
  local function stat(i) return mem.u32(sb1 + GAME_STATS + i * 4) end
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
    girl = mem.u8(sb2 + 0x08) == 1,
    id = mem.u16(sb2 + 0x0A),
    money = mem.u32(sb1 + 0x490),
    hours = mem.u16(sb2 + 0x0E),
    minutes = mem.u8(sb2 + 0x10),
    dex = flag(FLAG_POKEDEX) and (mem.u8(sb2 + 0x1A) == 0xDA and national or hoenn) or nil,
    badges = {},
    hof = stat(STAT_HOF_ENTERED) ~= 0 and stat(STAT_HOF_TIME) or 0,
    wins = stat(STAT_WINS), losses = stat(STAT_LOSSES), trades = stat(STAT_TRADES),
    pokeblocks = stat(STAT_POKEBLOCKS), contests = stat(STAT_CONTESTS),
    tower = mem.u16(sb2 + TOWER_WINS), streak = mem.u16(sb2 + TOWER_STREAK),
    stars = 0,
  }
  for i = 0, 7 do d.badges[i + 1] = flag(FLAG_BADGE1 + i) end
  -- the game's four stars: the Hall of Fame, every Hoenn Pokemon, fifty Battle Tower wins in a row, and one the pack
  -- does not count (every painting in the museum)
  if d.hof ~= 0 then d.stars = d.stars + 1 end
  if hoennBase then d.stars = d.stars + 1 end
  if d.streak >= 50 then d.stars = d.stars + 1 end
  return d
end

local palettes = {}
local function palette(d)
  local k = d.stars * 2 + (d.girl and 1 or 0)
  local p = palettes[k]
  if not p then
    p = G.rom(R.CARD_PALS + d.stars * 0x60, 32) .. G.rom(d.girl and R.CARD_GIRL_PAL or R.CARD_PALS + 0x20, 32)
      .. G.rom(R.CARD_PALS + 0x40, 32)
    palettes[k] = p
  end
  return p
end

local textPal
local function textPalette()
  if not textPal then
    local ink, red = mem.read(R.CARD_TEXT_PAL, 32), mem.read(R.CARD_RED_PAL, 32)
    local function col(raw, i) return string.unpack("<I2", raw, i * 2 + 1) end
    textPal = G.bank{ [INK] = col(ink, 1), [SHADOW] = col(ink, 8), [RED] = col(red, 1), [RED_SHADOW] = col(red, 8) }
  end
  return textPal
end

-- the front's map without the POKéDEX label, for a trainer who has none yet
local noDexMap
local function frontMap(d)
  local map = G.rom(R.CARD_FRONT, 1280)
  if d.dex then return map end
  if not noDexMap then
    for row = 10, 11 do
      local at = (row * 32 + 3) * 2
      map = map:sub(1, at) .. string.rep("\1\0", 6) .. map:sub(at + 13)
    end
    noDexMap = map
  end
  return noDexMap
end

local function tilemap(map, d, opaque)
  return gfx.tilemap{ tiles = G.rom(R.CARD_TILES, 0x1400), map = map, palette = palette(d), stride = 32, width = 240,
    height = 160, opaque = opaque }
end

local function sprites(d)
  local obj = G.obj()
  obj:add(G.lz(d.girl and R.TRAINER_PIC_GIRL or R.TRAINER_PIC_BOY),
    G.lz(d.girl and R.TRAINER_PAL_GIRL or R.TRAINER_PAL_BOY):sub(1, 32), 152, 40, 64, 64)
  local sheet, pal = G.rom(R.CARD_BADGES, 1024), G.rom(R.CARD_BADGE_PAL, 32)
  for i = 0, 7 do
    if d.badges[i + 1] then
      local top, bottom = i * 2, 16 + i * 2
      obj:add(sheet:sub(top * 32 + 1, top * 32 + 64) .. sheet:sub(bottom * 32 + 1, bottom * 32 + 64), pal,
        32 + i * 24, 120, 16, 16)
    end
  end
  local star = G.rom(R.CARD_TILES, 0x1400):sub(STAR_TILE * 32 + 1, STAR_TILE * 32 + 32)
  for i = 0, d.stars - 1 do obj:add(star, G.rom(R.CARD_STAR_PAL, 32), 120 + i * 8, 48, 8, 8) end
  return obj:image()
end

local function paintFront(c, d, colon)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function right(x, y, codes) put(x - G.width(codes, "normal"), y, codes) end
  put(160, 17, G.enc(string.format("%05d", d.id)))
  put(56, 41, d.name)
  right(128, 65, G.enc("$" .. d.money))
  if d.dex then right(128, 81, G.enc(tostring(d.dex))) end
  right(107, 97, G.enc(tostring(d.hours)))
  if colon then put(110, 97, G.enc(":")) end
  put(116, 97, G.enc(string.format("%02d", d.minutes)))
end

local function paintBack(c, d)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function red(x, y, codes) c:text(x - G.width(codes, "normal"), y, codes, "normal", RED, RED_SHADOW) end
  local function number(x, y, n) red(x, y, G.num(n)) end
  local function label(y, addr) put(24, y, G.str(addr, 40)) end

  local title = {}
  for _, part in ipairs({ d.name, G.str(R.STR.CARD_TITLE, 24) }) do
    for _, code in ipairs(part) do title[#title + 1] = code end
  end
  put(224 - G.width(title, "normal"), 17, title)

  if d.hof ~= 0 then
    label(41, R.STR.CARD_HOF)
    number(182, 41, d.hof >> 16)
    for x, part in pairs({ [185] = ":", [191] = string.format("%02d", (d.hof >> 8) & 0xFF), [206] = ":",
        [212] = string.format("%02d", d.hof & 0xFF) }) do
      c:text(x, 41, G.enc(part), "normal", RED, RED_SHADOW)
    end
  end
  if d.wins ~= 0 or d.losses ~= 0 then
    label(57, R.STR.CARD_LINK)
    number(176, 57, d.wins)
    number(224, 57, d.losses)
  end
  if d.trades ~= 0 then
    label(73, R.STR.CARD_TRADES)
    number(224, 73, d.trades)
  end
  if d.pokeblocks ~= 0 then
    label(89, R.STR.CARD_POKEBLOCKS)
    number(224, 89, d.pokeblocks)
  end
  if d.contests ~= 0 then
    label(105, R.STR.CARD_CONTESTS)
    number(224, 105, d.contests)
  end
  if d.tower ~= 0 or d.streak ~= 0 then
    -- the game's words move the pen twice (0xFC 0x13 x, from the text's left edge): draw them piece by piece
    local raw, x, part = G.str(R.STR.CARD_TOWER, 40), 24, {}
    local i = 1
    while i <= #raw do
      if raw[i] == 0xFC then
        put(x, 121, part)
        x, part, i = 24 + raw[i + 2], {}, i + 3
      else
        part[#part + 1], i = raw[i], i + 1
      end
    end
    put(x, 121, part)
    number(136, 121, d.tower)
    number(172, 121, d.streak)
  end
end

-- st: { back = bool, frame = 0|1 for the clock's colon }
function C.draw(st)
  local d = read()
  local out = { bg = tilemap(G.rom(R.CARD_STRIPES, 1280), d, true),
    box = tilemap(st.back and G.rom(R.CARD_BACK, 1280) or frontMap(d), d), girl = d.girl, back = st.back }
  local sig = table.concat({ table.concat(d.name, "."), d.id, d.money, d.hours, d.minutes, d.dex or "-", d.hof,
    d.wins, d.losses, d.trades, d.pokeblocks, d.contests, d.tower, d.streak, st.back and "b" or "f", st.frame }, ",")
  out.txt = G.picture("cardText", sig, 240, 160, textPalette(), function(c)
    if st.back then paintBack(c, d) else paintFront(c, d, st.frame == 0) end
  end)
  if not st.back then out.obj = sprites(d) end
  return out
end

function C.load()
  local nat, hoenn = mem.read(R.NAT_DEX, 822), mem.read(R.HOENN_DEX, 822)
  for s = 1, 411 do
    local n = string.unpack("<I2", nat, s * 2 - 1)
    local h = string.unpack("<I2", hoenn, s * 2 - 1)
    if n >= 1 and n <= 386 and h >= 1 and h <= 202 then hoennNat[h] = n end
  end
  for _, a in ipairs({ R.TRAINER_PIC_BOY, R.TRAINER_PIC_GIRL, R.TRAINER_PAL_BOY, R.TRAINER_PAL_GIRL }) do G.lz(a) end
  G.warm("normal", "0123456789:$'")
end

return C
