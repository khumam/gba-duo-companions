-- Text straight from the game's own ROM, in the language the player picked in the game (Europe, BZ6P only).
-- The Europe cartridge keeps all of its small text (item, spell, Esper, technique, command and enemy names) in one table of
-- 13,555 strings, five languages interleaved: string number = entry * 5 + the English offset + language (0 en, 1 de, 2 fr, 3 it, 4 es).
-- Nothing is copied into the pack: it reads the player's own ROM, so a name always matches what the game shows.
-- Layout found with FF6Tools (everything8215) and checked against the real ROM.
local M = {}

local PTR, BASE = 0x08800010, 0x08800000    -- 4-byte pointer per string (relative to BASE), and where they are relative to
local LANG = 0x02039409                     -- the language the player picked, kept for the whole game: 0 en, 1 de, 2 fr, 3 it, 4 es (found by choosing each language at the start and diffing RAM)
local END = 0x06                            -- string terminator

-- one byte per character; codes from 0xC2 are two bytes (icons, a few capitals), see below
local CH = {
  [0x00] = "e", [0x01] = " ", [0x02] = "a", [0x03] = "i", [0x04] = "r", [0x05] = "n", [0x06] = "", [0x07] = "o",
  [0x08] = "t", [0x09] = "s", [0x0A] = "l", [0x0B] = "d", [0x0C] = "u", [0x0D] = "c", [0x0E] = "m", [0x0F] = "g",
  [0x10] = "h", [0x11] = "p", [0x12] = ".", [0x13] = "f", [0x14] = "b", [0x15] = "A", [0x16] = "S", [0x17] = "M",
  [0x18] = "v", [0x19] = "T", [0x1A] = "C", [0x1B] = "k", [0x1C] = "P", [0x1D] = "I", [0x1E] = "é", [0x1F] = "K",
  [0x20] = "R", [0x21] = "z", [0x22] = "D", [0x23] = "O", [0x24] = "E", [0x25] = "H", [0x26] = "G", [0x27] = "B",
  [0x28] = "F", [0x29] = "y", [0x2A] = "w", [0x2B] = "U", [0x2C] = "'", [0x2D] = "q", [0x2E] = "L", [0x2F] = "N",
  [0x30] = "V", [0x31] = "-", [0x32] = "j", [0x33] = "x", [0x34] = "?", [0x35] = "Z", [0x36] = "Y", [0x37] = "W",
  [0x38] = ",", [0x39] = "ä", [0x3A] = "0", [0x3B] = ":", [0x3C] = "ü", [0x3D] = "ó", [0x3E] = "á", [0x3F] = "1",
  [0x40] = "+", [0x41] = "à", [0x42] = "í", [0x43] = "J", [0x44] = "è", [0x45] = "5", [0x46] = "2", [0x47] = "ö",
  [0x48] = "%", [0x49] = "ñ", [0x4A] = "â", [0x4B] = "\"", [0x4C] = "3", [0x4D] = "/", [0x4E] = "", [0x4F] = "Q",
  [0x50] = "É", [0x51] = "4", [0x52] = "!", [0x53] = "¿", [0x54] = "X", [0x55] = "ê", [0x56] = "ß", [0x57] = "ú",
  [0x58] = "8", [0x59] = "[", [0x5A] = "]", [0x5B] = "ô", [0x5C] = "ò", [0x5D] = "7", [0x5E] = "(", [0x5F] = ")",
  [0x60] = "6", [0x61] = "°", [0x62] = "Ó", [0x63] = "ù", [0x64] = "î", [0x65] = "ï", [0x66] = "", [0x67] = "9",
  [0x68] = "¡", [0x69] = "Ä", [0x6A] = "Ü", [0x6B] = "ç", [0x6C] = "û", [0x6D] = "&", [0x6E] = "Î", [0x6F] = "Á",
  [0x70] = "Œ", [0x71] = "È", [0x72] = "Â", [0x73] = "œ", [0x74] = "ì", [0x75] = "À", [0x76] = "Í", [0x77] = "=",
  [0x78] = "Ô", [0x79] = "Ö", [0x7A] = "Ú", [0x7B] = "Ç", [0x7C] = "Ê", [0x7D] = "Ë", [0x7E] = "Ì", [0x7F] = "Ï"
}
local TWO = { [0xC280] = "Ñ", [0xC281] = "Ò", [0xC282] = "Ù", [0xC283] = "Û", [0xC284] = "ë", [0xC39A] = " " }

local cache = {}

-- string number i, as text: icons dropped, trimmed; nil when the ROM looks wrong
local function raw(i)
  local c = cache[i]
  if c ~= nil then return c or nil end
  if i < 0 or i >= 13555 then return nil end
  local addr = BASE + mem.u32(PTR + 4 * i)
  local s = mem.read(addr, 64)
  local t, j = {}, 1
  while j <= #s do
    local b = s:byte(j)
    if b == END then break end
    if b >= 0xC2 then
      local ch = TWO[(b << 8) | (s:byte(j + 1) or 0)]
      if ch then t[#t + 1] = ch
      elseif b == 0xC2 then cache[i] = false; return nil end   -- a letter code that isn't known (some German words): better no name than half of one
      j = j + 2
    else
      t[#t + 1] = CH[b] or ""
      j = j + 1
    end
  end
  local r = table.concat(t):gsub("^%s+", ""):gsub("%s+$", "")
  cache[i] = r
  return r
end

-- true only on the Europe ROM and only when the table really is where it should be
M.ok = (mem.read(0x080000AC, 4) == "BZ6P") and raw(0x07B7) == "Dagger"

-- the language the player chose in the game: 0 en, 1 de, 2 fr, 3 it, 4 es
function M.lang()
  local l = mem.u8(LANG)
  if l > 4 then return 0 end
  return l
end

-- entry n of a group whose English strings start at string number [first]: the same entry in the game's language
function M.at(first, n)
  if not M.ok then return nil end
  local r = raw(n * 5 + first + M.lang())
  if r == "" then return nil end
  return r
end

return M
