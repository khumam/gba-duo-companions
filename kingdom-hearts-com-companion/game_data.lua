local regions = {
    B8CE = {
        player = 0x02039CA8, cards = 0x08F70AC0,
        map = 0x09EE4C80, rooms = 0x09EF7048, mapDescriptions = 0x09EE90D0,
        sora = 0x088E3702, keyblade = 0x088E3320, soraPalette = 0x08F683A4,
        countGlyphs = 0x0909D3AC, oneGlyph = 0x0909D2AC, valueGlyphs = 0x0905EAE8,
        sleightText = 0x0903BD0C, sleightPalette = 0x08F69BA4,
        sleightSheets = {{0x09080074, 0x09EE9FC0}, {0x090822F2, 0x09EEA004}, {0x09086C1C, 0x09EEA0B0}},
        worlds = 0x09EF90CC, worldText = 0x09EE9138,
        journal = 0x0815574C, journalStride = 56, journalArt = 12,
    },
    B8CP = {
        player = 0x0203A2B8, cards = 0x08F81A98,
        map = 0x09F7003C, rooms = 0x09F826B8, mapDescriptions = 0x09F74540,
        sora = 0x0890F026, keyblade = 0x0890EC44, soraPalette = 0x08F648FC,
        countGlyphs = 0x09182E08, oneGlyph = 0x09182D08, valueGlyphs = 0x090EB908,
        sleightText = 0x090D15C8, sleightPalette = 0x08F660FC,
        sleightSheets = {{0x09127204, 0x09F757B8}, {0x09131BFE, 0x09F7590C}, {0x0914A2E4, 0x09F75C68}},
        worlds = 0x09F849CC, worldText = 0x09F745A8,
        journal = 0x0887B200, journalStride = 52, journalArt = 8,
        localized = true,
    },
}
local M = {}
local R = regions[game.code]
local T = pack.require("tables")
local PLAYER = R.player
local DECK = PLAYER + 0x138
local CP_LIMIT = PLAYER + 2
local MAP_STOCK = PLAYER + 0xC18

-- The game's own punctuation; USA stores UTF-16, Europe one byte per character.
local special = {[0x85] = "…", [0x92] = "'", [0x93] = '"', [0x94] = '"', [0xB7] = "·", [0xE9] = "é",
    [0x25A0] = "■", [0x2605] = "★", [0xE000] = "—"}
local special8 = {[0x11] = "■", [0x15] = "★"}

local function glyph(char, extra)
    if char == 10 or char == 31 then return "\n" end
    if char >= 32 and char <= 126 then return string.char(char) end
    return (extra and extra[char]) or special[char] or "?"
end

local function utf16(address, length)
    local chars = {}
    local bytes = mem.read(address, length * 2)
    for i = 1, #bytes - 1, 2 do
        local char = string.unpack("<I2", bytes, i)
        if char == 0 then break end
        chars[#chars + 1] = glyph(char)
    end
    return table.concat(chars)
end

local function text8(address, length)
    local chars = {}
    local raw = mem.read(address, length)
    for i = 1, #raw do
        local char = raw:byte(i)
        if char == 0 then break end
        chars[#chars + 1] = glyph(char, special8)
    end
    return table.concat(chars)
end

-- A string with its line breaks kept.
local function paragraph(address, length)
    if R.localized then return text8(mem.u32(address), length) end
    return utf16(address, length)
end

local function english(address, length)
    return (paragraph(address, length):gsub("\n", " "))
end

local function lines(address)
    local out = {}
    for line in (paragraph(address, 200) .. "\n"):gmatch("(.-)\n") do
        out[#out + 1] = {text = line}
    end
    return out
end

local OAM_DIMS = {
    {{8,8},{16,16},{32,32},{64,64}},
    {{16,8},{32,8},{32,16},{64,32}},
    {{8,16},{8,32},{16,32},{32,64}},
}

local function isRom(address)
    return address >= 0x08000000 and address < 0x0A000000
end

-- A picture stored as its frame (a count, then OAM attribute triples), a palette and 4bpp tiles,
-- centred on a fixed canvas so the layout can give it a fixed box.
local pictures = {}
local function picture(frame, palette, tiles, width, height, keep)
    if not (isRom(frame) and isRom(palette) and isRom(tiles)) then return end
    local key = frame .. ":" .. tiles .. ":" .. width
    local args = pictures[key]
    if not args then
        local count = mem.u16(frame)
        if count < 1 or count > 32 then return end
        local raw = mem.read(frame + 2, count * 6)
        local parts = {}
        local left, top, right, bottom = 512, 512, -512, -512
        for i = 0, count - 1 do
            local a, b, c = string.unpack("<I2I2I2", raw, i * 6 + 1)
            local x, y = b & 511, a & 255
            if x > 255 then x = x - 512 end
            if y > 127 then y = y - 256 end
            local shape = OAM_DIMS[(a >> 14) + 1]
            if not shape then return end
            local w, h = table.unpack(shape[(b >> 14) + 1])
            parts[#parts + 1] = {x = x, y = y, w = w, h = h, tile = c & 1023, bank = 0,
                hflip = b & 0x1000 ~= 0, vflip = b & 0x2000 ~= 0}
            left, top = math.min(left, x), math.min(top, y)
            right, bottom = math.max(right, x + w), math.max(bottom, y + h)
        end
        local dx, dy = (width - (right - left)) // 2 - left, (height - (bottom - top)) // 2 - top
        if keep then dx, dy = 0, 0 end
        for _, part in ipairs(parts) do part.x, part.y = part.x + dx, part.y + dy end
        args = {tiles = tiles, palette = palette, width = width, height = height, parts = parts}
        pictures[key] = args
    end
    local ok, value = pcall(gfx.sprite, args)
    return ok and value or nil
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
        miniTiles = mem.u32(address + 4), miniPalette = mem.u32(address + 8),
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
        name = name:gsub("\n", " ")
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

-- The crown-shaped thumbnail Review Decks lays out in its tray.
function M.miniArt(id)
    local entry = card(id)
    return sprite(entry.miniTiles, entry.miniPalette, 16, 32)
end

local mapGroups = {"Green", "Red", "Blue", "Key"}
local mapNames = {}

-- A map card's group, which is the colour of its crown.
function M.mapColor(id)
    return mapGroups[mem.u16(R.map + id * 400 + 36)]
end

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
        -- Palettes 0 and 1 are Sora's sprite and shadow, which walk into this corner; the card stack uses higher ones.
        if shape and a & 0x0300 == 0 and a & 0x2000 == 0 and c >> 12 >= 2 and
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

local function bit(bytes, index)
    return (bytes:byte(index // 8 + 1) >> (index % 8)) & 1 == 1
end

-- 1 attack, 2 magic, 3 friend: the Status list's tabs.
local sleightKinds = {[5] = 1, [6] = 1, [67] = 3, [73] = 3, [74] = 3}
for id = 46, 52 do sleightKinds[id] = 1 end
for id = 14, 43 do sleightKinds[id] = 3 end

function M.sleights()
    local learned, fresh = mem.read(PLAYER + 0x14, 16), mem.read(PLAYER + 0x24, 16)
    local out = {}
    for index, id in ipairs(T.sleightBits) do
        if id and bit(learned, index - 1) then
            out[#out + 1] = {id = id, kind = sleightKinds[id] or 2, new = bit(fresh, index - 1)}
        end
    end
    return out
end

-- The list entry the game pre-draws: its type mark and its name, 80 x 16.
function M.sleightName(id)
    local where = T.sleightNames[id]
    if not where then return end
    local sheet, frames = table.unpack(R.sleightSheets[where[1]])
    return picture(mem.u32(frames + where[2] * 4), R.sleightPalette, sheet, 80, 16, true)
end

-- Europe keeps the same descriptions in a different order.
local function textSlot(id)
    if not R.localized then return id end
    if id == 0 then return 0 elseif id == 1 then return 2 elseif id == 7 then return 1
    elseif id == 8 then return 3 elseif id <= 6 then return id - 7
    elseif id <= 56 then return id - 5 elseif id <= 67 then return id - 6 end
    return id - 7
end

function M.sleightText(id)
    local pair = mem.u32(R.sleightText + textSlot(id) * 8)
    return lines(mem.u32(pair)), lines(mem.u32(pair + 4))
end

-- Donald and Goofy first, then the others in the game's bit order. Numbers are their friend cards.
local friendCards = {{1, 240}, {0, 250}, {2, 330}, {3, 340}, {4, 350}, {5, 360}, {6, 370}, {7, 670}}

function M.friends()
    local mask = mem.u8(PLAYER + 0x84)
    local out = {}
    for _, friend in ipairs(friendCards) do
        if (mask >> friend[1]) & 1 == 1 and #out < 3 then
            out[#out + 1] = {slot = #out + 1, card = friend[2], art = M.miniArt(friend[2])}
        end
    end
    return out
end

-- The stock holds one halfword per card owned; its top nibble marks the decks that use it.
function M.cardsInUse()
    local raw = mem.read(PLAYER + 0x3D8, 0xC18 - 0x3D8)
    local owned, used = 0, 0
    for i = 1, #raw - 1, 2 do
        local value = string.unpack("<I2", raw, i)
        if value & 0x0FFF == 0x0FFF then break end
        owned = owned + 1
        if value >> 12 ~= 0 then used = used + 1 end
    end
    return used, owned
end

-- World cards played, one per floor. A floor without one stays unnamed.
function M.floors()
    local raw = mem.read(PLAYER + 0x8E, 12 * 4)
    local out = {}
    for floor = 1, 12 do
        local id = raw:byte((floor - 1) * 4 + 1)
        if id >= 1 and id <= 13 then out[floor] = id end
    end
    return out
end

function M.worldName(id)
    return english(mem.u32(R.worlds + (id - 1) * 0x34 + 48), 40)
end

function M.worldDescription(id)
    return lines(mem.u32(R.worldText + T.worldText[id] * 4))
end

function M.worldArt(id, big)
    local info = R.worlds + (id - 1) * 0x34 + (big and 28 or 8)
    local frame, tiles, palette = mem.u32(info + 16), mem.u32(info + 8), mem.u32(info)
    if big then return picture(frame, palette, tiles, 104, 118) end
    return picture(frame, palette, tiles, 48, 48)
end

function M.journalState()
    return mem.read(PLAYER + 0x3C, 32), mem.read(PLAYER + 0x5C, 32)
end

M.bit = bit

local titles = {}
function M.journalTitle(record)
    if not titles[record] then
        titles[record] = english(mem.u32(R.journal + record * R.journalStride), 60)
    end
    return titles[record]
end

function M.journalLineCount(record)
    local info = R.journal + record * R.journalStride
    if R.localized then return mem.u16(mem.u32(info + 4) + 20) end
    return mem.u32(info + 8)
end

function M.journalLine(record, line)
    local list = mem.u32(R.journal + record * R.journalStride + 4)
    if R.localized then return (text8(mem.u32(mem.u32(list) + line * 4), 80):gsub("\n", " ")) end
    return (utf16(mem.u32(list + line * 4), 80):gsub("\n", " "))
end

function M.journalPicture(record)
    local art = R.journal + record * R.journalStride + R.journalArt
    return picture(mem.u32(art), mem.u32(art + 4), mem.u32(art + 8), 104, 118)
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
