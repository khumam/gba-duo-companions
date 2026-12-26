-- art.lua: draws with the game's own menu graphics and fonts, read from the player's ROM while the pack runs.
-- Nothing of the game's art ships with the pack. The formats are described in NOTES.md. USA ROM (AY5E) only.

local A = {}

local pack4, unpack4 = string.pack, string.unpack

local function zero(n) return string.rep("\0", n) end
local BLANK = zero(32)

local function pad32(s) return #s >= 32 and s:sub(1, 32) or s .. zero(32 - #s) end

-- ---- our 16 colours for text and windows, sampled from the game's screens ------------------------------------------
local C = { white = 1, black = 2, yellow = 3, cyan = 4, red = 5, navy = 6, blue = 7, sky = 8, mid = 9,
    gold = 10, green = 11, ink = 12, grey = 13, orange = 14, box = 15 }
A.C = C

local UI_RGB = {
    { 248, 248, 248 }, { 0, 0, 40 }, { 248, 224, 0 }, { 88, 232, 248 }, { 248, 64, 64 }, { 0, 0, 112 },
    { 0, 0, 232 }, { 8, 184, 248 }, { 8, 96, 232 }, { 248, 168, 0 }, { 64, 248, 96 }, { 0, 16, 56 },
    { 128, 144, 168 }, { 248, 152, 0 }, { 0, 104, 232 },
}

local function paletteOf(list)
    local out = { "\0\0" }
    for i = 1, 15 do
        local c = list[i]
        out[#out + 1] = pack4("<I2", c and ((c[1] >> 3) | ((c[2] >> 3) << 5) | ((c[3] >> 3) << 10)) or 0)
    end
    return table.concat(out)
end
local UIPAL = paletteOf(UI_RGB)
A.UIPAL = UIPAL

-- ---- fonts ----------------------------------------------------------------------------------------------------------
-- 1bpp, one byte a row (bit 7 left), [h] bytes a glyph, indexed by character code.
local FONTS = {
    name = { at = 0x08229F00, h = 12, adv = 6 },
    desc = { at = 0x08229500, h = 10, adv = 5 },
    small = { at = 0x08228D00, h = 8, adv = 4 },
}
for _, f in pairs(FONTS) do
    f.data = mem.read(f.at, 128 * f.h)
    f.plain, f.shadowed = {}, {}
end

-- a row byte as eight 4-bit pixels: nibble i is all ones when pixel i (from the left) is set
local NIB = {}
for b = 0, 255 do
    local m = 0
    for i = 0, 7 do
        if b & (0x80 >> i) ~= 0 then m = m | (0xF << (4 * i)) end
    end
    NIB[b] = m
end

-- A glyph as { row, fill mask, shadow mask } triples; the shadow sits one pixel right and down.
local function glyph(f, code, shadow)
    local cache = shadow and f.shadowed or f.plain
    local g = cache[code]
    if g then return g end
    g = {}
    local at, previous = code * f.h, 0
    for r = 0, f.h do
        local fill = r < f.h and NIB[f.data:byte(at + r + 1)] or 0
        local under = shadow and ((previous << 4) & ~fill) or 0
        if fill ~= 0 or under ~= 0 then
            g[#g + 1], g[#g + 2], g[#g + 3] = r, fill, under
        end
        previous = fill
    end
    cache[code] = g
    return g
end

function A.textWidth(s, font, adv)
    if #s == 0 then return 0 end
    return #s * (adv or FONTS[font].adv)
end

function A.fit(s, width, font, adv)
    adv = adv or FONTS[font].adv
    local n = width // adv
    if #s <= n then return s end
    return (s:sub(1, math.max(1, n - 2)):gsub("%s+$", "")) .. ".."
end

-- Greedy word wrap into lines of at most [n] characters.
function A.wrap(s, n)
    local lines, line = {}, ""
    for token in s:gmatch("%S+") do
        local word = token
        while #word > n do
            if line ~= "" then lines[#lines + 1], line = line, "" end
            lines[#lines + 1], word = word:sub(1, n), word:sub(n + 1)
        end
        if line == "" then
            line = word
        elseif #line + 1 + #word <= n then
            line = line .. " " .. word
        else
            lines[#lines + 1], line = line, word
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

-- ---- canvases -------------------------------------------------------------------------------------------------------
-- [w] x [h] pixels (multiples of 8) kept as 32-bit words of eight 4bpp pixels, one per tile column and line.
local Canvas = {}
Canvas.__index = Canvas

function A.canvas(w, h)
    return setmetatable({ w = w, h = h, cols = w // 8, rows = {} }, Canvas)
end

-- Fill [w] x [h] at (x, y) with colour [c] (0 clears).
function Canvas:rect(x, y, w, h, c)
    local rows, cols = self.rows, self.cols
    local cw = c * 0x11111111
    local x0, x1 = math.max(0, x), math.min(self.w, x + w)
    for py = math.max(0, y), math.min(self.h, y + h) - 1 do
        local px = x0
        while px < x1 do
            local col, at = px // 8, px % 8
            local n = math.min(8 - at, x1 - px)
            local mask = ((1 << (4 * n)) - 1) << (4 * at)
            local k = py * cols + col
            rows[k] = ((rows[k] or 0) & ~mask) | (cw & mask)
            px = px + n
        end
    end
end

-- A window like the game's: a one pixel rim round a flat fill, corners cut.
function Canvas:window(x, y, w, h, fill, rim)
    self:rect(x, y, w, h, rim)
    self:rect(x + 1, y + 1, w - 2, h - 2, fill)
    for _, p in ipairs({ { x, y }, { x + w - 1, y }, { x, y + h - 1 }, { x + w - 1, y + h - 1 } }) do
        self:rect(p[1], p[2], 1, 1, 0)
    end
end

-- One line of text. [opts]: adv, shadow (default true), align ("right" / "center" of [width] from x).
function Canvas:text(s, x, y, font, color, opts)
    local f = FONTS[font]
    local adv = opts and opts.adv or f.adv
    local shadow = not opts or opts.shadow ~= false
    if opts and opts.align then
        local free = (opts.width or self.w) - #s * adv
        if opts.align == "right" then x = x + free elseif opts.align == "center" then x = x + free // 2 end
    end
    local rows, cols, height = self.rows, self.cols, self.h
    local fw, sw = color * 0x11111111, C.black * 0x11111111
    for i = 1, #s do
        local code = s:byte(i)
        if code >= 128 then code = 63 end -- '?'
        local g = glyph(f, code, shadow)
        local col, shift = x // 8, 4 * (x % 8)
        for j = 1, #g, 3 do
            local py = y + g[j]
            if py >= 0 and py < height then
                local fill, under = g[j + 1], g[j + 2]
                local mask = (fill | under) << shift
                local value = ((fill & fw) | (under & sw)) << shift
                if col >= 0 and col < cols then
                    local k = py * cols + col
                    rows[k] = ((rows[k] or 0) & ~(mask & 0xFFFFFFFF)) | (value & 0xFFFFFFFF)
                end
                if mask > 0xFFFFFFFF and col + 1 >= 0 and col + 1 < cols then
                    local k = py * cols + col + 1
                    rows[k] = ((rows[k] or 0) & ~(mask >> 32)) | (value >> 32)
                end
            end
        end
        x = x + adv
    end
end

function Canvas:bytes()
    local out, n, rows, cols = {}, 0, self.rows, self.cols
    for ty = 0, self.h // 8 - 1 do
        local base = ty * 8 * cols
        for col = 0, cols - 1 do
            local k = base + col
            n = n + 1
            out[n] = pack4("<I4I4I4I4I4I4I4I4", rows[k] or 0, rows[k + cols] or 0, rows[k + 2 * cols] or 0,
                rows[k + 3 * cols] or 0, rows[k + 4 * cols] or 0, rows[k + 5 * cols] or 0, rows[k + 6 * cols] or 0,
                rows[k + 7 * cols] or 0)
        end
    end
    return table.concat(out)
end

local canvases, canvasCount = {}, 0
-- The bytes of a canvas, drawn by [draw] the first time [key] is asked for.
local function canvasBytes(key, w, h, draw)
    local bytes = canvases[key]
    if not bytes then
        if canvasCount >= 240 then canvases, canvasCount = {}, 0 end
        local c = A.canvas(w, h)
        draw(c)
        bytes = c:bytes()
        canvases[key], canvasCount = bytes, canvasCount + 1
    end
    return bytes
end
A.canvasBytes = canvasBytes
-- Whether [key] is drawn already (asking for it again costs next to nothing).
function A.drawn(key) return canvases[key] ~= nil end

function A.image(key, w, h, draw)
    return gfx.decode({ tiles = canvasBytes(key, w, h, draw), palette = UIPAL, width = w, height = h })
end

-- ---- sprites --------------------------------------------------------------------------------------------------------
-- [build] returns a list of parts { x, y, w, h, data, bank, hflip, vflip } (data: 4bpp tiles, 1D order; first is on
-- top) and the palette of each bank they use. More than 32 parts make more than one picture.
local sprites, spriteCount = {}, 0
function A.sprite(key, width, height, build)
    local entry = sprites[key]
    if not entry then
        if spriteCount >= 240 then sprites, spriteCount = {}, 0 end
        local parts, banks = build()
        local palette = {}
        for bank = 0, 15 do palette[#palette + 1] = banks[bank] or BLANK end
        palette = table.concat(palette)
        entry = {}
        for from = 1, #parts, 32 do
            local tiles, list, size, seen = {}, {}, 0, {}
            for i = from, math.min(#parts, from + 31) do
                local p = parts[i]
                local tile = seen[p[5]]
                if not tile then
                    tile = size
                    seen[p[5]] = tile
                    tiles[#tiles + 1] = p[5]
                    size = size + #p[5] // 32
                end
                list[#list + 1] = { x = p[1], y = p[2], w = p[3], h = p[4], tile = tile, bank = p[6],
                    hflip = p[7] or false, vflip = p[8] or false }
            end
            entry[#entry + 1] = { tiles = table.concat(tiles), palette = palette, width = width, height = height,
                parts = list }
        end
        sprites[key], spriteCount = entry, spriteCount + 1
    end
    local keys = {}
    for i, args in ipairs(entry) do keys[i] = gfx.sprite(args) end
    return keys[1], keys[2]
end

-- ---- "picture" resources: palette, tiles and a sparse map, as the game's loader reads them --------------------------
local resources = {}
local function resource(addr, tileSize)
    local r = resources[addr]
    if not r then
        local n = mem.u16(addr)
        local t = addr + 8 + 2 * n
        local count = mem.u16(t)
        local m = t + 8 + count * (tileSize or 32)
        local cells = mem.u16(m)
        r = { palette = mem.read(addr + 8, 2 * n), tiles = mem.read(t + 8, count * (tileSize or 32)),
            map = mem.read(m + 8, 4 * cells), count = cells }
        resources[addr] = r
    end
    return r
end
A.resource = resource

local function cell(r, i)
    local at, entry = unpack4("<I2I2", r.map, 4 * i + 1)
    return at & 0x3F, at >> 8, entry
end

-- A whole 4bpp resource of [w] x [h] pixels as one sprite block and its palette.
function A.block(addr, w, h)
    local r = resource(addr)
    local cols, cells = w // 8, {}
    for i = 0, r.count - 1 do
        local x, y, entry = cell(r, i)
        local tile = entry & 0x3FF
        cells[y * cols + x] = r.tiles:sub(tile * 32 + 1, tile * 32 + 32)
    end
    local out = {}
    for i = 0, cols * (h // 8) - 1 do out[#out + 1] = cells[i] or BLANK end
    return table.concat(out), pad32(r.palette)
end

local function mapString(cells, cols, rows)
    local out = {}
    for i = 0, cols * rows - 1 do out[#out + 1] = pack4("<I2", cells[i] or 0) end
    return table.concat(out)
end

-- A layer of [cols] x [rows] cells taken from a resource: [source](x, y) gives the resource cell to show there.
function A.grid(addr, cols, rows, source)
    local r = resource(addr)
    local known = r.grid
    if not known then
        known = {}
        for i = 0, r.count - 1 do
            local x, y, entry = cell(r, i)
            known[y * 64 + x] = (entry & 0xFFF) + 1
        end
        r.grid = known
    end
    local cells = {}
    for y = 0, rows - 1 do
        for x = 0, cols - 1 do
            local sx, sy = source(x, y)
            if sx then cells[y * cols + x] = known[sy * 64 + sx] end
        end
    end
    return { tiles = BLANK .. r.tiles, palette = pad32(r.palette), map = mapString(cells, cols, rows) }
end

A.mapString = mapString

local pictures, pictureCount = {}, 0
function A.pictured(key) return pictures[key] ~= nil end
-- Layers (bottom first) as one picture; [build] returns them and runs once a [key].
function A.picture(key, cols, rows, build)
    local args = pictures[key]
    if not args then
        if pictureCount >= 64 then pictures, pictureCount = {}, 0 end
        local layers, opaque = build()
        for _, l in ipairs(layers) do l.stride = cols end
        if opaque then layers[1].opaque = true end
        args = { layers = layers, palette = layers[1].palette, stride = cols, width = cols * 8, height = rows * 8 }
        pictures[key], pictureCount = args, pictureCount + 1
    end
    return gfx.tilemap(args)
end

-- ---- the Deck Edit screen's background ------------------------------------------------------------------------------
-- The stone wall repeats every 8 x 8 tiles; the bottom panel is the screen's rows 14-19.
local STONE = { 0x01, 0x10, 0x20, 0x30, 0x40, 0x50, 0x60, 0x70 }
local RIGHT = {
    { 0x50AD, 0x50AE, 0x50AF }, { 0x50B3, 0x50B4, 0x50BF }, { 0x50C3, 0x50C4, 0x50CF },
    { 0x50D3, 0x50DE, 0x50DF }, { 0x50E3, 0x50EE, 0x50EF }, { 0x50FD, 0x50FE, 0x50FF },
}
local STATEMENT = {
    { 0x32BA, 0x32BB, 0x32BC, 0x32BD, 0x32BE, 0x32BF }, { 0x328A, 0x326C, 0x326D, 0x326E, 0x326F, 0x32CF },
    { 0x32EA, 0x327C, 0x327D, 0x327E, 0x327F, 0x32EF }, { 0x32EA, 0x328C, 0x328D, 0x328E, 0x328F, 0x32EF },
    { 0x32EA, 0x32EB, 0x32EC, 0x32ED, 0x32EE, 0x32EF }, { 0x32FA, 0x32FB, 0x32FC, 0x32FD, 0x32FE, 0x32FF },
}

local deckArgs
-- 240 x [rows*8]: stone, and with [panel] the bottom panel in the last six rows.
function A.deckWall(rows, panel)
    deckArgs = deckArgs or {}
    local key = rows .. (panel and "p" or "")
    local args = deckArgs[key]
    if not args then
        local tiles, known, map = {}, {}, {}
        local function put(entry)
            local t = entry & 0x3FF
            local at = known[t]
            if not at then
                at = #tiles
                known[t] = at
                local base = t < 0x100 and 0x086E3030 or 0x086E93B0
                tiles[#tiles + 1] = mem.read(base + t * 32, 32)
            end
            map[#map + 1] = pack4("<I2", at | (entry & 0xFC00))
        end
        local first = panel and rows - 6 or rows
        for y = 0, rows - 1 do
            for x = 0, 29 do
                if y < first then
                    put(0x4000 | (STONE[y % 8 + 1] + x % 8))
                else
                    local k = y - first
                    local row = 0x50A0 + 0x10 * k
                    if x < 9 then put(row + x)
                    elseif x < 21 then put(row + 3 + (x - 9) % 6)
                    elseif x < 24 then put(RIGHT[k + 1][x - 20])
                    else put(STATEMENT[k + 1][x - 23]) end
                end
            end
        end
        local palette = zero(96) .. mem.read(0x086ED190, 32) .. mem.read(0x086ED030, 32) .. mem.read(0x086ED050, 32)
            .. zero(320)
        args = { tiles = table.concat(tiles), map = table.concat(map), palette = palette, stride = 30, width = 240,
            height = rows * 8, opaque = true }
        deckArgs[key] = args
    end
    return gfx.tilemap(args)
end

-- ---- the Deck Edit screen's sprites ---------------------------------------------------------------------------------
-- The OBJ sheet is 32 tiles wide, stored as four 16 x 16 tile blocks.
local function sheetTile(t)
    local c, r = t % 32, t // 32
    local base = r < 16 and (c < 16 and 0x086E5030 or 0x086E7030) or (c < 16 and 0x086E9030 or 0x086EB030)
    return base + ((r % 16) * 16 + c % 16) * 32
end

local blocks = {}
function A.deckBlock(t, w, h)
    local key = t * 4096 + w * 64 + h
    local data = blocks[key]
    if not data then
        local out = {}
        for j = 0, h // 8 - 1 do
            for i = 0, w // 8 - 1 do out[#out + 1] = mem.read(sheetTile(t + j * 32 + i), 32) end
        end
        data = table.concat(out)
        blocks[key] = data
    end
    return data
end

function A.deckPalette(n) return mem.read(0x086ED1B0 + n * 32, 32) end

-- the list's little card backs
local MINI = { monster = { 644, 5 }, magic = { 656, 6 }, effect = { 912, 6 }, ritual = { 784, 6 },
    fusion = { 528, 6 }, trap = { 540, 6 } }
function A.mini(face)
    local m = MINI[face] or MINI.monster
    return (A.sprite("mini" .. face, 32, 32, function()
        return { { 0, 0, 32, 32, A.deckBlock(m[1], 32, 32), m[2] } }, { [m[2]] = A.deckPalette(m[2]) }
    end))
end
A.MINI = MINI

-- ---- 8 bits a pixel, split into 4bpp layers -------------------------------------------------------------------------
-- The released apps only compose 4bpp, so colour n (1..) goes to layer (n-1)//15+1 as index (n-1)%15+1.
local function splitTile(source, at, out, layers)
    for row = 0, 7 do
        local a, b, c, d = 0, 0, 0, 0
        for x = 0, 7 do
            local v = source(at + row * 8 + x)
            if v ~= 0 then
                local group, nibble = (v - 1) // 15, ((v - 1) % 15 + 1) << (4 * x)
                if group == 0 then a = a | nibble elseif group == 1 then b = b | nibble
                elseif group == 2 then c = c | nibble else d = d | nibble end
            end
        end
        local words = { a, b, c, d }
        for l = 1, layers do out[l][#out[l] + 1] = pack4("<I4", words[l]) end
    end
end

local function groupPalettes(colors, layers)
    local out = {}
    for l = 1, layers do
        out[l] = pad32("\0\0" .. colors:sub((l - 1) * 30 + 3, (l - 1) * 30 + 32))
    end
    return out
end

-- The card view's frame, 104 x 144, three layers (31 colours).
local FRAMES = { monster = 0x08625460, effect = 0x08627AF8, fusion = 0x0862A190, ritual = 0x0862C828,
    magic = 0x0862EEC0, trap = 0x08631558 }
local frames = {}
function A.frame(face)
    local args = frames[face]
    if not args then
        local r = resource(FRAMES[face] or FRAMES.monster, 64)
        local out = { {}, {}, {} }
        local function source(i) return r.tiles:byte(i + 1) end
        for t = 0, #r.tiles // 64 - 1 do splitTile(source, t * 64, out, 3) end
        local cells = {}
        for i = 0, r.count - 1 do
            local x, y, entry = cell(r, i)
            cells[y * 13 + x] = (entry & 0xFFF) + 1
        end
        local map = mapString(cells, 13, 18)
        local palettes = groupPalettes(r.palette .. zero(32), 3)
        local layers = {}
        for l = 1, 3 do
            layers[l] = { tiles = BLANK .. table.concat(out[l]), map = map, palette = palettes[l], stride = 13 }
        end
        args = { layers = layers, palette = palettes[1], stride = 13, width = 104, height = 144 }
        frames[face] = args
    end
    return gfx.tilemap(args)
end

-- ---- the calendar ---------------------------------------------------------------------------------------------------
-- The game draws the calendar from a 240 x 160 8bpp bitmap; ours is 200 tall: header, six 22 px weeks, the trim
-- and the wooden board for the day's events.
local calendarArgs
local function calendarRow(y)
    if y < 37 then return y end
    if y < 169 then return 37 + (y - 37) % 22 end
    if y < 175 then return 111 + (y - 169) end
    return 117 + (y - 175)
end

function A.calendarBoard()
    if not calendarArgs then
        local bitmap = mem.read(0x087EA718, 240 * 160)
        local palette = mem.read(0x087F3D18, 512)
        -- Round each colour a little so the picture fits four 15 colour layers.
        local rounded, colors, index = {}, {}, {}
        for v = 0, 255 do
            local c = unpack4("<I2", palette, v * 2 + 1) & 0x739C -- drop two low bits a channel
            local at = index[c]
            if not at then
                colors[#colors + 1] = c
                at = #colors
                index[c] = at
            end
            rounded[v] = at
        end
        local pixels, counts = {}, {}
        for y = 0, 199 do
            local from = calendarRow(y) * 240
            local line = { bitmap:byte(from + 1, from + 240) }
            for x = 1, 240 do
                local at = rounded[line[x]]
                pixels[y * 240 + x] = at
                counts[at] = (counts[at] or 0) + 1
            end
        end
        -- Keep the 60 commonest colours; the others take the nearest of those.
        local used = {}
        for at = 1, #colors do
            if counts[at] then used[#used + 1] = at end
        end
        table.sort(used, function(a, b)
            if counts[a] ~= counts[b] then return counts[a] > counts[b] end
            return a < b
        end)
        local slot, kept = {}, {}
        for i = 1, math.min(60, #used) do
            slot[used[i]] = i
            kept[i] = colors[used[i]]
        end
        local function channels(c) return c & 31, (c >> 5) & 31, (c >> 10) & 31 end
        for i = 61, #used do
            local r, g, b = channels(colors[used[i]])
            local best, distance = 1, 1e9
            for j = 1, #kept do
                local r2, g2, b2 = channels(kept[j])
                local d = (r - r2) ^ 2 + (g - g2) ^ 2 + (b - b2) ^ 2
                if d < distance then best, distance = j, d end
            end
            slot[used[i]] = best
        end
        local out = { {}, {}, {}, {} }
        for ty = 0, 24 do
            for tx = 0, 29 do
                for row = 0, 7 do
                    local base = (ty * 8 + row) * 240 + tx * 8
                    local a, b, c, d = 0, 0, 0, 0
                    for x = 0, 7 do
                        local v = slot[pixels[base + x + 1]] - 1
                        local group, nibble = v // 15, (v % 15 + 1) << (4 * x)
                        if group == 0 then a = a | nibble elseif group == 1 then b = b | nibble
                        elseif group == 2 then c = c | nibble else d = d | nibble end
                    end
                    local words = { a, b, c, d }
                    for l = 1, 4 do out[l][#out[l] + 1] = pack4("<I4", words[l]) end
                end
            end
        end
        local sequence = {}
        for i = 0, 749 do sequence[i] = i end
        local map = mapString(sequence, 30, 25)
        local all = {}
        for i = 1, 60 do all[i] = pack4("<I2", kept[i] or 0) end
        local palettes = groupPalettes("\0\0" .. table.concat(all), 4)
        local layers = {}
        for l = 1, 4 do
            layers[l] = { tiles = table.concat(out[l]), map = map, palette = palettes[l], stride = 30 }
        end
        layers[1].opaque = true
        calendarArgs = { layers = layers, palette = palettes[1], stride = 30, width = 240, height = 200 }
    end
    return gfx.tilemap(calendarArgs)
end

-- An 8bpp calendar sprite (2D tile rows, 0x400 bytes apart) as a 4bpp block with its own palette.
local marks = {}
function A.calendarMark(addr, size)
    local key = addr .. ":" .. size
    local m = marks[key]
    if not m then
        local palette = mem.read(0x087F4D18, 192)
        local tiles = size // 8
        local colors, order = {}, {}
        local out = {}
        for ty = 0, tiles - 1 do
            for tx = 0, tiles - 1 do
                local data = mem.read(addr + ty * 0x400 + tx * 64, 64)
                for row = 0, 7 do
                    local word = 0
                    for x = 0, 7 do
                        local v = data:byte(row * 8 + x + 1)
                        if v ~= 0 then
                            local c = unpack4("<I2", palette, (v % 96) * 2 + 1) & 0x6318 -- at most 15 shades
                            local at = colors[c]
                            if not at then
                                if #order < 15 then
                                    order[#order + 1] = c
                                    at = #order
                                else
                                    local best, distance = 1, 1e9
                                    for j = 1, 15 do
                                        local o = order[j]
                                        local d = ((c & 31) - (o & 31)) ^ 2 + (((c >> 5) & 31) - ((o >> 5) & 31)) ^ 2
                                            + (((c >> 10) & 31) - ((o >> 10) & 31)) ^ 2
                                        if d < distance then best, distance = j, d end
                                    end
                                    at = best
                                end
                                colors[c] = at
                            end
                            word = word | (at << (4 * x))
                        end
                    end
                    out[#out + 1] = pack4("<I4", word)
                end
            end
        end
        local pal = { "\0\0" }
        for i = 1, 15 do pal[#pal + 1] = pack4("<I2", order[i] or 0) end
        m = { table.concat(out), table.concat(pal) }
        marks[key] = m
    end
    return m[1], m[2]
end

return A
