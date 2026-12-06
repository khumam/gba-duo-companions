local regions = {
    B8CE = {
        player = 0x02039CA8, cards = 0x08F70AC0,
        map = 0x09EE4C80, rooms = 0x09EF7048, mapDescriptions = 0x09EE90D0,
        sora = 0x088E3702, keyblade = 0x088E3320, soraPalette = 0x08F683A4,
        countGlyphs = 0x0909D3AC, oneGlyph = 0x0909D2AC, valueGlyphs = 0x0905EAE8,
    },
    B8CP = {
        player = 0x0203A2B8, cards = 0x08F81A98,
        map = 0x09F7003C, rooms = 0x09F826B8, mapDescriptions = 0x09F74540,
        sora = 0x0890F026, keyblade = 0x0890EC44, soraPalette = 0x08F648FC,
        countGlyphs = 0x09182E08, oneGlyph = 0x09182D08, valueGlyphs = 0x090EB908,
        localized = true,
    },
}
local M = {}
local R = regions[game.code]
local PLAYER = R.player
local DECK = PLAYER + 0x138
local CP_LIMIT = PLAYER + 2
local MAP_STOCK = PLAYER + 0xC18

local function utf16(address, length)
    local chars = {}
    local bytes = mem.read(address, length * 2)
    for i = 1, #bytes - 1, 2 do
        local char = string.unpack("<I2", bytes, i)
        if char == 0 then break end
        chars[#chars + 1] = (char == 10 or char == 31) and " " or
            (char >= 32 and char <= 126 and string.char(char) or "?")
    end
    return table.concat(chars)
end

local function text8(address, length)
    local raw = mem.read(address, length)
    return (raw:match("^[^%z]*") or ""):gsub("[\031\n]", " "):gsub("[^ -~]", "?")
end

local function english(address, length)
    if R.localized then return text8(mem.u32(address), length) end
    return utf16(address, length)
end

function M.roomName(id)
    if id == nil or id >= 26 then return end
    return english(mem.u32(R.rooms + id * 4), 36)
end

local function sprite(tiles, palette, width, height)
    local ok, value = pcall(gfx.decode, {tiles = tiles, palette = palette, width = width, height = height})
    return ok and value or nil
end

local portraitArgs
function M.sora()
    if not portraitArgs then
        portraitArgs = {
            tiles = mem.read(R.sora, 768) .. mem.read(R.keyblade, 64),
            palette = R.soraPalette, width = 40, height = 48,
            parts = {
                {x = 31, y = 15, w = 8, h = 16, tile = 24, bank = 0},
                {x = 0, y = 0, w = 32, h = 32, tile = 0, bank = 0},
                {x = 0, y = 31, w = 32, h = 16, tile = 16, bank = 0},
            },
        }
    end
    local ok, value = pcall(gfx.sprite, portraitArgs)
    return ok and value or nil
end

function M.ready(started, battle)
    local maxHp, level = mem.u16(PLAYER), mem.u8(PLAYER + 0x10)
    local scene = mem.u32(0x02000008)
    local bg = mem.u16(0x04000008)
    -- Early rooms use the idle scene pointer again after the intro's fade.
    -- The field layers and valid Sora stats also identify a fresh room.
    local field = mem.u16(0x04000000) & 0x1E07 == 0x1E00 and mem.u16(0x0400000A) == 0x1E09
    local inGame = started or battle or field or (scene >= 0x02000100 and scene < 0x02040000)
        or bg == 0x1C03 or bg == 0x1A02
    return not not inGame and maxHp >= 1 and maxHp <= 9999 and level >= 1 and level <= 99
end

function M.stats()
    local hp = mem.u16(PLAYER - 0xC6)
    local maxHp = mem.u16(PLAYER)
    return {
        maxHp = maxHp, hp = hp <= maxHp and hp or maxHp,
        cp = mem.u16(CP_LIMIT), level = mem.u8(PLAYER + 0x10),
        exp = mem.u32(PLAYER + 8), nextExp = mem.u32(PLAYER + 12),
        moogle = mem.u32(PLAYER + 0x7C), equipped = mem.u8(PLAYER + 0x80) + 1,
    }
end

local categories = {"Attack", "Magic", "Item", "Enemy"}
local cardCache = {}
local function card(id)
    local item = cardCache[id]
    if item then return item end
    local address = R.cards + id * 52
    local category = mem.u16(address + 26) + 1
    item = {
        id = id, name = english(mem.u32(address - 4), 36),
        category = categories[category] or "Card", categoryId = category,
        value = mem.u8(address + 16), tiles = mem.u32(address + 40), palette = mem.u32(address + 44),
    }
    cardCache[id] = item
    return item
end

function M.decks()
    local out = {}
    local equipped = mem.u8(PLAYER + 0x80) + 1
    for index = 1, 3 do
        local address = DECK + (index - 1) * 0xE0
        local name = R.localized and text8(address + 0xC6, 20) or utf16(address + 0xC6, 10)
        out[index] = {
            index = index, name = name ~= "" and name or ("Deck " .. index),
            cp = mem.u16(address + 0xDA), count = mem.u8(address + 0xDC),
            equipped = equipped == index,
        }
    end
    return out
end

function M.deckCards(index)
    local bytes = mem.read(DECK + (index - 1) * 0xE0, 198)
    local out = {}
    for slot = 1, 99 do
        local raw = string.unpack("<I2", bytes, (slot - 1) * 2 + 1)
        local id = raw & 0x0FFF
        if id < 655 then
            local entry = card(id)
            out[#out + 1] = {
                slot = slot, id = id, name = entry.name, value = entry.value,
                category = entry.category, categoryId = entry.categoryId,
            }
        end
    end
    return out
end

function M.cardArt(id)
    local entry = card(id)
    return sprite(entry.tiles, entry.palette, 32, 32)
end

local mapGroups = {"Green", "Red", "Blue", "Key"}
local mapNames = {}

function M.mapCards()
    local raw = mem.read(MAP_STOCK, 260)
    local rows, total = {}, 0
    for id = 0, 25 do
        local stock = 0
        for i = id * 10 + 1, id * 10 + 10 do stock = stock + raw:byte(i) end
        local info = R.map + id * 400
        local kind = mem.u16(info + 36)
        if kind ~= 4 then total = total + stock end
        if stock > 0 then
            if not mapNames[id] then
                local nameId = mem.u16(info + 32)
                mapNames[id] = english(mem.u32(R.rooms + nameId * 4), 36)
            end
            rows[#rows + 1] = {
                id = id, name = mapNames[id], stock = stock, color = mapGroups[kind],
                art = sprite(mem.u32(info + 12), mem.u32(info + 16), 16, 32),
            }
        end
    end
    return rows, total
end

function M.mapDetail(row)
    local info = R.map + row.id * 400
    local nameId = mem.u16(info + 32)
    local counts = {}
    local stock = mem.read(MAP_STOCK + row.id * 10, 10)
    for value = 0, 9 do
        local count = stock:byte(value + 1)
        counts[#counts + 1] = {value = value, qty = count, empty = count == 0}
    end
    return {
        name = row.name, stock = row.stock, color = row.color, counts = counts,
        description = english(mem.u32(R.mapDescriptions + nameId * 4), 140),
        art = row.art,
    }
end

local OAM_DIMS = {
    {{8,8},{16,16},{32,32},{64,64}},
    {{16,8},{32,8},{32,16},{64,32}},
    {{8,16},{8,32},{16,32},{32,64}},
}

local countGlyphs, valueGlyphs = {}, {}
local function loadGlyphs()
    for number = 0, 9 do
        valueGlyphs[mem.read(R.valueGlyphs + number * 32, 32)] = number
        local address = R.countGlyphs + (number == 0 and 9 or number - 1) * 32
        if number == 1 then address = R.oneGlyph end
        countGlyphs[mem.read(address, 32)] = number
    end
end

function M.battleCards()
    if next(valueGlyphs) == nil then loadGlyphs() end
    local oam = mem.read(0x07000000, 1024)
    local parts, tiles, banks, nextTile = {}, {}, {}, 0
    local hasCounter = false
    local digits, current, upcoming = {}, nil, nil
    for index = 1, #oam, 8 do
        local a, b, c = string.unpack("<I2I2I2", oam, index)
        local x, y = b & 511, a & 255
        if x > 255 then x = x - 512 end
        if y >= 160 then y = y - 256 end
        local shape = OAM_DIMS[(a >> 14) + 1]
        local counter = x == -2 and y >= 143 and shape == OAM_DIMS[2]
        if shape and a & 0x0300 == 0 and a & 0x2000 == 0 and
            (c >> 10) & 3 == 1 and (x >= 0 or counter) and x <= 40 and y >= 103 and y < 160 then
            local dim = shape[(b >> 14) + 1]
            local count = dim[1] * dim[2] // 64
            local bank = c >> 12
            local chunk = mem.read(0x06010000 + (c & 1023) * 32, count * 32)
            if count == 1 then
                if y == 148 and (x == 2 or x == 8 or x == 14) then
                    digits[x] = countGlyphs[chunk]
                elseif x == 26 and y >= 125 and y <= 146 then
                    current = valueGlyphs[chunk]
                elseif x == 33 and y >= 145 then
                    upcoming = valueGlyphs[chunk]
                end
            end
            tiles[#tiles + 1] = chunk
            banks[bank + 1] = mem.read(0x05000200 + bank * 32, 32)
            parts[#parts + 1] = {x = x, y = y - 104, w = dim[1], h = dim[2], tile = nextTile,
                bank = bank, hflip = b & 0x1000 ~= 0, vflip = b & 0x2000 ~= 0}
            nextTile = nextTile + count
            if counter then hasCounter = true end
            if #parts == 24 then break end
        end
    end
    if not hasCounter then return end
    for i = 1, 16 do banks[i] = banks[i] or string.rep("\0", 32) end
    local ok, value = pcall(gfx.sprite, {tiles = table.concat(tiles), palette = table.concat(banks),
        width = 48, height = 56, parts = parts})
    local remaining
    for _, x in ipairs({2, 8, 14}) do
        if digits[x] ~= nil then remaining = (remaining or 0) * 10 + digits[x] end
    end
    return ok and value or nil, remaining, current, upcoming
end

-- The HUD's 8x8 digit sprites are evidence of an arena even when the
-- transition or the battle menu changes the background-control registers.
local function hasBattleHud()
    if next(countGlyphs) == nil then loadGlyphs() end
    local oam = mem.read(0x07000000, 1024)
    for offset = 1, #oam, 8 do
        local a, b, c = string.unpack("<I2I2I2", oam, offset)
        local x, y = b & 511, a & 255
        if (x == 2 or x == 8 or x == 14) and y == 148 and a & 0xE300 == 0
            and b >> 14 == 0 and (c >> 10) & 3 == 1 then
            if countGlyphs[mem.read(0x06010000 + (c & 1023) * 32, 32)] ~= nil then return true end
        end
    end
    return false
end

local function arenaRegisters()
    local display = mem.u16(0x04000000)
    return display, mem.u16(0x04000008), mem.u16(0x0400000A)
end

function M.battleExited()
    local display, bg0, bg1 = arenaRegisters()
    return (display & 7 == 0 and bg1 == 0x1E09 and (bg0 == 0x1F0C or bg0 == 0x1F0E))
        or bg0 == 0x1C03 or bg0 == 0x1A02 or bg1 == 0x1709
end

function M.battle()
    local display, bg0, bg1 = arenaRegisters()
    if display & 0x1000 == 0 then return end
    -- The battle HUD allocation moves when the arena uses different assets.
    local hud = mem.u32(0x02033E7C)
    if hud < 0x02000000 or hud > 0x0203FFD0 or hud & 3 ~= 0 then return end
    local hp, maxHp = mem.u16(hud + 0x2C), mem.u16(hud + 0x2E)
    if maxHp == 0 or maxHp > 9999 or hp > maxHp then return end
    -- Ordinary fights can retain the field's BG0 configuration with BG0 disabled.
    local arena = display & 0x47 == 0x42 and bg1 == 0x1E09
        and (bg0 == 0x1C08 or display & 0x0100 == 0)
    if arena or (not M.battleExited() and hasBattleHud()) then return {hp = hp, maxHp = maxHp} end
end

return M
