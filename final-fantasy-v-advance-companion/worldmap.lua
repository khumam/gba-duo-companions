-- The overworld map page for FFV Advance (USA only for now): one pixel per world tile (256 x 256), a dot for the party.
-- The game keeps only a 32-row band of the world in RAM, so the rows are decoded from the ROM instead: a block per world
-- (ROM pointer table 0x0812935C) = 257 u16 row offsets, then per row (id, last column) pairs. Colours come from the metatile
-- sheet the game keeps in EWRAM (a 32-wide u16 tilemap, id n at column n & 15, row n >> 4, 2 x 2 tiles) and the BG2 tiles in VRAM,
-- so the picture is built on the overworld once per world, cached, and kept in towns and battles (see NOTES.md).
-- Flag-gated patch records (a few cells, ROM 0x08127BAC) are not applied.
local M = {}

local WORLDS = { [0] = 0x08279BAC, 0x08280EA8, 0x0828760C }   -- ROM row blocks: three worlds
local NAMES  = { [0] = "World 1", "World 2", "World 3" }
local SHEET  = 0x0200FE0C   -- 2 KB: the metatile sheet of the loaded world
local TILES  = 0x06000000   -- BG2 character base 0, 8bpp, 64 bytes a tile (map at 0xE000, so tiles 0..223)
local PAL    = 0x05000000
local BAND   = 0x02009700   -- the 32 world rows the game has decoded, 256 bytes each (row & 31)
local POSX, POSY = 0x0200E2B2, 0x0200E2B3   -- bytes: the party's world tile
local ROWS_PER_TICK, TILEROWS_PER_TICK = 32, 4

local worlds = {}
local detectW
local last = { x = nil, y = nil, id = nil }

-- video mode 2, BG2 on as a 64 x 64 tile 8bpp affine layer at screenblock 28
local function onWorld()
  local disp = mem.u16(0x04000000)
  if (disp & 7) ~= 2 or (disp & 0x400) == 0 then return false end
  local c = mem.u16(0x0400000C)
  return (c >> 14) == 2 and (c & 0x80) ~= 0 and ((c >> 8) & 31) == 28
end

local function rowOf(base, y)   -- decode one row of a world block from the ROM
  local a, b = mem.u16(base + 2 * y), mem.u16(base + 2 * y + 2)
  local data = mem.read(base + a, b - a)
  local parts, col = {}, 0
  for i = 1, #data, 2 do
    local v, last = data:byte(i, i + 1)
    parts[#parts + 1] = string.rep(string.char(v), last + 1 - col)
    col = last + 1
  end
  return table.concat(parts)
end

-- which world is loaded: the band row for the party's row against each world's decoded row (the band is rotated by a constant)
local function detect(y)
  local band = mem.read(BAND + (y & 31) * 256, 256)
  local rows = {}
  for w = 0, 2 do rows[w] = rowOf(WORLDS[w], y) end
  local function score(w, s)
    local n, row = 0, rows[w]
    for i = 1, 256, 4 do if band:byte(i) == row:byte((i - 1 + s) % 256 + 1) then n = n + 1 end end
    return n
  end
  for w = 0, 2 do if score(w, 218) >= 56 then return w end end   -- the usual rotation (of 64 samples)
  -- another rotation: look through all of them, one world per call so a tick stays small
  detectW = ((detectW or -1) + 1) % 3
  for s = 0, 255 do if score(detectW, s) >= 56 then return detectW end end
end

local function newWorld(w) return { stage = "scan", y = 0, rows = {}, count = {}, tileRow = 0, out = {}, w = w } end

local function bgr(p, i) local c = p:byte(2 * i + 1) | (p:byte(2 * i + 2) << 8); return (c & 31) * 255 // 31, ((c >> 5) & 31) * 255 // 31, ((c >> 10) & 31) * 255 // 31 end

local function colours(w)
  local sheet, tiles, pal = mem.read(SHEET, 2048), mem.read(TILES, 0xE000), mem.read(PAL, 512)
  w.col = {}
  for id in pairs(w.count) do
    local base = ((id >> 4) << 6) | ((id & 15) << 1)
    local r, g, b = 0, 0, 0
    for _, o in ipairs({ 0, 1, 32, 33 }) do
      local e = sheet:byte((base + o) * 2 + 1) | (sheet:byte((base + o) * 2 + 2) << 8)
      local t = e & 0xFF
      if t >= 0xE0 then t = 0 end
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

local function step(w)
  if w.stage == "scan" then
    for _ = 1, ROWS_PER_TICK do
      local row = rowOf(WORLDS[w.w], w.y)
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

function M.update(ui)
  local out = { mapReady = false, mapDot = false, mapNote = "Camina por el mapa del mundo para dibujarlo." }
  local usa = (game and game.code) == "BZ5E"
  if not usa then out.mapNote = "La página del mapa está hecha para la versión de EE. UU. del juego." end
  local live = usa and onWorld()
  if live then
    local x, y = mem.u8(POSX), mem.u8(POSY)
    last.x, last.y = x, y
    if not last.id or not worlds[last.id] then
      local w = detect(y)
      if w then last.id = w; worlds[w] = worlds[w] or newWorld(w) end
    end
  end
  local cur = worlds[last.id or -1]
  if cur and cur.stage ~= "done" and live then
    out.mapNote = string.format("Drawing the map... %d%%", step(cur))
  end
  if cur and cur.stage == "done" and ui and ui.page == "map" then
    local ok, img = pcall(gfx.decode, { tiles = cur.tiles, palette = cur.palStr, width = 256, height = 256 })
    if ok then out.mapReady, out.mapImg = true, img else out.mapNote = "Esta página requiere una versión más reciente de GBA Duo." end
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
  out.mapLive, out.mapStale, out.mapWait = live, usa and not live and last.x ~= nil, not out.mapReady
  return out
end

return M
