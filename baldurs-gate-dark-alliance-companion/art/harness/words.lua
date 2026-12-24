local ROM = io.open(arg[1], "rb"):read("a")
local function byte(a) return a >= 0x08000000 and (ROM:byte(a - 0x08000000 + 1) or 0) or 0 end
mem = { u8 = byte }
function mem.u16(a) return byte(a) | byte(a + 1) << 8 end
function mem.u32(a) return mem.u16(a) | mem.u16(a + 2) << 16 end
function mem.read(a, n) local t = {} for i = 0, n - 1 do t[#t + 1] = string.char(byte(a + i)) end return table.concat(t) end
local src = io.open("main.lua"):read("a") .. [[
for cat = 1, 10 do for s = 1, 15 do for v = 0, 31 do
  local w = ((cat * 100 + s) << 5) | v
  local it = item(w)
  if it and it.kind ~= "GEM" then print(w, it.cat, it.name) end
end end end
]]
assert(load(src))()
