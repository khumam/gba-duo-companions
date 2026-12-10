-- Wario Land 4 Companion Pack 0.9: the game's own interface pieces, drawn from the player's ROM (US rev 0) with single-layer
-- gfx.tilemap calls (asked for again on every update: the app's image cache drops old pictures):
--   text()   WL4's 8x16 text font (the hallway's boss names), white with a navy outline, or gold
--   digits() the gold italic HUD digits (coins, score)
--   frame()  the bevelled silver frame from the hallway's boss portrait
local M = {}

local FONT = 0x08738C18      -- font sheet, 32 tiles a row: glyph tops on one row, bottoms 32 tiles further
local DIGITS = 0x0868701C    -- HUD digits 0-9, tops then bottoms 32 tiles further
local UI = 0x086520C4        -- hallway interface sheet (frame pieces at tiles 0x11B-0x13F)
local PAL = 0x0868671C       -- the hallway text palette (bank 14 on that screen)
local BLANK_FONT, BLANK_DIGIT, BLANK_UI = 0, 18, 30

-- glyph -> tile of its top half in the font sheet (bottom = +32)
local GLYPH = {}
do
  local row1 = "0123456789ABCDEFGHIJKLMNOPQRST"   -- slots 2-31 of the row at tile 64
  local row2 = "UVWXYZabcdefghijklmnopqrstuvwxyz" -- slots 0-31 of the row at tile 128
  for i = 1, #row1 do GLYPH[row1:sub(i, i)] = 64 + 1 + i end
  for i = 1, #row2 do GLYPH[row2:sub(i, i)] = 128 + i - 1 end
  GLYPH["&"] = 193
end

local strings = pcall(gfx.tilemap, { tiles = string.rep("\0", 32), map = "\0\0", palette = string.rep("\0", 32),
  width = 8, height = 8 })

-- gold: the same palette with white, lavender and grey turned to gold, amber and brown
local gold
local function goldPalette()
  if gold ~= nil then return gold end
  if not strings then gold = false; return false end
  local raw = mem.read(PAL, 32)
  local t = {}
  for c = 0, 15 do t[c + 1] = raw:sub(c * 2 + 1, c * 2 + 2) end
  t[2] = string.pack("<I2", 0x0888)   -- outline: dark brown
  t[3] = string.pack("<I2", 0x1F7F)   -- white: gold
  t[4] = string.pack("<I2", 0x129F)   -- lavender: amber
  t[5] = string.pack("<I2", 0x0D52)   -- grey: brown
  gold = table.concat(t)
  return gold
end

-- running out of time or memory is passed on (main.lua keeps the last finished screen); other failures draw nothing
local function draw(spec)
  local ok, k = pcall(gfx.tilemap, spec)
  if ok then return k end
  if type(k) == "string" and (k:find("exceeded", 1, true) or k:find("memory", 1, true)) then error(k, 0) end
  return nil
end
-- the same words are asked for on every update: keep each one's description (at most 256 kept)
local texts, textCount = {}, 0
local function remember(key, spec)
  if textCount >= 256 then texts, textCount = {}, 0 end
  texts[key] = spec
  textCount = textCount + 1
  return spec
end

local function row(entries) return string.pack("<" .. string.rep("I2", #entries), table.unpack(entries)) end

-- WL4 text, at most 32 characters (letters, digits, space, &); other characters draw as spaces
function M.text(s, style)
  if not strings or not s or s == "" then return nil end
  local key = (style or "") .. "|" .. s
  local hit = texts[key]
  if hit then return draw(hit) end
  s = s:sub(1, 32)
  local top, bot = {}, {}
  for i = 1, #s do
    local g = GLYPH[s:sub(i, i)]
    top[i] = g or BLANK_FONT
    bot[i] = g and g + 32 or BLANK_FONT
  end
  local pal = PAL
  if style == "gold" then pal = goldPalette() or PAL end
  return draw(remember(key, { tiles = FONT, map = row(top) .. row(bot), palette = pal, stride = #s, width = #s * 8,
    height = 16 }))
end

-- gold HUD digits for a number (or a string of digits)
function M.digits(n, width)
  if not strings then return nil end
  local key = "#" .. tostring(n) .. "|" .. tostring(width)
  local hit = texts[key]
  if hit then return draw(hit) end
  local s = tostring(n)
  if width and #s < width then s = string.rep("0", width - #s) .. s end
  s = s:sub(1, 16)
  local top, bot = {}, {}
  for i = 1, #s do
    local d = tonumber(s:sub(i, i))
    top[i] = d or BLANK_DIGIT
    bot[i] = d and d + 32 or BLANK_DIGIT
  end
  return draw(remember(key, { tiles = DIGITS, map = row(top) .. row(bot), palette = goldPalette() or PAL, stride = #s,
    width = #s * 8, height = 16 }))
end

-- the bevelled silver frame, w x h tiles (at least 3 x 3), empty inside
local frames = {}
function M.frame(w, h, style)
  if not strings then return nil end
  local key = w .. "x" .. h .. (style or "")
  local map = frames[key]
  if not map then
    local rows = {}
    for y = 0, h - 1 do
      local r = {}
      for x = 0, w - 1 do
        local t, hf = BLANK_UI, x == w - 1
        if y == 0 then
          t = (x == 0 or x == w - 1) and 0x11B or ((x == 1 or x == w - 2) and 0x11C or (x % 2 == 0 and 0x13D or 0x13E))
        elseif y == h - 1 then
          t = (x == 0 or x == w - 1) and 0x11E or (x % 2 == 1 and 0x11F or 0x13F)
        elseif x == 0 or x == w - 1 then
          t = ({ 0x13B, 0x11D, 0x13C, 0x11D })[(y - 1) % 4 + 1]
        end
        r[x + 1] = t | (hf and 0x400 or 0)
      end
      rows[#rows + 1] = row(r)
    end
    map = table.concat(rows)
    frames[key] = map
  end
  local pal = PAL
  if style == "gold" then pal = goldPalette() or PAL end
  return draw({ tiles = UI, map = map, palette = pal, stride = w, width = w * 8, height = h * 8 })
end

return M
