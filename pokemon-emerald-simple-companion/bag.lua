-- The bag screen: the game's own BAG menu. Art: pret/pokeemerald graphics/bag, addresses found in the ROM and
-- checked against the game's screen.

local G = pack.require("gfx")
local D = pack.require("data")

local BG_TILES, BG_MAP = 0x08D9A620, 0x08D9A88C
local BG_PALS = { [0] = 0x08D9A588, [1] = 0x08D9A5D4 } -- by the player's gender
local BAG_SHEETS = { [0] = 0x08D98E84, [1] = 0x08D99A00 }
local BAG_PAL = 0x08D9A560
local ARROWS, ARROWS_PAL = 0x086142C8, 0x086142A8
local ICONS = 0x08614410 -- per item: the picture, then its palette (both LZ77)
local ITEMS = 0x085839A0
local HM_ICON = 0x08DC6378 -- 16 x 16
local TM_MOVES = 0x08615B94 -- u16 per TM, then per HM
local CLOSE_BAG, RETURN_TO, THE_FIELD = 0x085E8DB4, 0x085E91C0, 0x085E9149
local CLOSE_ICON = 377 -- the return arrow is the item after the last one
local FIRST_TM, FIRST_HM, FIRST_BERRY = 289, 339, 133

local SB1_PTR, SB2_PTR = 0x03005D8C, 0x03005D90

-- in the game's order: where the pocket is in the save block, how many slots, its title, the bag's picture of it
local POCKETS = {
  [0] = { at = 0x560, size = 30, title = 0x085E91CE, frame = 1 },
  { at = 0x650, size = 16, title = 0x085E91D4, frame = 3 },
  { at = 0x690, size = 64, title = 0x085E91DF, frame = 4, sort = true },
  { at = 0x790, size = 46, title = 0x085E91E9, frame = 5, sort = true },
  { at = 0x5D8, size = 30, title = 0x085E91F1, frame = 2, key = true },
}

local ROWS = 8
local INK, LIGHT, TITLE_SHADOW = 1, 2, 3

local P = {}

local function pocketItems(p)
  local sb1, sb2 = mem.u32(SB1_PTR), mem.u32(SB2_PTR)
  local key = mem.u32(sb2 + 0xAC) & 0xFFFF
  local raw = mem.read(sb1 + p.at, p.size * 4)
  local out = {}
  for i = 0, p.size - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id ~= 0 and id < CLOSE_ICON then out[#out + 1] = { id = id, qty = qty ~ key } end
  end
  -- the game sorts these two pockets when it opens the bag
  if p.sort then table.sort(out, function(a, b) return a.id < b.id end) end
  return out
end

-- pocket and first row on screen, with the cursor kept inside the list and on screen
local function place(st)
  local pocket = POCKETS[st.pocket] and st.pocket or 0
  local items = pocketItems(POCKETS[pocket])
  local rows = #items + 1 -- and CLOSE BAG
  local row = math.max(0, math.min(rows - 1, st.row))
  local top = math.max(0, math.min(math.max(0, rows - ROWS), st.top))
  top = math.max(row - ROWS + 1, math.min(row, top))
  return pocket, items, row, top
end

function P.count(pocket)
  local p = POCKETS[pocket]
  return p and #pocketItems(p) or 0
end

local function bankColour(bank, i)
  return string.unpack("<I2", bank, i * 2 + 1)
end

local textPals = {}
local function textPalette(gender)
  if not textPals[gender] then
    local bank = G.lz(BG_PALS[gender]):sub(33, 64)
    textPals[gender] = G.bank{ [INK] = bankColour(bank, 1), [LIGHT] = bankColour(bank, 3),
      [TITLE_SHADOW] = bankColour(bank, 4), [4] = bankColour(bank, 15), [5] = bankColour(bank, 11) }
  end
  return textPals[gender]
end

local maps = {}
local function backdrop(gender, pocket)
  local m = maps[pocket]
  if not m then
    local base = G.lz(BG_MAP)
    local dots = {}
    for i = 0, 4 do dots[#dots + 1] = string.pack("<I2", i == pocket and 0x102B or 0x1017) end
    local at = (3 * 32 + 5) * 2
    m = base:sub(1, at) .. table.concat(dots) .. base:sub(at + 11)
    maps[pocket] = m
  end
  return gfx.tilemap{ tiles = G.lz(BG_TILES), map = m, palette = G.lz(BG_PALS[gender]), stride = 32,
    width = 240, height = 160, opaque = true }
end

local function padded(number, width)
  return G.enc(string.format("%0" .. width .. "d", number))
end

local function putRight(c, right, y, codes)
  c:text(right - G.width(codes, "narrow"), y, codes, "narrow", INK, LIGHT)
end

local function itemEntry(id)
  return ITEMS + id * 44
end

local function paintRow(c, pocket, item, y)
  local p = POCKETS[pocket]
  local function put(x, codes) c:text(x, y, codes, "narrow", INK, LIGHT) end
  if pocket == 2 then
    local hm = item.id >= FIRST_HM
    if hm then
      c:blit(120, y - 1, G.rom(HM_ICON, 128), 0, 2, 2, { [1] = INK, [10] = 0, [11] = 5, [15] = 4 })
      put(137, G.enc(tostring(item.id - FIRST_HM + 1)))
    else
      put(120, G.enc("{NO}"))
      put(120 + G.width(G.enc("{NO}"), "narrow"), padded(item.id - FIRST_TM + 1, 2))
    end
    put(147, D.moveName(mem.u16(TM_MOVES + (item.id - FIRST_TM) * 2)))
    if hm then return end
  elseif pocket == 3 then
    put(120, G.enc("{NO}"))
    put(120 + G.width(G.enc("{NO}"), "narrow"), padded(item.id - FIRST_BERRY + 1, 2))
    put(147, D.itemName(item.id))
  else
    put(120, D.itemName(item.id))
  end
  if p.key then return end
  put(pocket == 3 and 210 or 215, G.enc("×"))
  putRight(c, 231, y, G.enc(tostring(item.qty)))
end

local function description(item)
  if not item then
    local first = G.lines(RETURN_TO, 24)[1]
    local second = {}
    for _, code in ipairs(G.lines(THE_FIELD, 16)[1]) do second[#second + 1] = code end
    second[#second + 1] = 0xAD
    return { first, second }
  end
  return G.lines(mem.u32(itemEntry(item.id) + 20), 120)
end

-- An item's 24 x 24 picture as a 32 x 32 sprite's tiles, and its palette.
local icons = {}
function P.icon(id)
  local art = icons[id]
  if not art then
    local data = G.lz(mem.u32(ICONS + id * 8))
    local rows = {}
    for r = 0, 2 do rows[#rows + 1] = data:sub(r * 96 + 1, r * 96 + 96) .. string.rep("\0", 32) end
    art = { table.concat(rows), G.lz(mem.u32(ICONS + id * 8 + 4)):sub(1, 32) }
    icons[id] = art
  end
  return art[1], art[2]
end

local function iconSprite(obj, id)
  local tiles, pal = P.icon(id)
  obj:add(tiles, pal, 8, 72, 32, 32)
end

-- what is in a pocket: { { id, qty }, ... }
function P.items(pocket)
  return POCKETS[pocket] and pocketItems(POCKETS[pocket]) or {}
end

local function sprites(gender, pocket, item, more, less)
  local obj = G.obj()
  local arrows, arrowPal = G.lz(ARROWS), G.rom(ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 164, 4, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 164, 141, 16, 16, false, true) end
  obj:add(arrows:sub(1, 128), arrowPal, 19, 8, 16, 16)
  obj:add(arrows:sub(1, 128), arrowPal, 93, 8, 16, 16, true)
  iconSprite(obj, item and item.id or CLOSE_ICON)
  local frame = POCKETS[pocket].frame
  obj:add(G.lz(BAG_SHEETS[gender]):sub(frame * 2048 + 1, frame * 2048 + 2048), G.lz(BAG_PAL):sub(1, 32),
    36, 34, 64, 64)
  return obj:image()
end

function P.load()
  for _, a in ipairs({ BG_TILES, BG_MAP, BG_PALS[0], BG_PALS[1], BAG_SHEETS[0], BAG_SHEETS[1], BAG_PAL, ARROWS }) do
    G.lz(a)
  end
  for _, s in ipairs({ "POTION", "SUPER", "BALL", "×0123456789" }) do G.warm("narrow", s) end
end

-- st: { pocket = 0..4, row = cursor in the pocket (the count = CLOSE BAG), top = first row on screen }
function P.draw(st)
  local pocket, items, row, top = place(st)
  local gender = mem.u8(mem.u32(SB2_PTR) + 0x08) == 1 and 1 or 0
  local item = items[row + 1]

  local sig = { gender, pocket, row, top, #items }
  for i = top + 1, math.min(#items, top + ROWS) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0

  local out = {
    bg = backdrop(gender, pocket),
    obj = sprites(gender, pocket, item, top + ROWS < #items + 1, top > 0),
    pocket = pocket, row = row, top = top, girl = gender == 1,
  }
  out.txt = G.picture("bagText", table.concat(sig, ";"), 240, 160, textPalette(gender), function(c)
    local title = G.lines(POCKETS[pocket].title, 16)[1]
    c:text(32 + (64 - G.width(title, "normal")) // 2, 9, title, "normal", INK, TITLE_SHADOW)
    for i = 0, ROWS - 1 do
      local index, y = top + i, 17 + i * 16
      if index > #items then break end
      if index == row then c:text(112, y, G.enc("▶"), "narrow", INK, LIGHT) end
      if index == #items then c:text(120, y, G.lines(CLOSE_BAG, 16)[1], "narrow", INK, LIGHT)
      else paintRow(c, pocket, items[index + 1], y) end
    end
    for i, line in ipairs(description(item)) do
      if i > 3 then break end
      c:text(3, 105 + (i - 1) * 16, line, "normal", INK, LIGHT)
    end
  end)
  return out
end

return P
