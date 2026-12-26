-- Item, Djinn, class and description text from the cartridge's context-dependent Huffman text bank.
-- Format reference: https://github.com/Penrim/Project-Golden-Singularity/blob/main/tools/gstext.py
local profiles = {
  -- firstPsy: message of Psynergy id 0 ("Nothing"), the names follow in id order. psyTable: the ability table, one
  -- psyStride-byte entry per id, PP cost in byte 1 (both read off the ROMs 2026-12-12, checked against the games' own
  -- Psynergy screens).
  AGSE = { blocks = 0x080736B8, firstItem = 387, maxItem = 0x10C, firstDjinn = 1119,
           firstPsy = 819, psyTable = 0x0807EE60, psyStride = 16,
           itemDesc = 118, psyDesc = 1338, djinnDesc = 1638, classBase = 1857 },
  AGFE = { blocks = 0x080A9F54, firstItem = 608, maxItem = 0x1CB, firstDjinn = 1747,
           firstPsy = 1447, psyTable = 0x080B7C1C, psyStride = 12,
           itemDesc = 147, psyDesc = 2181, djinnDesc = 2481, classBase = 2915 },
}
local MAX_PSY = 238

local rom = profiles[mem.read(0x080000AC, 4)]
local function romAddress(addr)
  return addr >= 0x08000000 and addr < 0x0A000000
end

local forest, offsets
if rom then
  local first = mem.u32(rom.blocks)
  if romAddress(first - 8) and first % 4 == 0 then
    forest, offsets = mem.u32(first - 8), mem.u32(first - 4)
  end
  if not forest or not romAddress(forest) or not romAddress(offsets + 511) or offsets <= forest then
    rom = nil
  end
end

local trees, labels, banks = {}, {}, {}
local function treeFor(previous)
  if trees[previous] then return trees[previous] end
  local addr = forest + mem.u16(offsets + previous * 2)
  if addr < forest or addr >= offsets then return nil end

  local shape = mem.read(addr, math.min(64, offsets - addr))
  local nodes, pending, leaves = {}, 1, 0
  -- In preorder a node is 0 and a leaf is 1. Leaf values are packed backwards
  -- immediately before the tree. A branch only needs the index of its right child.
  local branches = {}
  for i = 0, #shape * 8 - 1 do
    local index = i + 1
    if shape:byte(i // 8 + 1) & (1 << (i % 8)) == 0 then
      branches[#branches + 1] = index
      pending = pending + 1
    else
      leaves = leaves + 1
      local p = addr - 3 * ((leaves + 1) // 2)
      if p < forest then return nil end
      local value = mem.u8(p) | (mem.u8(p + 1) << 8) | (mem.u8(p + 2) << 16)
      nodes[index] = (value >> ((leaves % 2) * 12)) & 0xFFF
      pending = pending - 1
      while #branches > 0 do
        local branch = branches[#branches]
        if not nodes[branch] then
          nodes[branch] = -(index + 1)
          break
        end
        branches[#branches] = nil
      end
      if pending == 0 then
        trees[previous] = nodes
        return nodes
      end
    end
  end
end

local function messageLocation(id)
  local block, entry = id // 256, id % 256
  local bank = banks[block]
  if not bank then
    local start, lengths = mem.u32(rom.blocks + block * 8), mem.u32(rom.blocks + block * 8 + 4)
    if not romAddress(start) or not romAddress(lengths) or start >= lengths then return nil end
    bank = { pos = start, lengths = lengths, read = 0, entries = {} }
    banks[block] = bank
  end
  while bank.read <= entry do
    local size, byte = 0, 255
    while byte == 255 and size <= 1020 do
      byte = mem.u8(bank.lengths)
      bank.lengths = bank.lengths + 1
      size = size + byte
    end
    bank.entries[bank.read] = { bank.pos, size }
    bank.pos = bank.pos + size
    bank.read = bank.read + 1
  end
  return table.unpack(bank.entries[entry])
end

local function label(id)
  if not rom then return nil end
  if labels[id] ~= nil then return labels[id] or nil end
  labels[id] = false
  local addr, size = messageLocation(id)
  if not addr or size == 0 or size > 128 or not romAddress(addr + size - 1) then return nil end
  local data = mem.read(addr, size)
  local bit, previous, chars = 0, 0, {}
  for _ = 1, 64 do
    local nodes = treeFor(previous)
    if not nodes then return nil end
    local node = 1
    while nodes[node] < 0 do
      local byte = data:byte(bit // 8 + 1)
      if not byte then return nil end
      node = byte & (1 << (bit % 8)) ~= 0 and -nodes[node] or node + 1
      bit = bit + 1
    end
    previous = nodes[node]
    if previous == 0 then
      local name = table.concat(chars)
      if name ~= "" and not name:match("^%?+$") then labels[id] = name end
      return labels[id] or nil
    end
    if previous > 255 then return nil end
    if previous == 0x1D then
      -- The following byte is a colour/style operand, not part of the label.
      chars.skip = true
    elseif chars.skip then
      chars.skip = false
    elseif previous >= 32 and previous < 127 then
      chars[#chars + 1] = string.char(previous)
    end
  end
end

return {
  hasBank = rom ~= nil,
  -- the one-line descriptions the game shows under its lists, and the class name of a class id
  itemDescription = function(id)
    if rom and id >= 1 and id <= rom.maxItem then return label(rom.itemDesc + id - 1) end
  end,
  psyDescription = function(id)
    if rom and id >= 3 and id <= MAX_PSY then return label(rom.psyDesc + id) end
  end,
  djinnDescription = function(element, i)
    if rom then return label(rom.djinnDesc + (element - 1) * 20 + i - 1) end
  end,
  class = function(id)
    if rom and id > 0 and id < 256 then return label(rom.classBase + id) end
  end,
  item = function(id)
    if rom and id <= rom.maxItem then return label(rom.firstItem + id - 1) end
  end,
  -- name and PP cost of a Psynergy id (nil when the ROM has no name for it)
  psynergy = function(id)
    if not rom or id < 3 or id > MAX_PSY then return nil end
    local name = label(rom.firstPsy + id)
    if not name then return nil end
    local pp = rom.psyTable + id * rom.psyStride + 1
    return name, romAddress(pp) and mem.u8(pp) or nil
  end,
  djinn = function(element, index)
    if rom then return label(rom.firstDjinn + (element - 1) * 20 + index - 1) end
  end,
}
