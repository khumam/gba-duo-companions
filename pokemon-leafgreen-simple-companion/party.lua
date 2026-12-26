-- The party menu, drawn like the game's: same backdrop, slot boxes, icons, message window and action menu.
-- Positions are the game's own (measured on its screen, see NOTES.md).

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")
local win = pack.require("window")

local BG_TILES, BG_MAP, BG_PAL = R.PARTY_TILES, R.PARTY_MAP, R.PARTY_PAL
-- slot boxes: one tile number per cell
local BOX_MAIN, BOX_MAIN_NOHP = R.BOX_MAIN, R.BOX_MAIN_NOHP
local BOX_WIDE, BOX_WIDE_NOHP, BOX_EMPTY = R.BOX_WIDE, R.BOX_WIDE_NOHP, R.BOX_EMPTY

local ICON_TILES, ICON_PALIDX, ICON_PALS = R.ICON_TILES, R.ICON_PALIDX, R.ICON_PALS
local BALL_TILES, BALL_PAL = R.BALL_TILES, R.BALL_PAL
local AIL_TILES, AIL_PAL = R.AIL_TILES, R.AIL_PAL
local HELD_TILES, HELD_PAL = R.HELD_TILES, R.HELD_PAL

-- where each slot's box starts (in tiles) and its size
local function slotRect(i)
  if i == 0 then return 1, 3, 10, 7 end
  return 12, 1 + (i - 1) * 3, 18, 3
end

-- Box colours per state, as indexes into the menu's palette: border, then the fill / stripe colours.
local STATES = {
  normal = { 17, 52, 53, 54, 52, 54 },
  selected = { 33, 116, 117, 118, 33, 33 },
  fainted = { 17, 84, 85, 86, 84, 86 },
  faintedSelected = { 33, 148, 149, 150, 33, 33 },
  swapFrom = { 33, 100, 101, 102, 33, 33 },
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

local function slotBank(state)
  local s = STATES[state]
  return G.bank{ [0] = color(0), color(s[1]), color(50), color(1), color(s[2]), color(s[3]), color(s[4]), color(s[5]),
    color(s[6]), color(57), color(58), color(7), color(76), color(61), color(62), color(63) }
end

-- the striped backdrop with the CANCEL plate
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
      local tx, ty, w, h = slotRect(i)
      local addr = (i == 0 and (kind == "nohp" and BOX_MAIN_NOHP or BOX_MAIN))
        or (kind == "empty" and BOX_EMPTY) or (kind == "nohp" and BOX_WIDE_NOHP) or BOX_WIDE
      if not (i == 0 and kind == "empty") then
        local box = G.rom(addr, w * h)
        for y = 0, h - 1 do
          for x = 0, w - 1 do
            cells[(ty + y) * 32 + tx + x] = box:byte(y * w + x + 1) | ((i + 1) << 12)
          end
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

-- text colours of the slot boxes
local TXT = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#737373"), [3] = G.rgb("#42ceff"), [4] = G.rgb("#006394"),
  [5] = G.rgb("#ff9c94"), [6] = G.rgb("#9c4239"), [7] = G.rgb("#73ffad"), [8] = G.rgb("#5ad684"),
  [9] = G.rgb("#ffe639"), [10] = G.rgb("#cdac08"), [11] = G.rgb("#ff7331"), [12] = G.rgb("#c63900"),
  [13] = G.rgb("#525252") }

-- per slot: name, level, gender, HP, max HP and the HP bar, relative to nothing (screen pixels)
local function slotText(i)
  if i == 0 then
    return { name = { 32, 35 }, lv = { 40, 44 }, sex = { 72, 44 }, hp = { 46, 60 }, max = { 61, 60 }, bar = { 32, 59 } }
  end
  local y = 8 + (i - 1) * 24
  return { name = { 118, y + 3 }, lv = { 128, y + 12 }, sex = { 160, y + 12 }, hp = { 198, y + 12 },
    max = { 213, y + 12 }, bar = { 184, y + 10 } }
end

local function rightNum(c, x, y, n)
  local digit = G.width(G.num(0), "small")
  local codes = G.num(n)
  c:text(x + 3 * digit - G.width(codes, "small"), y, codes, "small", 1, 2)
end

local function paintSlot(c, i, m)
  local at = slotText(i)
  c:text(at.name[1], at.name[2], m.nick, "small", 1, 2)
  if m.egg then return end
  if not D.ailment(m) then
    local lv = { 0x34 }
    for _, k in ipairs(G.num(m.level)) do lv[#lv + 1] = k end
    c:text(at.lv[1], at.lv[2], lv, "small", 1, 2)
  end
  if m.gender == "m" then c:text(at.sex[1], at.sex[2], { 0xB5 }, "small", 3, 4)
  elseif m.gender == "f" then c:text(at.sex[1], at.sex[2], { 0xB6 }, "small", 5, 6) end
  rightNum(c, at.hp[1], at.hp[2], m.hp)
  c:text(at.max[1], at.max[2], { 0xBA }, "small", 1, 2)
  rightNum(c, at.max[1] + G.width({ 0xBA }, "small"), at.max[2], m.maxHp)
  -- HP bar, 48 x 3
  local px = 0
  if m.maxHp > 0 and m.hp > 0 then px = math.max(1, math.min(48, m.hp * 48 // m.maxHp)) end
  local x, y = at.bar[1], at.bar[2]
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
  local ptr = mem.u32(ICON_TILES + species * 4)
  local palAt = mem.u8(ICON_PALIDX + species)
  return G.rom(ptr, 0x400), G.rom(ICON_PALS + palAt * 32, 32)
end

local function sprites(party, cursor, frame, cancelBall)
  local obj = G.obj()
  -- front first: status pictures, held items, icons, then the balls behind them
  for i, m in pairs(party) do
    local a = D.ailment(m)
    if a then
      local x, y = 120, 23 + (i - 1) * 24
      if i == 0 then x, y = 40, 48 end
      obj:add(G.lz(AIL_TILES):sub(a * 128 + 1, a * 128 + 128), G.rom(AIL_PAL, 32), x, y, 32, 8)
    end
  end
  for i, m in pairs(party) do
    if m.item ~= 0 then
      local x, y = 104, 24 + (i - 1) * 24
      if i == 0 then x, y = 16, 46 end
      obj:add(G.rom(HELD_TILES, 32), G.rom(HELD_PAL, 32), x, y, 8, 8)
    end
  end
  for i = 0, 5 do
    local m = party[i]
    if m then
      local tiles, pal = iconTiles(m.egg and D.EGG or m.species)
      local x, y = 84, 2 + (i - 1) * 24
      if i == 0 then x, y = 0, 24 end
      -- the chosen Pokemon hops; the others just move their two frames
      if i == cursor and frame == 1 then y = y - 2 end
      local f = (m.hp > 0 or m.egg) and frame or 0
      obj:add(tiles:sub(f * 512 + 1, f * 512 + 512), pal, x, y, 32, 32)
    end
  end
  local balls, ballPal = G.lz(BALL_TILES), G.lz(BALL_PAL):sub(1, 32)
  for i = 0, 5 do
    if party[i] then
      local x, y = 86, 9 + (i - 1) * 24
      if i == 0 then x, y = 0, 18 end
      local at = i == cursor and 512 or 0
      obj:add(balls:sub(at + 1, at + 512), ballPal, x, y, 32, 32)
    end
  end
  if cancelBall then obj:add(balls:sub(1, 512), ballPal, 182, 132, 32, 32) end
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
  for _, a in ipairs({ BG_TILES, BG_MAP, BG_PAL, BALL_TILES, BALL_PAL, AIL_TILES }) do G.lz(a) end
  color(0)
  G.warm("small", "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ{LV}/♂♀")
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
      if st.swap == i then state = "swapFrom"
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
    if not st.menu then c:text(204, 137, G.enc("CANCEL"), "small", 1, 2) end
  end)

  out.obj = sprites(party, st.cursor, st.frame, not st.menu)

  local msg = st.note and MESSAGES[st.note]
  if not msg then
    if st.swap then msg = "Move to where?"
    elseif st.menu then msg = "Do what with this {PK}{MN}?"
    else msg = "Choose a POKéMON." end
  end
  out.win = win.message("partyMsg", msg, st.menu and 18 or 23)
  out.list = st.menu and win.menu("partyMenu", P.MENU)
  out.menu = st.menu
  out.cancel = not st.menu
  return out
end

return P
