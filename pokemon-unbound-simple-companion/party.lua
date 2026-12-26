-- The party menu, drawn like the game's: same backdrop, slot boxes, icons, message window and action menu.
-- Positions are the game's own (measured on its screen, see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local win = pack.require("window")

local BG_TILES, BG_MAP, BG_PAL = R.PARTY_TILES, R.PARTY_MAP, R.PARTY_PAL

-- each slot's box: top left corner in tiles (14 x 5), two staggered columns
local SLOTS = { [0] = { 1, 0 }, { 15, 1 }, { 1, 5 }, { 15, 6 }, { 1, 10 }, { 15, 11 } }
local BOX_W, BOX_H = 14, 5

-- Box colours per state, as indexes into the menu's palette, in canvas-bank slots 1, 4, 5, 6, 7 and 8.
local STATES = {
  normal = { 49, 52, 53, 54, 55, 56 },
  selected = { 97, 116, 117, 118, 1, 104 },
  fainted = { 81, 84, 85, 86, 87, 88 },
  faintedSelected = { 97, 148, 149, 150, 1, 104 },
  swapTarget = { 97, 100, 101, 102, 1, 104 },
  swapFrom = { 161, 100, 101, 102, 167, 168 },
}

local colors
local function color(i)
  if not colors then
    local raw = G.lz(BG_PAL)
    colors = {}
    for k = 0, #raw // 2 - 1 do colors[k] = string.unpack("<I2", raw, k * 2 + 1) end
  end
  return colors[i] or 0
end

-- The game draws the boxes half see-through over the backdrop: every colour gets half of what is behind it
-- added. Behind is the plain dark blue almost everywhere; the grid lines go on top as their own layer.
local function lit(c, dr, dg, db)
  return math.min(31, (c & 31) + (dr or 1)) | math.min(31, ((c >> 5) & 31) + (dg or 1)) << 5
    | math.min(31, (c >> 10) + (db or 2)) << 10
end

local function slotBank(state)
  local s = STATES[state]
  local cols = { color(s[1]), color(50), color(1), color(s[2]), color(s[3]), color(s[4]), color(s[5]), color(s[6]),
    color(57), color(58), color(59), color(60), color(18), color(29), color(63) }
  for i = 1, #cols do cols[i] = lit(cols[i]) end
  cols[0] = color(0)
  return G.bank(cols)
end

-- the backdrop with the CANCEL plate
local function backdrop()
  return gfx.tilemap{ tiles = G.lz(BG_TILES), map = G.lz(BG_MAP), palette = G.lz(BG_PAL), stride = 32,
    width = 240, height = 160, opaque = true }
end

-- the six slot boxes, clear between them; each slot has its own palette bank for its state
local mapCache
local function boxes(slots)
  local sig = table.concat(slots, ",")
  if not mapCache or mapCache.sig ~= sig then
    local cells, banks = {}, {}
    for i = 0, 5 do
      local kind, state = slots[i + 1]:match("^(%a+):(%a+)$")
      local tx, ty = SLOTS[i][1], SLOTS[i][2]
      local addr = (kind == "empty" and R.BOX_EMPTY) or (kind == "nohp" and R.BOX_NOHP) or R.BOX
      local box = G.rom(addr, BOX_W * BOX_H)
      for y = 0, BOX_H - 1 do
        for x = 0, BOX_W - 1 do
          cells[(ty + y) * 32 + tx + x] = box:byte(y * BOX_W + x + 1) | ((i + 1) << 12)
        end
      end
      banks[#banks + 1] = slotBank(state)
    end
    local out = {}
    for k = 0, 32 * 20 - 1 do out[#out + 1] = string.pack("<I2", cells[k] or 0) end
    mapCache = { sig = sig, map = table.concat(out), pal = string.rep("\0", 32) .. table.concat(banks) }
  end
  return gfx.tilemap{ tiles = G.lz(BG_TILES), map = mapCache.map, palette = mapCache.pal, stride = 32,
    width = 240, height = 160 }
end

-- the grid lines where they pass behind a box (style.css gives this layer its strength). One slot's lines cost a sixth
-- of the whole layer, so they are worked out two slots a tick (a call may only spend a million instructions) and
-- kept; the picture is drawn from the slots that are ready, so it fills in over the first ticks.
local GRID = G.bank{ [1] = G.rgb("#e0e0e0"), [2] = G.rgb("#ffffff") }
local gridPoints = {}

local function slotGrid(i, kind)
  local tiles, map, pal = G.lz(BG_TILES), G.lz(BG_MAP), G.lz(BG_PAL)
  local tx, ty = SLOTS[i][1], SLOTS[i][2]
  local box = G.rom((kind == "empty" and R.BOX_EMPTY) or (kind == "nohp" and R.BOX_NOHP) or R.BOX, BOX_W * BOX_H)
  local points = {}
  for y = 0, BOX_H - 1 do
    for x = 0, BOX_W - 1 do
      local e = string.unpack("<I2", map, ((ty + y) * 32 + tx + x) * 2 + 1)
      local at = (e & 1023) * 32 + 1
      local tile = tiles:sub(at, at + 31)
      local b = tile:byte(1)
      -- most tiles are one flat colour: nothing to draw
      if tile ~= string.rep(string.char(b), 32) then
        local front = box:byte(y * BOX_W + x + 1) * 32 + 1
        local bank = (e >> 12) * 32
        for row = 0, 7 do
          local sy = (e & 0x800) ~= 0 and 7 - row or row
          for col = 0, 7 do
            local sx = (e & 0x400) ~= 0 and 7 - col or col
            local v = (tile:byte(sy * 4 + sx // 2 + 1) >> (sx % 2 * 4)) & 15
            local rgb = string.unpack("<I2", pal, bank + v * 2 + 1)
            local light = (rgb & 31) + ((rgb >> 5) & 31) + (rgb >> 10)
            if light >= 20 and (tiles:byte(front + row * 4 + col // 2) >> (col % 2 * 4)) & 15 ~= 0 then
              points[#points + 1] = { (tx + x) * 8 + col, (ty + y) * 8 + row, light >= 30 and 2 or 1 }
            end
          end
        end
      end
    end
  end
  return points
end

local function grid(slots)
  local kinds, ready, budget = {}, {}, 1
  for i = 1, 6 do kinds[i] = slots[i]:match("^%a+") end
  for i = 1, 6 do
    local key = kinds[i] .. (i - 1)
    if not gridPoints[key] and budget > 0 then
      gridPoints[key] = slotGrid(i - 1, kinds[i])
      budget = budget - 1
    end
    ready[i] = gridPoints[key] and kinds[i] or "wait"
  end
  return G.picture("partyGrid", table.concat(ready, ","), 240, 160, GRID, function(c)
    for i = 1, 6 do
      for _, p in ipairs(gridPoints[kinds[i] .. (i - 1)] or {}) do c:plot(p[1], p[2], p[3]) end
    end
  end)
end

-- text colours of the slot boxes (see-through like them); 14 is the CANCEL letters' shadow over its blue plate
local function txtBank()
  local hex = { "#ffffff", "#737373", "#00efff", "#006b63", "#e63a3a", "#732131", "#63ff63", "#19c521", "#ffde00",
    "#efad00", "#ff9c9c", "#ff4a3a", "#212121" }
  local cols = {}
  for i, h in ipairs(hex) do cols[i] = lit(G.rgb(h)) end
  cols[14] = lit(G.rgb("#737373"), 1, 5, 13)
  return G.bank(cols)
end
local TXT = txtBank()

-- a slot's top left corner in pixels
local function origin(i) return SLOTS[i][1] * 8, SLOTS[i][2] * 8 end

-- numbers sit right-aligned in three digits
local function rightNum(c, x, y, n)
  local codes = G.num(n)
  c:text(x + 3 * G.width(G.num(0), "small") - G.width(codes, "small"), y, codes, "small", 1, 2)
end

local function paintSlot(c, i, m)
  local bx, by = origin(i)
  c:text(bx + 40, by + 5, m.nick, "small", 1, 2)
  if m.egg then return end
  if not D.ailment(m) then
    local lv = { 0x34 }
    for _, k in ipairs(G.num(m.level)) do lv[#lv + 1] = k end
    c:text(bx + 5, by + 25, lv, "small", 1, 2)
  end
  if m.gender == "m" then c:text(bx + 98, by + 5, { 0xB5 }, "small", 3, 4)
  elseif m.gender == "f" then c:text(bx + 98, by + 5, { 0xB6 }, "small", 5, 6) end
  rightNum(c, bx + 59, by + 25, m.hp)
  c:text(bx + 74, by + 25, { 0xBA }, "small", 1, 2)
  rightNum(c, bx + 74 + G.width({ 0xBA }, "small"), by + 25, m.maxHp)
  -- HP bar, 48 x 3
  local px = 0
  if m.maxHp > 0 and m.hp > 0 then px = math.max(1, math.min(48, m.hp * 48 // m.maxHp)) end
  local x, y = bx + 56, by + 22
  c:rect(x, y, 48, 1, 13)
  c:rect(x, y + 1, 48, 2, 2)
  if px > 0 then
    local light, dark = 7, 8
    if px <= 9 then light, dark = 11, 12 elseif px <= 24 then light, dark = 9, 10 end
    c:rect(x, y, px, 1, dark)
    c:rect(x, y + 1, px, 2, light)
  end
end

local function iconTiles(species)
  local ptr = mem.u32(R.ICON_TILES + species * 4)
  local palAt = mem.u8(R.ICON_PALIDX + species)
  return G.rom(ptr, 0x400), G.rom(R.ICON_PALS + palAt * 32, 32)
end

local function sprites(party, cursor, frame, cancelBall)
  local obj = G.obj()
  -- front first: status pictures, held items, icons, then the balls behind them
  for i, m in pairs(party) do
    local a = not m.egg and D.ailment(m)
    if a then
      local x, y = origin(i)
      obj:add(G.lz(R.PARTY_AIL):sub(a * 128 + 1, a * 128 + 128), G.lz(R.PARTY_AIL_PAL):sub(1, 32),
        x + 2, y + 29, 32, 8)
    end
  end
  for i, m in pairs(party) do
    if m.item ~= 0 then
      local x, y = origin(i)
      obj:add(G.rom(R.HELD, 32), G.rom(R.HELD_PAL, 32), x + 22, y + 20, 8, 8)
    end
  end
  for i = 0, 5 do
    local m = party[i]
    if m then
      local tiles, pal = iconTiles(m.egg and D.EGG or m.species)
      local x, y = origin(i)
      -- the chosen Pokemon hops at the side of its box; the others just move their two frames
      if i == cursor then x, y = x + 10, y - (frame == 1 and 3 or 7)
      else x, y = x + 6, y - 4 end
      local f = (m.hp > 0 or m.egg) and frame or 0
      obj:add(tiles:sub(f * 512 + 1, f * 512 + 512), pal, x, y, 32, 32)
    end
  end
  local balls, ballPal = G.lz(R.PARTY_BALL), G.lz(R.PARTY_BALL_PAL):sub(1, 32)
  for i = 0, 5 do
    if party[i] then
      local x, y = origin(i)
      local at = i == cursor and 512 or 0
      obj:add(balls:sub(at + 1, at + 512), ballPal, x, y, 32, 32)
    end
  end
  if cancelBall then obj:add(balls:sub(1, 512), ballPal, 182, 132, 32, 32) end
  return obj:image()
end

local MESSAGES = {
  cant = "Can't use that here.",
  off = "Game changes are off.",
}

local P = {}
P.iconTiles = iconTiles
P.MENU = { "Summary", "Switch", "Cancel" }

-- the game's compressed graphics, unpacked once while loading
function P.load()
  for _, a in ipairs({ BG_TILES, BG_MAP, BG_PAL, R.PARTY_BALL, R.PARTY_BALL_PAL, R.PARTY_AIL, R.PARTY_AIL_PAL }) do
    G.lz(a)
  end
  color(0)
  G.warm("small", "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz{LV}/♂♀")
  G.warm("normal", "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz é.?!'▶{PK}{MN}")
end

-- st: { cursor = 0..5, menu = bool, swap = source slot or nil, note = message id or nil, frame = 0|1 }
function P.draw(st)
  local count = st.empty and 0 or D.partyCount()
  local party = {}
  for i = 0, count - 1 do party[i] = D.mon(i) end

  local slots = {}
  for i = 0, 5 do
    local m = party[i]
    local kind = not m and "empty" or (m.egg and "nohp" or "hp")
    local state = "normal"
    if m then
      local fnt = not m.egg and m.hp == 0
      if st.swap and st.cursor == i then state = "swapTarget"
      elseif st.swap == i then state = "swapFrom"
      elseif st.cursor == i then state = fnt and "faintedSelected" or "selected"
      elseif fnt then state = "fainted" end
    end
    slots[#slots + 1] = kind .. ":" .. state
  end

  local out = { bg = backdrop(), box = boxes(slots) }
  for i = 0, 5 do out["s" .. i] = party[i] ~= nil end

  local sig = {}
  for i = 0, count - 1 do
    local m = party[i]
    sig[#sig + 1] = table.concat({ table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.gender or "-",
      D.ailment(m) or "-", m.egg and 1 or 0 }, ",")
  end
  out.txt = G.picture("partyText", table.concat(sig, ";"), 240, 160, TXT, function(c)
    for i = 0, count - 1 do paintSlot(c, i, party[i]) end
    -- the button the game keeps at the bottom right
    if not st.menu then c:text(204, 137, G.enc("Cancel"), "small", 1, 14) end
  end)

  out.grid = grid(slots)
  out.obj = sprites(party, st.cursor, st.frame, not st.menu)

  local msg = st.note and MESSAGES[st.note]
  if not msg then
    if st.swap then msg = "Move to where?"
    elseif st.menu then msg = "Do what with this {PK}{MN}?"
    else msg = "Choose a Pokémon." end
  end
  out.win = win.message("partyMsg", msg, st.menu and 18 or 23)
  out.list = st.menu and win.menu("partyMenu", P.MENU)
  out.menu = st.menu
  out.cancel = not st.menu
  return out
end

return P
