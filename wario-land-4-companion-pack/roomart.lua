-- Wario Land 4 Companion Pack 0.8.1: rooms drawn from the player's ROM (US rev 0), for the Stage overview, room
-- previews and the map when the live view isn't available. Nothing is shipped: each room is read from its room
-- header, layers (RLE packed), the tileset's map16 blocks, tiles and palette, then drawn with one gfx.tilemap layer.
-- The front, main and back layers are merged cell by cell (an empty cell shows the layer behind it). Animated
-- tiles (water, lava, flashing walls) show their first frame. The work is spread over updates: image() returns nil until it's ready.
local ROOMS = pack.require("rooms_rom")   -- room key -> room header address
local M = {}

local TILESETS = 0x083F2298               -- 36 bytes per tileset: tiles, size, palette, ..., map16 at +20
local ANIM_IDS = 0x083F8098               -- 16 animated tile groups per tileset (u16 each, switch off)
local ANIM_GROUPS = 0x083F7828            -- 8 bytes per group: type, speed, frames, -, tile data (4 tiles a frame)
local FIRST_TILE = 0x41                   -- tileset tiles sit at BG tile 0x41; 0x00-0x40 are animated tiles
local CELLS_PER_CALL = 900                -- map16 cells expanded per update (about 60k instructions)
local ZERO = string.rep("\0", 32)

local function u32(a) return mem.u16(a) + 65536 * mem.u16(a + 2) end

local tilesets = {}
local function tileset(ts)
  local t = tilesets[ts]
  if t ~= nil then return t or nil end
  local e = TILESETS + ts * 36
  local fg, len, pal, map16 = u32(e), u32(e + 4), u32(e + 8), u32(e + 20)
  if fg < 0x08000000 or pal < 0x08000000 or map16 < 0x08000000 or len <= 0 or len > 0xC000 then
    tilesets[ts] = false
    return nil
  end
  local raw = mem.read(fg, math.min(len, 65536 - FIRST_TILE * 32))
  -- the tiles as the game lays them out: 16 animated groups of 4 tiles (first frame), an empty tile, the tileset's
  local anim = {}
  for g = 0, 15 do
    local id = mem.u16(ANIM_IDS + ts * 32 + g * 2)
    local data = id ~= 0 and u32(ANIM_GROUPS + id * 8 + 4) or 0
    anim[g + 1] = data >= 0x08000000 and mem.read(data, 128) or string.rep(ZERO, 4)
  end
  local all = table.concat(anim) .. ZERO .. raw
  local blank = {}
  for k = 0, #all // 32 - 1 do
    if all:sub(k * 32 + 1, k * 32 + 32) == ZERO then blank[k] = true end
  end
  t = { tiles = all, pal = pal, meta = mem.read(map16, 1024 * 8), blank = blank, blankTile = FIRST_TILE - 1,
        count = #all // 32 }
  tilesets[ts] = t
  return t
end

-- layer data: width, height, then the low bytes and the high bytes, each RLE packed (8- or 16-bit run lengths)
local function rle(addr)
  local w, h = mem.u8(addr), mem.u8(addr + 1)
  local n = w * h
  if n == 0 or n > 65536 then return nil end
  local src = mem.read(addr + 2, math.min(65536, n * 4 + 64))
  local p = 1
  local planes = {}
  for plane = 1, 2 do
    local out, d = {}, 1
    local mode = src:byte(p); p = p + 1
    while true do
      local ctrl, run, fill
      if mode == 1 then
        ctrl = src:byte(p); p = p + 1
        if not ctrl or ctrl == 0 then break end
        run, fill = ctrl & 0x7F, ctrl & 0x80 ~= 0
      else
        local a, b = src:byte(p, p + 1); p = p + 2
        if not a then break end
        ctrl = a * 256 + b
        if ctrl == 0 then break end
        run, fill = ctrl & 0x7FFF, ctrl & 0x8000 ~= 0
      end
      if fill then
        local v = src:byte(p); p = p + 1
        for j = 0, run - 1 do out[d + j] = v end
      else
        for j = 0, run - 1 do out[d + j] = src:byte(p + j) end
        p = p + run
      end
      d = d + run
      if d > n + 1 then return nil end
    end
    planes[plane] = out
  end
  local lo, hi = planes[1], planes[2]
  local cells = {}
  for i = 1, n do cells[i] = (lo[i] or 0) + 256 * (hi[i] or 0) end
  return w, h, cells
end

local jobs = {}

local function step(key, job)
  if job.stage == 1 then
    local hdr = ROOMS[key]
    if not hdr then return false end
    local ts = mem.u8(hdr)
    job.ts = tileset(ts)
    if not job.ts then return false end
    if mem.u8(hdr + 2) ~= 0x10 then return false end
    job.l1 = u32(hdr + 12)
    job.l2 = mem.u8(hdr + 3) == 0x10 and u32(hdr + 16) or nil
    job.l0 = mem.u8(hdr + 1) == 0x10 and u32(hdr + 8) or nil
    job.stage = 2
  elseif job.stage == 2 then
    job.w, job.h, job.c1 = rle(job.l1)
    if not job.w or job.w > 128 or job.h > 255 then return false end
    if not (job.l2 or job.l0) then job.rows, job.my = {}, 0 end   -- one map row holds at most 256 cells
    job.stage = (job.l2 or job.l0) and 3 or 4
  elseif job.stage == 3 then
    if job.l2 then
      local w, h, c = rle(job.l2)
      if w == job.w and h == job.h then job.c2 = c end
    end
    if job.l0 then
      local w0, h0, c0 = rle(job.l0)
      if w0 == job.w and h0 == job.h then
        -- a front layer that covers most of the room is an overlay the game blends in (water tint, fog): skip it
        local used = 0
        for k = 1, #c0 do if c0[k] ~= 0 then used = used + 1 end end
        if used * 2 < #c0 then job.c0 = c0 end
      end
    end
    job.stage = 4
    job.rows, job.my = {}, 0
  elseif job.stage == 4 then
    job.rows = job.rows or {}
    job.my = job.my or 0
    local ts, meta, blank, bt = job.ts, job.ts.meta, job.ts.blank, job.ts.blankTile
    local w, h, c1, c2 = job.w, job.h, job.c1, job.c2
    local layersOf = { job.c0, c1, c2 }
    local fmt = "<" .. string.rep("I2", 2 * w)
    local budget = CELLS_PER_CALL
    local limit = ts.count
    while job.my < h and budget > 0 do
      local my = job.my
      local top, bot = {}, {}
      for mx = 0, w - 1 do
        local i = my * w + mx + 1
        for q = 0, 3 do
          local e = bt
          for l = 1, 3 do                         -- front first: the first non-empty cell wins
            local cl = layersOf[l]
            if cl then
              local v = string.unpack("<I2", meta, (cl[i] & 0x3FF) * 8 + q * 2 + 1)
              local t = v & 0x3FF
              if t < limit and not blank[t] then e = v; break end
            end
          end
          local col = mx * 2 + (q & 1) + 1
          if q < 2 then top[col] = e else bot[col] = e end
        end
      end
      -- by row number, so a row cut short by the time limit is simply done again next update
      job.rows[my * 2 + 1] = string.pack(fmt, table.unpack(top))
      job.rows[my * 2 + 2] = string.pack(fmt, table.unpack(bot))
      job.my = my + 1
      budget = budget - w
    end
    if job.my < h then return nil end
    job.map = table.concat(job.rows)
    job.rows, job.c0, job.c1, job.c2 = nil, nil, nil, nil
    job.stage = 5
  end
  return nil
end

local built, specs = {}, {}
local order, KEEP = {}, 24                -- rooms kept: the 24 most recently drawn (memory is 16 MB for the script)
local workLeft = 1
-- call once per update: only one room is put together per update
function M.tick() workLeft = 1 end

-- room key ("m1-0-00") -> gfx image key, at most maxW x maxH px; nil while it's being put together, false if this
-- room can't be drawn here (unknown, too wide, or an old app)
function M.image(key, maxW, maxH)
  local b = built[key]
  if b == false then return false end
  if not b then
    if workLeft <= 0 then return nil end
    workLeft = workLeft - 1
    local job = jobs[key]
    if not job then job = { stage = 1 }; jobs[key] = job end
    local steps = 0
    while job.stage < 5 and steps < 3 do
      local r = step(key, job)
      if r == false then built[key] = false; jobs[key] = nil; return false end
      steps = steps + 1
      if job.stage == 4 and job.my and job.my > 0 and job.my < job.h then break end
    end
    if job.stage < 5 then return nil end
    b = { w = job.w, h = job.h, map = job.map, ts = job.ts }
    built[key] = b
    jobs[key] = nil
    order[#order + 1] = key
    if #order > KEEP then
      local old = table.remove(order, 1)
      built[old] = nil
      for id in pairs(specs) do if id:sub(1, #old + 1) == old .. "@" then specs[id] = nil end end
    end
  end
  local id = key .. "@" .. maxW .. "x" .. maxH
  local spec = specs[id]
  if spec == false then return false end
  if not spec then
    local W, H = b.w * 16, b.h * 16
    local scale = 1
    while scale < 8 and (W / scale > maxW or H / scale > maxH) do scale = scale + 1 end
    spec = { width = W, height = H, scale = scale, palette = b.ts.pal,
             layers = { { tiles = b.ts.tiles, map = b.map, stride = b.w * 2, opaque = false } } }
    specs[id] = spec
  end
  local ok, k = pcall(gfx.tilemap, spec)
  if not ok then
    if type(k) == "string" and (k:find("exceeded", 1, true) or k:find("memory", 1, true)) then error(k, 0) end
    specs[id] = false
    return false
  end
  return k
end

return M
