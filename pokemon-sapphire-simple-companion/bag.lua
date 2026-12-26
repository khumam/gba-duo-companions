-- The bag screen: the game's own BAG menu, drawn from the player's ROM and checked against the game's screen. These
-- games draw no picture of the item; the pocket's title, the TM / HM and berry marks and the registered item's mark
-- are tiles of the background.

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

local FIRST_TM, FIRST_HM, FIRST_BERRY = 289, 339, 133
local REGISTERED = 0x496 -- SaveBlock1: the item on SELECT
local CURSOR_COLOUR = 0x2D9F

-- in the game's order: where the pocket is in SaveBlock1, how many slots, its title's tiles, the bag's picture of it
local POCKETS = {
  [0] = { at = 0x560, size = 20, title = 0x80, frame = 1 },
  { at = 0x600, size = 16, title = 0xC0, frame = 3 },
  { at = 0x640, size = 64, title = 0x90, frame = 4, sort = true },
  { at = 0x740, size = 46, title = 0x98, frame = 5, sort = true },
  { at = 0x5B0, size = 20, title = 0x88, frame = 2, key = true },
}

local ROWS = 8
local INK, LIGHT = 1, 2

local P = {}

local function pocketItems(p)
  local raw = mem.read(R.SB1 + p.at, p.size * 4)
  local out = {}
  for i = 0, p.size - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id ~= 0 and id < 377 then out[#out + 1] = { id = id, qty = qty } end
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

-- what is in a pocket: { { id, qty }, ... }
function P.items(pocket)
  return POCKETS[pocket] and pocketItems(POCKETS[pocket]) or {}
end

-- the background: the game's map with the pocket's dot and title, and the marks of the rows on screen
local lastKey, lastMap
local function backdrop(gender, pocket, items, top)
  local p = POCKETS[pocket]
  local registered = p.key and mem.u16(R.SB1 + REGISTERED) or 0
  local marks = {} -- { column, row, tiles of the upper row, tiles of the lower row }
  for i = 0, ROWS - 1 do
    local item = items[top + i + 1]
    if not item then break end
    if pocket == 2 and item.id >= FIRST_HM then
      marks[#marks + 1] = { 14, 2 + 2 * i, { 0x105D, 0x105E }, { 0x106D, 0x106E } }
    elseif pocket == 2 or pocket == 3 then
      marks[#marks + 1] = { 14, 2 + 2 * i, { 0x59 }, { 0x69 } }
    elseif item.id == registered then
      marks[#marks + 1] = { 26, 2 + 2 * i, { 0x5A, 0x5B, 0x5C }, { 0x6A, 0x6B, 0x6C } }
    end
  end
  local key = { pocket }
  for _, m in ipairs(marks) do key[#key + 1] = m[1] .. "." .. m[2] .. "." .. m[3][1] end
  key = table.concat(key, ";")
  if key ~= lastKey then
    local cells = {}
    local function put(x, y, tile) cells[#cells + 1] = { (y * 32 + x) * 2, string.pack("<I2", tile) } end
    for i = 0, 4 do put(5 + i, 9, i == pocket and 0x107D or 0x107C) end
    for i = 0, 7 do
      put(4 + i, 10, p.title + i)
      put(4 + i, 11, p.title + 0x20 + i)
    end
    for _, m in ipairs(marks) do
      for i, tile in ipairs(m[3]) do put(m[1] + i - 1, m[2], tile) end
      for i, tile in ipairs(m[4]) do put(m[1] + i - 1, m[2] + 1, tile) end
    end
    table.sort(cells, function(a, b) return a[1] < b[1] end)
    local base, out, from = G.rom(R.BAG_MAP, 0x800), {}, 1
    for _, c in ipairs(cells) do
      out[#out + 1] = base:sub(from, c[1])
      out[#out + 1] = c[2]
      from = c[1] + 3
    end
    out[#out + 1] = base:sub(from)
    lastKey, lastMap = key, table.concat(out)
  end
  return gfx.tilemap{ tiles = G.lz(R.BAG_TILES), map = lastMap,
    palette = G.lz(gender == 1 and R.BAG_PAL_GIRL or R.BAG_PAL_BOY), stride = 32, width = 240, height = 160,
    opaque = true }
end

local textPal
local function textPalette()
  textPal = textPal or G.bank{ [INK] = G.rgb("#4a4a4a"), [LIGHT] = G.rgb("#d6d6ce") }
  return textPal
end

local function putRight(c, right, y, codes)
  c:text(right - G.width(codes, "normal"), y, codes, "normal", INK, LIGHT)
end

local function paintRow(c, pocket, item, y)
  local function put(x, codes) c:text(x, y, codes, "normal", INK, LIGHT) end
  if pocket == 2 then
    local hm = item.id >= FIRST_HM
    if hm then
      put(129, G.enc(tostring(item.id - FIRST_HM + 1)))
    else
      put(120, G.enc(string.format("%02d", item.id - FIRST_TM + 1)))
    end
    put(136, D.moveName(mem.u16(R.TM_MOVES + (item.id - FIRST_TM) * 2)))
    if hm then return end
  elseif pocket == 3 then
    put(120, G.enc(string.format("%02d", item.id - FIRST_BERRY + 1)))
    put(136, D.itemName(item.id))
  else
    put(112, D.itemName(item.id))
  end
  if POCKETS[pocket].key then return end
  put(pocket == 3 and 208 or 214, G.enc("×"))
  putRight(c, 232, y, G.enc(tostring(item.qty)))
end

local function description(item)
  if not item then return { G.str(R.STR.RETURN_TO, 16), G.str(R.STR.THE_FIELD, 16) } end
  return G.lines(mem.u32(R.ITEMS + item.id * 44 + 20), 120)
end

local function sprites(gender, pocket, row, top, rows)
  local obj = G.obj()
  -- the cursor's box
  local pal = G.bank{ [12] = CURSOR_COLOUR }
  local y = 16 + 16 * (row - top)
  obj:add(G.rom(R.BAG_CURSOR_LEFT, 64), pal, 111, y, 8, 16)
  for _, x in ipairs({ 113, 145, 177, 193 }) do obj:add(G.rom(R.BAG_CURSOR_MID, 256), pal, x, y, 32, 16) end
  obj:add(G.rom(R.BAG_CURSOR_RIGHT, 64), pal, 225, y, 8, 16)
  local arrows, arrowPal = G.rom(R.BAG_ARROWS, 256), G.rom(R.BAG_ARROWS_PAL, 32)
  if top > 0 then obj:add(arrows:sub(1, 64), arrowPal, 164, 1, 16, 8) end
  if top + ROWS < rows then obj:add(arrows:sub(65, 128), arrowPal, 164, 148, 16, 8) end
  obj:add(arrows:sub(129, 192), arrowPal, 17, 80, 8, 16)
  obj:add(arrows:sub(193, 256), arrowPal, 103, 80, 8, 16)
  obj:add(G.rom(R.BAG_ROUND, 128), G.rom(R.BAG_ROUND_PAL, 32), 8, 80, 16, 16)
  local frame = POCKETS[pocket].frame
  obj:add(G.lz(gender == 1 and R.BAG_SHEET_GIRL or R.BAG_SHEET_BOY):sub(frame * 2048 + 1, frame * 2048 + 2048),
    G.lz(R.BAG_SPRITE_PAL):sub(1, 32), 26, 8, 64, 64)
  return obj:image()
end

function P.load()
  for _, a in ipairs({ R.BAG_TILES, R.BAG_PAL_BOY, R.BAG_PAL_GIRL, R.BAG_SHEET_BOY, R.BAG_SHEET_GIRL,
    R.BAG_SPRITE_PAL }) do
    G.lz(a)
  end
  G.warm("normal", "POTIONSUPERBALLCLOSEBAG×0123456789")
end

-- st: { pocket = 0..4, row = cursor in the pocket (the count = CLOSE BAG), top = first row on screen }
function P.draw(st)
  local pocket, items, row, top = place(st)
  local gender = mem.u8(R.SB2 + 0x08) == 1 and 1 or 0
  local item = items[row + 1]

  local sig = { pocket, row, top, #items }
  for i = top + 1, math.min(#items, top + ROWS) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0

  local out = {
    bg = backdrop(gender, pocket, items, top),
    obj = sprites(gender, pocket, row, top, #items + 1),
    pocket = pocket, row = row, top = top, girl = gender == 1,
  }
  out.txt = G.picture("bagText", table.concat(sig, ";"), 240, 160, textPalette(), function(c)
    for i = 0, ROWS - 1 do
      local index, y = top + i, 16 + i * 16
      if index > #items then break end
      if index == #items then c:text(112, y, G.str(R.STR.CLOSE_BAG, 16), "normal", INK, LIGHT)
      else paintRow(c, pocket, items[index + 1], y) end
    end
    for i, line in ipairs(description(item)) do
      if i > 3 then break end
      c:text(4, 104 + (i - 1) * 16, line, "normal", INK, LIGHT)
    end
  end)
  return out
end

return P
