-- packlib.lua -- vendored runtime for packs built with skills/tools/packkit/packkit.py.
-- `packkit build PACK` copies this file from skills/tools/packkit/templates/packlib.lua and writes
-- gamedata.lua from PACK/gamedata.json. Do not edit the copy in a pack; edit the template and rebuild.
--
-- Sandbox-safe: no io/os/require; only mem, string, table, math, error/pcall/ipairs/pairs/tostring/type.

local lib = {}

local READERS = {
  u8 = function(a) return mem.u8(a) end,
  s8 = function(a) return mem.s8(a) end,
  u16 = function(a) return mem.u16(a) end,
  s16 = function(a) return mem.s16(a) end,
  u32 = function(a) return mem.u32(a) end,
  s32 = function(a) return mem.s32(a) end,
}
local WIDTHS = { u8 = 1, s8 = 1, u16 = 2, s16 = 2, u32 = 4, s32 = 4 }

local function readType(addr, kind)
  local f = READERS[kind]
  if not f then error("packlib: bad value type '" .. tostring(kind) .. "'", 3) end
  return f(addr)
end

local function codecTable(charsets, name)
  if name == nil or name == "ascii" then
    return { base = "ascii", term = { 0 } }
  end
  local c = charsets and charsets[name]
  if not c then error("packlib: unknown codec '" .. tostring(name) .. "'", 3) end
  return c
end

local function decodeAt(charsets, codec, addr, maxLen)
  local c = codecTable(charsets, codec)
  local map = c.map or {}
  local term = {}
  for _, t in ipairs(c.term or {}) do term[t] = true end
  local base = c.base or "none"
  local limit = maxLen or 64
  local out, n = {}, 0
  for i = 0, limit - 1 do
    local byte = mem.u8(addr + i)
    if term[byte] then break end
    local ch = map[byte]
    if ch == nil then
      if base == "ascii" and byte >= 0x20 and byte <= 0x7E then
        ch = string.char(byte)
      else
        ch = ""
      end
    end
    if ch ~= "" then
      n = n + 1
      out[n] = ch
    end
  end
  return table.concat(out)
end

local Build = {}
Build.__index = Build

function Build:_addr(name, seen)
  local f = self.spec.ram[name]
  if not f then error("packlib: unknown ram field '" .. tostring(name) .. "'", 3) end
  if f.addr ~= nil then return f.addr end
  seen = seen or {}
  if seen[name] then error("packlib: base cycle at ram field '" .. tostring(name) .. "'", 3) end
  seen[name] = true
  local bf = self.spec.ram[f.base]
  if not bf then error("packlib: ram field '" .. tostring(name) .. "' has unknown base '" .. tostring(f.base) .. "'", 3) end
  local baseValue = readType(self:_addr(f.base, seen), bf.type)
  return baseValue + (f.offset or 0)
end

-- Address of a RAM field (resolving `base` pointers). Useful for writes too.
function Build:addr(name)
  return self:_addr(name)
end

-- Declared read: a scalar for count 1 (or no count), a 1-based array when count > 1.
function Build:read(name)
  local f = self.spec.ram[name]
  if not f then error("packlib: unknown ram field '" .. tostring(name) .. "'", 3) end
  local addr = self:_addr(name)
  local width = WIDTHS[f.type]
  local stride = f.stride or width
  local count = f.count or 1
  if count == 1 then return readType(addr, f.type) end
  local out = {}
  for i = 0, count - 1 do
    out[i + 1] = readType(addr + i * stride, f.type)
  end
  return out
end

-- Alias for read(): G:ram("hp") reads the field as declared in gamedata.json.
function Build:ram(name)
  return self:read(name)
end

-- Always returns a 1-based array, even for a single-value field.
function Build:array(name)
  local f = self.spec.ram[name]
  if not f then error("packlib: unknown ram field '" .. tostring(name) .. "'", 3) end
  if (f.count or 1) == 1 then return { self:read(name) } end
  return self:read(name)
end

-- Element i (1-based) of a RAM array or ROM table.
function Build:at(name, i)
  local f = self.spec.ram[name]
  if f then
    local stride = f.stride or WIDTHS[f.type]
    return readType(self:_addr(name) + (i - 1) * stride, f.type)
  end
  local r = self.spec.rom[name]
  if r and r.kind == "table" then
    return readType(r.addr + (i - 1) * r.stride, r.type)
  elseif r and r.kind == "ptrs" then
    return self:ptr(name, i)
  end
  error("packlib: '" .. tostring(name) .. "' is not an array or table", 2)
end

local function typedReader(kind)
  return function(self, name)
    return readType(self:_addr(name), kind)
  end
end
Build.u8 = typedReader("u8")
Build.s8 = typedReader("s8")
Build.u16 = typedReader("u16")
Build.s16 = typedReader("s16")
Build.u32 = typedReader("u32")
Build.s32 = typedReader("s32")

-- ROM pointer table access ----------------------------------------------------

function Build:ptr(name, i)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "ptrs" then
    error("packlib: '" .. tostring(name) .. "' is not a pointer table", 2)
  end
  local at = r.table + (i - 1) * r.ptrStride
  local raw = readType(at, r.ptrSize == 2 and "u16" or "u32")
  if raw == 0 then return 0 end
  return r.ptrBase + raw + r.targetOffset
end

function Build:ptrs(name)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "ptrs" then
    error("packlib: '" .. tostring(name) .. "' is not a pointer table", 2)
  end
  local out = {}
  for i = 1, r.count do out[i] = self:ptr(name, i) end
  return out
end

function Build:string(name)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "string" then
    error("packlib: '" .. tostring(name) .. "' is not a string table", 2)
  end
  return decodeAt(self.charsets, r.codec, r.addr, r.max)
end

-- text("missions") returns the whole decoded pointer-table list;
-- text("missions", i) returns one entry; for a `string` table it returns the string.
function Build:text(name, i)
  local r = self.spec.rom[name]
  if not r then error("packlib: unknown rom table '" .. tostring(name) .. "'", 2) end
  if r.kind == "string" then return decodeAt(self.charsets, r.codec, r.addr, r.max) end
  if r.kind == "ptrs" then
    if i ~= nil then
      local p = self:ptr(name, i)
      if p == 0 then return "" end
      return decodeAt(self.charsets, r.codec, p, r.max)
    end
    local out = {}
    for k = 1, r.count do
      local p = self:ptr(name, k)
      out[k] = p == 0 and "" or decodeAt(self.charsets, r.codec, p, r.max)
    end
    return out
  end
  error("packlib: '" .. tostring(name) .. "' has no text (kind " .. tostring(r.kind) .. ")", 2)
end

function Build:texts(name)
  return self:text(name)
end

function Build:table(name)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "table" then
    error("packlib: '" .. tostring(name) .. "' is not a numeric table", 2)
  end
  local out = {}
  for i = 1, r.count do out[i] = readType(r.addr + (i - 1) * r.stride, r.type) end
  return out
end

function Build:record(name, i)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "records" then
    error("packlib: '" .. tostring(name) .. "' is not a record table", 2)
  end
  local base = r.addr + (i - 1) * r.size
  local out = {}
  for field, f in pairs(r.fields) do
    out[field] = readType(base + f.offset, f.type)
  end
  return out
end

function Build:records(name)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "records" then
    error("packlib: '" .. tostring(name) .. "' is not a record table", 2)
  end
  local out = {}
  for i = 1, r.count do out[i] = self:record(name, i) end
  return out
end

function Build:bytes(name)
  local r = self.spec.rom[name]
  if not r or r.kind ~= "bytes" then
    error("packlib: '" .. tostring(name) .. "' is not a bytes block", 2)
  end
  return mem.read(r.addr, r.len)
end

-- Generated probe checks: byte/text signatures that a ROM must have to use this build.
function Build:probe()
  local checks = self.spec.probe or {}
  for i, c in ipairs(checks) do
    if c.bytes ~= nil then
      if mem.read(c.addr, #c.bytes) ~= c.bytes then
        return false, "Unsupported ROM: signature check " .. i .. " failed."
      end
    elseif c.text ~= nil then
      if mem.read(c.addr, #c.text) ~= c.text then
        return false, "Unsupported ROM: signature check " .. i .. " failed."
      end
    end
  end
  return true
end

-- Data object -----------------------------------------------------------------

local Data = {}
Data.__index = Data

local function matches(build, game)
  local codes = build.gameCode or {}
  if #codes > 0 then
    local hit = false
    for _, code in ipairs(codes) do
      if code == game.code then hit = true break end
    end
    if not hit then return false end
  end
  local versions = build.version or {}
  if #versions > 0 then
    local hit = false
    for _, v in ipairs(versions) do
      if v == game.version then hit = true break end
    end
    if not hit then return false end
  end
  local crcs = build.crc32 or {}
  if #crcs > 0 then
    local hit = false
    local crc = game.crc32
    for _, c in ipairs(crcs) do
      if c == crc then hit = true break end
    end
    if not hit then return false end
  end
  return true
end

function lib.new(spec)
  local data = setmetatable({ spec = spec, builds = spec.builds or {}, charsets = spec.charsets or {} }, Data)
  return data
end

-- Bound build object for the running ROM, or nil when no build matches.
-- With manifest formatVersion 5, game.variant (from match.variants) picks the build id directly.
function Data:forGame(game)
  if not game then return nil end
  local chosen
  if game.variant ~= nil then
    for _, b in ipairs(self.builds) do
      if b.id == game.variant then chosen = b break end
    end
  else
    for _, b in ipairs(self.builds) do
      if matches(b, game) then chosen = b break end
    end
  end
  if not chosen then return nil end
  local obj = setmetatable({ spec = chosen, charsets = self.charsets }, Build)
  obj.id = chosen.id
  return obj
end

function Data:unsupported(game)
  if not game then return "No game is loaded." end
  return "This pack has no data for " .. tostring(game.code) .. " v" .. tostring(game.version) .. " yet."
end

return lib
