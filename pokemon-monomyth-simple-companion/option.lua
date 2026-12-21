-- The OPTION menu, drawn like the game's: a blue title bar, the list window with the row under the cursor in white and
-- the others grey, the description window under it. The game shows five rows at a time; the pack shows six (the page is
-- 176 high), so its twelve rows (the game's ten, with GAME CHANGES and the app's WIDE VIEW in place of Save) are two
-- screens, flipped by the two arrows. The rows show the game's own settings; with GAME CHANGES on, a tap picks a value.

local G = pack.require("gfx")
local W = pack.require("window")
local S = pack.require("scene")
local SC = pack.require("scenes_option")

local SB2_PTR = 0x03001244
local DESCRIPTIONS = 0x089C6350 -- the game's table: 4 pointers per row (one per value)
local FRAME_COUNT = 26

-- canvas colours; each text colour is a (face, shadow) pair in two shades, the lit row's and the grey rows'
local WHITE, GREY, ORANGE, RED, BLACK, PINK, DULL, BLUE, HEAD_SHADOW = 1, 2, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 },
  13, 14
local LIT = { [WHITE] = "#ffffff", [GREY] = "#c0bfbf", [3] = "#ffb552", [4] = "#c67b00", [5] = "#ff8c84", [6] = "#ff3118",
  [7] = "#4a4a4a", [8] = "#dedede", [9] = "#f7cec6", [10] = "#de6b63", [11] = "#949494", [12] = "#dedede",
  [BLUE] = "#1073e7", [HEAD_SHADOW] = "#4a4a4a" }
local DARK = { [WHITE] = "#ffffff", [GREY] = "#c0bfbf", [3] = "#c0873d", [4] = "#955c00", [5] = "#c06963", [6] = "#c02412",
  [7] = "#383737", [8] = "#a7a6a6", [9] = "#ba9a94", [10] = "#a7504a", [11] = "#6f6f6f", [12] = "#a7a6a6",
  [BLUE] = "#1073e7", [HEAD_SHADOW] = "#4a4a4a" }
local FONT, LABEL_DY, HEAD_DY, DESC_X, DESC_DY = "normal", 1, 1, 21, 8
local HEAD_FONT = "small"

local LEA = { 0xC6, 0x35, 0xBB } -- "L=A" as the game writes it (its font has no ASCII =)

-- label, field, then the values (word, x)
local ROWS = {
  { "Battle Anims", "battle", { { "On", 120 }, { "Off", 198 } } },
  { "Pokémon Anims", "pokeAnim", { { "On", 120 }, { "Off", 198 } } },
  { "AI Difficulty", "diff" },
  { "Sound", "sound", { { "Mono", 120 }, { "Stereo", 180 } } },
  { "Button Mode", "button", { { "Normal", 120 }, { "L/R", 165 }, { LEA, 194 } } },
  { "Frame", "frame" },
  { "Color Variants", "color", { { "On", 120 }, { "Off", 198 } } },
  { "Bicycle Music", "bike", { { "On", 120 }, { "Off", 198 } } },
  { "Surf Music", "surf", { { "On", 120 }, { "Off", 198 } } },
  { "Dex Units", "units", { { "Imperial", 120 }, { "Metric", 180 } } },
  { "GAME CHANGES", "changes" },
  { "WIDE VIEW", "wide" },
}
local CHANGES, WIDE = 10, 11 -- row numbers (0-based)
local SHOWN, HEIGHT = 6, 176

local O = {}

local lit, dark
local function palettes()
  if not lit then
    local a, b = {}, {}
    for i, c in pairs(LIT) do a[i] = G.rgb(c) end
    for i, c in pairs(DARK) do b[i] = G.rgb(c) end
    lit, dark = G.bank(a), G.bank(b)
  end
  return lit, dark
end

local TEXT = G.bank{ [1] = G.rgb("#ffffff"), [2] = G.rgb("#4a4a4a"), [3] = G.rgb("#dedede") }

-- SaveBlock2's option bytes: +0x13 button mode (bits 0-1), Bicycle music on (2), Surf music on (3), Pokemon Anims off
-- (4), Dex units Imperial (5), difficulty (6-7); +0x14 text speed (0-2), frame (3-7); +0x15 Stereo (0), Battle Anims
-- off (2), Color Variants on (4). Every value here is the index of the word the row shows as picked.
local function read()
  local sb2 = mem.u32(SB2_PTR)
  if sb2 < 0x02000000 or sb2 >= 0x02040000 then return {} end
  local a, b, c = mem.u8(sb2 + 0x13), mem.u8(sb2 + 0x14), mem.u8(sb2 + 0x15)
  return {
    battle = (c >> 2) & 1, pokeAnim = (a >> 4) & 1, diff = (a >> 6) & 3, sound = c & 1,
    button = math.min(2, a & 3), frame = (b >> 3) & 31, color = 1 - ((c >> 4) & 1),
    bike = 1 - ((a >> 2) & 1), surf = 1 - ((a >> 3) & 1), units = 1 - ((a >> 5) & 1),
  }
end

-- the byte, the bit, and the bit's value for the first word
local BITS = {
  battle = { 0x15, 2, 0 }, pokeAnim = { 0x13, 4, 0 }, sound = { 0x15, 0, 0 },
  color = { 0x15, 4, 1 }, bike = { 0x13, 2, 1 }, surf = { 0x13, 3, 1 }, units = { 0x13, 5, 1 },
}

-- True while the game's own Option window is open: it keeps a copy of the settings and would undo a write.
function O.gameOpen()
  return mem.u16(0x04000008) == 0x1E05 and mem.u16(0x0400000A) == 0x1F04
end

-- Sets `field` to the word `value` (0-based) as the row shows it; true when written. Only the bits it names change.
function O.set(field, value)
  local sb2 = mem.u32(SB2_PTR)
  if sb2 < 0x02000000 or sb2 >= 0x02040000 then return false, "no save block" end
  if O.gameOpen() then return false, "the game's Option window is open" end
  if field == "button" then
    if value < 0 or value > 2 then return false, "out of range" end
    return mem.write(sb2 + 0x13, string.char((mem.u8(sb2 + 0x13) & ~3) | value))
  elseif field == "frame" then
    if value < 0 or value >= FRAME_COUNT then return false, "out of range" end
    return mem.write(sb2 + 0x14, string.char((mem.u8(sb2 + 0x14) & 7) | (value << 3)))
  end
  local b = BITS[field]
  if not b or value < 0 or value > 1 then return false, "read only" end
  local bit = value == 0 and b[3] or 1 - b[3]
  return mem.write(sb2 + b[1], string.char((mem.u8(sb2 + b[1]) & ~(1 << b[2])) | (bit << b[2])))
end

-- A tap on a value's zone (0 left, 1 middle, 2 right) of row `row`: the word under it is set, FRAME steps on. Returns
-- nil when the row has nothing to set, else what O.set says.
function O.pick(row, zone)
  local r = ROWS[row + 1]
  if not r then return nil end
  if r[2] == "frame" then return O.set("frame", (W.frameType() + 1) % FRAME_COUNT) end
  if not r[3] then return nil end
  local value = zone
  if #r[3] == 2 then value = zone == 0 and 0 or 1 end
  return O.set(r[2], math.min(value, #r[3] - 1))
end

-- Fills whole tiles with one colour (the bands sit on the tile grid).
local function fill(c, tx, ty, tw, th, colour)
  local tile = string.rep(string.char(colour * 17), 32)
  for y = ty, ty + th - 1 do
    for x = tx, tx + tw - 1 do c:tile(x, y, tile) end
  end
end

local function put(c, x, y, word, colour)
  local codes = type(word) == "table" and word or G.enc(word)
  c:text(x, y, codes, FONT, colour[1], colour[2])
  return x + G.width(codes, FONT)
end

-- One row's words at screen slot `slot`. The difficulty has its own looks: locked (the default: Monomyth picked but
-- greyed), Monomyth, Heroic, and a three-word one for the hardest.
local function paintRow(c, slot, row, values)
  local r = ROWS[row + 1]
  local y = 24 + 16 * slot + LABEL_DY
  put(c, 24, y, r[1], ORANGE)
  local field = r[2]
  if field == "frame" then
    local x = put(c, 120, y, "Type", BLACK)
    put(c, x, y, tostring((values.frame or 0) + 1), RED)
  elseif field == "diff" then
    local d = values.diff or 1
    if d == 3 then
      put(c, 120, y, "Myth", BLACK); put(c, 150, y, "Hero", BLACK); put(c, 180, y, "Ordeal", RED)
    elseif d == 1 then
      put(c, 120, y, "Monomyth", PINK); put(c, 181, y, "Heroic", DULL)
    else
      put(c, 120, y, "Monomyth", d == 0 and RED or BLACK); put(c, 181, y, "Heroic", d == 2 and RED or BLACK)
    end
  elseif r[3] then
    local on = values[field] or 0
    for i, word in ipairs(r[3]) do put(c, word[2], y, word[1], i - 1 == on and RED or BLACK) end
  end
end

-- The description under the cursor: the game's own line pair for that row and word, or the pack's for its two rows.
local OWN = {
  [CHANGES] = { G.enc("Lets a tap change the settings"), G.enc("of the game while you play.") },
  [WIDE] = { G.enc("Shows more of the map around you."), G.enc("XL shows even more of it.") },
}
local function description(row, values)
  if OWN[row] then return OWN[row] end
  local field = ROWS[row + 1][2]
  local v = values[field] or 0
  if field == "diff" then v = ({ [0] = 0, [1] = 0, [2] = 1, [3] = 2 })[v]
  elseif field == "frame" then v = 0 end
  local p = mem.u32(DESCRIPTIONS + (row * 4 + v) * 4)
  if p < 0x08000000 or p >= 0x0A000000 then return {} end
  return G.lines(p, 90)
end

-- st: { sel = the row the cursor is on (0..11), top = the first row shown (0 or 6), changes = the app allows writes }
function O.draw(st)
  local values = read()
  local sel = math.max(0, math.min(#ROWS - 1, st.sel or 0))
  local top = st.top == SHOWN and SHOWN or 0
  local litPal, darkPal = palettes()
  local out = {}
  out.bg = G.picture("optionFrame", "f" .. W.frameType(), 240, HEIGHT, W.palette(), function(c)
    W.frame(c, 1, 2, 28, 14)
    W.frame(c, 1, 16, 28, 6)
  end)
  local sig = top .. "," .. sel
  for _, f in ipairs({ "battle", "pokeAnim", "diff", "sound", "button", "frame", "color", "bike", "surf", "units" }) do
    sig = sig .. "," .. tostring(values[f])
  end
  -- the grey rows (and the title bar)
  out.txt = G.picture("optionRows", sig, 240, HEIGHT, darkPal, function(c)
    c:rect(0, 0, 240, 16, BLUE)
    local head = G.enc("Options")
    c:text((240 - G.width(head, HEAD_FONT)) // 2 + 2, HEAD_DY, head, HEAD_FONT, WHITE, HEAD_SHADOW)
    for slot = 0, SHOWN - 1 do fill(c, 2, 3 + 2 * slot, 26, 2, GREY) end
    for slot = 0, SHOWN - 1 do paintRow(c, slot, top + slot, values) end
  end)
  -- the row under the cursor, white and bright, over its grey twin
  local slot = sel - top
  if slot >= 0 and slot < SHOWN then
    out.lit = G.picture("optionLit", sig, 240, HEIGHT, litPal, function(c)
      fill(c, 2, 3 + 2 * slot, 26, 2, WHITE)
      paintRow(c, slot, sel, values)
    end)
  else
    out.lit = ""
  end
  local desc = description(sel, values)
  out.desc = G.picture("optionDesc", sel .. "," .. sig, 240, HEIGHT, TEXT, function(c)
    for i, line in ipairs(desc) do
      if i <= 2 then c:text(DESC_X, 128 + DESC_DY + (i - 1) * 16, line, FONT, 2, 3) end
    end
  end)
  -- the pack's two rows have values only the app knows (writes allowed, the wide mode): their words are pictures the
  -- layout shows or slides into place
  out.changesOn, out.changesOff, out.wide = "", "", ""
  if top == SHOWN then
    local pal = sel == CHANGES and litPal or darkPal
    for name, on in pairs({ changesOn = 0, changesOff = 1 }) do
      out[name] = G.picture(name, "g" .. (sel == CHANGES and 1 or 0), 240, HEIGHT, pal, function(c)
        for i, word in ipairs({ { "On", 120 }, { "Off", 198 } }) do
          put(c, word[2], 24 + 16 * (CHANGES - SHOWN) + LABEL_DY, word[1], i - 1 == on and RED or BLACK)
        end
      end)
    end
    out.wide = G.picture("wideValues", "w" .. (sel == WIDE and 1 or 0), 72, 48, sel == WIDE and litPal or darkPal, function(c)
      for on = 0, 2 do
        for i, word in ipairs({ { "Off", 0 }, { "On", 28 }, { "XL", 52 } }) do
          put(c, word[2], on * 16 + LABEL_DY, word[1], i - 1 == on and RED or BLACK)
        end
      end
    end)
  end
  -- the arrows (the game's own sprites); the lower one sits under the sixth row
  local obj = G.obj()
  local sc = SC.o0
  S.sprites(sc, obj, function(s) return s.y > 50 end, 0, 0)
  S.sprites(sc, obj, function(s) return s.y < 50 end, 0, 16)
  out.obj = obj:image()
  out.top = top
  out.low = top == SHOWN
  out.high = top == 0
  return out
end

function O.load()
  G.warm(FONT, "OptionsBattleAnimsPokémonAIDifficultySoundButtonModeFrameColorVariantsBicycleMusicSurfDexUnits" ..
    "GAMECHANGESWIDEVIEWOnOffMonomythHeroicMythHeroOrdealMonoStereoNormalL/RL=AImperialMetricType0123456789" ..
    " .,'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")
end

return O
