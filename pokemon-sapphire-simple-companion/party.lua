-- The party menu, drawn like the game's: same backdrop, slot boxes, HP bars, icons, message window and action menu.
-- Positions are the game's own (measured on its screen, see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local win = pack.require("window")

-- The slot boxes, as the game builds them out of its backdrop tiles: per row, the left end, the middle and the
-- right end. The first slot is 11 x 7 tiles, the others 19 x 3.
local MAIN = { { 0x24, 0x25, 0x27 }, { 0x34, 0x35, 0x37 }, { 0x34, 0x35, 0x37 }, { 0x34, 0x35, 0x37 },
  { 0x44, 0x45, 0x47 }, { 0x44, 0x45, 0x47 }, { 0x54, 0x55, 0x57 } }
local WIDE = { { 0x50, 0x51, 0x53 }, { 0x60, 0x61, 0x63 }, { 0x70, 0x71, 0x73 } }
local EMPTY = { { 0x20, 0x21, 0x23 }, { 0x30, 0x31, 0x33 }, { 0x40, 0x41, 0x43 } }
-- the box's palette bank per state
-- (SWITCH: the box being moved is swapFrom while the cursor is still on it, swapAway once it has left)
local BANK = { normal = 3, fainted = 5, swapFrom = 6, selected = 7, faintedSelected = 9, swapAway = 10 }

-- the pieces of the bar layer: tile numbers in the sheet built below
local LABEL, CAP, LV, MALE, FEMALE, AILMENT = 9, 11, 76, 78, 80, 140
-- the sheet's last tile is clear: tile 0 is an empty piece of bar
local BLANK = 168

local sheet, sheetPal
local function barSheet()
  if not sheet then
    sheet = G.lz(R.HP_TILES):sub(1, 12 * 32) .. G.lz(R.SIGN_TILES):sub(1, 128 * 32) .. G.lz(R.AIL_TILES):sub(1, 28 * 32)
      .. string.rep("\0", 32)
    sheetPal = G.lz(R.PARTY_PAL):sub(1, 11 * 32) .. G.lz(R.AIL_PAL):sub(1, 32)
  end
  return sheet, sheetPal
end

local function screenMap(cells, blank)
  local out = {}
  for k = 0, 32 * 20 - 1 do out[#out + 1] = string.pack("<I2", cells[k] or blank or 0) end
  return table.concat(out)
end

-- the striped backdrop with the CANCEL plate, which the game writes into the backdrop's map itself
local PLATE = { [18] = { 0x102A, 0x100B, 0x100C, 0x100D, 0x100E, 0x102F },
  [19] = { 0x101A, 0x101B, 0x101C, 0x101D, 0x101E, 0x101F } }
local plated
local function backdrop()
  if not plated then
    plated = G.lz(R.PARTY_MAP)
    for y, row in pairs(PLATE) do
      local at = (y * 32 + 24) * 2
      plated = plated:sub(1, at) .. string.pack("<I2I2I2I2I2I2", table.unpack(row)) .. plated:sub(at + 13)
    end
  end
  return gfx.tilemap{ tiles = G.lz(R.PARTY_TILES), map = plated, palette = G.lz(R.PARTY_PAL), stride = 32,
    width = 240, height = 160, opaque = true }
end

local function fill(cells, shape, tx, ty, w, bank)
  for y, row in ipairs(shape) do
    for x = 0, w - 1 do
      local tile = x == 0 and row[1] or (x == w - 1 and row[3] or row[2])
      cells[(ty + y - 1) * 32 + tx + x] = tile | (bank << 12)
    end
  end
end

-- the six slot boxes; the game puts this layer a pixel lower (layout.py does the same)
local boxCache
local function boxes(slots)
  local sig = table.concat(slots, ",")
  if not boxCache or boxCache.sig ~= sig then
    local cells = {}
    for i = 0, 5 do
      local state = slots[i + 1]
      if i == 0 then
        if state ~= "empty" then fill(cells, MAIN, 0, 3, 11, BANK[state]) end
      else
        local ty = 1 + (i - 1) * 3
        if state == "empty" then fill(cells, EMPTY, 11, ty, 19, 3)
        else fill(cells, WIDE, 11, ty, 19, BANK[state]) end
      end
    end
    boxCache = { sig = sig, map = screenMap(cells) }
  end
  return gfx.tilemap{ tiles = G.lz(R.PARTY_TILES), map = boxCache.map, palette = G.lz(R.PARTY_PAL), stride = 32,
    width = 240, height = 160 }
end

-- HP bars, "Lv", the gender signs and the status pictures: the game's front tile layer
local barCache
local function bars(party, sig)
  if not barCache or barCache.sig ~= sig then
    local cells = {}
    local function put(tx, ty, tile, bank) cells[ty * 32 + tx] = tile | (bank << 12) end
    for i = 0, 5 do
      local m = party[i]
      if m and not m.egg then
        -- the bar: "HP", six cells of 8 pixels, the end cap
        local bx, by = 2, 7
        if i > 0 then bx, by = 21, 2 + (i - 1) * 3 end
        local px = 0
        if m.maxHp > 0 and m.hp > 0 then px = math.max(1, math.min(48, m.hp * 48 // m.maxHp)) end
        local bank = (px <= 9 and 6) or (px <= 24 and 5) or 4
        put(bx, by, LABEL, 3)
        put(bx + 1, by, LABEL + 1, 3)
        for k = 0, 5 do put(bx + 2 + k, by, math.max(0, math.min(8, px - k * 8)), bank) end
        put(bx + 8, by, CAP, 3)

        local lx, ly = 5, 6
        if i > 0 then lx, ly = 16, i * 3 end
        local a = D.ailment(m)
        if a then
          for k = 0, 3 do put(lx + k, ly, AILMENT + a * 4 + k, 11) end
        else
          put(lx, ly, LV, 0)
        end
        if m.gender then put(lx + 4, ly, m.gender == "m" and MALE or FEMALE, 0) end
      end
    end
    barCache = { sig = sig, map = screenMap(cells, BLANK) }
  end
  local tiles, pal = barSheet()
  return gfx.tilemap{ tiles = tiles, map = barCache.map, palette = pal, stride = 32, width = 240, height = 160 }
end

-- text colours of the slot boxes: white with a dark shadow
local TXT = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#4a4a4a") }

-- "current/max" as the game spaces it, from where a three digit number would start. It depends on how many digits
-- each side has.
local CUR_AT = { 9, 3, 0 }
local SLASH_AT = { 14, 13, 15 }
local MAX_AT = { [11] = 29, [12] = 23, [13] = 19, [22] = 23, [23] = 18, [33] = 20 }

local function paintHp(c, x, y, hp, max)
  local a, b = math.min(3, #tostring(hp)), math.min(3, #tostring(max))
  c:text(x + CUR_AT[a], y, G.num(hp), "small", 1, 2)
  c:text(x + SLASH_AT[a], y, { 0xBA }, "small", 1, 2)
  c:text(x + (MAX_AT[a * 10 + b] or 20), y, G.num(max), "small", 1, 2)
end

local function paintSlot(c, i, m)
  local nx, ny = 32, 40
  if i > 0 then nx, ny = 120, 16 + (i - 1) * 24 end
  c:text(nx, ny, m.nick, "small", 1, 2)
  if m.egg then return end
  local lx, ly, hx, hy = 48, 48, 45, 64
  if i > 0 then lx, ly, hx, hy = 136, ny + 8, 197, ny + 8 end
  if not D.ailment(m) then c:text(lx, ly, G.num(m.level), "small", 1, 2) end
  paintHp(c, hx, hy, m.hp, m.maxHp)
end

local function iconTiles(species)
  local ptr = mem.u32(R.ICON_TILES + species * 4)
  local palAt = mem.u8(R.ICON_PALIDX + species)
  return G.rom(ptr, 0x400), G.rom(R.ICON_PALS + palAt * 32, 32)
end

local function sprites(party, cursor, frame)
  local obj = G.obj()
  -- front first: held items, then the icons
  for i, m in pairs(party) do
    if m.item ~= 0 then
      local x, y = 104, 24 + (i - 1) * 24
      if i == 0 then x, y = 16, 46 end
      obj:add(G.rom(R.HELD_TILES, 32), G.rom(R.HELD_PAL, 32), x, y, 8, 8)
    end
  end
  for i = 0, 5 do
    local m = party[i]
    if m then
      local tiles, pal = iconTiles(m.egg and D.EGG or m.species)
      local x, y = 88, 2 + (i - 1) * 24
      if i == 0 then x, y = 0, 25 end
      -- the chosen Pokemon hops; the others just move their two frames
      if i == cursor and frame == 1 then y = y - 2 end
      local f = (m.hp > 0 or m.egg) and frame or 0
      obj:add(tiles:sub(f * 512 + 1, f * 512 + 512), pal, x, y, 32, 32)
    end
  end
  return obj:image()
end

local MESSAGES = {
  cant = "Can't use that here.",
  off = "GAME CHANGES is off.",
}

local P = {}
P.iconTiles = iconTiles
P.MENU = { "SUMMARY", "SWITCH", "CANCEL" }

-- the game's compressed graphics, unpacked once while loading
function P.load()
  G.lz(R.PARTY_TILES)
  G.lz(R.PARTY_MAP)
  G.lz(R.PARTY_PAL)
  barSheet()
  G.warm("small", "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ/♂♀")
  G.warm("normal", "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz é.?!'{PK}{MN}")
end

-- st: { cursor = 0..5, menu = bool, swap = source slot or nil, note = message id or nil, frame = 0|1 }
function P.draw(st)
  local count = st.empty and 0 or D.partyCount()
  local party = {}
  for i = 0, count - 1 do party[i] = D.mon(i) end

  local slots = {}
  for i = 0, 5 do
    local m = party[i]
    local state = "empty"
    if m then
      local fnt = not m.egg and m.hp == 0
      if st.swap == i then state = st.cursor == i and "swapFrom" or "swapAway"
      elseif st.cursor == i then state = fnt and "faintedSelected" or "selected"
      elseif fnt then state = "fainted"
      else state = "normal" end
    end
    slots[#slots + 1] = state
  end

  local sig = {}
  for i = 0, count - 1 do
    local m = party[i]
    sig[#sig + 1] = table.concat({ table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.gender or "-",
      D.ailment(m) or "-", m.egg and 1 or 0 }, ",")
  end
  sig = table.concat(sig, ";")

  local out = { bg = backdrop(), box = boxes(slots), bars = bars(party, sig) }
  for i = 0, 5 do out["s" .. i] = party[i] ~= nil end

  out.txt = G.picture("partyText", sig, 240, 160, TXT, function(c)
    for i = 0, count - 1 do paintSlot(c, i, party[i]) end
  end)

  out.obj = sprites(party, st.cursor, st.frame)

  local msg = st.note and MESSAGES[st.note]
  if not msg then
    local m = party[st.cursor]
    if st.swap then msg = "Move to where?"
    elseif st.menu and m then
      local name = {}  -- G.enc returns a cached table: copy it, never append to it
      for _, c in ipairs(G.enc("Do what with ")) do name[#name + 1] = c end
      for _, c in ipairs(m.nick) do name[#name + 1] = c end
      name[#name + 1] = G.enc("?")[1]
      msg = name
    else msg = "Choose a POKéMON." end
  end
  out.win = win.draw("partyWin", msg, st.menu and P.MENU or nil, st.menu and 19 or 24)
  out.menu = st.menu
  out.cancel = not st.menu
  return out
end

return P
