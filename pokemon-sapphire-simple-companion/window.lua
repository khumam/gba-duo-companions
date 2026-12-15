-- The game's standard text window: the message box along the bottom and the menu list at the right.

local G = pack.require("gfx")
local R = pack.require("rom")

-- The window frame is the one picked in the game's OPTION menu: { tiles, palette } per type.
local FRAME_COUNT = 20
-- canvas colours: 1..12 are the frame's own, 13 the menu cursor's red, 14 and 15 the letters' face and shadow
local CURSOR, INK, SHADOW, FRAME_COLOURS = 13, 14, 15, 12

local W = {}

function W.frameType()
  local t = (mem.u16(R.SB2 + 0x14) >> 3) & 31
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
  local tiles = mem.read(mem.u32(R.FRAMES + t * 8), 9 * 32)
  local raw = mem.read(mem.u32(R.FRAMES + t * 8 + 4), 32)
  local seen = {}
  for i = 1, #tiles do
    local b = tiles:byte(i)
    seen[b & 15], seen[b >> 4] = true, true
  end
  seen[14] = true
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
    if slot[14] == b then list[a] = list[b] end -- the window's fill keeps its colour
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
    solid = string.rep(string.char(slot[14] * 17), 32) }
  frames[t] = f
  return f
end

-- The palette of a window picture; `face` and `shadow` ("#rrggbb") change the letters' two colours.
function W.palette(face, shadow)
  local f = frame(W.frameType())
  face, shadow = face or "#4a4a4a", shadow or "#d6d6ce"
  local pal = f.pals[face]
  if not pal then
    local cols = {}
    for k, v in ipairs(f.list) do cols[k] = v end
    cols[CURSOR], cols[INK], cols[SHADOW] = G.rgb("#ff635a"), G.rgb(face), G.rgb(shadow)
    pal = G.bank(cols)
    f.pals[face] = pal
  end
  return pal
end

-- the colour the frame fills a window with
function W.fill()
  local at = (frame(W.frameType()).solid:byte(1) & 15) * 2 + 1
  return (string.unpack("<I2", W.palette(), at))
end

-- A framed window on canvas `c`, position and size in tiles.
function W.frame(c, tx, ty, tw, th)
  local f = frame(W.frameType())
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

function W.text(c, x, y, s, font)
  return c:text(x, y, type(s) == "string" and G.enc(s) or s, font or "normal", INK, SHADOW)
end

-- The game's menu cursor: a red outline 16 high, its corners left out.
function W.cursor(c, x, y, w)
  c:rect(x + 1, y, w - 2, 1, CURSOR)
  c:rect(x + 1, y + 15, w - 2, 1, CURSOR)
  c:rect(x, y + 1, 1, 14, CURSOR)
  c:rect(x + w - 1, y + 1, 1, 14, CURSOR)
end

-- The bottom message box (`width` in tiles) and, when `items` is given, the menu window at the right with its cursor.
function W.draw(slot, message, items, width)
  width = width or 30
  -- `message` is our text or a list of game codes (a line with a nickname in it)
  local text = type(message) == "string" and message or table.concat(message, ".")
  local sig = text .. "|" .. width .. "|" .. (items and table.concat(items, ",") or "") .. "|" .. W.frameType()
  return G.picture(slot, sig, 240, 160, W.palette(), function(c)
    if text ~= "" then
      W.frame(c, 0, 16, width, 4)
      W.text(c, 8, 136, message)
    end
    if items then
      local top = 20 - (#items * 2 + 2)
      W.frame(c, 19, top, 11, #items * 2 + 2)
      for i, label in ipairs(items) do
        W.text(c, 160, top * 8 + 8 + (i - 1) * 16, label)
      end
      W.cursor(c, 159, top * 8 + 8, 74)
    end
  end)
end

-- The pack's tab row: one window the width of the screen. `tabs` = { {page, label, x, w}, ... }.
function W.nav(tabs, open)
  local sig = open .. W.frameType()
  for _, t in ipairs(tabs) do sig = sig .. "," .. t.label end
  return G.picture("nav", sig, 240, 24, W.palette(), function(c)
    W.frame(c, 0, 0, 30, 3)
    for _, t in ipairs(tabs) do
      local codes = G.enc(t.label)
      W.text(c, t.x + (t.w - G.width(codes, "normal")) // 2, 4, codes)
      if t.page == open then W.cursor(c, t.x, 4, t.w) end
    end
  end)
end

-- Before there is anything to show: a title window and an OPEN button (layout.py puts the tap area on it).
function W.wait()
  local name = mem.u32(0x080000AC) == 0x45505841 and "POKéMON SAPPHIRE" or "POKéMON RUBY"
  return G.picture("wait", "wait" .. W.frameType(), 240, 160, W.palette(), function(c)
    W.frame(c, 4, 6, 22, 6)
    local title = G.enc(name)
    W.text(c, 120 - G.width(title, "normal") // 2, 56, title)
    local line = G.enc("Waiting for the game...")
    W.text(c, 120 - G.width(line, "normal") // 2, 72, line)
    W.frame(c, 11, 13, 8, 3)
    local open = G.enc("OPEN")
    W.text(c, 120 - G.width(open, "normal") // 2, 108, open)
    W.cursor(c, 96, 108, 48)
  end)
end

return W
