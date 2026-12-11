-- The overworld map page: one pixel per world tile, drawn from the game's own RAM (found 2026-12-02, see NOTES.md).
-- While the party is on a world map the game holds all 256 x 256 tiles of it in EWRAM (one metatile id per byte), a
-- table that says which four 8x8 tiles each id is made of, and the tiles themselves in BG2's VRAM. The picture is built
-- from those once per world (spread over several ticks: the budget), cached, and kept while the party is in a town or
-- a battle (VRAM is reused there); the dot follows the party's world position.
local M = {}

local WORLD = 0x02010000   -- 256 x 256 bytes, row-major: the metatile id of each world tile
local META  = 0x02006F50   -- 4 bytes per id: tile ids TL TR BL BR (BG2 8bpp tiles)
local TILES = 0x06004000   -- BG2 character base 1: 256 tiles, 64 bytes each (8bpp)
local PAL   = 0x05000000   -- BG palette, 256 BGR555 colours
local MAPID = 0x02001F64   -- u16: low bits = the map the party is on (0 World of Balance, 1 World of Ruin)
local POSX, POSY = 0x020000E0, 0x020000E2   -- u16: the party's world tile while on a world map
local NAMES = { [0] = "World of Balance", [1] = "World of Ruin" }
local ROWS_PER_TICK, TILEROWS_PER_TICK = 48, 4

local worlds = {}          -- worlds[id] = { stage, ... , key args when done }
local last = { x = nil, y = nil, id = nil }

-- on the overworld: video mode 1 with BG2 on as a 128 x 128 tile 8bpp affine layer at character base 1
local function onWorld()
  local disp = mem.u16(0x04000000)
  if (disp & 7) ~= 1 or (disp & 0x400) == 0 then return false end
  local c = mem.u16(0x0400000C)
  return (c >> 14) == 3 and (c & 0x80) ~= 0 and ((c >> 2) & 3) == 1
end

local function newWorld()
  return { stage = "scan", y = 0, rows = {}, count = {}, tileRow = 0, out = {} }
end

local function bgr(p, i) local c = p:byte(2 * i + 1) | (p:byte(2 * i + 2) << 8); return (c & 31) * 255 // 31, ((c >> 5) & 31) * 255 // 31, ((c >> 10) & 31) * 255 // 31 end

-- average colour of every metatile id the world uses (16 sample pixels per 8x8 tile)
local function colours(w)
  local tiles, pal, meta = mem.read(TILES, 0x4000), mem.read(PAL, 512), mem.read(META, 1024)
  w.col = {}
  for id in pairs(w.count) do
    local r, g, b = 0, 0, 0
    for q = 0, 3 do
      local t = meta:byte(id * 4 + q + 1)
      for py = 0, 6, 2 do
        for px = 0, 6, 2 do
          local rr, gg, bb = bgr(pal, tiles:byte(t * 64 + py * 8 + px + 1))
          r, g, b = r + rr, g + gg, b + bb
        end
      end
    end
    w.col[id] = { r // 64, g // 64, b // 64 }
  end
end

-- median cut to 15 colours (palette index 0 is transparent in gfx.decode), weighted by how often a metatile occurs
local function quantize(w)
  local items = {}
  for id, c in pairs(w.col) do items[#items + 1] = { id = id, r = c[1], g = c[2], b = c[3], n = w.count[id] } end
  local boxes = { items }
  while #boxes < 15 do
    local bi, best = nil, 0
    for i, bx in ipairs(boxes) do
      if #bx > 1 then
        local lo, hi = { 255, 255, 255 }, { 0, 0, 0 }
        local tot = 0
        for _, it in ipairs(bx) do
          tot = tot + it.n
          local v = { it.r, it.g, it.b }
          for k = 1, 3 do if v[k] < lo[k] then lo[k] = v[k] end; if v[k] > hi[k] then hi[k] = v[k] end end
        end
        local spread = math.max(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3])
        local score = spread * math.sqrt(tot)
        if score > best then bi, best = i, score end
      end
    end
    if not bi then break end
    local bx = boxes[bi]
    local lo, hi = { 255, 255, 255 }, { 0, 0, 0 }
    for _, it in ipairs(bx) do
      local v = { it.r, it.g, it.b }
      for k = 1, 3 do if v[k] < lo[k] then lo[k] = v[k] end; if v[k] > hi[k] then hi[k] = v[k] end end
    end
    local axis, wide = "r", hi[1] - lo[1]
    if hi[2] - lo[2] > wide then axis, wide = "g", hi[2] - lo[2] end
    if hi[3] - lo[3] > wide then axis = "b" end
    table.sort(bx, function(p, q) if p[axis] ~= q[axis] then return p[axis] < q[axis] end; return p.id < q.id end)
    local tot, run, cut = 0, 0, 1
    for _, it in ipairs(bx) do tot = tot + it.n end
    for i, it in ipairs(bx) do
      run = run + it.n
      if run * 2 >= tot then cut = i; break end
    end
    if cut >= #bx then cut = #bx - 1 end
    local a, b = {}, {}
    for i, it in ipairs(bx) do if i <= cut then a[#a + 1] = it else b[#b + 1] = it end end
    boxes[bi] = a
    boxes[#boxes + 1] = b
  end
  w.idx, w.palette = {}, {}
  for i, bx in ipairs(boxes) do
    local r, g, b, n = 0, 0, 0, 0
    for _, it in ipairs(bx) do r, g, b, n = r + it.r * it.n, g + it.g * it.n, b + it.b * it.n, n + it.n; w.idx[it.id] = i end
    r, g, b = r // n, g // n, b // n
    w.palette[i] = (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10)
  end
  local ps = { "\0\0" }
  for i = 1, 15 do ps[#ps + 1] = string.pack("<I2", w.palette[i] or 0) end
  w.palStr = table.concat(ps)
end

-- one 8-pixel-high strip of tiles: 32 tiles x 32 bytes of 4bpp
local function paintTileRow(w, tr)
  local idx, rows = w.idx, w.rows
  local out = {}
  for tc = 0, 31 do
    local x0 = tc * 8 + 1
    for py = 0, 7 do
      local a, b, c, d, e, f, g, h = rows[tr * 8 + py + 1]:byte(x0, x0 + 7)
      out[#out + 1] = string.char(idx[a] | (idx[b] << 4), idx[c] | (idx[d] << 4), idx[e] | (idx[f] << 4), idx[g] | (idx[h] << 4))
    end
  end
  return table.concat(out)
end

-- one step of the build; returns the progress 0..100
local function step(w)
  if w.stage == "scan" then
    for _ = 1, ROWS_PER_TICK do
      local row = mem.read(WORLD + w.y * 256, 256)
      w.rows[w.y + 1] = row
      local count = w.count
      for i = 1, 256 do local id = row:byte(i); count[id] = (count[id] or 0) + 1 end
      w.y = w.y + 1
      if w.y >= 256 then w.stage = "colour"; break end
    end
    return w.y * 40 // 256
  elseif w.stage == "colour" then
    colours(w); w.stage = "quant"; return 45
  elseif w.stage == "quant" then
    quantize(w); w.stage = "paint"; return 50
  elseif w.stage == "paint" then
    for _ = 1, TILEROWS_PER_TICK do
      w.out[#w.out + 1] = paintTileRow(w, w.tileRow)
      w.tileRow = w.tileRow + 1
      if w.tileRow >= 32 then
        w.tiles, w.stage = table.concat(w.out), "done"
        w.rows, w.out, w.col = nil, nil, nil
        break
      end
    end
    return 50 + w.tileRow * 50 // 32
  end
  return 100
end

-- Called from update(): returns the map page's fields.
function M.update(ui)
  local out = { mapReady = false, mapDot = false, mapNote = "Camina por el mapa del mundo para dibujarlo." }
  local live = onWorld()
  local id = mem.u16(MAPID) & 0x1FF
  if live and id <= 1 then
    local x, y = mem.u16(POSX), mem.u16(POSY)
    if x < 256 and y < 256 then last.x, last.y = x, y end
    last.id = id
    if not worlds[id] then worlds[id] = newWorld() end
  end
  local cur = worlds[last.id or -1]
  if cur and cur.stage ~= "done" and live then
    local p = step(cur)
    out.mapNote = string.format("Drawing the map... %d%%", p)
  end
  if cur and cur.stage == "done" and ui and ui.page == "map" then
    local ok, img = pcall(gfx.decode, { tiles = cur.tiles, palette = cur.palStr, width = 256, height = 256 })
    if ok then
      out.mapReady, out.mapImg = true, img
    else
      out.mapNote = "Esta página requiere una versión más reciente de GBA Duo."
    end
  end
  if last.x then
    out.mapDot = true
    out.dotLeft = string.format("%.2f%%", (last.x + 0.5) * 100 / 256)
    out.dotTop = string.format("%.2f%%", (last.y + 0.5) * 100 / 256)
    out.mapPos = string.format("%d, %d", last.x, last.y)
  else
    out.mapPos = "-"
  end
  out.mapWorld = NAMES[last.id or -1] or "World map"
  out.mapLive, out.mapStale, out.mapWait = live, not live and last.x ~= nil, not out.mapReady
  return out
end

return M
