local regions = {
    B8CE = {
        campaign = 0x02039BB0, floorState = 0x0203C590, floors = 0x0984C868,
        tiles = 0x0976B340, palette = 0x0984A0F8, darkPalette = 0x0984A038,
    },
    B8CP = {
        campaign = 0x0203A1C0, floorState = 0x0203CB80, floors = 0x0982923C,
        tiles = 0x097394D8, palette = 0x0981E7A0, darkPalette = 0x0981E6E0,
    },
}
local R = regions[game.code]
local M = {}

-- Game order: upper right, lower left, lower right, upper left.
local directions = {{1, -1}, {-1, 1}, {1, 1}, {-1, -1}}
local roomTile = {
    [0] = 0, 5, 3, 6, 4, 11, 10, 14, 2, 8, 9, 12, 7, 15, 13, 16,
}
local tileSpacing, padding, roomCount = 3, 1, 32
local blankTile = string.pack("<I2", 17 * 16)
local cachedFloor, graph, previousFlags, previousRoom, args
local tiles, palette

local function readFloor(floor)
    local links = mem.read(mem.u32(R.floors + floor * 12 + 4), roomCount * 4)
    local rooms = {}
    local minX, minY, maxX, maxY = 0, 0, 0, 0

    local function visit(id, x, y)
        if id >= roomCount or rooms[id] then return end
        local adjacent = {links:byte(id * 4 + 1, id * 4 + 4)}
        rooms[id] = {x = x, y = y, adjacent = adjacent}
        minX, minY = math.min(minX, x), math.min(minY, y)
        maxX, maxY = math.max(maxX, x), math.max(maxY, y)
        for index, delta in ipairs(directions) do
            visit(adjacent[index], x + delta[1], y + delta[2])
        end
    end

    visit(0, 0, 0)
    for _, room in pairs(rooms) do
        room.x = (room.x - minX) * tileSpacing + padding
        room.y = (room.y - minY) * tileSpacing + padding
    end
    return {
        rooms = rooms,
        cols = (maxX - minX) * tileSpacing + 4 + padding * 2,
        rows = (maxY - minY) * tileSpacing + 4 + padding * 2,
    }
end

local function renderFloor(flags, current)
    if not tiles then
        tiles = mem.read(R.tiles, 17 * 16 * 32) .. string.rep("\0", 32)
        -- Ivory, gold, current-room blue, charcoal, and dark gold.
        palette = mem.read(R.palette, 96) .. mem.read(R.darkPalette, 64)
    end

    -- The native map puts alternate columns on separate layers where room tiles overlap.
    local layers = {{}, {}}
    for index = 1, graph.cols * graph.rows do
        layers[1][index], layers[2][index] = blankTile, blankTile
    end
    for id, room in pairs(graph.rooms) do
        local state = flags:byte(id * 16 + 1)
        local opened = state & 2 ~= 0
        local story = state & 12 ~= 0
        local links = 0
        if opened then
            for index, neighbor in ipairs(room.adjacent) do
                if graph.rooms[neighbor] and flags:byte(neighbor * 16 + 1) & 2 ~= 0 then
                    links = links | (1 << (index - 1))
                end
            end
        end
        local bank = opened and 0 or 3
        if story then bank = state & 8 ~= 0 and 1 or 4 end
        if id == current then bank = 2 end
        local firstTile = (story and links == 0 and 1 or roomTile[links]) * 16
        local layer = layers[1 + ((room.x - padding) // tileSpacing) % 2]
        for y = 0, 3 do
            for x = 0, 3 do
                layer[(room.y + y) * graph.cols + room.x + x + 1] =
                    string.pack("<I2", (bank << 12) | (firstTile + y * 4 + x))
            end
        end
    end
    return {
        width = graph.cols * 8, height = graph.rows * 8, stride = graph.cols,
        palette = palette,
        layers = {
            {tiles = tiles, map = table.concat(layers[1])},
            {tiles = tiles, map = table.concat(layers[2])},
        },
    }
end

-- The floor Sora is on, counting from 1.
function M.floor()
    return mem.u8(R.campaign + 0xE) + 1
end

function M.view()
    if mem.u32(R.campaign + 8) & 8 ~= 0 then return end
    local floor = mem.u8(R.campaign + 0xE)
    local current = mem.u8(R.floorState + 6)
    if floor > 13 or current >= roomCount then return end
    local flags = mem.read(R.floorState + 0x1C, roomCount * 16)
    if flags:byte(current * 16 + 1) & 15 == 0 then return end

    if floor ~= cachedFloor then
        graph, cachedFloor, args = readFloor(floor), floor, nil
    end
    local room = graph.rooms[current]
    if not room then return end
    if not args or previousFlags ~= flags or previousRoom ~= current then
        args = renderFloor(flags, current)
        previousFlags, previousRoom = flags, current
    end
    local art = gfx.tilemap(args)
    return art, string.format("%.2f%%", (room.x * 8 + 16) * 100 / args.width),
        string.format("%.2f%%", (room.y * 8 + 15) * 100 / args.height),
        args.width .. " / " .. args.height, floor + 1, flags:byte(current * 16 + 9)
end

return M
