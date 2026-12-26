-- The game's text windows: the plain grey message box along the bottom and, in the frame picked in OPTION, the menu
-- list at the right.

local G = pack.require("gfx")
local R = pack.require("rom")

-- The window frame is the one picked in the game's OPTION menu: { tiles, palette } per type.
local FRAMES, FRAME_COUNT = R.FRAMES, 10
local SB2_PTR = R.SB2_PTR
-- canvas colours: 1..13 are the frame's own, 14 and 15 the letters' face and shadow; the frame's colour 1 fills
local INK, SHADOW, FRAME_COLOURS = 14, 15, 13

local W = {}

function W.frameType()
  local sb2 = mem.u32(SB2_PTR)
  if sb2 < 0x02000000 or sb2 >= 0x02040000 then return 0 end
  local t = (mem.u16(sb2 + 0x14) >> 3) & 31
  return t < FRAME_COUNT and t or 0
end

local function distance(a, b)
  local d = 0
  for s = 0, 10, 5 do
    local x = ((a >> s) & 31) - ((b >> s) & 31)
    d = d + x * x
  end
  return d
end

-- A frame's tiles moved into canvas colours 1..13 (a busy frame's closest colours merge).
local frames = {}
local function frame(t)
  local f = frames[t]
  if f then return f end
  local tiles = mem.read(mem.u32(FRAMES + t * 8), 9 * 32)
  local raw = mem.read(mem.u32(FRAMES + t * 8 + 4), 32)
  local seen = {}
  for i = 1, #tiles do
    local b = tiles:byte(i)
    seen[b & 15], seen[b >> 4] = true, true
  end
  seen[1] = true
  local list, slot = {}, { [0] = 0 }
  for i = 1, 15 do
    if seen[i] then
      local colour = string.unpack("<I2", raw, i * 2 + 1)
      local at
      for k, v in ipairs(list) do if v == colour then at = k end end
      if not at then list[#list + 1] = colour; at = #list end
      slot[i] = at
    end
  end
  while #list > FRAME_COLOURS do
    local best, a, b
    for i = 1, #list do
      for j = i + 1, #list do
        local d = distance(list[i], list[j])
        if not best or d < best then best, a, b = d, i, j end
      end
    end
    if slot[1] == b then list[a] = list[b] end -- the window's fill keeps its colour
    table.remove(list, b)
    for i = 1, 15 do
      if slot[i] == b then slot[i] = a elseif slot[i] and slot[i] > b then slot[i] = slot[i] - 1 end
    end
  end
  local out = {}
  for i = 1, #tiles do
    local v = tiles:byte(i)
    out[i] = string.char((slot[v & 15] or 0) | ((slot[v >> 4] or 0) << 4))
  end
  f = { tiles = table.concat(out), list = list, pals = {},
    solid = string.rep(string.char(slot[1] * 17), 32) }
  frames[t] = f
  return f
end

-- The palette of a window picture; `face` and `shadow` ("#rrggbb") change the letters' two colours.
function W.palette(face, shadow)
  local f = frame(W.frameType())
  face, shadow = face or "#636363", shadow or "#d6d6ce"
  local pal = f.pals[face]
  if not pal then
    local cols = {}
    for k, v in ipairs(f.list) do cols[k] = v end
    cols[INK], cols[SHADOW] = G.rgb(face), G.rgb(shadow)
    pal = G.bank(cols)
    f.pals[face] = pal
  end
  return pal
end

-- the plain frame: its three colours as canvas colours 1 (fill), 2 and 3
local std
local function stdFrame()
  if std then return std end
  local tiles = mem.read(R.STD_FRAME, 9 * 32)
  local slot = { [0] = 0, [1] = 1, [11] = 2, [13] = 3 }
  local out = {}
  for i = 1, #tiles do
    local v = tiles:byte(i)
    out[i] = string.char((slot[v & 15] or 1) | ((slot[v >> 4] or 1) << 4))
  end
  local cols = { mem.u16(R.STD_PAL + 2), mem.u16(R.STD_PAL + 22), mem.u16(R.STD_PAL + 26) }
  cols[INK], cols[SHADOW] = G.rgb("#636363"), G.rgb("#d6d6ce")
  std = { tiles = table.concat(out), solid = string.rep(string.char(0x11), 32), palette = G.bank(cols) }
  return std
end

local function nine(c, f, tx, ty, tw, th)
  local tiles = f.tiles
  for y = 0, th - 1 do
    for x = 0, tw - 1 do
      local col = x == 0 and 0 or (x == tw - 1 and 2 or 1)
      local row = y == 0 and 0 or (y == th - 1 and 6 or 3)
      local at = (row + col) * 32
      c:tile(tx + x, ty + y, col == 1 and row == 3 and f.solid or tiles:sub(at + 1, at + 32))
    end
  end
end

-- The plain frame (title windows, messages): its palette, and a window of it on canvas `c`.
function W.std() return stdFrame() end
function W.stdFrame(c, tx, ty, tw, th)
  nine(c, stdFrame(), tx, ty, tw, th)
end

-- A framed window on canvas `c`, position and size in tiles.
function W.frame(c, tx, ty, tw, th)
  nine(c, frame(W.frameType()), tx, ty, tw, th)
end

function W.text(c, x, y, s, font)
  return c:text(x, y, type(s) == "string" and G.enc(s) or s, font or "normal", INK, SHADOW)
end

-- The bottom message box, `width` in tiles.
function W.message(slot, message, width)
  width = width or 30
  local f = stdFrame()
  return G.picture(slot, message .. "|" .. width, 240, 160, f.palette, function(c)
    if message == "" then return end
    nine(c, f, 0, 16, width, 4)
    W.text(c, 8, 138, message)
  end)
end

-- The menu window at the right, with its arrow.
function W.menu(slot, items)
  local sig = table.concat(items, ",") .. "|" .. W.frameType()
  return G.picture(slot, sig, 240, 160, W.palette(), function(c)
    local top = 20 - (#items * 2 + 2)
    W.frame(c, 18, top, 12, #items * 2 + 2)
    for i, label in ipairs(items) do
      W.text(c, 160, top * 8 + 10 + (i - 1) * 16, label)
    end
    W.text(c, 152, top * 8 + 10, "▶")
  end)
end

-- The pack's tab row: one window the width of the screen. `tabs` = { {page, label, x, w}, ... }.
function W.nav(tabs, open)
  local sig = open .. W.frameType()
  for _, t in ipairs(tabs) do sig = sig .. "," .. t.label end
  return G.picture("nav", sig, 240, 24, W.palette(), function(c)
    W.frame(c, 0, 0, 30, 3)
    for _, t in ipairs(tabs) do
      if t.page == open then W.text(c, t.x, 4, "▶", "small") end
      W.text(c, t.x + 8, 4, t.label, "small")
    end
  end)
end

-- Before there is anything to show: a title window and an OPEN button (layout.py puts the tap area on it).
function W.wait()
  return G.picture("wait", "wait" .. W.frameType(), 240, 160, W.palette(), function(c)
    W.frame(c, 4, 6, 22, 6)
    local title = G.enc("POKéMON FIRERED")
    W.text(c, 120 - G.width(title, "normal") // 2, 57, title)
    local line = G.enc("Waiting for the game...")
    W.text(c, 120 - G.width(line, "normal") // 2, 73, line)
    W.frame(c, 11, 13, 8, 3)
    W.text(c, 101, 108, "OPEN")
    W.text(c, 93, 108, "▶")
  end)
end

return W
