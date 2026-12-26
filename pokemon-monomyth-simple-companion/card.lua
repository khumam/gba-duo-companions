-- The trainer card, drawn like the game's: the front (name, money, Pokedex, time, eight badges and the trainer's picture)
-- and the back (the game's counters). The frame, the badges and the colours are replayed from the game's own screen
-- (scenes_card.lua); the trainer's picture is the one thing the game unpacks with its own code, so it is a small
-- picture of the pack's own (assets/trainer). The words are painted with the game's fonts.

local G = pack.require("gfx")
local S = pack.require("scene")
local SC = pack.require("scenes_card")

local SB1_PTR, SB2_PTR = 0x03001240, 0x03001244
local KEY = 0x40 -- SaveBlock2: the key the game scrambles money and counters with
local MONEY, OWNED = 0x494, 0x3827 -- SaveBlock1: money (scrambled), the Pokedex's 51 "owned" bytes
local BADGE1, BADGES2_8, COAT = 0x19D4, 0x19D5, 0x10 -- flag bytes: badge 1 is bit 7 of the first, 2-8 bits 0-6 of the next
local LINK_TRADES, FRIEND_CODES, HOF_TIME, HOF_ENTERED = 0x1CBC, 0x1D34, 0x1C6C, 0x1C90 -- scrambled counters

local INK, SHADOW, RED, RED_SHADOW = 1, 2, 3, 4
local FONT = "normal"

local C = {}

local function popcount(s)
  local n = 0
  for i = 1, #s do
    local b = s:byte(i)
    while b ~= 0 do n = n + (b & 1); b = b >> 1 end
  end
  return n
end

local function read()
  local sb1, sb2 = mem.u32(SB1_PTR), mem.u32(SB2_PTR)
  local key = mem.u32(sb2 + KEY)
  local function scrambled(off) return mem.u32(sb1 + off) ~ key end
  local first, rest = mem.u8(sb1 + BADGE1), mem.u8(sb1 + BADGES2_8)
  local d = {
    name = G.str(sb2, 7),
    girl = mem.u8(sb2 + 0x08) == 1 and 1 or 0,
    id = mem.u16(sb2 + 0x0A),
    money = scrambled(MONEY),
    hours = mem.u16(sb2 + 0x0E),
    minutes = mem.u8(sb2 + 0x10),
    dex = popcount(mem.read(sb1 + OWNED, 51)),
    coat = first & COAT ~= 0 and 1 or 0,
    badges = { first & 0x80 ~= 0 },
    trades = scrambled(LINK_TRADES),
    codes = scrambled(FRIEND_CODES),
    hof = scrambled(HOF_ENTERED) ~= 0 and scrambled(HOF_TIME) or 0,
  }
  for i = 0, 6 do d.badges[i + 2] = (rest >> i) & 1 == 1 end
  return d
end

local palettes = {}
local function palette(girl)
  local p = palettes[girl]
  if not p then
    local pal = SC.front.pal
    if girl == 1 then
      -- the girl's card has cream dots instead of blue ones (bank 1, colours 12 and 13)
      pal = pal:sub(1, 32 + 24) .. string.pack("<I2I2", 0x4AFC, 0x57BF) .. pal:sub(32 + 29)
    end
    p = pal
    palettes[girl] = p
  end
  return p
end

local textPal
local function textPalette()
  if not textPal then
    local bank = SC.front.pal:sub(15 * 32 + 1, 15 * 32 + 32)
    local function col(i) return string.unpack("<I2", bank, i * 2 + 1) end
    textPal = G.bank{ [INK] = col(2), [SHADOW] = col(3), [RED] = col(4), [RED_SHADOW] = col(5) }
  end
  return textPal
end

-- the game's picture of one of the eight badges sits at (4 + 3 i, 15) on the badge row of the card
local blankMap = string.rep("\0", 1280)
local badgeMaps = {}
local function badgeMap(d)
  local key = 0
  for i = 1, 8 do if d.badges[i] then key = key | (1 << (i - 1)) end end
  local map = badgeMaps[key]
  if not map then
    map = blankMap
    for i = 0, 7 do
      if key & (1 << i) ~= 0 then map = S.patch(map, SC.front.bg[3].map, { 4 + 3 * i, 15, 2, 2 }) end
    end
    badgeMaps[key] = map
  end
  return map
end

local function paintFront(c, d, colon)
  local function put(x, y, codes, face, shadow) return c:text(x, y, codes, FONT, face or INK, shadow or SHADOW) end
  local function right(x, y, codes) put(x - G.width(codes, FONT), y, codes) end
  put(154, 17, G.enc("IDNo." .. string.format("%05d", d.id)))
  local x = put(24, 41, G.enc("Name:"))
  put(x + 3, 41, d.name)
  put(24, 65, G.enc("Money"))
  right(136, 65, G.enc("$" .. d.money))
  put(24, 81, G.enc("PokéDex"))
  right(136, 81, G.enc(tostring(d.dex)))
  put(24, 97, G.enc("Time"))
  right(113, 97, G.enc(tostring(d.hours)))
  if colon then put(119, 97, G.enc(":")) end
  put(124, 97, G.enc(string.format("%02d", d.minutes)))
end

local function paintBack(c, d)
  local function put(x, y, codes, face, shadow) c:text(x, y, codes, FONT, face or INK, shadow or SHADOW) end
  local title = {}
  for _, code in ipairs(d.name) do title[#title + 1] = code end
  for _, code in ipairs(G.enc("'s Trainer Card")) do title[#title + 1] = code end
  put(224 - G.width(title, FONT), 17, title)
  local function row(y, label, value)
    put(24, y, G.enc(label))
    put(224 - G.width(value, FONT), y, value, RED, RED_SHADOW)
  end
  row(41, "Link Trades Conducted", G.enc(tostring(d.trades)))
  row(57, "Friend Codes Registered", G.enc(tostring(d.codes)))
  if d.hof ~= 0 then
    row(73, "Hall of Fame Debut", G.enc(string.format("%d:%02d:%02d", d.hof >> 16, (d.hof >> 8) & 0xFF, d.hof & 0xFF)))
  end
end

-- st: { back = bool, frame = 0|1 for the clock's colon }
function C.draw(st)
  local d = read()
  local sc = st.back and SC.back or SC.front
  local pal = palette(d.girl)
  local out = { girl = d.girl == 1, back = st.back }
  out.bg = S.layer(sc, 2, { palette = pal, opaque = true })
  out.l0 = S.layer(sc, 0, { palette = pal })
  if not st.back then
    out.l3 = S.layer(sc, 3, { map = badgeMap(d), palette = pal })
    out.pic = "asset:trainer/" .. (d.girl == 1 and "f" or "m") .. d.coat .. ".png"
  end
  local sig = table.concat({ table.concat(d.name, "."), d.id, d.money, d.hours, d.minutes, d.dex, d.trades, d.codes, d.hof,
    st.back and "b" or "f", st.frame }, ",")
  out.txt = G.picture("cardText", sig, 240, 160, textPalette(), function(c)
    if st.back then paintBack(c, d) else paintFront(c, d, st.frame == 0) end
  end)
  return out
end

function C.load()
  S.tiles(SC.front, 0); S.tiles(SC.back, 0)
  G.warm(FONT, "IDNo.Name:MoneyPokéDexTime$0123456789:'sTrainerCardLinkTradesConductedFriendCodesRegisteredHallofFameDebut")
end

return C
