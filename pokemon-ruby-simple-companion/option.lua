-- The OPTION menu, drawn like the game's. Its rows show the game's own settings; with GAME CHANGES on, a tap picks
-- a value. CANCEL's row holds the pack's GAME CHANGES switch, and one more row under it the app's WIDE VIEW. The page
-- is 176 high (16 more than the game's screen) so both fit.

local G = pack.require("gfx")
local W = pack.require("window")
local R = pack.require("rom")

local BUTTON_MODE, OPTION_BITS = 0x13, 0x14 -- SaveBlock2
local FRAME_COUNT = 20

-- canvas colours; the game darkens everything but the title window and the row the cursor is on
local FILL = 1
local ORANGE, RED, BLACK = { 3, 4 }, { 5, 6 }, { 7, 8 }
local DIM = 6 -- canvas colour + DIM is the darkened one
local COLOURS = { [3] = "#ffb552", [4] = "#c67b00", [5] = "#ff8c84", [6] = "#ff3118", [7] = "#4a4a4a",
  [8] = "#d6d6ce", [9] = "#90652e", [10] = "#704500", [11] = "#904e4a", [12] = "#901b0d", [13] = "#2a2929",
  [14] = "#797873" }

local L_EQUALS_A = { 0xC6, 0x35, 0xBB } -- "L=A" as the game writes it

-- name, the field, and each value's word and x
local ROWS = {
  { "TEXT SPEED", "speed", { { "SLOW", 120 }, { "MID", 155 }, { "FAST", 184 } } },
  { "BATTLE SCENE", "scene", { { "ON", 120 }, { "OFF", 190 } } },
  { "BATTLE STYLE", "style", { { "SHIFT", 120 }, { "SET", 190 } } },
  { "SOUND", "sound", { { "MONO", 120 }, { "STEREO", 172 } } },
  { "BUTTON MODE", "button", { { "NORMAL", 120 }, { "LR", 166 }, { L_EQUALS_A, 188 } } },
  { "FRAME", "frame" },
  { "GAME CHANGES", "changes" },
  { "WIDE VIEW", "wide" },
}
local CHANGES, WIDE, HEIGHT = 6, 7, 176
-- where each field sits in the u16 at OPTION_BITS: shift, mask
local BITS = { speed = { 0, 7 }, frame = { 3, 31 }, sound = { 8, 1 }, style = { 9, 1 }, scene = { 10, 1 } }

local O = {}

-- the text palette; colour 1 is the frame's own fill, which lights the cursor's row
local pals = {}
local function palette()
  local fill = W.fill()
  if not pals[fill] then
    local cols = { [FILL] = fill }
    for i, c in pairs(COLOURS) do cols[i] = G.rgb(c) end
    pals[fill] = G.bank(cols)
  end
  return pals[fill]
end

-- a palette as the game darkens it: every channel less 7/16
local dimmed = {}
local function darken(pal)
  local out = dimmed[pal]
  if not out then
    local t = {}
    for i = 0, 15 do
      local c, v = string.unpack("<I2", pal, i * 2 + 1), 0
      for s = 0, 10, 5 do
        local x = (c >> s) & 31
        v = v | ((x - ((x * 7) >> 4)) << s)
      end
      t[#t + 1] = string.pack("<I2", v)
    end
    out = table.concat(t)
    dimmed[pal] = out
  end
  return out
end

local function read()
  local v = mem.u16(R.SB2 + OPTION_BITS)
  local out = { button = mem.u8(R.SB2 + BUTTON_MODE) }
  for field, b in pairs(BITS) do out[field] = (v >> b[1]) & b[2] end
  return out
end

-- value of field: 0-based. Returns true when written.
function O.set(field, value)
  if field == "button" then
    if value < 0 or value > 2 then return false, "out of range" end
    return mem.write(R.SB2 + BUTTON_MODE, string.char(value))
  end
  local b = BITS[field]
  if not b or field == "sound" then return false, "read only" end
  local max = field == "frame" and FRAME_COUNT - 1 or field == "speed" and 2 or 1
  if value < 0 or value > max then return false, "out of range" end
  local v = mem.u16(R.SB2 + OPTION_BITS)
  v = (v & ~(b[2] << b[1])) | (value << b[1])
  return mem.write(R.SB2 + OPTION_BITS, string.pack("<I2", v))
end

-- One row's words on canvas `c`. `on` is the value picked (0-based), `dim` 0 or DIM.
local function row(c, k, on, dim)
  local y = 40 + 16 * k
  local function put(x, codes, colour)
    return c:text(x, y, codes, "normal", colour[1] + dim, colour[2] + dim)
  end
  local r = ROWS[k + 1]
  put(32, G.enc(r[1]), ORANGE)
  if r[2] == "frame" then
    put(120, G.enc("TYPE"), BLACK)
    put(144, G.enc(tostring(on + 1)), RED)
  elseif r[2] ~= "changes" and r[2] ~= "wide" then
    for i, word in ipairs(r[3]) do
      put(word[2], type(word[1]) == "table" and word[1] or G.enc(word[1]), i - 1 == on and RED or BLACK)
    end
  end
end

-- st: { sel = row the cursor is on, 0..7 }
function O.draw(st)
  local values = read()
  local sel = math.max(0, math.min(#ROWS - 1, st.sel))
  local frame = W.frameType()
  local out = {}
  out.bg = G.picture("optionFrame", "f" .. frame, 240, HEIGHT, darken(W.palette()), function(c)
    W.frame(c, 2, 0, 26, 4)
    W.frame(c, 2, 4, 26, 18)
  end)
  -- the title's window stays bright, all but its outer line of pixels
  out.head = G.picture("optionHead", "f" .. frame, 240, HEIGHT, W.palette(), function(c)
    W.frame(c, 2, 0, 26, 4)
    c:rect(16, 0, 208, 1, 0)
    c:rect(16, 31, 208, 1, 0)
    c:rect(16, 0, 1, 32, 0)
    c:rect(223, 0, 1, 32, 0)
  end)
  local sig = sel .. "," .. values.speed .. values.scene .. values.style .. values.sound .. values.button .. "," ..
    values.frame .. "," .. frame
  out.txt = G.picture("optionText", sig, 240, HEIGHT, palette(), function(c)
    c:rect(24, 40 + 16 * sel, 191, 16, FILL)
    c:text(32, 8, G.enc("OPTION"), "normal", ORANGE[1], ORANGE[2])
    for k = 0, #ROWS - 1 do
      row(c, k, values[ROWS[k + 1][2]] or 0, k == sel and 0 or DIM)
    end
  end)
  -- WIDE VIEW is the app's setting, which only the layout can read: its three states, one under the other, and the
  -- layout slides the right one into its window
  local faded = sel == WIDE and 0 or DIM
  out.wide = G.picture("wideValues", "w" .. faded, 88, 48, palette(), function(c)
    for on = 0, 2 do
      for i, word in ipairs({ { "OFF", 0 }, { "ON", 37 }, { "XL", 76 } }) do
        local colour = i - 1 == on and RED or BLACK
        c:text(word[2], on * 16, G.enc(word[1]), "normal", colour[1] + faded, colour[2] + faded)
      end
    end
  end)
  -- the GAME CHANGES row's two states: the app says which one holds
  local dim = sel == CHANGES and 0 or DIM
  for name, on in pairs({ changesOn = 0, changesOff = 1 }) do
    out[name] = G.picture(name, "d" .. dim, 88, 16, palette(), function(c)
      for i, word in ipairs({ { "ON", 0 }, { "OFF", 70 } }) do
        local colour = i - 1 == on and RED or BLACK
        c:text(word[2], 0, G.enc(word[1]), "normal", colour[1] + dim, colour[2] + dim)
      end
    end)
  end
  return out
end

function O.load()
  G.warm("normal", "OPTIONTEXTSPEEDSLOWMIDFASTBATTLESCENESTYLESOUNDBUTTONMODEFRAMEGAMECHANGESONOFFSHIFTSETMONOSTEREO" ..
    "NORMALLRTYPEWIDEVIEWXL0123456789")
end

return O
