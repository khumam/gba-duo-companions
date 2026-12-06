local M = {}

local function firstMissing(mask)
    for index = 0, 15 do
        if mask & (1 << index) == 0 then return index end
    end
end

local function color(palette, index)
    return palette:sub(index * 2 + 1, index * 2 + 2)
end

local function banksForGroup(palette, group)
    local banks = {}
    for skip = 0, 15 do
        local base = group * 32
        banks[#banks + 1] = "\0\0" .. palette:sub(base + 1, base + skip * 2)
            .. palette:sub(base + skip * 2 + 3, base + 32)
    end
    return table.concat(banks)
end

local function unpackTile(raw, offset)
    local pixels, used = {}, {0, 0, 0, 0}
    for row = offset, offset + 42, 6 do
        local bits = string.unpack("<I6", raw, row)
        for shift = 0, 42, 6 do
            local index = (bits >> shift) & 63
            local group = index // 16 + 1
            used[group] = used[group] | (1 << (index % 16))
            pixels[#pixels + 1] = index
        end
    end
    return pixels, used
end

local function tileBanks(pixelsUsed, palette, baseBanks, baseIds)
    -- Each upper layer reserves index 0 for transparency. Its tilemap selects the
    -- bank that omits a color absent from that tile. In the few tiles using all
    -- 16 colors of an upper group, move one color to an unused base-layer slot.
    local skips, spill, base = {}, {}, baseBanks[1]
    for group = 2, 4 do
        local skip = firstMissing(pixelsUsed[group])
        if not skip then
            local slot = assert(firstMissing(pixelsUsed[1]), "card tile has no free palette entry")
            pixelsUsed[1] = pixelsUsed[1] | (1 << slot)
            skip = 0
            spill[group * 16 - 16] = slot
            base = base:sub(1, slot * 2) .. color(palette, group * 16 - 16) .. base:sub(slot * 2 + 3)
        end
        skips[group] = skip
    end
    if not baseIds[base] then
        assert(#baseBanks < 16, "too many card tile palette variants")
        baseIds[base] = #baseBanks
        baseBanks[#baseBanks + 1] = base
    end
    skips[1] = baseIds[base]
    return skips, spill
end

local function decode(id)
    local raw = mem.read(0x082A6500 + id * 4320, 4320)
    local palette = mem.read(0x08608360 + id * 128, 128)
    local baseBanks = {palette:sub(1, 32)}
    local baseIds = {[baseBanks[1]] = 0}
    local tiles, maps = {{}, {}, {}, {}}, {{}, {}, {}, {}}

    -- The ROM gives us six bytes for each eight-pixel scanline, in tile order.
    for tile = 0, 89 do
        local pixels, used = unpackTile(raw, tile * 48 + 1)
        local banks, spill = tileBanks(used, palette, baseBanks, baseIds)
        local output = {{}, {}, {}, {}}
        for row = 1, 8 do
            local base, second, third, fourth = 0, 0, 0, 0
            for column = 0, 7 do
                local value = pixels[(row - 1) * 8 + column + 1]
                local group, index = value // 16 + 1, value % 16
                if spill[value] then
                    group, index = 1, spill[value]
                elseif group > 1 and index < banks[group] then
                    index = index + 1
                end
                local nibble = index << (column * 4)
                if group == 1 then base = base | nibble
                elseif group == 2 then second = second | nibble
                elseif group == 3 then third = third | nibble
                else fourth = fourth | nibble end
            end
            output[1][row] = string.pack("<I4", base)
            output[2][row] = string.pack("<I4", second)
            output[3][row] = string.pack("<I4", third)
            output[4][row] = string.pack("<I4", fourth)
        end
        for layer = 1, 4 do
            tiles[layer][#tiles[layer] + 1] = table.concat(output[layer])
            maps[layer][#maps[layer] + 1] = string.pack("<I2", tile | (banks[layer] << 12))
        end
    end

    local layers = {}
    for layer = 1, 4 do
        layers[layer] = {
            tiles = table.concat(tiles[layer]), map = table.concat(maps[layer]),
            palette = layer == 1 and table.concat(baseBanks) or banksForGroup(palette, layer - 1),
            stride = 9, opaque = layer == 1,
        }
    end
    return layers
end

local cachedId, cachedArt
local cache, order = {}, {}

function M.draw(id)
    if id == cachedId then return cachedArt end
    local layers = cache[id]
    if not layers then
        local ok
        ok, layers = pcall(decode, id)
        if not ok then return nil end
        if #order >= 8 then cache[table.remove(order, 1)] = nil end
        order[#order + 1], cache[id] = id, layers
    end
    local ok, result = pcall(gfx.tilemap, {width = 72, height = 80, layers = layers})
    if ok then cachedId, cachedArt = id, result end
    return ok and result or nil
end

return M
