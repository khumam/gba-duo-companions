-- The party menu, drawn like the game's: same backdrop, slot boxes, icons, message window and action menu.
-- The boxes, backdrop and windows are the game's own screen (recorded tilemaps, pixels read from the ROM); the
-- pack paints what the game draws live (names, levels, HP) on top. Positions are measured on the game's screen.

local G = pack.require("gfx")
local D = pack.require("data")
local S = pack.require("scene")
local SC = pack.require("scenes_party")
local BANKS = pack.require("party_banks")

local P0, EMPTY, MENU = SC.p0, SC.empty, SC.menu

-- where each slot's box starts (tiles) and its size
local BOX_W, BOX_H = 14, 5
local BOX = { { 1, 0 }, { 15, 1 }, { 1, 5 }, { 15, 6 }, { 1, 10 }, { 15, 11 } }
local function origin(i) return BOX[i + 1][1] * 8, BOX[i + 1][2] * 8 end
local function rect(i) return { BOX[i + 1][1], BOX[i + 1][2], BOX_W, BOX_H } end

-- sprites: the pictures the game keeps in ROM
local BALL_TILES, AIL_TILES = 0x08D6DB7C, 0x08D6DE30
local HELD_ITEM, HELD_PAL = 0x08AB1D0C, 0x08AB1D4C   -- the little ball shown beside a Pokemon that holds an item
local ICONS = {}

local function iconOf(species)
  local k = (species - 1) // 50
  local chunk = ICONS[k]
  if not chunk then chunk = pack.require("icons_" .. k); ICONS[k] = chunk end
  return chunk[species]
end

-- the palette of the slot boxes: bank 3 + slot, in the state's colours
local function boxPalette(states)
  local parts = { P0.pal:sub(1, 96) }
  for i = 0, 5 do parts[#parts + 1] = BANKS[states[i + 1]] end
  parts[#parts + 1] = P0.pal:sub(9 * 32 + 1)
  return table.concat(parts)
end

local layerCache
local function boxes(states, empties)
  local sig = table.concat(states, ",") .. "|" .. table.concat(empties, ",")
  if not layerCache or layerCache.sig ~= sig then
    local tiles = S.tiles(P0, 0)
    local map = P0.bg[0].map
    -- the recorded screen has a Pokemon in slot 0, so there is no empty leader box to copy: with an empty party (the
    -- bedroom before the first Pokemon, never shown by the game) slot 0 takes the cells of slot 2's box
    if empties[1] == "1" then map = S.patch(map, map:sub(5 * 64 + 1) .. string.rep("\0", 5 * 64), rect(0)) end
    local bare, fills = S.tiles(EMPTY, 0), S.fillSet(P0, 0)
    for i = 0, 5 do
      -- a box with nobody in it is the empty slot's; the windows of a full box start from its plain colour
      if empties[i + 1] == "1" then tiles = S.patchTiles(tiles, bare, map, rect(i)) end
    end
    layerCache = { sig = sig, tiles = tiles, pal = boxPalette(states), map = map }
  end
  return S.layer(P0, 0, { tiles = layerCache.tiles, palette = layerCache.pal, map = layerCache.map })
end

-- ---- text and bars -----------------------------------------------------------------------------------------------

-- the text picture's colours: letters, then the two gender signs
local TXT = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#737373"), [3] = G.rgb("#00bdf7"), [4] = G.rgb("#006b9c"),
  [5] = G.rgb("#ff3142"), [6] = G.rgb("#942131") }
-- the bars' colours
local BAR = G.bank{ [1] = G.rgb("#292129"), [2] = G.rgb("#4a4a63"), [3] = G.rgb("#ffffff"), [4] = G.rgb("#737373"),
  [5] = G.rgb("#525252"), [6] = G.rgb("#5ad684"), [7] = G.rgb("#73ffad"), [8] = G.rgb("#cead08"), [9] = G.rgb("#ffe739"),
  [10] = G.rgb("#c63900"), [11] = G.rgb("#ff7331"), [12] = G.rgb("#ffd652"), [13] = G.rgb("#ffb542") }

local NAME, LV, SEX = { 33, 2 }, { 3, 25 }, { 100, 1 }
local NUM_Y, SLASH_X, CUR_END, MAX_END = 23, 63, 63, 81   -- HP numbers: current ends at CUR_END, '/', maximum ends at MAX_END
local BAR_X, BAR_Y = 32, 16     -- the capsule's top left, in the box

local function rightNum(c, xEnd, y, n)
  local codes = G.num(n)
  c:text(xEnd - G.width(codes, "small"), y, codes, "small", 1, 2)
end

local function paintText(c, i, m)
  local ox, oy = origin(i)
  c:text(ox + NAME[1], oy + NAME[2], m.nick, "small", 1, 2)
  if m.egg then return end
  local lv = { 0x34 }
  for _, k in ipairs(G.num(m.level)) do lv[#lv + 1] = k end
  c:text(ox + LV[1], oy + LV[2], lv, "small", 1, 2)
  if m.gender == "m" then c:text(ox + SEX[1], oy + SEX[2], { 0xB5 }, "small", 3, 4)
  elseif m.gender == "f" then c:text(ox + SEX[1], oy + SEX[2], { 0xB6 }, "small", 5, 6) end
  rightNum(c, ox + CUR_END, oy + NUM_Y, m.hp)
  c:text(ox + SLASH_X, oy + NUM_Y, { 0xBA }, "small", 1, 2)
  rightNum(c, ox + MAX_END, oy + NUM_Y, m.maxHp)
end

-- The HP capsule (x 41..113, y 16..22 on slot 0): the "HP" label and the frame as the game draws them, in three parts:
-- the left end with the label (15 px), the track (56 px, the bar itself) and the right end (2 px).
-- F frame, s its shadow, w track edge, Y / O the label's two yellows, . nothing.
local LEFT = { ".sFFFFFFFFFFFFF", "sFYYFYYFYYYYYFF", "FFYYFYYFYYFFYFw", "FFOOOOOFOOOOOFw", "FFOOFOOFOOFFFFw",
  "sFOOFOOFOOFFFFF", ".sFFFFFFFFFFFFF" }
local RIGHT = { "s.", "Fs", "wF", "wF", "wF", "Fs", "s." }
local MIDDLE = { "F", "w", "f", "l", "l", "w", "F" }   -- f / l: the bar's dark and light rows
local BAR_FILL = 56
local BAR_AT = { 33, 16 }

local function paintBar(c, i, m, frame)
  local ox, oy = origin(i)
  local x0, y0 = ox + BAR_AT[1], oy + BAR_AT[2]
  local px = 0
  if m.maxHp > 0 and m.hp > 0 then px = math.max(1, math.min(BAR_FILL, m.hp * BAR_FILL // m.maxHp)) end
  local dark, light = 6, 7
  if px <= 11 then dark, light = 10, 11 elseif px <= 28 then dark, light = 8, 9 end
  local colour = { F = frame, s = 4, w = 3, Y = 12, O = 13 }
  local function row(y, s, x)
    for k = 1, #s do
      local v = colour[s:sub(k, k)]
      if v then c:plot(x + k - 1, y, v) end
    end
  end
  for r = 1, 7 do
    local y = y0 + r - 1
    row(y, LEFT[r], x0)
    row(y, RIGHT[r], x0 + 15 + BAR_FILL)
    local kind = MIDDLE[r]
    if kind == "F" then c:rect(x0 + 15, y, BAR_FILL, 1, frame)
    elseif kind == "w" then c:rect(x0 + 15, y, BAR_FILL, 1, 3)
    else
      local on, off = dark, 5
      if kind == "l" then on, off = light, 4 end
      c:rect(x0 + 15, y, BAR_FILL, 1, off)
      if px > 0 then c:rect(x0 + 15, y, px, 1, on) end
    end
  end
end

-- ---- sprites -----------------------------------------------------------------------------------------------------

local function sprites(party, st)
  local obj = G.obj()
  local pal1, pal2 = S.obank(P0, 1), S.obank(P0, 2)
  local ailTiles = G.lz(AIL_TILES)
  for i = 0, 5 do
    local m = party[i]
    local a = m and D.ailment(m)
    if a then
      local ox, oy = origin(i)
      obj:add(ailTiles:sub(a * 128 + 1, a * 128 + 128), pal2, ox + 80, oy + 27, 32, 8)
    end
  end
  for i = 0, 5 do
    local m = party[i]
    if m and m.species > 0 and not m.egg then
      local icon = iconOf(m.species)
      if icon then
        local ox, oy = origin(i)
        local x, y = ox - 4, oy - 2
        if i == st.cursor then x, y = x + 4, y + (st.frame == 1 and -3 or 1) end
        obj:add(icon[1], icon[2], x, y, 32, 32)
      end
    end
  end
  local balls = G.lz(BALL_TILES)
  for i = 0, 5 do
    if party[i] then
      local ox, oy = origin(i)
      local at = i == st.cursor and 512 or 0
      obj:add(balls:sub(at + 1, at + 512), pal1, ox, oy + 2, 32, 32)
    end
  end
  for i = 0, 5 do
    local m = party[i]
    if m and m.item and m.item ~= 0 then
      local ox, oy = origin(i)
      obj:add(G.rom(HELD_ITEM, 32), G.rom(HELD_PAL, 32), ox + 26, oy + 29, 8, 8)
    end
  end
  if not st.menu then obj:add(balls:sub(1, 512), pal1, 182, 132, 32, 32) end
  return obj:image()
end

local MESSAGES = {
  cant = "Can't use that here.",
  off = "GAME CHANGES is off.",
}

-- the message window and the menu: the game's dark grey letters on white, and the white "Cancel" on the button
local MSG = G.bank{ [1] = G.rgb("#626262"), [2] = G.rgb("#d5d5cd"), [3] = G.rgb("#ffffff"), [4] = G.rgb("#737373") }
local MSG_AT, MENU_AT, MENU_PITCH, ARROW_X, CANCEL_AT = { 8, 137 }, { 160, 88 }, 16, 152, { 204, 137 }

local function message(st)
  if st.note and MESSAGES[st.note] then return MESSAGES[st.note] end
  if st.swap then return "Move to where?" end
  if st.menu then return "Do what with this {PK}{MN}?" end
  -- with a single Pokemon the game words it differently (checked in the game with 1 and with 3)
  if D.partyCount() <= 1 then return "Choose Pok\u{e9}mon or cancel." end
  return "Choose a Pok\u{e9}mon."
end

local function paintMessage(c, st)
  c:text(MSG_AT[1], MSG_AT[2], G.enc(message(st)), "normal", 1, 2)
  if st.menu then
    for k, label in ipairs({ "Summary", "Switch", "Item", "Cancel" }) do
      local y = MENU_AT[2] + (k - 1) * MENU_PITCH
      c:text(MENU_AT[1], y, G.enc(label), "normal", 1, 2)
      if st.mcur == k - 1 then c:text(ARROW_X, y, { 0xEF }, "normal", 1, 2) end
    end
  else
    c:text(CANCEL_AT[1], CANCEL_AT[2], G.enc("Cancel"), "small", 3, 4)
  end
end

local P = {}
P.MENU = { "Summary", "Switch", "Item", "Cancel" }

-- the menu icon of a species: its 512 bytes of tiles and its palette (nil when the species has none)
function P.icon(species)
  local icon = species > 0 and iconOf(species)
  if icon then return icon[1], icon[2] end
end

function P.load()
  for _, a in ipairs({ BALL_TILES, AIL_TILES }) do G.lz(a) end
  S.tiles(P0, 0); S.tiles(EMPTY, 0); S.tiles(MENU, 0)
  G.warm("small", "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ{LV}/♂♀")
  G.warm("normal", "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz é.?!'▶{PK}{MN}")
end

-- st: { cursor = 0..5, menu = bool, swap = source slot or nil, note = message id or nil, frame = 0|1 }
function P.draw(st)
  local count = st.empty and 0 or D.partyCount()
  local party = {}
  for i = 0, count - 1 do party[i] = D.mon(i) end

  local states, empties, frames = {}, {}, {}
  for i = 0, 5 do
    local m = party[i]
    local state
    if not m then
      -- no cursor on an empty box, and none at all while the party is empty (the game never shows that)
      state = st.cursor == i and count > 0 and "emptySelected" or "empty"
    else
      local fnt = not m.egg and m.hp == 0
      if st.swap == i then state = "swap"
      elseif st.cursor == i then state = fnt and "faintedSelected" or "selected"
      else state = fnt and "fainted" or "normal" end
    end
    states[#states + 1] = state
    empties[#empties + 1] = m and "0" or "1"
    frames[#frames + 1] = (state == "selected" or state == "faintedSelected" or state == "swap"
      or state == "emptySelected") and 2 or 1
  end

  local out = { bg = S.layer(P0, 1, { opaque = true }), box = boxes(states, empties) }

  local sig = {}
  for i = 0, count - 1 do
    local m = party[i]
    sig[#sig + 1] = table.concat({ table.concat(m.nick, "."), m.level, m.hp, m.maxHp, m.gender or "-", m.egg and 1 or 0 }, ",")
  end
  local key = table.concat(sig, ";")
  out.bars = G.picture("partyBars", key .. "|" .. table.concat(frames, ","), 240, 160, BAR, function(c)
    for i = 0, count - 1 do if not party[i].egg then paintBar(c, i, party[i], frames[i + 1]) end end
  end)
  out.txt = G.picture("partyText", key, 240, 160, TXT, function(c)
    for i = 0, count - 1 do paintText(c, i, party[i]) end
  end)
  out.obj = sprites(party, st)
  out.msg = G.picture("partyMsg", table.concat({ message(st), st.menu and "m" or "-", st.mcur or 0 }, "|"), 240, 160, MSG,
    function(c) paintMessage(c, st) end)

  if st.menu then
    out.win = S.layer(MENU, 2, { tiles = S.tiles(MENU, 0), palette = MENU.pal })
  else
    out.win = S.layer(P0, 2)
  end
  out.menu = st.menu
  out.cancel = not st.menu
  for i = 0, 5 do out["s" .. i] = party[i] ~= nil end
  return out
end

return P
