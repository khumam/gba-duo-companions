-- Replays a screen the game draws: the tilemaps and palettes are recorded (art/snap.py), the pixels are read from the
-- player's own ROM at run time (raw tiles or LZ77 blocks), so the pack ships no game art.
--
-- A scene is { pal, obj, bg = { [n] = { cb, prio, map } }, runs = { [cb] = { run... } }, sprites, oruns }.
-- A run is { vt = first VRAM tile, n = tiles, lz = block | raw = address, si = first tile in the block } or
-- { vt, n = 1, fill = byte } (a tile of one colour: also the place the game writes its own text).

local G = pack.require("gfx")

local S = {}

local blank = string.rep("\0", 32)

local function build(runs)
  local parts, pos = {}, 0
  for _, r in ipairs(runs) do
    if r.vt > pos then parts[#parts + 1] = string.rep("\0", (r.vt - pos) * 32); pos = r.vt end
    if r.fill then
      parts[#parts + 1] = string.rep(string.char(r.fill), 32)
      pos = pos + 1
    elseif r.pix then
      parts[#parts + 1] = r.pix
      pos = pos + 1
    elseif r.rows then
      for y = 0, 7 do
        local c = (r.rows >> (4 * y)) & 15
        parts[#parts + 1] = string.rep(string.char(c * 17), 4)
      end
      pos = pos + 1
    elseif r.lz then
      parts[#parts + 1] = G.lz(r.lz):sub(r.si * 32 + 1, (r.si + r.n) * 32)
      pos = pos + r.n
    else
      parts[#parts + 1] = G.rom(r.raw, r.n * 32)
      pos = pos + r.n
    end
  end
  return table.concat(parts)
end

-- The tiles of character base `cb`, one 32-byte string per tile number (a number the scene never uses is clear).
function S.tiles(scene, cb)
  scene.cache = scene.cache or {}
  local key = "t" .. cb
  local t = scene.cache[key]
  if not t then t = build(scene.runs[cb] or {}); scene.cache[key] = t end
  return t
end

-- The sprite tiles (tile n at byte n * 32).
function S.otiles(scene)
  scene.cache = scene.cache or {}
  local t = scene.cache.o
  if not t then t = build(scene.oruns or {}); scene.cache.o = t end
  return t
end

-- Backgrounds that carry something, back to front (a higher priority number is behind; of two equal, the higher BG).
function S.order(scene)
  local list = {}
  for n, bg in pairs(scene.bg) do list[#list + 1] = { n = n, prio = bg.prio } end
  table.sort(list, function(a, b)
    if a.prio ~= b.prio then return a.prio > b.prio end
    return a.n > b.n
  end)
  local out = {}
  for _, e in ipairs(list) do out[#out + 1] = e.n end
  return out
end

-- One background as a picture. `o` may replace the `map`, the `tiles` string, the `palette` or ask for `opaque`.
function S.layer(scene, n, o)
  local bg = scene.bg[n]
  if not bg then return "" end
  o = o or {}
  return gfx.tilemap{ tiles = o.tiles or S.tiles(scene, bg.cb), map = o.map or bg.map, palette = o.palette or scene.pal,
    stride = 32, width = 240, height = 160, opaque = o.opaque or false }
end

-- The 32-byte palette bank `b` of the backgrounds / the sprites.
function S.bank(scene, b) return scene.pal:sub(b * 32 + 1, b * 32 + 32) end
function S.obank(scene, b) return scene.obj:sub(b * 32 + 1, b * 32 + 32) end

-- Adds the scene's own (ROM-drawn) sprites to `obj`, in the order they were drawn back to front. `skip(sprite)` leaves
-- some out (the pack draws those itself).
function S.sprites(scene, obj, skip, dx, dy)
  local tiles = S.otiles(scene)
  local list = scene.sprites
  for i = #list, 1, -1 do
    local s = list[i]
    if not s.dyn and not (skip and skip(s)) then
      local n = (s.w // 8) * (s.h // 8)
      obj:add(tiles:sub(s.tile * 32 + 1, (s.tile + n) * 32), S.obank(scene, s.pal), s.x + (dx or 0), s.y + (dy or 0),
        s.w, s.h, s.hf == 1, s.vf == 1)
    end
  end
end

-- A map with the cells of `rect` ({ x, y, w, h } in tiles) copied from `from` over `map` (32 cells per row, 2 bytes each).
function S.patch(map, from, rect)
  local rows = {}
  for ty = 0, 19 do
    local at = ty * 64 + 1
    if ty >= rect[2] and ty < rect[2] + rect[4] then
      local a = at + rect[1] * 2
      rows[#rows + 1] = map:sub(at, a - 1) .. from:sub(a, a + rect[3] * 2 - 1) .. map:sub(a + rect[3] * 2, at + 63)
    else
      rows[#rows + 1] = map:sub(at, at + 63)
    end
  end
  return table.concat(rows)
end

-- The tile numbers of character base `cb` that are plain one-colour tiles (the game's text windows are recorded so).
function S.fillSet(scene, cb)
  scene.cache = scene.cache or {}
  local key = "f" .. cb
  local set = scene.cache[key]
  if not set then
    set = {}
    for _, r in ipairs(scene.runs[cb] or {}) do if r.fill or r.rows or r.pix then set[r.vt] = true end end
    scene.cache[key] = set
  end
  return set
end

-- The tile strings of `from` over `tiles` for the tile numbers the cells of `rect` use in `map` (only those in the
-- set `only`, when given).
function S.patchTiles(tiles, from, map, rect, only)
  local list = {}
  local seen = {}
  for ty = rect[2], rect[2] + rect[4] - 1 do
    for tx = rect[1], rect[1] + rect[3] - 1 do
      local e = string.unpack("<I2", map, (ty * 32 + tx) * 2 + 1) & 0x3FF
      if not seen[e] and (not only or only[e]) then seen[e] = true; list[#list + 1] = e end
    end
  end
  table.sort(list)
  -- rebuild the string tile by tile where something changes
  local out, last = {}, 0
  for _, e in ipairs(list) do
    if e * 32 > #tiles then tiles = tiles .. string.rep("\0", e * 32 + 32 - #tiles) end
    out[#out + 1] = tiles:sub(last * 32 + 1, e * 32)
    out[#out + 1] = from:sub(e * 32 + 1, e * 32 + 32)
    if #out[#out] < 32 then out[#out] = out[#out] .. string.rep("\0", 32 - #out[#out]) end
    last = e + 1
  end
  out[#out + 1] = tiles:sub(last * 32 + 1)
  return table.concat(out)
end

return S
