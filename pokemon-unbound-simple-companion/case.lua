-- TM Case and Berry Pouch: the screens the two blue key items open in the game. Addresses found in the ROM and
-- checked against the game's screens (see NOTES.md).

local G = pack.require("gfx")
local party = pack.require("party")
local bag = pack.require("bag")
local summary = pack.require("summary")
local D = pack.require("data")
local R = pack.require("rom")

-- rows on screen, where a row's words start, the title's x
local KINDS = {
  tm = { pocket = R.POCKETS.tms, rows = 5, x = 120, titleX = 31, title = R.STR.tmCase, close = R.STR.closeCase },
  berry = { pocket = R.POCKETS.berries, rows = 7, x = 97, titleX = 12, title = R.STR.berryPouch,
    close = R.STR.closePouch },
}
local CLOSE_ICON = 375
local HM = 120 -- numbers above this are HMs

local COLORS = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#636363"), [3] = G.rgb("#d6d6ce"),
  [6] = G.rgb("#424242"), [7] = G.rgb("#f78431"), [12] = G.rgb("#c5c5c5"), [13] = G.rgb("#313131") }

local P = {}

local function caseItems(kind)
  local raw = mem.read(kind.pocket[1], kind.pocket[2] * 4)
  local out = {}
  for i = 0, kind.pocket[2] - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id ~= 0 and id < 0x400 then
      out[#out + 1] = { id = id, qty = qty, n = mem.u8(R.ITEMS + id * 44 + 25) }
    end
  end
  -- by number, the HMs first
  table.sort(out, function(a, b)
    local ha, hb = kind == KINDS.tm and a.n > HM, kind == KINDS.tm and b.n > HM
    if ha ~= hb then return ha end
    return a.n < b.n
  end)
  return out
end

function P.count(name)
  return KINDS[name] and #caseItems(KINDS[name]) or 0
end

local function moveOf(item)
  local id = mem.u16(R.TM_MOVES + (item.n - 1) * 2)
  local move = D.move(id)
  move.id = id
  return move
end

local function canLearn(species, number)
  local word = mem.u32(R.LEARNSETS + species * 16 + (number - 1) // 32 * 4)
  return word >> ((number - 1) % 32) & 1 == 1
end

-- what a row says
local function writeRow(c, kind, x, y, item)
  local number
  if kind == KINDS.tm then
    if item.n > HM then
      c:blit(x, y, G.rom(R.HM_BADGE, 128), 0, 2, 2)
      x = x + 18
      number = tostring(item.n - HM)
    else
      number = string.format("%03d", item.n)
    end
  else
    number = string.format("%02d", item.n)
  end
  x = c:text(x, y, G.enc("{NO}"), "small", 1, 2) + 1
  x = c:text(x, y, G.enc(number .. " "), "small", 1, 2)
  c:text(x, y, kind == KINDS.tm and D.moveName(moveOf(item).id) or D.itemName(item.id), "normal", 1, 2)
end

local function words(kind, name, items, row, top)
  local item = items[row + 1]
  local sig = { name, row, top, #items }
  for i = top + 1, math.min(#items, top + kind.rows) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0
  return G.picture("caseText", table.concat(sig, ";"), 240, 160, COLORS, function(c)
    c:text(kind.titleX, 9, G.str(kind.title, 16), "normal", 2, 3)

    for i = 0, kind.rows - 1 do
      local index, y = top + i, 10 + i * 16
      if index > #items then break end
      if index == row then c:text(kind.x - 8, y, G.enc("▶"), "normal", 1, 2) end
      if index == #items then
        c:text(kind.x, y, G.str(R.STR.close, 8), "normal", 1, 2)
      else
        local it = items[index + 1]
        writeRow(c, kind, kind.x, y, it)
        if name == "berry" then
          c:text(198, y, G.enc("×"), "small", 1, 2)
          local qty = G.num(it.qty)
          c:text(221 - G.width(qty, "small"), y, qty, "small", 1, 2)
        end
      end
    end

    local lines = G.lines(item and mem.u32(R.ITEMS + item.id * 44 + 20) or kind.close, 160)
    local dx, dy, most = 40, 130, 2
    if name == "tm" then dx, dy, most = 98, 99, 4 end
    for i = 1, math.min(most, #lines) do
      c:text(dx, dy + (i - 1) * 14, lines[i], "normal", 1, 2)
    end

    if name == "tm" then
      local move = item and moveOf(item)
      local function value(line, n)
        local codes = G.enc(n and n > 1 and tostring(n) or "---")
        c:text(81 - G.width(codes, "normal"), 104 + line * 12, codes, "normal", 13, 12)
      end
      if not move then value(0, nil) end -- where the category picture goes
      value(1, move and move.power)
      value(2, move and move.accuracy)
      value(3, move and move.pp)
    end
  end)
end

-- the game's grey for a Pokemon that can't learn the move
local function grey(pal)
  local out = {}
  for i = 0, 15 do
    local c = string.unpack("<I2", pal, i * 2 + 1)
    local v = ((c & 31) * 76 + (c >> 5 & 31) * 151 + (c >> 10 & 31) * 29) >> 8
    out[#out + 1] = string.pack("<I2", v | v << 5 | v << 10)
  end
  return table.concat(out)
end

local function tmSprites(items, row, more, less, frame)
  local obj = G.obj()
  local item = items[row + 1]
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 164, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 164, 80, 16, 16, false, true) end

  -- the party: grey and still where the chosen machine can't be taught, moving where it can
  for i = 0, D.partyCount() - 1 do
    local m = D.mon(i)
    local tiles, pal = party.iconTiles(m.egg and D.EGG or m.species)
    local able = item and not m.egg and canLearn(m.species, item.n)
    if not able then pal = grey(pal) end
    local at = able and frame * 512 or 0
    obj:add(tiles:sub(at + 1, at + 512), pal, 1 + i % 3 * 35, 27 + i // 3 * 27, 32, 32)
  end

  -- POWER, ACCURACY, PP
  local info = G.rom(R.SUM_PAL_INFO, 32)
  for i, tile in ipairs{ 0xC0, 0xC8, 0xE0 } do
    local top, bottom = G.rom(R.MENU_INFO + tile * 32, 160), G.rom(R.MENU_INFO + (tile + 16) * 32, 160)
    local y = 104 + i * 12
    obj:add(top:sub(1, 128) .. bottom:sub(1, 128), info, 8, y, 32, 16)
    obj:add(top:sub(129, 160) .. bottom:sub(129, 160), info, 40, y, 8, 16)
  end

  local move = item and moveOf(item)
  summary.typeChip(obj, move and move.type or 0, 11, 104)
  if move then
    local art = G.rom(R.CATEGORY + math.min(move.category, 2) * 192, 192)
    obj:add(art:sub(1, 64) .. art:sub(97, 160), info, 57, 104, 16, 16)
    obj:add(art:sub(65, 96) .. art:sub(161, 192), info, 73, 104, 8, 16)
  end
  return obj:image()
end

local function pouchSprites(items, row, more, less)
  local obj = G.obj()
  local item = items[row + 1]
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 152, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 152, 112, 16, 16, false, true) end
  local tiles, pal = bag.icon(item and item.id or CLOSE_ICON)
  obj:add(tiles, pal, 8, 131, 32, 32)
  obj:add(G.lz(R.POUCH_SPRITE), G.lz(R.POUCH_SPRITE_PAL):sub(1, 32), 8, 44, 64, 64)
  return obj:image()
end

local function backdrop(name)
  local tiles, map, pal = R.CASE_TILES, R.CASE_MAP, R.CASE_PAL
  if name == "berry" then tiles, map, pal = R.POUCH_TILES, R.POUCH_MAP, R.POUCH_PAL end
  return gfx.tilemap{ tiles = G.lz(tiles), map = G.lz(map), palette = G.lz(pal), stride = 32, width = 240,
    height = 160, opaque = true }
end

function P.load()
  for _, a in ipairs({ R.CASE_TILES, R.CASE_MAP, R.CASE_PAL, R.POUCH_TILES, R.POUCH_MAP, R.POUCH_PAL,
    R.POUCH_SPRITE, R.POUCH_SPRITE_PAL }) do G.lz(a) end
end

-- st: { kind = "tm" | "berry", row = cursor (the count = Close), top = first row on screen, frame = 0 | 1 }
function P.draw(st)
  local name = st.kind == "berry" and "berry" or "tm"
  local kind = KINDS[name]
  local items = caseItems(kind)
  local rows = #items + 1
  local row = math.max(0, math.min(rows - 1, st.row))
  local top = math.max(0, math.min(math.max(0, rows - kind.rows), st.top))
  top = math.max(row - kind.rows + 1, math.min(row, top))

  local sprites = name == "tm" and tmSprites or pouchSprites
  return { bg = backdrop(name), txt = words(kind, name, items, row, top),
    obj = sprites(items, row, top + kind.rows < rows, top > 0, st.frame == 1 and 1 or 0), kind = name, row = row, top = top,
    tm = name == "tm", berry = name == "berry" }
end

return P
