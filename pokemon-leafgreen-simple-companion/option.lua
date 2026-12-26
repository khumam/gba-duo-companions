-- The OPTION menu, drawn like the game's: each row shows the setting's value, and with GAME CHANGES on a tap on the
-- value moves to the next one. CANCEL's row holds the pack's GAME CHANGES switch, and one more row under it the
-- app's WIDE VIEW. The page is 176 high (16 more than the game's screen) so both fit.

local G = pack.require("gfx")
local W = pack.require("window")
local R = pack.require("rom")

local BUTTON_MODE, OPTION_BITS = 0x13, 0x14 -- SaveBlock2
local HEIGHT, ROW, PITCH, VALUE = 176, 58, 13, 146
local GREY_TOP, GREY_BOTTOM = 56, 168

-- canvas colours; the game darkens every row but the one the cursor is on (by 2/16)
local WHITE, GREY = 1, 2
local NAME, PICKED = { 3, 4 }, { 5, 6 }
local DIM = 4 -- canvas colour + DIM is the darkened one
local BLACK, BLUE, DARK, RED = 11, 12, 13, 14

local ROWS = {
  { "TEXT SPEED", "speed", { "SLOW", "MID", "FAST" } },
  { "BATTLE SCENE", "scene", { "ON", "OFF" } },
  { "BATTLE STYLE", "style", { "SHIFT", "SET" } },
  { "SOUND", "sound", { "MONO", "STEREO" } },
  { "BUTTON MODE", "button", { "HELP", "LR", { 0xC6, 0x35, 0xBB } } }, -- "L=A" as the game writes it
  { "FRAME", "frame" },
  { "GAME CHANGES", "changes" },
  { "WIDE VIEW", "wide" },
}
local CHANGES, WIDE = 6, 7
-- where each field sits in the u16 at OPTION_BITS: shift, mask
local BITS = { speed = { 0, 7 }, frame = { 3, 31 }, sound = { 8, 1 }, style = { 9, 1 }, scene = { 10, 1 } }
local COUNT = { speed = 3, scene = 2, style = 2, button = 3, frame = 10 }

local O = {}

local function saveBlock()
  local sb2 = mem.u32(R.SB2_PTR)
  if sb2 < 0x02000000 or sb2 >= 0x02040000 then return nil end
  return sb2
end

local function read()
  local sb2 = saveBlock()
  local v = sb2 and mem.u16(sb2 + OPTION_BITS) or 0
  local out = { button = sb2 and mem.u8(sb2 + BUTTON_MODE) or 0 }
  for field, b in pairs(BITS) do out[field] = (v >> b[1]) & b[2] end
  return out
end

-- Moves the setting on row `k` to its next value, as the game's right arrow does. SOUND is left to the game, which
-- has to tell its sound engine. Returns nothing when the row has nothing to write, else true or false, "why".
function O.step(k)
  local field = ROWS[k + 1] and ROWS[k + 1][2]
  local n = COUNT[field]
  if not n then return nil end
  local sb2 = saveBlock()
  if not sb2 then return false, "no save block" end
  local value = (read()[field] + 1) % n
  if field == "button" then return mem.write(sb2 + BUTTON_MODE, string.char(value)) end
  local b = BITS[field]
  local v = mem.u16(sb2 + OPTION_BITS)
  v = (v & ~(b[2] << b[1])) | (value << b[1])
  return mem.write(sb2 + OPTION_BITS, string.pack("<I2", v))
end

local pal
local function palette()
  if not pal then
    local function rgb(hex) return G.rgb(hex) end
    local function dim(c)
      local r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
      return (r - r * 2 // 16) | (g - g * 2 // 16) << 5 | (b - b * 2 // 16) << 10
    end
    local cols = { [WHITE] = rgb("#ffffff"), [NAME[1]] = rgb("#636363"), [NAME[2]] = rgb("#d6d6ce"),
      [PICKED[1]] = rgb("#ffbd73"), [PICKED[2]] = rgb("#e70808"), [BLACK] = rgb("#000000"),
      [BLUE] = rgb("#007bc6"), [DARK] = rgb("#636363"), [RED] = rgb("#e70808") }
    cols[GREY] = dim(cols[WHITE])
    for _, i in ipairs({ NAME[1], NAME[2], PICKED[1], PICKED[2] }) do cols[i + DIM] = dim(cols[i]) end
    pal = G.bank(cols)
  end
  return pal
end

local function solid(colour) return string.rep(string.char(colour * 17), 32) end

local function fill(c, tx, ty, tw, th, tile)
  for y = ty, ty + th - 1 do
    for x = tx, tx + tw - 1 do c:tile(x, y, tile) end
  end
end

-- the grey inside of the list, white where the cursor is (ROW + PITCH * sel, 14 px high)
local function paper(c, sel)
  local from = ROW + PITCH * sel
  local to = from + 13
  for ty = GREY_TOP // 8, GREY_BOTTOM // 8 - 1 do
    local rows = {}
    for y = ty * 8, ty * 8 + 7 do
      rows[#rows + 1] = string.rep(string.char((y >= from and y <= to and WHITE or GREY) * 17), 4)
    end
    fill(c, 2, ty, 26, 1, table.concat(rows))
  end
end

-- the game's button hints along the top
local function hints(c)
  local function icon(x, offset)
    local at = R.KEYPAD + offset * 32
    c:blit(x, 4, G.rom(at, 16) .. G.rom(at + 0x1F0, 16), 0, 1, 1, { [1] = WHITE, [2] = DARK, [3] = GREY, [4] = RED })
  end
  local function word(x, s) c:text(x, 0, G.enc(s), "small", WHITE, DARK) end
  icon(109, 32)
  word(117, "PICK")
  icon(141, 33)
  word(149, "SWITCH")
  icon(182, 0)
  icon(190, 1)
  word(198, "CANCEL")
end

local function put(c, x, y, codes, colour, dim)
  c:text(x, y, codes, "normal", colour[1] + dim, colour[2] + dim)
end

-- st: { sel = row the cursor is on, 0..7 }
function O.draw(st)
  local values = read()
  local sel = math.max(0, math.min(#ROWS - 1, st.sel))
  local out = {}
  out.back = G.picture("optionBack", "1", 240, HEIGHT, palette(), function(c)
    fill(c, 0, 0, 30, 2, solid(BLUE))
    fill(c, 0, 2, 30, HEIGHT // 8 - 2, solid(BLACK))
    hints(c)
  end)
  local frame = W.frameType()
  out.bg = G.picture("optionFrame", "f" .. frame, 240, HEIGHT, W.palette(), function(c)
    W.frame(c, 1, 6, 28, 16)
  end)
  local std = W.std()
  out.title = G.picture("optionTitle", "1", 240, HEIGHT, std.palette, function(c)
    W.stdFrame(c, 1, 2, 28, 4)
    W.text(c, 24, 25, "OPTION")
  end)
  local sig = table.concat({ sel, values.speed, values.scene, values.style, values.sound, values.button,
    values.frame }, ",")
  out.txt = G.picture("optionText", sig, 240, HEIGHT, palette(), function(c)
    paper(c, sel)
    for k = 0, #ROWS - 1 do
      local y, dim = ROW + PITCH * k, k == sel and 0 or DIM
      local r = ROWS[k + 1]
      put(c, 24, y, G.enc(r[1]), NAME, dim)
      if r[2] == "frame" then
        put(c, VALUE, y, G.enc("TYPE " .. (values.frame + 1)), PICKED, dim)
      elseif r[3] then
        local word = r[3][values[r[2]] + 1] or r[3][1]
        put(c, VALUE, y, type(word) == "table" and word or G.enc(word), PICKED, dim)
      end
    end
  end)
  -- GAME CHANGES and WIDE VIEW are the app's, which only the layout can read: a picture for each state
  local dim = sel == CHANGES and 0 or DIM
  for name, word in pairs({ changesOn = "ON", changesOff = "OFF" }) do
    out[name] = G.picture(name, "d" .. dim, 240, HEIGHT, palette(), function(c)
      put(c, VALUE, ROW + PITCH * CHANGES, G.enc(word), PICKED, dim)
    end)
  end
  -- WIDE VIEW's three words, 16 px apart: the layout slides the one in use into its row
  local faded = sel == WIDE and 0 or DIM
  out.wide = G.picture("wideValues", "w" .. faded, 48, 48, palette(), function(c)
    for on, word in ipairs({ "OFF", "ON", "XL" }) do
      c:text(0, (on - 1) * 16, G.enc(word), "normal", PICKED[1] + faded, PICKED[2] + faded)
    end
  end)
  return out
end

function O.load()
  G.warm("normal", "OPTIONTEXTSPEEDSLOWMIDFASTBATTLESCENESTYLESOUNDBUTTONMODEFRAMEGAMECHANGESONOFFSHIFTSETMONOSTEREO" ..
    "HELPLRTYPEWIDEVIEWXL0123456789")
end

return O
