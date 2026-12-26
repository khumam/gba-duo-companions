-- The bag screen: the game's own BAG menu (Pokemon Monomyth: eight pockets). The backgrounds are replayed from a scene
-- recorded off the game (scenes_bag.lua: tilemaps and palettes only, the pixels come from the player's ROM), the pocket
-- bags come from one small scene per pocket, the item pictures from the game's icon table. The pack draws the text.

local G = pack.require("gfx")
local D = pack.require("data")
local S = pack.require("scene")
local SC = pack.require("scenes_bag")

local POCKET_TABLE = 0x0203C18C -- gBagPockets: 8 x { slot pointer, capacity }, live (it moves when a save loads)
local SB2_PTR = 0x03001244
local ICONS = 0x08AAFA00 -- per item: the picture, then its palette (both LZ77); the entry after the last item is the return arrow
local CLOSE_ICON = 447
local ITEMS = 0x089F15D2 -- 32 bytes per item; the description pointer is at +22
local TM_MOVES = 0x08AB1EF0 -- u16 per TM, then per HM
local HM_ICON = 0x08D9CE54 -- 16 x 16
local ARROWS = 0x08AAF8FC
local CLOSE_BAG, RETURN_TO, THE_FIELD = 0x08A9D9F5, 0x08A9DE08, 0x08A9DD8F
local FIRST_TM, FIRST_HM, FIRST_BERRY = 332, 383, 133

-- in the game's order: the title, what the pocket shows beside the name
local POCKETS = {
  [0] = { title = 0x08A9DE16 }, -- Items
  { title = 0x08A9DE1C }, -- Medicine
  { title = 0x08A9DE25 }, -- PokeBalls
  { title = 0x08A9DE39 }, -- Battle Items
  { title = 0x08A9DE2F, sort = true, tm = true }, -- TMs & HMs
  { title = 0x08A9DE46, sort = true, berries = true }, -- Berries
  { title = 0x08A9DE4E, key = true }, -- Key Items
  { title = 0x08A9DE58 }, -- Free Space
}
local POCKET_COUNT = 8

local ROWS = 8
local INK, LIGHT, TITLE_SHADOW, HM_A, HM_B = 1, 2, 3, 4, 5
local DOT_LIT, DOT_DIM, DOTS = 4139, 4119, 8

local P = {}

local function pocketItems(index)
  local p = POCKETS[index]
  local sb2 = mem.u32(SB2_PTR)
  local key = mem.u32(sb2 + 0x40) & 0xFFFF
  local entry = POCKET_TABLE + index * 8
  local at, size = mem.u32(entry), mem.u32(entry + 4)
  local out = {}
  if at < 0x02000000 or at >= 0x02040000 or size == 0 or size > 200 then return out end
  local raw = mem.read(at, size * 4)
  for i = 0, size - 1 do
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
  local items = pocketItems(pocket)
  local rows = #items + 1 -- and CLOSE BAG
  local row = math.max(0, math.min(rows - 1, st.row))
  local top = math.max(0, math.min(math.max(0, rows - ROWS), st.top))
  top = math.max(row - ROWS + 1, math.min(row, top))
  return pocket, items, row, top
end

function P.count(pocket)
  return POCKETS[pocket] and #pocketItems(pocket) or 0
end

-- what is in a pocket: { { id, qty }, ... }
function P.items(pocket)
  return POCKETS[pocket] and pocketItems(pocket) or {}
end

local textPal
local function textPalette()
  if not textPal then
    textPal = G.bank{ [INK] = G.rgb("#000000"), [LIGHT] = G.rgb("#d6d6ce"), [TITLE_SHADOW] = G.rgb("#7b7b7b"),
      [HM_A] = G.rgb("#ff94b5"), [HM_B] = G.rgb("#5a007b") }
  end
  return textPal
end

local maps = {}
local function dotted(pocket)
  local m = maps[pocket]
  if not m then
    local base = SC.full.bg[2].map
    local dots = {}
    for i = 0, DOTS - 1 do dots[#dots + 1] = string.pack("<I2", i == pocket and DOT_LIT or DOT_DIM) end
    local at = (3 * 32 + 4) * 2
    m = base:sub(1, at) .. table.concat(dots) .. base:sub(at + DOTS * 2 + 1)
    maps[pocket] = m
  end
  return m
end

local function padded(number, width)
  return G.enc(string.format("%0" .. width .. "d", number))
end

local function putRight(c, right, y, codes)
  c:text(right - G.width(codes, "narrow"), y, codes, "narrow", INK, LIGHT)
end

local function paintRow(c, pocket, item, y)
  local p = POCKETS[pocket]
  local function put(x, codes) c:text(x, y, codes, "narrow", INK, LIGHT) end
  if p.tm then
    local hm = item.id >= FIRST_HM
    local number = hm and item.id - FIRST_HM + 1 or item.id - FIRST_TM + 1
    if hm then
      c:blit(120, y - 1, G.rom(HM_ICON, 128), 0, 2, 2, { [1] = INK, [10] = 0, [11] = HM_B, [15] = HM_A })
      put(137, G.enc(tostring(number)))
    else
      put(120, G.enc("{NO}"))
      put(120 + G.width(G.enc("{NO}"), "narrow"), padded(number, 2))
    end
    put(147, D.moveName(mem.u16(TM_MOVES + (item.id - FIRST_TM) * 2)))
    if hm then return end
  elseif p.berries then
    put(120, G.enc("{NO}"))
    put(120 + G.width(G.enc("{NO}"), "narrow"), padded(item.id - FIRST_BERRY + 1, 2))
    put(147, D.itemName(item.id))
  else
    put(120, D.itemName(item.id))
  end
  if p.key or p.tm then return end
  -- the game right-aligns "x" and the number as one string: each extra digit pulls the cross 2 px left
  local digits = tostring(item.qty)
  put((p.berries and 214 or 217) - 2 * (#digits - 1), G.enc("×"))
  putRight(c, 231, y, G.enc(digits))
end

local function description(item)
  if not item then
    -- the game builds the second line from a string variable: "the field" and a full stop
    local second = {}
    for _, code in ipairs(G.lines(THE_FIELD, 16)[1]) do second[#second + 1] = code end
    second[#second + 1] = 0xAD
    return { G.lines(RETURN_TO, 24)[1], second }
  end
  return G.lines(mem.u32(ITEMS + item.id * 32 + 22), 120)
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


local function sprites(pocket, item, more, less)
  local sc = SC["p" .. pocket]
  local obj = G.obj()
  local arrows, arrowPal = G.lz(ARROWS), S.obank(sc, sc.sprites[1].pal) -- the title arrows' own palette
  if less then obj:add(arrows:sub(129, 256), arrowPal, 164, 3, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 164, 140, 16, 16, false, true) end
  -- the item sprite (the pack draws the picture of the item under the cursor) is the one at (8, 72)
  S.sprites(sc, obj, function(s) return s.x == 8 and s.y == 72 end)
  local tiles, pal = P.icon(item and item.id or CLOSE_ICON)
  obj:add(tiles, pal, 8, 72, 32, 32)
  return obj:image()
end

function P.load()
  G.lz(ARROWS)
  for i = 0, POCKET_COUNT - 1 do S.otiles(SC["p" .. i]) end
  S.tiles(SC.full, 0); S.tiles(SC.full, 1)
  for _, s in ipairs({ "POTION", "SUPER", "BALL", "×0123456789", "Items", "Medicine" }) do G.warm("narrow", s) end
end

-- st: { pocket = 0..7, row = cursor in the pocket (the count = CLOSE BAG), top = first row on screen }
function P.draw(st)
  local pocket, items, row, top = place(st)
  local item = items[row + 1]

  local sig = { pocket, row, top, #items }
  for i = top + 1, math.min(#items, top + ROWS) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0

  local out = {
    bg = S.layer(SC.full, 2, { map = dotted(pocket), opaque = true }),
    l0 = S.layer(SC.full, 0), l1 = S.layer(SC.full, 1),
    obj = sprites(pocket, item, top + ROWS < #items + 1, top > 0),
    pocket = pocket, row = row, top = top, girl = false,
  }
  out.txt = G.picture("bagText", table.concat(sig, ";"), 240, 160, textPalette(), function(c)
    local title = G.lines(POCKETS[pocket].title, 16)[1]
    c:text(37 + (54 - G.width(title, "short")) // 2, 9, title, "short", INK, TITLE_SHADOW)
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
