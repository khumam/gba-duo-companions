-- Decoder for the three unfiltered Huffman/LZ formats in the native Farm Map
-- archives. The stream uses little-endian words, with bits read high to low.
local function reader(data)
  local pos, word, available = 5, 0, 0
  return function(n)
    if available >= n then
      available = available - n
      return (word >> available) & ((1 << n) - 1)
    end
    local prefix = word & ((1 << available) - 1)
    n = n - available
    word, pos = string.unpack("<I4", data, pos)
    available = 32 - n
    return (prefix << n) | (word >> available)
  end
end

local function huffman(read, width)
  -- Canonical Huffman codes, prefixed with a 1 to distinguish their lengths.
  local symbols, code = {}, 1
  for _ = 1, width * 2 do
    code = code << 1
    local count = read(width)
    for _ = 1, count do
      symbols[code] = read(width)
      code = code + 1
    end
  end
  local function symbol()
    local path = 1
    for _ = 1, width * 2 do
      path = (path << 1) | read(1)
      local value = symbols[path]
      if value then return value end
    end
    error("Invalid Farm Map Huffman code")
  end
  if width == 8 then return symbol end
  return function() return (symbol() << 4) | symbol() end
end

local function variableLength(read, width)
  local value = 0
  for _ = 1, 10 do
    local part = read(width)
    value = (value << (width - 1)) | (part >> 1)
    if (part & 1) == 0 then return value end
  end
  error("Invalid Farm Map run length")
end

local chars = {}
for byte = 0, 255 do chars[byte] = string.char(byte) end

return function(address, packedSize, size)
  local data = mem.read(address, packedSize)
  assert(string.unpack("<I4", data) == (size << 8) | 0x70, "Invalid Farm Map archive")
  local read = reader(data)
  local control = read(8)
  assert(control == 0x0B or control == 0x12 or control == 0x13, "Unsupported Farm Map archive")
  local literal = huffman(read, control == 0x0B and 4 or 8)
  local paired = (control & 7) == 3
  local indexBits, lengthBits, minCopy, unit = 3, 4, 3, 1
  if paired then indexBits, lengthBits, minCopy, unit = 2, 3, 2, 2 end
  local extended = (1 << indexBits) - 1
  local starts, widths, nextStart = {}, {}, 1
  for id = 0, extended - 1 do
    starts[id], widths[id] = nextStart, read(4) + 1
    nextStart = nextStart + (1 << widths[id])
  end

  local out, written = {}, 0
  while written < size do
    local count, distance = 1, 0
    if read(1) ~= 0 then
      local id = read(indexBits)
      local long = 0
      if id == extended then
        long = variableLength(read, lengthBits)
        if read(1) ~= 0 then
          id = read(indexBits)
          assert(id < extended, "Invalid Farm Map backreference")
        else
          count = long + 1
        end
      end
      if id ~= extended then
        distance = (starts[id] + read(widths[id])) * unit
        count = (long << lengthBits) + read(lengthBits) + minCopy
      end
    end
    local stop = written + count * unit
    assert(stop <= size and distance <= written, "Farm Map archive exceeds its output")
    if distance > 0 then
      for i = written + 1, stop do out[i] = out[i - distance] end
    else
      for i = written + 1, stop do out[i] = chars[literal()] end
    end
    written = stop
  end
  return table.concat(out)
end
