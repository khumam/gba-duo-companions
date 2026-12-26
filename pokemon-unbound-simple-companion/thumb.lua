-- Runs one of the game's own Thumb routines on a copy of memory: reads come from the console, writes stay here.
-- Used where the hack has a long list of special cases it is better not to copy (the player's place on the map).

local STOP, STACK, M32 = 0x0FFFFFF0, 0x0F000400, 0xFFFFFFFF

-- entry: address of the routine; over: { [address] = byte }, filled with what it writes. Returns r0, or nil if the
-- routine does something this does not know.
return function(entry, over)
  local r = { [0] = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, STACK, STOP + 1, 0 }
  local N, Z, C, V = false, false, false, false
  local pc = entry & ~1

  -- 0x0E000000 up is scratch space of the caller's own: zero until written
  local function u8(a) return over[a] or a >= 0x0E000000 and 0 or mem.u8(a) end
  local function load(a, len)
    if len == 1 then return u8(a) end
    a = a & ~(len - 1)
    local patched = a >= 0x0E000000
    for i = 0, len - 1 do patched = patched or over[a + i] ~= nil end
    if not patched then
      if len == 2 then return mem.u16(a) end
      return mem.u32(a)
    end
    local out = 0
    for i = len - 1, 0, -1 do out = out << 8 | u8(a + i) end
    return out
  end
  local function store(a, value, len)
    a = a & ~(len - 1)
    for i = 0, len - 1 do over[a + i] = value >> i * 8 & 0xFF end
  end
  local function signed(value, bits)
    local top = 1 << bits - 1
    return ((value & (top * 2 - 1)) ~ top) - top
  end

  local function nz(res) N, Z = res >= 0x80000000, res == 0 end
  local function add(a, b, carry)
    local sum = a + b + carry
    local res = sum & M32
    C, V = sum > M32, (~(a ~ b) & (a ~ res) & 0x80000000) ~= 0
    nz(res)
    return res
  end
  local function sub(a, b, carry) return add(a, ~b & M32, carry) end
  local function shift(kind, value, by)
    if by == 0 then nz(value); return value end
    local res
    if kind == 0 then -- lsl
      res = by < 32 and value << by & M32 or 0
      C = by <= 32 and (value >> (32 - by) & 1) == 1
    elseif kind == 1 then -- lsr
      res = by < 32 and value >> by or 0
      C = by <= 32 and (value >> (by - 1) & 1) == 1
    else -- asr
      local s = signed(value, 32)
      by = math.min(by, 32)
      res = (s // (1 << by)) & M32
      C = ((s // (1 << by - 1)) & 1) == 1
    end
    nz(res)
    return res
  end
  local function passes(cond)
    if cond == 0 then return Z elseif cond == 1 then return not Z
    elseif cond == 2 then return C elseif cond == 3 then return not C
    elseif cond == 4 then return N elseif cond == 5 then return not N
    elseif cond == 6 then return V elseif cond == 7 then return not V
    elseif cond == 8 then return C and not Z elseif cond == 9 then return not C or Z
    elseif cond == 10 then return N == V elseif cond == 11 then return N ~= V
    elseif cond == 12 then return not Z and N == V elseif cond == 13 then return Z or N ~= V end
    return false
  end

  for _ = 1, 4000 do
    if pc == STOP then return r[0] end
    local h = mem.u16(pc)
    local nextpc = pc + 2
    local op = h >> 13
    local d, s = h & 7, h >> 3 & 7
    if op == 0 then
      local kind = h >> 11 & 3
      if kind < 3 then
        local by = h >> 6 & 31
        if by == 0 and kind > 0 then by = 32 end
        r[d] = shift(kind, r[s], by)
      else
        local b = (h >> 10 & 1) == 1 and (h >> 6 & 7) or r[h >> 6 & 7]
        if (h >> 9 & 1) == 1 then r[d] = sub(r[s], b, 1) else r[d] = add(r[s], b, 0) end
      end
    elseif op == 1 then
      local kind, rd, imm = h >> 11 & 3, h >> 8 & 7, h & 0xFF
      if kind == 0 then r[rd] = imm; nz(imm)
      elseif kind == 1 then sub(r[rd], imm, 1)
      elseif kind == 2 then r[rd] = add(r[rd], imm, 0)
      else r[rd] = sub(r[rd], imm, 1) end
    elseif h >> 10 == 0x10 then -- ALU
      local kind, a, b = h >> 6 & 15, r[d], r[s]
      local res
      if kind == 0 then res = a & b; nz(res)
      elseif kind == 1 then res = a ~ b; nz(res)
      elseif kind == 2 then res = shift(0, a, b & 0xFF)
      elseif kind == 3 then res = shift(1, a, b & 0xFF)
      elseif kind == 4 then res = shift(2, a, b & 0xFF)
      elseif kind == 5 then res = add(a, b, C and 1 or 0)
      elseif kind == 6 then res = sub(a, b, C and 1 or 0)
      elseif kind == 8 then nz(a & b)
      elseif kind == 9 then res = sub(0, b, 1)
      elseif kind == 10 then sub(a, b, 1)
      elseif kind == 11 then add(a, b, 0)
      elseif kind == 12 then res = a | b; nz(res)
      elseif kind == 13 then res = a * b & M32; nz(res)
      elseif kind == 14 then res = a & ~b & M32; nz(res)
      elseif kind == 15 then res = ~b & M32; nz(res)
      else return nil end
      if res then r[d] = res end
    elseif h >> 10 == 0x11 then -- high registers, bx
      local kind = h >> 8 & 3
      local rs, rd = h >> 3 & 15, d | (h >> 4 & 8)
      local b = rs == 15 and pc + 4 or r[rs]
      if kind == 3 then
        if b & 1 == 0 then return nil end
        nextpc = b & ~1
      elseif kind == 1 then
        sub(r[rd], b, 1)
      else
        local res = kind == 0 and (r[rd] + b) & M32 or b
        if rd == 15 then nextpc = res & ~1 else r[rd] = res end
      end
    elseif h >> 11 == 9 then -- ldr rd, [pc, #imm]
      r[h >> 8 & 7] = load(((pc + 4) & ~3) + (h & 0xFF) * 4, 4)
    elseif h >> 12 == 5 then -- register offset
      local kind, at = h >> 9 & 7, (r[s] + r[h >> 6 & 7]) & M32
      if kind == 0 then store(at, r[d], 4)
      elseif kind == 1 then store(at, r[d], 2)
      elseif kind == 2 then store(at, r[d], 1)
      elseif kind == 3 then r[d] = signed(load(at, 1), 8) & M32
      elseif kind == 4 then r[d] = load(at, 4)
      elseif kind == 5 then r[d] = load(at, 2)
      elseif kind == 6 then r[d] = load(at, 1)
      else r[d] = signed(load(at, 2), 16) & M32 end
    elseif op == 3 then -- word / byte with offset
      local len = (h >> 12 & 1) == 1 and 1 or 4
      local at = r[s] + (h >> 6 & 31) * len
      if (h >> 11 & 1) == 1 then r[d] = load(at, len) else store(at, r[d], len) end
    elseif h >> 12 == 8 then -- halfword with offset
      local at = r[s] + (h >> 6 & 31) * 2
      if (h >> 11 & 1) == 1 then r[d] = load(at, 2) else store(at, r[d], 2) end
    elseif h >> 12 == 9 then -- stack relative
      local rd, at = h >> 8 & 7, r[13] + (h & 0xFF) * 4
      if (h >> 11 & 1) == 1 then r[rd] = load(at, 4) else store(at, r[rd], 4) end
    elseif h >> 12 == 10 then -- add rd, pc/sp
      r[h >> 8 & 7] = ((h >> 11 & 1) == 1 and r[13] or (pc + 4) & ~3) + (h & 0xFF) * 4
    elseif h >> 8 == 0xB0 then
      r[13] = r[13] + ((h >> 7 & 1) == 1 and -1 or 1) * (h & 0x7F) * 4
    elseif h & 0xF600 == 0xB400 then -- push / pop
      local list, extra = h & 0xFF, h >> 8 & 1
      if (h >> 11 & 1) == 0 then
        local at = r[13]
        if extra == 1 then at = at - 4; store(at, r[14], 4) end
        for i = 7, 0, -1 do
          if list >> i & 1 == 1 then at = at - 4; store(at, r[i], 4) end
        end
        r[13] = at
      else
        local at = r[13]
        for i = 0, 7 do
          if list >> i & 1 == 1 then r[i] = load(at, 4); at = at + 4 end
        end
        if extra == 1 then nextpc = load(at, 4) & ~1; at = at + 4 end
        r[13] = at
      end
    elseif h >> 12 == 12 then -- ldmia / stmia
      local rb, list = h >> 8 & 7, h & 0xFF
      local at, loads = r[rb], (h >> 11 & 1) == 1
      for i = 0, 7 do
        if list >> i & 1 == 1 then
          if loads then r[i] = load(at, 4) else store(at, r[i], 4) end
          at = at + 4
        end
      end
      if not (loads and list >> rb & 1 == 1) then r[rb] = at end
    elseif h >> 12 == 13 then
      local cond = h >> 8 & 15
      if cond >= 14 then return nil end
      if passes(cond) then nextpc = pc + 4 + signed(h & 0xFF, 8) * 2 end
    elseif h >> 11 == 0x1C then
      nextpc = pc + 4 + signed(h & 0x7FF, 11) * 2
    elseif h >> 11 == 0x1E then -- bl, first half
      r[14] = (pc + 4 + signed(h & 0x7FF, 11) * 4096) & M32
    elseif h >> 11 == 0x1F then -- bl, second half
      nextpc = (r[14] + (h & 0x7FF) * 2) & ~1
      r[14] = (pc + 2) | 1
    else
      return nil
    end
    pc = nextpc
  end
  return nil
end
