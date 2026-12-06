local M = {}
local Art = pack.require("card_art")

local SAVE = 0x02011C20
local PLAYER = 0x020192E4
local OPPONENT = 0x0201A048
local HAND = 0x02019968
local CARD_COUNT = 820

local function cleanText(bytes)
    local stop = bytes:find("\0", 1, true)
    return (stop and bytes:sub(1, stop - 1) or bytes):gsub("[^ -~\n]", " "):gsub("%s+", " ")
end

local function readText(address, size)
    return cleanText(mem.read(address, size))
end

local function pointedText(tableAddress, index, size)
    return readText(mem.u32(tableAddress + 4 * index), size)
end

-- Read the ROM name bank once under the script load budget; card selection
-- and filtering then use Lua strings and never scan the bank on the emu bus.
local NAME_STRIDE = 64
local names = mem.read(0x0822C720 + NAME_STRIDE, CARD_COUNT * NAME_STRIDE)
local cards = {}
local function cardName(id)
    if id < 1 or id > CARD_COUNT then return end
    local entry = cards[id]
    if entry == nil then
        local name = cleanText(names:sub((id - 1) * NAME_STRIDE + 1, id * NAME_STRIDE))
        entry = name ~= "" and { name = name, search = name:lower() } or false
        cards[id] = entry
    end
    return entry or nil
end

local lastInventoryBytes, inventory, inventoryTotals
local erasedInventory = string.rep("\255", CARD_COUNT * 4)
local blankInventory = string.rep("\0", CARD_COUNT * 4)
local noCards, noTotals = {}, {0, 0, 0, 0}

function M.inventory()
    local bytes = mem.read(SAVE + 12, CARD_COUNT * 4)
    if bytes == erasedInventory or bytes == blankInventory then return noCards, noTotals end
    if bytes == lastInventoryBytes then return inventory, inventoryTotals end
    local counts = {}
    local totals = {0, 0, 0, 0}
    for id = 1, CARD_COUNT do
        local packed = string.unpack("<I2", bytes, (id - 1) * 4 + 1)
        -- All 820 records in the supported ROM map to named cards.
        if packed ~= 0 then
            local amounts = {packed & 0x3FF, (packed >> 10) & 3, (packed >> 12) & 3, packed >> 14}
            counts[id] = amounts
            for i = 1, 4 do totals[i] = totals[i] + amounts[i] end
        end
    end
    lastInventoryBytes, inventory, inventoryTotals = bytes, counts, totals
    return counts, totals
end

function M.cardName(id)
    local entry = cardName(id)
    return entry and entry.name
end

function M.searchName(id)
    local entry = cardName(id)
    return entry and entry.search
end

local attributes = {"", "Light", "Dark", "Water", "Fire", "Earth", "Wind", "Divine"}

local details = {}
function M.detail(id)
    local cached = details[id]
    if cached then return cached end
    local packed = mem.u32(0x08621DE0 + id * 4)
    local kind = (packed >> 20) & 31
    local isMonster = kind > 0 and kind < 21
    local subtype = ""
    if kind == 21 or kind == 22 then
        local subtypeId = (packed >> 17) & 7
        if subtypeId > 0 and subtypeId < 7 then
            subtype = pointedText(0x08198934, subtypeId, 16):gsub("/", " / ")
        end
    elseif isMonster and ((packed >> 18) & 3) == 2 then
        subtype = " / Fusion"
    elseif isMonster and ((packed >> 18) & 3) == 3 then
        subtype = " / Ritual"
    elseif isMonster and ((packed >> 18) & 3) == 1 then
        subtype = " / Effect"
    end
    local detail = {
        id = id, name = M.cardName(id),
        description = readText(0x082461A0 + id * 480, 480),
        kind = (kind <= 24 and pointedText(0x081988D0, kind, 24) or "") .. subtype,
        monster = isMonster,
        atk = ((packed >> 9) & 511) * 10,
        def = (packed & 511) * 10,
        level = "LV " .. ((packed >> 25) & 15),
        attribute = attributes[(packed >> 29) + 1],
    }
    details[id] = detail
    return detail
end

M.cardArt = Art.draw

-- The Record screen orders several duelists differently from the ROM name table.
local recordOrder = {
    0, 1, 4, 2, 3, 5, 7, 9, 6, 8, 10, 11, 14, 12, 13, 15, 16, 19, 17, 18, 24, 21, 22, 23,
}

-- Blocks reserve 0x1E8 bytes, with short palettes on some portraits.
local portraitTileOffsets = {
    40, 40, 40, 40, 38, 40, 40, 40, 40, 40, 40, 38,
    40, 38, 40, 38, 38, 38, 38, 38, 38, 38, 36, 38,
}

function M.portrait(index)
    local palette = index == 24 and 0x087EA538 or 0x087E7964 + (index - 1) * 0x1E8
    local ok, result = pcall(gfx.decode, {
        tiles = palette + portraitTileOffsets[index], palette = palette, width = 48, height = 16,
    })
    return ok and result or nil
end

local recordBytes, cachedRecords
function M.records(refreshArt)
    local bytes = mem.read(SAVE + 0x20D4, #recordOrder * 4)
    if bytes == recordBytes and not refreshArt then return cachedRecords end
    local rows = {}
    for i, id in ipairs(recordOrder) do
        local score = string.unpack("<I4", bytes, (i - 1) * 4 + 1)
        if i <= 5 or score ~= 0 then
            rows[#rows + 1] = {
                name = pointedText(0x08198468, id, 24),
                wins = score & 0x7FF, draws = score >> 22, losses = (score >> 11) & 0x7FF,
                portrait = M.portrait(i),
            }
        end
    end
    recordBytes, cachedRecords = bytes, rows
    return rows
end

local function video()
    local display = mem.u16(0x04000000)
    return display, mem.u16(0x04000008), mem.u16(0x0400000A),
        mem.u16(0x0400000C), mem.u16(0x0400000E)
end

function M.cardView()
    local display, bg0, bg1, bg2, bg3 = video()
    return display & 7 == 0 and bg0 == 0x44 and bg1 == 0x186 and bg2 == 0x285 and bg3 == 0x8405
end

function M.duelExited()
    local display, bg0, bg1 = video()
    if display & 0x80 ~= 0 then return false end
    return bg1 == 0x84 or bg1 == 0x1A01 or bg1 == 0x4105
        or (display & 0x47 == 0x04 and bg0 == 7 and bg1 == 0x8106)
end

function M.duel(active, includeHand)
    local display, bg0, bg1, bg2, bg3 = video()
    local lp, opponentLp = mem.u16(PLAYER), mem.u16(OPPONENT)
    local arena = display & 0x47 == 0x40 and bg1 == 0x8106
    -- Dialogues and effects can change the mode, the active layers or OBJ mapping.
    -- While a duel is active, the arena's other layers and live LP still identify it.
    local arenaOverlay = active and bg0 == 7 and bg2 == 0x8305 and bg3 == 0x504 and lp > 0 and opponentLp > 0
    if not arena and not arenaOverlay then return end
    local handCount, opponentHand = mem.u8(PLAYER + 2), mem.u8(OPPONENT + 2)
    local deck, opponentDeck = mem.u8(PLAYER + 3), mem.u8(OPPONENT + 3)
    if handCount > 70 or opponentHand > 70 or deck > 60 or opponentDeck > 60 then return end
    local hand
    if includeHand then
        hand = {}
        for i = 0, handCount - 1 do
            local id = mem.u16(HAND + 4 * i) & 0x7FF
            if cardName(id) then hand[#hand + 1] = id end
        end
    end
    return {
        lp = lp, opponentLp = opponentLp,
        deck = deck, opponentDeck = opponentDeck, hand = hand, handSize = handCount, opponentHand = opponentHand,
    }
end

return M
