-- TM CASE and BERRY POUCH: the screens the two blue key items open in the game. Addresses found in the ROM and
-- checked against the game's screens (see NOTES.md).

local G = pack.require("gfx")
local bag = pack.require("bag")
local summary = pack.require("summary")
local D = pack.require("data")
local R = pack.require("rom")

local TM01, HM01, BERRY = 289, 339, 133
local KINDS = {
  tm = { at = 0x464, size = 58, rows = 5, first = TM01, last = 346, left = 80, itemX = 8, arrow = 81,
    title = R.STR.tmCase, close = R.STR.closeCase },
  berry = { at = 0x54C, size = 43, rows = 7, first = BERRY, last = 175, left = 88, itemX = 9, arrow = 113,
    title = R.STR.berryPouch, close = R.STR.closePouch },
}
local CLOSE_ICON = 375

local TITLE, INK, VALUE = { 1, 2 }, { 2, 3 }, { 13, 12 }

local P = {}

local function caseItems(kind)
  local sb1, sb2 = mem.u32(R.SB1_PTR), mem.u32(R.SB2_PTR)
  local key = mem.u32(sb2 + 0xF20) & 0xFFFF
  local raw = mem.read(sb1 + kind.at, kind.size * 4)
  local out = {}
  for i = 0, kind.size - 1 do
    local id, qty = string.unpack("<I2I2", raw, i * 4 + 1)
    if id >= kind.first and id <= kind.last then out[#out + 1] = { id = id, qty = qty ~ key } end
  end
  -- the game sorts by number and puts the HMs first
  table.sort(out, function(a, b)
    local ha, hb = a.id >= HM01, b.id >= HM01
    if ha ~= hb then return ha end
    return a.id < b.id
  end)
  return out
end

function P.count(name)
  return KINDS[name] and #caseItems(KINDS[name]) or 0
end

local function moveOf(id)
  local move = mem.u16(R.TM_MOVES + (id - TM01) * 2)
  local power, type, accuracy, pp = mem.read(R.BATTLE_MOVES + move * 12 + 1, 4):byte(1, 4)
  return { id = move, power = power, type = type, accuracy = accuracy, pp = pp }
end

local function moveName(id)
  return G.str(R.MOVE_NAMES + moveOf(id).id * 13, 13)
end

-- what a row says, from x
local function writeRow(c, kind, x, y, item)
  if kind == KINDS.tm and item.id >= HM01 then
    c:blit(x, y, G.rom(R.HM_BADGE, 128), 0, 2, 2)
    x = x + 18
  end
  if kind == KINDS.tm then
    local hm = item.id >= HM01
    local number = hm and tostring(item.id - HM01 + 1) or string.format("%02d", item.id - TM01 + 1)
    x = c:text(x, y, G.enc("{NO}"), "small", INK[1], INK[2]) + 1
    x = c:text(x, y, G.enc(number .. " "), "small", INK[1], INK[2])
    c:text(x, y, moveName(item.id), "normal", INK[1], INK[2])
  else
    x = c:text(x, y, G.enc("{NO}"), "small", INK[1], INK[2]) + 1
    x = c:text(x, y, G.enc(string.format("%02d ", item.id - BERRY + 1)), "small", INK[1], INK[2])
    c:text(x, y, D.itemName(item.id), "normal", INK[1], INK[2])
  end
end

local function textPalette()
  local pal, info = G.rom(R.TEXT_PAL, 32), G.rom(R.MENU_INFO_PAL, 32)
  return pal:sub(1, 12) .. G.rom(R.HM_PAL, 4) .. pal:sub(17, 24) .. info:sub(21, 22) .. info:sub(29, 30)
    .. pal:sub(29, 32)
end

local function words(kind, name, items, row, top)
  local item = items[row + 1]
  local sig = { name, row, top, #items }
  for i = top + 1, math.min(#items, top + kind.rows) do sig[#sig + 1] = items[i].id .. "." .. items[i].qty end
  sig[#sig + 1] = item and item.id or 0
  return G.picture("caseText", table.concat(sig, ";"), 240, 160, textPalette(), function(c)
    local title = G.str(kind.title, 16)
    c:text((kind.left + (name == "tm" and -8 or 0) - G.width(title, "normal")) // 2, 9, title, "normal",
      TITLE[1], TITLE[2])

    local x = kind.left + kind.itemX
    for i = 0, kind.rows - 1 do
      local index, y = top + i, 10 + i * 16
      if index > #items then break end
      if index == row then c:text(x - 8, y, G.enc("▶"), "normal",
        INK[1], INK[2]) end
      if index == #items then
        c:text(x, y, G.str(R.STR.close, 8), "normal", INK[1], INK[2])
      else
        local it = items[index + 1]
        writeRow(c, kind, x, y, it)
        if it.id < HM01 then
          local at = name == "tm" and 206 or 198
          c:text(at, y, G.enc("×"), "small", INK[1], INK[2])
          local qty = G.num(it.qty)
          c:text(at + 23 - G.width(qty, "small"), y, qty, "small", INK[1], INK[2])
        end
      end
    end

    local lines = G.lines(item and mem.u32(R.ITEMS + item.id * 44 + 20) or kind.close, 160)
    local dx, dy, most = 40, 130, 2
    if name == "tm" then dx, dy, most = 98, 99, 4 end
    for i = 1, math.min(most, #lines) do
      c:text(dx, dy + (i - 1) * 14, lines[i], "normal", TITLE[1], TITLE[2])
    end

    if name == "tm" then
      local move = item and moveOf(item.id)
      local function value(line, n)
        local codes = G.enc(n and n > 1 and tostring(n) or "---")
        c:text(81 - G.width(codes, "normal"), 104 + line * 12, codes, "normal", VALUE[1], VALUE[2])
      end
      if not move then value(0, nil) end
      value(1, move and move.power)
      value(2, move and move.accuracy)
      value(3, move and move.pp)
    end
  end)
end

local function tmSprites(items, row, more, less)
  local obj, disc = G.obj(), ""
  local item = items[row + 1]
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 152, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 152, 80, 16, 16, false, true) end

  local info = G.rom(R.MENU_INFO_PAL, 32)
  for i, tile in ipairs{ 0xA8, 0xC0, 0xC8, 0xE0 } do
    local top, bottom = G.rom(R.MENU_INFO + tile * 32, 160), G.rom(R.MENU_INFO + (tile + 16) * 32, 160)
    local y = 104 + (i - 1) * 12
    obj:add(top:sub(1, 128) .. bottom:sub(1, 128), info, 8, y, 32, 16)
    obj:add(top:sub(129, 160) .. bottom:sub(129, 160), info, 40, y, 8, 16)
  end

  if item then
    local move = moveOf(item.id)
    summary.typeChip(obj, move.type, 56, 104)
    local hm = item.id >= HM01
    local n = hm and item.id - HM01 or item.id - TM01 + 8
    local bank = mem.u16(R.DISC_PAL_OFFSET + move.type * 2) // 16
    local d = G.obj()
    d:add(G.lz(R.DISC):sub(hm and 513 or 1, hm and 1024 or 512), G.lz(R.DISC_PAL):sub(bank * 32 + 1, bank * 32 + 32),
      25 - (14 * n) // 58, 30 + (8 * n) // 58, 32, 32)
    disc = d:image()
  end
  return obj:image(), disc
end

local function pouchSprites(items, row, more, less)
  local obj = G.obj()
  local item = items[row + 1]
  local arrows, arrowPal = G.lz(R.ARROWS), G.rom(R.ARROWS_PAL, 32)
  if less then obj:add(arrows:sub(129, 256), arrowPal, 152, 0, 16, 16) end
  if more then obj:add(arrows:sub(129, 256), arrowPal, 152, 113, 16, 16, false, true) end
  local tiles, pal = bag.icon(item and item.id or CLOSE_ICON)
  obj:add(tiles, pal, 8, 131, 32, 32)
  obj:add(G.lz(R.POUCH_SPRITE), G.lz(R.POUCH_SPRITE_PAL):sub(1, 32), 8, 44, 64, 64)
  return obj:image()
end

local backs = {}
local function backdrop(name, female)
  local key = name .. (female and "f" or "m")
  local b = backs[key]
  if not b then
    if name == "tm" then
      local pal = G.lz(female and R.CASE_PAL_FEMALE or R.CASE_PAL)
      b = { R.CASE_TILES, R.CASE_MAP, pal, R.CASE_FRONT }
    else
      local pal = G.lz(R.POUCH_PAL)
      if female then pal = G.lz(R.POUCH_PAL_FEMALE) .. pal:sub(33) end
      b = { R.POUCH_TILES, R.POUCH_MAP, pal }
    end
    backs[key] = b
  end
  local function picture(map, opaque)
    return gfx.tilemap{ tiles = G.lz(b[1]), map = G.lz(map), palette = b[3], stride = 32, width = 240, height = 160,
      opaque = opaque }
  end
  return picture(b[2], true), b[4] and picture(b[4], false) or ""
end

function P.load()
  for _, a in ipairs({ R.CASE_TILES, R.CASE_MAP, R.CASE_FRONT, R.CASE_PAL, R.CASE_PAL_FEMALE, R.DISC, R.DISC_PAL,
    R.POUCH_TILES, R.POUCH_MAP, R.POUCH_PAL, R.POUCH_PAL_FEMALE, R.POUCH_SPRITE, R.POUCH_SPRITE_PAL }) do G.lz(a) end
end

-- st: { kind = "tm" | "berry", row = cursor (the count = CLOSE), top = first row on screen }
function P.draw(st)
  local name = st.kind == "berry" and "berry" or "tm"
  local kind = KINDS[name]
  local items = caseItems(kind)
  local rows = #items + 1
  local row = math.max(0, math.min(rows - 1, st.row))
  local top = math.max(0, math.min(math.max(0, rows - kind.rows), st.top))
  top = math.max(row - kind.rows + 1, math.min(row, top))

  local female = mem.u8(mem.u32(R.SB2_PTR) + 0x08) == 1
  local bg, front = backdrop(name, female)
  local obj, disc
  if name == "tm" then obj, disc = tmSprites(items, row, top + kind.rows < rows, top > 0)
  else obj, disc = pouchSprites(items, row, top + kind.rows < rows, top > 0), "" end

  return { bg = bg, disc = disc, front = front, txt = words(kind, name, items, row, top), obj = obj, kind = name,
    row = row, top = top, tm = name == "tm", berry = name == "berry" }
end

return P
