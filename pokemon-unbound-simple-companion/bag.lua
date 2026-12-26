-- The bag screen: the game's own Cube menu, its three pockets. Addresses found in the ROM and checked against the
-- game's screen (see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

-- in the game's order: where the pocket is, how many slots, its title, the cube sprite's frame
local POCKETS = {
  [0] = { at = R.POCKETS.items, title = "Items", frame = 2 },
  { at = R.POCKETS.key, title = "Key Items", frame = 3, key = true },
  { at = R.POCKETS.balls, title = "Poké Balls", frame = 1 },
}
-- TM Case and Berry Pouch: key items that open their own case, written in blue
local CASES = { [364] = true, [365] = true }
local CANCEL_ICON = 375 -- the return arrow

local ROWS = 6
local TITLE, INK, BLUE = { 2, 3 }, { 1, 2 }, { 9, 8 }
local COLORS = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#636363"), [3] = G.rgb("#d6d6ce"),
  [8] = G.rgb("#3152ce"), [9] = G.rgb("#a5c5f7"), [13] = G.rgb("#ff9c94"), [14] = G.rgb("#ffffff"),
  [15] = G.rgb("#bd5a52") }

local P = {}

local function pocketItems(p)
  local raw = mem.read(p.at[1], p.at[2] * 4)
  local out = {}
  for i = 0, p.at[2] - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id ~= 0 and id < 0x400 then out[#out + 1] = { id = id, qty = qty } end
  end
  return out
end

-- pocket and first row on screen, with the cursor kept inside the list and on screen
local function place(st)
  local pocket = POCKETS[st.pocket] and st.pocket or 0
  local items = pocketItems(POCKETS[pocket])
  local rows = #items + 1 -- and Cancel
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
  return #P.items(pocket)
end

local function backdrop()
  return gfx.tilemap{ tiles = G.lz(R.BAG_TILES), map = G.lz(R.BAG_MAP), palette = G.lz(R.BAG_PAL), stride = 32,
    width = 240, height = 160, opaque = true }
end

-- the SELECT badge of the registered item. Its eleven rows are not in plain tile order: where each row of each of
-- its three columns sits was measured against the game's screen.
local function badge(c, x, y)
  local data = G.rom(R.SELECT_BADGE, 192)
  for row = 1, 11 do
    for col = 0, 2 do
      local at
      if row <= 6 then at = col * 32 + row * 4
      elseif row == 7 then at = (col + 2) * 32 + 28
      else at = (col + 3) * 32 + (row - 8) * 4 end
      for px = 0, 7 do
        local v = (data:byte(at + px // 2 + 1) >> (px % 2 * 4)) & 15
        if v ~= 0 then c:plot(x + col * 8 + px, y + row, v) end
      end
    end
  end
end

local function put(c, x, y, codes, col, font)
  return c:text(x, y, codes, font or "normal", col[1], col[2])
end

local function description(item)
  if not item then return { G.str(R.STR.closeBag, 16) } end
  return G.lines(mem.u32(R.ITEMS + item.id * 44 + 20), 200)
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

local function sprites(pocket, item, more, less)
  local obj = G.obj()
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 152, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 152, 96, 16, 16, false, true) end
  if pocket > 0 then obj:add(arrows:sub(1, 128), arrowPal, 0, 64, 16, 16) end
  if pocket < 2 then obj:add(arrows:sub(1, 128), arrowPal, 64, 64, 16, 16, true) end
  local tiles, pal = P.icon(item and item.id or CANCEL_ICON)
  obj:add(tiles, pal, 8, 124, 32, 32)
  local at = POCKETS[pocket].frame * 2048
  obj:add(G.lz(R.CUBE):sub(at + 1, at + 2048), G.lz(R.CUBE_PAL):sub(1, 32), 8, 36, 64, 64)
  return obj:image()
end

function P.load()
  for _, a in ipairs({ R.BAG_TILES, R.BAG_MAP, R.BAG_PAL, R.CUBE, R.CUBE_PAL, R.ARROWS }) do G.lz(a) end
  G.warm("small", "×0123456789")
end

-- st: { pocket = 0..2, row = cursor in the pocket (the count = Cancel), top = first row on screen }
function P.draw(st)
  local pocket, items, row, top = place(st)
  local item = items[row + 1]
  local p = POCKETS[pocket]
  local registered = mem.u16(mem.u32(R.SB1_PTR) + R.REGISTERED)

  local sig = { pocket, row, top, #items, registered }
  for i = top + 1, math.min(#items, top + ROWS) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0

  local out = {
    bg = backdrop(),
    obj = sprites(pocket, item, top + ROWS < #items + 1, top > 0),
    pocket = pocket, row = row, top = top, left = pocket > 0, right = pocket < 2,
  }
  out.txt = G.picture("bagText", table.concat(sig, ";"), 240, 160, COLORS, function(c)
    local title = G.enc(p.title)
    put(c, 44 - G.width(title, "normal") // 2, 9, title, TITLE)
    for i = 0, ROWS - 1 do
      local index, y = top + i, 10 + i * 16
      if index > #items then break end
      if index == row then put(c, 89, y, G.enc("▶"), INK) end
      if index == #items then
        put(c, 97, y, G.enc("Cancel"), INK)
      else
        local it = items[index + 1]
        put(c, 97, y, D.itemName(it.id), CASES[it.id] and BLUE or INK)
        if it.id == registered then badge(c, 200, y + 1) end
        if not p.key then
          put(c, 198, y, G.enc("×"), INK, "small")
          local qty = G.num(it.qty)
          put(c, 221 - G.width(qty, "small"), y, qty, INK, "small")
        end
      end
    end
    for i, line in ipairs(description(item)) do
      if i > 3 then break end
      put(c, 40, 101 + i * 14, line, INK)
    end
  end)
  return out
end

return P
