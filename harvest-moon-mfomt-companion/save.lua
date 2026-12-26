-- Native GameStateSaveImage and heap layout for BFGE (USA).
local S = {
  farm = 0x14,
  coop = 0x420,
  barn = 0x600,
  shipping = 0x58,
  wallet = 0x1AB8,
  farmer = 0x1BE8,
  dog = 0x1C80,
  fishing = 0x2CBC,
}

local HEAP_START = 0x02001F10
local HEAP_END = 0x02040000
local HEADER_SIZE = 0x10
local SAVE_SIZE = 0x3530
local SCENE_SLOT = 0x0300040C
local SCENE_VTABLE = 0x080EE138
local SCENE_MODEL = 0x358

-- The naming screens use ASCII and special keyboard symbols.
local symbols = {
  [0xA2] = "「", [0xA3] = "」", [0xA5] = "·",
  [0xB1] = "♀", [0xB2] = "♂", [0xB3] = "♪", [0xB4] = "♡", [0xB6] = "☆", [0xB7] = "★",
  [0x8140] = " ", [0x8144] = ".", [0x8145] = "·", [0x8146] = ":", [0x8148] = "?", [0x8149] = "!",
  [0x8160] = "~", [0x8166] = "'", [0x8169] = "(", [0x816A] = ")", [0x8171] = "「", [0x8172] = "」",
  [0x817B] = "+", [0x817C] = "-", [0x817E] = "×", [0x815E] = "/", [0x8183] = "<", [0x8184] = ">",
  [0x818B] = "°", [0x8189] = "♂", [0x818A] = "♀", [0x8193] = "%", [0x8195] = "&", [0x8196] = "*",
  [0x8199] = "☆", [0x819A] = "★", [0x819B] = "○", [0x81CD] = "♡", [0x81F4] = "♪",
}

function S.name(address, size)
  local raw = mem.read(address, size):match("^[^%z\r]+")
  if not raw then return end
  local decoded, i = {}, 1
  while i <= #raw do
    local letter = raw:byte(i)
    if (letter == 0x81 or letter == 0x82) and i < #raw then
      i = i + 1
      letter = (letter << 8) | raw:byte(i)
    end
    local glyph = symbols[letter]
    if letter >= 0x20 and letter <= 0x7E then glyph = string.char(letter)
    elseif letter >= 0x824F and letter <= 0x8258 then glyph = string.char(letter - 0x824F + 0x30)
    elseif letter >= 0x8260 and letter <= 0x8279 then glyph = string.char(letter - 0x8260 + 0x41)
    elseif letter >= 0x8281 and letter <= 0x829A then glyph = string.char(letter - 0x8281 + 0x61) end
    if not glyph then return end
    decoded[#decoded + 1] = glyph
    i = i + 1
  end
  return table.concat(decoded)
end

local function checkSave(header, size, used)
  if used ~= 1 or size < SAVE_SIZE or size >= SAVE_SIZE + HEADER_SIZE * 2 then return end
  local base = header + HEADER_SIZE
  local farm = S.name(base + S.farm, 13)
  local player = S.name(base + S.farmer, 13)
  local gold = mem.u32(base + S.wallet)
  local items = mem.u32(base + S.farmer + 0x60)
  local tools = mem.u32(base + S.farmer + 0x84)
  local day = (mem.u8(base + 0x11) >> 2) & 31
  if farm and player and day < 30 and gold <= 99999999
      and (items == 2 or items == 4 or items == 8) and items == tools then
    return base, farm, player, gold
  end
end

local function heapHeader(address)
  return string.unpack("<I4I4I4I4", mem.read(address, HEADER_SIZE))
end

function S.blocks()
  local address, previous = HEAP_START, 0
  return function()
    if address == 0 or address > HEAP_END - HEADER_SIZE then return end
    local size, used, prev, nextBlock = heapHeader(address)
    if prev ~= previous or used > 1 or size % 4 ~= 0 or size > HEAP_END - address - HEADER_SIZE then return end
    if nextBlock ~= 0 and nextBlock ~= address + HEADER_SIZE + size then return end
    previous, address = address, nextBlock
    return previous, size, used
  end
end

function S.active()
  local scene = mem.u32(SCENE_SLOT)
  if scene < HEAP_START or scene > HEAP_END - SCENE_MODEL - 4 or scene % 4 ~= 0
      or mem.u32(scene) ~= SCENE_VTABLE then return end
  local base = mem.u32(scene + SCENE_MODEL)
  if base < HEAP_START + HEADER_SIZE or base > HEAP_END - SAVE_SIZE or base % 4 ~= 0 then return end
  local header = base - HEADER_SIZE
  return checkSave(header, heapHeader(header))
end

function S.affection(actor)
  return (mem.u32(actor + 0x18) >> 13) & 0xFF
end

local function signed16(value)
  return value < 0x8000 and value or value - 0x10000
end

function S.location(address)
  local packed = string.unpack("<I6", mem.read(address, 6))
  return packed & 0x3FF, signed16((packed >> 10) & 0xFFFF), signed16((packed >> 26) & 0xFFFF)
end

function S.horse(base)
  if (mem.u32(base + 0x24) & 0x400) ~= 0 then return base + 0x28 end
end

local housing = { coop = { S.coop, 0x18, 0x30, 4 }, barn = { S.barn, 0x2C, 0x3C, 8 } }

function S.capacity(base, kind)
  local h = housing[kind]
  return h[4] * (1 + (mem.u8(base + h[1]) & 1))
end

function S.animal(base, kind, index)
  local h = housing[kind]
  if not h or not index or index ~= math.floor(index) or index < 0 or index >= S.capacity(base, kind) then return end
  local slot = base + h[1] + h[2] + index * h[3]
  local flags = mem.u8(slot)
  if (flags & 1) == 0 then return end
  local species = kind == "coop" and "Chicken" or ((flags & 2) ~= 0 and "Cow" or "Sheep")
  return slot + 4, species
end

return S
