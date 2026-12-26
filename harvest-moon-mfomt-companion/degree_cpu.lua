-- Read-only Thumb evaluator for the BFGE Farm Degree routines. The simulated
-- stack is private to each call. No instruction can write to game memory.
local M = {}
local ROM = 0x08000000
local STACK = 0x01000000
local END = STACK + 0x800
local MASK = 0xFFFFFFFF
local MODEL_SIZE = 0x3530
local SCENE_SLOT = 0x0300040C
local SCENE_MODEL = 0x358
local opcodes = {}
local accessWidths = {4, 2, 1, 1, 4, 2, 1, 2}
local function signed(value, bits)
  local sign = 1 << (bits - 1)
  return (value ~ sign) - sign
end

function M.start(base, scene, model, entry)
  local r, stack = {}, {}
  for i = 0, 14 do r[i] = 0 end
  r[0], r[13], r[14] = END - 4, END - 4, 1
  local pc = ROM + entry
  local n, z, c, v = false, false, false, false
  local function flags(value)
    value = value & MASK
    n, z = value >= 0x80000000, value == 0
    return value
  end
  local function add(a, b, carry)
    local sum = a + b + carry
    local value = flags(sum)
    c = sum > MASK
    v = ((a ~ value) & (b ~ value)) >= 0x80000000
    return value
  end
  local function sub(a, b, borrow)
    local value = flags(a - b - borrow)
    c = a >= b + borrow
    v = ((a ~ b) & (a ~ value)) >= 0x80000000
    return value
  end
  local function shift(a, amount, kind)
    if amount == 0 then return flags(a) end
    if kind == 0 then
      c = amount <= 32 and (a >> (32 - amount) & 1) ~= 0
      return flags(amount < 32 and a << amount or 0)
    elseif kind == 1 then
      c = amount <= 32 and (a >> (amount - 1) & 1) ~= 0
      return flags(amount < 32 and a >> amount or 0)
    elseif kind == 2 then
      amount = math.min(32, amount)
      c = (a >> (amount - 1) & 1) ~= 0
      local mask = a >= 0x80000000 and (MASK << (32 - amount)) or 0
      return flags((a >> amount) | mask)
    end
    amount = amount & 31
    local value = flags(a >> amount | a << (32 - amount))
    c = value >= 0x80000000
    return value
  end
  local function read(address, width)
    if address >= STACK and address < END then
      if address == END - 4 and width == 4 then return base end
      local value = 0
      for i = 0, width - 1 do value = value | ((stack[address + i] or 0) << (8 * i)) end
      return value
    elseif address >= base and address + width <= base + MODEL_SIZE then
      return (string.unpack("<I" .. width, model, address - base + 1))
    elseif address == SCENE_SLOT and width == 4 then
      return scene
    elseif address == scene + SCENE_MODEL and width == 4 then
      return base
    elseif address >= ROM and address + width <= 0x09000000 then
      if width == 4 then return mem.u32(address) end
      if width == 2 then return mem.u16(address) end
      return mem.u8(address)
    end
    error(string.format("Farm Degree read at %08X", address))
  end
  local function write(address, width, value)
    assert(address >= STACK and address + width <= END - 4, "Farm Degree write outside private stack")
    for i = 0, width - 1 do stack[address + i] = (value >> (8 * i)) & 255 end
  end
  local steps = 0
  return function(limit)
    for used = 1, limit do
      if pc == 0 then return r[0], used - 1 end
      steps = steps + 1
      assert(steps <= 50000, "Farm Degree routine exceeded its instruction limit")
      assert(pc >= ROM and pc < ROM + 0x100000, "Farm Degree unexpected branch")
      if pc == 0x080D8B02 or pc == 0x080D8AF0 then
        local a, b = r[0], r[1]
        if pc == 0x080D8AF0 then a, b = signed(a, 32), signed(b, 32) end
        local quotient = math.abs(a) // math.abs(b)
        if (a < 0) ~= (b < 0) then quotient = -quotient end
        r[0], r[1], pc = quotient & MASK, (a - quotient * b) & MASK, r[14] & ~1
      else
        local op = opcodes[pc]
        if not op then op = mem.u16(pc); opcodes[pc] = op end
        local nextPC = pc + 2
        local d, s, t = op & 7, (op >> 3) & 7, (op >> 6) & 7
        if op < 0x1800 then
          local kind, amount = op >> 11, (op >> 6) & 31
          r[d] = shift(r[s], kind ~= 0 and amount == 0 and 32 or amount, kind)
        elseif op < 0x2000 then
          local b = op & 0x400 ~= 0 and t or r[t]
          r[d] = op & 0x200 ~= 0 and sub(r[s], b, 0) or add(r[s], b, 0)
        elseif op < 0x4000 then
          local kind, a, b = (op >> 11) & 3, (op >> 8) & 7, op & 255
          if kind == 0 then r[a] = flags(b)
          elseif kind == 1 then sub(r[a], b, 0)
          elseif kind == 2 then r[a] = add(r[a], b, 0)
          else r[a] = sub(r[a], b, 0) end
        elseif op < 0x4400 then
          local kind, a, b = (op >> 6) & 15, r[d], r[s]
          if kind == 0 then r[d] = flags(a & b)
          elseif kind == 1 then r[d] = flags(a ~ b)
          elseif kind >= 2 and kind <= 4 then r[d] = shift(a, b & 255, kind - 2)
          elseif kind == 5 then r[d] = add(a, b, c and 1 or 0)
          elseif kind == 6 then r[d] = sub(a, b, c and 0 or 1)
          elseif kind == 7 then r[d] = shift(a, b & 255, 3)
          elseif kind == 8 then flags(a & b)
          elseif kind == 9 then r[d] = sub(0, b, 0)
          elseif kind == 10 then sub(a, b, 0)
          elseif kind == 11 then add(a, b, 0)
          elseif kind == 12 then r[d] = flags(a | b)
          elseif kind == 13 then r[d] = flags(a * b)
          elseif kind == 14 then r[d] = flags(a & ~b)
          else r[d] = flags(~b) end
        elseif op < 0x4800 then
          local kind, a, b = (op >> 8) & 3, d | ((op >> 4) & 8), (op >> 3) & 15
          r[15] = pc + 4
          if kind == 1 then sub(r[a], r[b], 0)
          elseif kind == 3 then
            assert(r[b] & 1 ~= 0 or r[b] == 0, "Farm Degree unexpected ARM call")
            nextPC = r[b] & ~1
          else
            local value = kind == 0 and (r[a] + r[b]) & MASK or r[b]
            if a == 15 then nextPC = value & ~1 else r[a] = value end
          end
        elseif op < 0x5000 then
          r[(op >> 8) & 7] = read(((pc + 4) & ~3) + (op & 255) * 4, 4)
        elseif op < 0x6000 then
          local kind, address = (op >> 9) & 7, r[s] + r[t]
          local width = accessWidths[kind + 1]
          if kind < 3 then write(address, width, r[d])
          else
            local value = read(address, width)
            r[d] = (kind == 3 or kind == 7) and signed(value, width * 8) & MASK or value
          end
        elseif op < 0x9000 then
          local width = op >= 0x8000 and 2 or (op & 0x1000 ~= 0 and 1 or 4)
          local address = r[s] + ((op >> 6) & 31) * width
          if op & 0x800 ~= 0 then r[d] = read(address, width) else write(address, width, r[d]) end
        elseif op < 0xA000 then
          local reg, address = (op >> 8) & 7, r[13] + (op & 255) * 4
          if op & 0x800 ~= 0 then r[reg] = read(address, 4) else write(address, 4, r[reg]) end
        elseif op < 0xB000 then
          r[(op >> 8) & 7] = (op & 0x800 ~= 0 and r[13] or ((pc + 4) & ~3)) + (op & 255) * 4
        elseif op & 0xFF00 == 0xB000 then
          r[13] = r[13] + (op & 127) * (op & 128 ~= 0 and -4 or 4)
        elseif op & 0xF600 == 0xB400 then
          if op & 0x800 == 0 then
            if op & 0x100 ~= 0 then r[13] = r[13] - 4; write(r[13], 4, r[14]) end
            for i = 7, 0, -1 do
              if op & (1 << i) ~= 0 then r[13] = r[13] - 4; write(r[13], 4, r[i]) end
            end
          else
            for i = 0, 7 do
              if op & (1 << i) ~= 0 then r[i] = read(r[13], 4); r[13] = r[13] + 4 end
            end
            if op & 0x100 ~= 0 then nextPC = read(r[13], 4) & ~1; r[13] = r[13] + 4 end
          end
        elseif op >= 0xC000 and op < 0xD000 then
          local reg, mask = (op >> 8) & 7, op & 255
          local address, load = r[reg], op & 0x800 ~= 0
          for i = 0, 7 do
            if mask & (1 << i) ~= 0 then
              if load then r[i] = read(address, 4) else write(address, 4, r[i]) end
              address = address + 4
            end
          end
          if not load or mask & (1 << reg) == 0 then r[reg] = address end
        elseif op >= 0xD000 and op < 0xDE00 then
          local conditions = {z, not z, c, not c, n, not n, v, not v, c and not z, not c or z,
            n == v, n ~= v, not z and n == v, z or n ~= v}
          if conditions[((op >> 8) & 15) + 1] then nextPC = pc + 4 + signed(op & 255, 8) * 2 end
        elseif op & 0xF800 == 0xE000 then
          nextPC = pc + 4 + signed(op & 0x7FF, 11) * 2
        elseif op & 0xF800 == 0xF000 then
          r[14] = pc + 4 + signed(op & 0x7FF, 11) * 4096
        elseif op & 0xF800 == 0xF800 then
          nextPC, r[14] = r[14] + (op & 0x7FF) * 2, (pc + 2) | 1
        else
          error(string.format("Farm Degree opcode %04X at %08X", op, pc))
        end
        pc = nextPC
      end
    end
    if pc == 0 then return r[0], limit end
    return nil, limit
  end
end
return M
