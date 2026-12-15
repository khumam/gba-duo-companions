-- The bag screen: the game's own BAG menu, its three pockets. Addresses found in the ROM and checked against the
-- game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

-- in the game's order: where the pocket is in save block 1, how many slots, its title, the bag sprite's frame
local POCKETS = {
  [0] = { at = 0x310, size = 42, title = "ITEMS", frame = 2 },
  { at = 0x3B8, size = 30, title = "KEY ITEMS", frame = 3, key = true },
  { at = 0x430, size = 13, title = "POKé BALLS", frame = 1 },
}
-- TM CASE and BERRY POUCH: key items that open their own case, written in blue
local CASES = { [364] = true, [365] = true }
local LAST_ITEM = 374 -- the last real item; the return arrow's picture is the one after it
local CANCEL_ICON = 375

local ROWS = 6
local TITLE, INK, BLUE = { 1, 2 }, { 2, 3 }, { 8, 9 }

local P = {}

local function pocketItems(p)
  local sb1, sb2 = mem.u32(R.SB1_PTR), mem.u32(R.SB2_PTR)
  local key = mem.u32(sb2 + 0xF20) & 0xFFFF
  local raw = mem.read(sb1 + p.at, p.size * 4)
  local out = {}
  for i = 0, p.size - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id ~= 0 and id <= LAST_ITEM then out[#out + 1] = { id = id, qty = qty ~ key } end
  end
  return out
end

-- pocket and first row on screen, with the cursor kept inside the list and on screen
local function place(st)
  local pocket = POCKETS[st.pocket] and st.pocket or 0
  local items = pocketItems(POCKETS[pocket])
  local rows = #items + 1 -- and CANCEL
  local row = math.max(0, math.min(rows - 1, st.row))
  local top = math.max(0, math.min(math.max(0, rows - ROWS), st.top))
  top = math.max(row - ROWS + 1, math.min(row, top))
  return pocket, items, row, top
end

function P.items(pocket)
  local p = POCKETS[pocket]
  return p and pocketItems(p) or {}
end

function P.count(pocket)
  local p = POCKETS[pocket]
  return p and #pocketItems(p) or 0
end

local maps = {}
local function backdrop(female)
  local key = female and 1 or 0
  local m = maps[key]
  if not m then
    local pal = G.lz(R.BAG_PAL)
    if female then pal = G.lz(R.BAG_PAL_FEMALE) .. pal:sub(33) end
    m = { pal = pal }
    maps[key] = m
  end
  return gfx.tilemap{ tiles = G.lz(R.BAG_TILES), map = G.lz(R.BAG_MAP), palette = m.pal, stride = 32, width = 240,
    height = 160, opaque = true }
end

local function put(c, x, y, codes, col, font)
  return c:text(x, y, codes, font or "normal", col[1], col[2])
end

local function description(item)
  if not item then return { G.str(R.STR.closeBag, 16) } end
  return G.lines(mem.u32(R.ITEMS + item.id * 44 + 20), 140)
end

local icons = {}
function P.icon(id)
  local art = icons[id]
  if not art then
    local data = G.lz(mem.u32(R.ITEM_ICONS + id * 8))
    local rows = {}
    for r = 0, 2 do rows[#rows + 1] = data:sub(r * 96 + 1, r * 96 + 96) .. string.rep("\0", 32) end
    art = { table.concat(rows), G.lz(mem.u32(R.ITEM_ICONS + id * 8 + 4)):sub(1, 32) }
    icons[id] = art
  end
  return art[1], art[2]
end

local function sprites(female, pocket, item, more, less)
  local obj = G.obj()
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 152, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 152, 97, 16, 16, false, true) end
  if pocket > 0 then obj:add(arrows:sub(1, 128), arrowPal, 0, 64, 16, 16) end
  if pocket < 2 then obj:add(arrows:sub(1, 128), arrowPal, 65, 64, 16, 16, true) end
  local tiles, pal = P.icon(item and item.id or CANCEL_ICON)
  obj:add(tiles, pal, 8, 124, 32, 32)
  local at = POCKETS[pocket].frame * 2048
  obj:add(G.lz(female and R.BAG_SPRITE_FEMALE or R.BAG_SPRITE):sub(at + 1, at + 2048), G.lz(R.BAG_SPRITE_PAL):sub(1, 32),
    8, 36, 64, 64)
  return obj:image()
end

function P.load()
  for _, a in ipairs({ R.BAG_TILES, R.BAG_MAP, R.BAG_PAL, R.BAG_PAL_FEMALE, R.BAG_SPRITE, R.BAG_SPRITE_FEMALE,
    R.BAG_SPRITE_PAL, R.ARROWS }) do G.lz(a) end
  G.warm("small", "×0123456789")
end

-- st: { pocket = 0..2, row = cursor in the pocket (the count = CANCEL), top = first row on screen }
function P.draw(st)
  local pocket, items, row, top = place(st)
  local female = mem.u8(mem.u32(R.SB2_PTR) + 0x08) == 1
  local item = items[row + 1]
  local p = POCKETS[pocket]

  local sig = { pocket, row, top, #items }
  for i = top + 1, math.min(#items, top + ROWS) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0

  local out = {
    bg = backdrop(female),
    obj = sprites(female, pocket, item, top + ROWS < #items + 1, top > 0),
    pocket = pocket, row = row, top = top, left = pocket > 0, right = pocket < 2,
  }
  out.txt = G.picture("bagText", table.concat(sig, ";"), 240, 160, G.rom(R.TEXT_PAL, 32), function(c)
    local title = G.enc(p.title)
    put(c, 44 - G.width(title, "normal") // 2, 9, title, TITLE)
    for i = 0, ROWS - 1 do
      local index, y = top + i, 10 + i * 16
      if index > #items then break end
      if index == row then put(c, 89, y, G.enc("▶"), INK) end
      if index == #items then
        put(c, 97, y, G.enc("CANCEL"), INK)
      else
        local it = items[index + 1]
        put(c, 97, y, D.itemName(it.id), CASES[it.id] and BLUE or INK)
        if not p.key then
          put(c, 198, y, G.enc("×"), INK, "small")
          local qty = G.num(it.qty)
          put(c, 221 - G.width(qty, "small"), y, qty, INK, "small")
        end
      end
    end
    for i, line in ipairs(description(item)) do
      if i > 3 then break end
      put(c, 40, 101 + i * 14, line, TITLE)
    end
  end)
  return out
end

return P
