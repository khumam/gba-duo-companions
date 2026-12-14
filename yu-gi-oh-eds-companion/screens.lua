-- screens.lua: turns the data main.lua read into the pictures each page shows.
local S = {}
local A = pack.require("art")
local Data = pack.require("game_data")
local C = A.C
local pack = string.pack

local NAV = { { "cards", "Deck Edit" }, { "battle", "Battle" }, { "record", "Record" }, { "calendar", "Calendar" } }

-- The two big pictures are built once at load (a 5M budget) rather than on the tick that first shows them (1M).
function S.prepare()
    A.deckWall(25, true)
    A.calendarBoard()
end

-- ---- shared ---------------------------------------------------------------------------------------------------------
local function nav(page, duelling)
    return A.image("nav:" .. page .. (duelling and "!" or ""), 240, 16, function(c)
        for i, tab in ipairs(NAV) do
            local x, on = (i - 1) * 60, tab[1] == page
            c:window(x, 0, 60, 16, on and C.blue or C.navy, on and C.gold or C.sky)
            local color = on and C.yellow or (tab[1] == "battle" and not duelling) and C.grey or C.white
            c:text(tab[2], x, 2, "name", color, { align = "center", width = 60 })
        end
    end)
end

local function textImage(key, w, h, text, font, color, x, y, opts)
    return A.image(key, w, h, function(c) c:text(text, x or 0, y or 0, font, color, opts) end)
end

-- ---- card pictures --------------------------------------------------------------------------------------------------
local ATTR_ICON = { 0x08636828, 0x086368F0, 0x086369B8, 0x08636A80, 0x08636B48, 0x08636C10, 0x08636E68 }
local TRAP_ICON, MAGIC_ICON = 0x08636CD8, 0x08636DA0
local TYPE_ICON = { 0x08637474, 0x0863753C, 0x08637604, 0x086376CC, 0x08637794, 0x0863785C, 0x08637924, 0x086379EC,
    0x08637AB4, 0x08637B74, 0x08637C3C, 0x08637D04, 0x08637DCC, 0x08637E94, 0x08637F5C, 0x08638024, 0x086380EC,
    0x086381B4, 0x0863827C, 0x08638344 }
local SUB_ICON = { 0x08636F30, 0x08636FEC, 0x086370A8, 0x08637164, 0x08637220, 0x086372D8 }

local function attributeIcon(card)
    if card.kindId == 22 then return MAGIC_ICON end
    if card.kindId == 21 then return TRAP_ICON end
    return ATTR_ICON[card.attributeId]
end

local function typeIcon(card)
    if card.monster then return TYPE_ICON[card.kindId] end
    return SUB_ICON[card.subtypeId]
end

local statDigits, star
local function digitPalette()
    return "\0\0" .. pack("<I2", 0x7FFF) .. pack("<I2", 0x7F4C) .. string.rep("\0", 26)
end

-- attribute and type icons, sword and shield, ATK and DEF, level stars: 96 x 32
local function cardInfo(card)
    return A.sprite("info:" .. card.id, 96, 32, function()
        local parts, banks = {}, {}
        local function icon(addr, bank, x)
            if not addr then return end
            local data, palette = A.block(addr, 16, 16)
            parts[#parts + 1], banks[bank] = { x, 0, 16, 16, data, bank }, palette
        end
        icon(attributeIcon(card), 1, 0)
        icon(typeIcon(card), 2, 18)
        if card.monster then
            local sword, palette = A.block(0x0863CA1C, 8, 16)
            parts[#parts + 1], banks[3] = { 38, 0, 8, 16, sword, 3 }, palette
            statDigits = statDigits or mem.read(0x0871CA54, 320)
            banks[4] = digitPalette()
            for line, value in ipairs({ card.atk, card.def }) do
                local text = tostring(value)
                for i = 1, #text do
                    local d = text:byte(i) - 48
                    parts[#parts + 1] = { 80 - 8 * (#text - i + 1), (line - 1) * 8, 8, 8,
                        statDigits:sub(d * 32 + 1, d * 32 + 32), 4 }
                end
            end
            star = star or mem.read(0x08704EC8, 32)
            banks[5] = mem.read(0x08704EE8, 32)
            for i = 0, math.min(12, card.stars) - 1 do parts[#parts + 1] = { i * 8, 20, 8, 8, star, 5 } end
        end
        if #parts == 0 then parts[1] = { 0, 0, 8, 8, string.rep("\0", 32), 0 } end
        return parts, banks
    end)
end

local function art(card) return card.art end

-- ---- the deck page --------------------------------------------------------------------------------------------------
local function deckDigit(d) return (d >= 1 and d <= 5) and 383 + d or 448 + (d == 0 and 4 or d - 6) end

-- the game's bottom panel: the three decks and their counts, and the box on the right for the fusion deck
local function strip(scope, card, totals)
    local copies = card and { card.trunk, card.main, card.side } or {}
    local key = table.concat({ "strip", scope, copies[1] or "", copies[2] or "", copies[3] or "", totals[1], totals[2],
        totals[3], totals[4] }, ":")
    return A.sprite(key, 240, 48, function()
        local parts = {}
        local function add(x, y, w, h, tile, bank, hflip, vflip)
            parts[#parts + 1] = { x, y, w, h, A.deckBlock(tile, w, h), bank, hflip, vflip }
        end
        local function number(n, right, y)
            local text = tostring(n)
            for i = 1, #text do add(right - 8 * (#text - i + 1), y, 8, 16, deckDigit(text:byte(i) - 48), 10) end
        end
        if scope <= 3 then
            local x = ({ 16, 72, 128 })[scope]
            add(x, 0, 16, 16, 192, 0); add(x + 34, 0, 16, 16, 192, 0, true)
            add(x, 29, 16, 16, 192, 0, false, true); add(x + 34, 29, 16, 16, 192, 0, true, true)
        else
            add(192, 0, 16, 16, 192, 0); add(224, 0, 16, 16, 192, 0, true)
            add(192, 32, 16, 16, 192, 0, false, true); add(224, 32, 16, 16, 192, 0, true, true)
        end
        -- on top the chosen card's copies, below the deck's total, as the game lays them out
        for i, right in ipairs({ 56, 112, 176 }) do
            if copies[i] then number(copies[i], right, 7) end
            number(totals[i], right, 24)
        end
        number(totals[4], 232, 26)
        add(29, 0, 32, 16, scope == 1 and 0 or 128, 0)
        add(80, 0, 32, 16, scope == 2 and 4 or 132, 0)
        add(135, 0, 32, 16, scope == 3 and 8 or 324, 0)
        add(13, 9, 32, 32, 768, 4)
        add(72, 10, 32, 32, 24, 3)
        add(127, 10, 32, 32, 16, 2)
        local banks = {}
        for _, n in ipairs({ 0, 2, 3, 4, 10 }) do banks[n] = A.deckPalette(n) end
        return parts, banks
    end)
end

local function fusionLabel(scope)
    return A.image("fusion:" .. scope, 40, 8, function(c)
        c:rect(0, 0, 40, 8, C.box)
        c:text("FUSION", 0, 0, "small", scope == 4 and C.yellow or C.white, { align = "center", width = 40, adv = 5 })
    end)
end

-- the stone frame round the card art, 88 x 96
local function artFrame()
    return A.sprite("frame", 88, 96, function()
        local parts = {}
        for _, p in ipairs({ { 48, 0, 32, 16, 139 }, { 0, 0, 32, 16, 389 }, { 16, 0, 32, 16, 391 },
            { 72, 0, 16, 16, 142 }, { 0, 16, 16, 32, 203 }, { 0, 48, 16, 32, 331 }, { 72, 16, 16, 32, 206 },
            { 72, 48, 16, 32, 334 }, { 0, 80, 32, 16, 453 }, { 24, 80, 32, 16, 456 }, { 56, 80, 32, 16, 460 } }) do
            parts[#parts + 1] = { p[1], p[2], p[3], p[4], A.deckBlock(p[5], p[3], p[4]), 1 }
        end
        return parts, { [1] = A.deckPalette(1) }
    end)
end

local function nameRow(name, qty)
    return A.image("row:" .. name .. ":" .. qty, 120, 24, function(c)
        local lines = A.wrap(name, 16)
        if #lines > 2 then lines = { lines[1], A.fit(table.concat(lines, " ", 2), 96, "name") } end
        if #lines < 2 then
            c:text(lines[1] or "", 0, 6, "name", C.white)
        else
            c:text(lines[1], 0, 0, "name", C.white)
            c:text(lines[2], 0, 11, "name", C.white)
        end
        c:text("x" .. qty, 0, 6, "name", C.cyan, { align = "right", width = 120 })
    end)
end

-- Only a few new pictures a tick, so a long list fills in over a moment instead of overrunning one. What counts is
-- what art.lua still holds: its caches clear now and then, and the rows are paced again after that.
local ROWS_PER_TICK = 16
local function rowPictures(rows, limit)
    local fresh = 0
    for _, row in ipairs(rows) do
        local made = A.drawn("row:" .. row.name .. ":" .. row.qty)
        if not made and fresh < limit then fresh, made = fresh + 1, true end
        if made then row.img = nameRow(row.name, row.qty) end
        row.mini = A.mini(row.face)
    end
end

local function pageLabel(text)
    return A.image("pager:" .. text, 48, 16, function(c)
        c:text(text, 0, 2, "name", C.white, { align = "center", width = 48 })
    end)
end

local function pagerKey(label, on)
    return A.image("key:" .. label .. tostring(on), 24, 16, function(c)
        c:window(0, 0, 24, 16, on and C.blue or C.navy, on and C.sky or C.grey)
        c:text(label, 0, 2, "name", on and C.white or C.grey, { align = "center", width = 24 })
    end)
end

function S.cards(out, ui)
    local scope = out.scopeTrunk and 1 or out.scopeMain and 2 or out.scopeSide and 3 or 4
    local v = {
        wall = A.deckWall(25, true),
        strip = strip(scope, out.card, { out.trunk or 0, out.main or 0, out.side or 0, out.fusion or 0 }),
        fusion = fusionLabel(scope),
        frame = artFrame(),
        page = pageLabel(out.cardPage or "1 / 1"),
        prev = pagerKey("<", out.hasPrevious),
        next = pagerKey(">", out.hasNext),
    }
    -- the card view covers the list and costs a tick's worth on its own, so no new rows while it's open
    rowPictures(out.cards or {}, out.viewCard and 0 or ROWS_PER_TICK)
    if out.card then
        v.info = cardInfo(out.card)
        v.art = art(out.card)
    else
        v.empty = A.image("empty:" .. (out.cardMessage or ""), 80, 48, function(c)
            for i, line in ipairs(A.wrap(out.cardMessage or "", 13)) do
                c:text(line, 0, (i - 1) * 12, "name", C.white)
            end
        end)
    end
    return v
end

-- ---- the card view --------------------------------------------------------------------------------------------------
local function cardOverlay(card)
    return A.sprite("over:" .. card.id, 104, 144, function()
        local parts, banks = {}, {}
        local addr = attributeIcon(card)
        if addr then
            local data, palette = A.block(addr, 16, 16)
            parts[#parts + 1], banks[1] = { 76, 6, 16, 16, data, 1 }, palette
        end
        if card.monster then
            star = star or mem.read(0x08704EC8, 32)
            banks[5] = mem.read(0x08704EE8, 32)
            local n = math.min(8, card.stars)
            for i = 1, n do parts[#parts + 1] = { 92 - 8 * i, 22, 8, 8, star, 5 } end
            local text = A.canvasBytes("atk:" .. card.atk .. ":" .. card.def, 32, 16, function(c)
                c:text("ATK", 0, 0, "small", C.black, { shadow = false })
                c:text("DEF", 0, 8, "small", C.black, { shadow = false })
                c:text(tostring(card.atk), 0, 0, "small", C.black, { shadow = false, align = "right", width = 32 })
                c:text(tostring(card.def), 0, 8, "small", C.black, { shadow = false, align = "right", width = 32 })
            end)
            parts[#parts + 1], banks[6] = { 60, 117, 32, 16, text, 6 }, A.UIPAL
        end
        if #parts == 0 then parts[1] = { 0, 0, 8, 8, string.rep("\0", 32), 0 } end
        return parts, banks
    end)
end

local function faceOf(card) return Data.face(card.id) end

function S.cardView(card, owned)
    local v = {
        head = A.image("head:" .. card.name, 240, 16, function(c)
            c:rect(0, 0, 240, 16, C.blue)
            c:text(A.fit(card.name, 232, "name"), 4, 2, "name", C.white)
        end),
        kind = A.image("kind:" .. card.kind, 136, 16, function(c)
            c:rect(0, 0, 136, 16, C.navy)
            c:text(A.fit("[" .. card.kind .. "]", 130, "name"), 4, 2, "name", C.white)
        end),
        frame = A.frame(faceOf(card)),
        over = cardOverlay(card),
        art = art(card),
    }
    local lines = A.wrap(card.description, 26)
    local h = math.min(256, (#lines * 11 + 12) // 8 * 8)
    v.text = A.image("desc:" .. card.id, 136, h, function(c)
        for i, line in ipairs(lines) do c:text(line, 3, (i - 1) * 11 + 1, "desc", C.white) end
    end)
    v.textCss = string.format("%.3fpx", h * 2.168)
    local counts = owned and ("Trunk " .. card.trunk .. "   Main " .. card.main .. "   Side " .. card.side
        .. "   Fusion " .. card.fusion) or "In your hand"
    v.copies = A.image("copies:" .. counts, 240, 32, function(c)
        c:window(0, 0, 240, 32, C.navy, C.sky)
        c:text(counts, 0, 4, "name", C.white, { align = "center", width = 240, adv = 5 })
        c:text("TAP TO CLOSE", 0, 19, "small", C.cyan, { align = "center", width = 240, adv = 5 })
    end)
    return v
end

-- ---- the duel page --------------------------------------------------------------------------------------------------
local lpDigits, cursorBlock
local function duelWall()
    return A.picture("duel", 30, 25, function()
        local sand = A.grid(0x0867CC0C, 30, 25, function(x, y) return x % 4, y % 4 end)
        local boxes = A.grid(0x0867BB7C, 30, 25, function(x, y)
            if y < 5 then return x, y + 17 end
        end)
        return { sand, boxes }, true
    end)
end

local function lifePoints(mine, theirs, lowMine, lowTheirs)
    return A.sprite(table.concat({ "lp", mine, theirs, tostring(lowMine), tostring(lowTheirs) }, ":"), 240, 40, function()
        lpDigits = lpDigits or mem.read(0x0867E6BC, 320)
        local plain = mem.read(0x0867E4BC, 32)
        local red = plain:sub(1, 2) .. pack("<I2", 0x001F) .. plain:sub(5)
        local parts = {}
        local function number(value, right, y, bank)
            local text = tostring(value)
            for i = 1, #text do
                local d = text:byte(i) - 48
                parts[#parts + 1] = { right - 8 * (#text - i + 1), y, 8, 8, lpDigits:sub(d * 32 + 1, d * 32 + 32), bank }
            end
        end
        number(mine, 96, 16, lowMine and 2 or 1)
        number(theirs, 200, 24, lowTheirs and 2 or 1)
        local label = mem.read(0x0867EE5C, 64)
        parts[#parts + 1] = { 40, 16, 16, 8, label, 3 }
        parts[#parts + 1] = { 144, 24, 16, 8, label, 3 }
        return parts, { [1] = plain, [2] = red, [3] = mem.read(0x0867EE3C, 32) }
    end)
end

local function counts(key, hand, deck)
    return A.image(key .. hand .. ":" .. deck, 56, 8, function(c)
        c:text("H" .. hand .. " D" .. deck, 0, 0, "small", C.ink, { shadow = false, align = "center", width = 56, adv = 5 })
    end)
end

local HAND_SLOTS = 16
S.HAND_SLOTS = HAND_SLOTS
local function handPicture(cards, selected)
    local key = { "hand", selected }
    for i = 1, #cards do key[#key + 1] = cards[i].face end
    return A.sprite(table.concat(key, ":"), 240, 64, function()
        local parts, banks = {}, {}
        cursorBlock = cursorBlock or mem.read(0x08677A1C, 512)
        for i = 1, math.min(HAND_SLOTS, #cards) do
            local x, y = (i - 1) % 8 * 29 + 3, (i - 1) // 8 * 32
            local m = A.MINI[cards[i].face] or A.MINI.monster
            if i == selected then
                parts[#parts + 1], banks[1] = { x + 10, y + 10, 32, 32, cursorBlock, 1 }, mem.read(0x0867793C, 32)
            end
            parts[#parts + 1], banks[m[2]] = { x, y, 32, 32, A.deckBlock(m[1], 32, 32), m[2] }, A.deckPalette(m[2])
        end
        if #parts == 0 then parts[1] = { 0, 0, 8, 8, string.rep("\0", 32), 0 } end
        return parts, banks
    end)
end

function S.duel(out)
    local duel = out.duel
    local bar = "My Deck:" .. duel.deck
    local right = "Opp. Deck:" .. duel.opponentDeck .. "  Hand:" .. duel.opponentHand
    local v = {
        wall = duelWall(),
        lp = lifePoints(duel.lp, duel.opponentLp, out.lowLp, out.lowOpponentLp),
        mine = counts("mine", duel.handSize, duel.deck),
        theirs = counts("theirs", duel.opponentHand, duel.opponentDeck),
        hand = handPicture(out.handCards, out.selectedSlot),
        bar = A.image("bar:" .. bar .. right, 240, 16, function(c)
            c:rect(0, 0, 240, 16, C.navy)
            c:text(bar, 3, 2, "name", C.cyan)
            c:text(right, -3, 2, "name", C.white, { align = "right", width = 240 })
        end),
    }
    if out.noHand then
        v.none = textImage("nohand", 160, 16, "No cards in hand.", "name", C.white, 0, 2,
            { align = "center", width = 160 })
    end
    local card = out.handCard
    if card then
        v.art = art(card)
        v.info = cardInfo(card)
        v.name = A.image("dname:" .. card.name, 152, 32, function(c)
            local lines = A.wrap(card.name, 25)
            for i = 1, math.min(2, #lines) do c:text(lines[i], 0, (i - 1) * 13 + (#lines == 1 and 6 or 0), "name", C.white) end
        end)
        v.kind = textImage("dkind:" .. card.kind, 152, 16, A.fit("[" .. card.kind .. "]", 150, "name"), "name", C.white, 0, 2)
    end
    return v
end

-- ---- the record page ------------------------------------------------------------------------------------------------
local PLATES = { 0x087E6610, 0x087E6974, 0x087E6C38, 0x087E7078, 0x087E743C }
local scoreTiles

local function scoreBoard()
    local function row(y)
        if y < 14 then return y elseif y < 19 then return 13 end
        return y - 5
    end
    return A.picture("score", 30, 25, function()
        local paper = A.grid(0x087E35B8, 30, 25, function(x, y) return x, y % 20 end)
        local frame = A.grid(0x087E4280, 30, 25, function(x, y) return x, row(y) end)
        return { paper, frame }, true
    end)
end

local function scoreKey(record)
    return table.concat({ "record", record.index, record.wins, record.draws, record.losses }, ":")
end

local function scoreRow(record)
    return A.picture(scoreKey(record), 26, 3, function()
        local i = record.index
        local group, slot = (i - 1) // 5, (i - 1) % 5
        local panel = A.grid(0x087E52A4, 26, 3, function(x, y) return x, y + 3 end)
        local plate = A.grid(PLATES[group + 1], 26, 3, function(x, y)
            if y == 0 and x < 8 then return x, slot * 3 end
        end)
        local portrait = A.grid(0x087E795C + (i - 1) * 0x1E8, 26, 3, function(x, y)
            if x >= 1 and x <= 6 and y >= 1 then return x - 1, y - 1 end
        end)
        scoreTiles = scoreTiles or (string.rep("\0", 32) .. mem.read(0x087E3478, 320))
        local cells = {}
        for column, value in ipairs({ record.wins, record.draws, record.losses }) do
            for d = 1, #value do cells[2 * 26 + 10 + (column - 1) * 6 + d - 1] = value:byte(d) - 48 + 1 end
        end
        local digits = { tiles = scoreTiles, palette = mem.read(0x087E3278, 32), map = A.mapString(cells, 26, 3) }
        return { panel, plate, portrait, digits }
    end)
end

function S.record(out)
    local v = { board = scoreBoard() }
    local fresh = 0
    for _, record in ipairs(out.records or {}) do
        local made = A.pictured(scoreKey(record))
        if not made and fresh < 10 then fresh, made = fresh + 1, true end
        record.img = made and scoreRow(record) or nil
    end
    return v
end

-- ---- the calendar page ----------------------------------------------------------------------------------------------
local MONTH_SHEET = 0x087F5DF8
local DIGITS = { plain = 0x087F4118, sunday = 0x087F4518, saturday = 0x087F4918 }
local CURSOR_EDGE, CURSOR, DUEL_MARK, OTHER_MARK = 0x087F4FD8, 0x087F50D8, 0x087F4DD8, 0x087F4E58

local sheetBlocks = {}
local function sheetBlock(tile, w, h)
    local key = tile * 4096 + w * 64 + h
    local data = sheetBlocks[key]
    if not data then
        local out = {}
        for j = 0, h // 8 - 1 do out[#out + 1] = mem.read(MONTH_SHEET + (tile + j * 32) * 32, w // 8 * 32) end
        data = table.concat(out)
        sheetBlocks[key] = data
    end
    return data
end

-- a gold pointer, left (-1) or right (1)
local function arrow(direction)
    return A.image("arrow:" .. direction, 24, 16, function(c)
        local function column(i) return direction < 0 and 8 + i or 15 - i end
        for i = 0, 7 do c:rect(column(i), 7 - i, 1, 2 * i + 2, C.black) end
        for i = 1, 6 do c:rect(column(i), 8 - i, 1, 2 * i, C.gold) end
    end)
end

local function calendarHead(calendar)
    return A.sprite("calhead:" .. calendar.monthIndex .. ":" .. calendar.year, 240, 40, function()
        local parts = {}
        local i = calendar.monthIndex - 1
        local tile = (i // 3) * 2 * 32 + (i % 3) * 10
        parts[#parts + 1] = { 16, 8, 32, 16, sheetBlock(tile, 32, 16), 7 }
        parts[#parts + 1] = { 48, 8, 32, 16, sheetBlock(tile + 4, 32, 16), 7 }
        parts[#parts + 1] = { 80, 8, 16, 16, sheetBlock(tile + 8, 16, 16), 7 }
        for day = 0, 6 do
            parts[#parts + 1] = { 16 + 32 * day, 25, 32, 16, sheetBlock(8 * 32 + 1 + 4 * day, 32, 16), 8 }
        end
        local year = tostring(calendar.year)
        for d = 1, #year do
            parts[#parts + 1] = { 200 + 6 * d, 16, 8, 8,
                mem.read(DIGITS.saturday + (year:byte(d) - 48) * 32, 32), 6 }
        end
        return parts, { [6] = mem.read(0x087F3F18, 32), [7] = mem.read(0x087F5DD8, 32), [8] = mem.read(0x087F7DF8, 32) }
    end)
end

local function cellOrigin(slot)
    return 13 + (slot - 1) % 7 * 32, 37 + (slot - 1) // 7 * 22
end

local function calendarDays(calendar)
    local numbers, marks, key, cursor = {}, {}, { calendar.monthIndex, calendar.year }, nil
    for slot = 1, 42 do
        local day = calendar.days["day" .. slot]
        if day then
            numbers[#numbers + 1] = { slot = slot, day = day }
            if day.marked then
                marks[#marks + 1] = { slot = slot, duel = day.duel }
                key[#key + 1] = slot .. (day.duel and "d" or "m")
            end
            if day.selected then cursor = slot end
        end
    end
    local first = numbers[1] and numbers[1].slot or 1
    local base = "caldays:" .. calendar.monthIndex .. ":" .. calendar.year .. ":" .. first
    local v = {}
    v.days, v.days2 = A.sprite(base, 240, 200, function()
        local parts = {}
        for _, n in ipairs(numbers) do
            local x, y = cellOrigin(n.slot)
            local column = (n.slot - 1) % 7
            local kind = n.day.off and DIGITS.sunday or column == 6 and DIGITS.saturday or DIGITS.plain
            parts[#parts + 1] = { x + 3, y + 3, 8, 8, mem.read(kind + n.day.number * 32, 32), 6 }
        end
        return parts, { [6] = mem.read(0x087F3F18, 32) }
    end)
    if #marks > 0 then
        v.marks, v.marks2 = A.sprite(table.concat(key, ":"), 240, 200, function()
            local parts, banks = {}, {}
            for _, m in ipairs(marks) do
                local x, y = cellOrigin(m.slot)
                local bank = m.duel and 1 or 2
                local data, palette = A.calendarMark(m.duel and DUEL_MARK or OTHER_MARK, 16)
                banks[bank] = palette
                parts[#parts + 1] = { x + 11, y + 13, 16, 16, data, bank }
            end
            return parts, banks
        end)
    end
    if cursor then
        v.cursor = A.sprite("calcursor:" .. cursor, 240, 200, function()
            local x, y = cellOrigin(cursor)
            -- the striped edge over the blue fill, as the game stacks its two sprites
            local edge, edgePalette = A.calendarMark(CURSOR_EDGE, 32)
            local fill, fillPalette = A.calendarMark(CURSOR, 32)
            return { { x, y, 32, 32, edge, 1 }, { x, y, 32, 32, fill, 2 } }, { [1] = edgePalette, [2] = fillPalette }
        end)
    end
    return v
end

function S.calendar(out)
    local calendar = out.calendar
    local v = calendarDays(calendar)
    v.board = A.calendarBoard()
    v.head = calendarHead(calendar)
    v.event = A.image("event:" .. calendar.selected .. "|" .. (calendar.event or ""), 224, 24, function(c)
        c:text(calendar.selected, 0, 0, "desc", C.yellow)
        c:text(A.fit(calendar.event or "", 222, "desc"), 0, 12, "desc", C.white)
    end)
    -- only the day that isn't under the cursor needs a mark of its own
    for slot = 1, 42 do
        local day = calendar.days["day" .. slot]
        if day then day.todayMark = day.today and not day.selected end
    end
    v.prev, v.next = arrow(-1), arrow(1)
    return v
end

-- ---- waiting --------------------------------------------------------------------------------------------------------
function S.waiting()
    return {
        wall = A.deckWall(25, false),
        box = A.image("waiting", 208, 64, function(c)
            c:window(0, 0, 208, 64, C.navy, C.sky)
            c:text("Yu-Gi-Oh!", 0, 6, "name", C.yellow, { align = "center", width = 208 })
            c:text("The Eternal Duelist Soul", 0, 20, "name", C.white, { align = "center", width = 208 })
            c:text("Choose a starter deck", 0, 36, "desc", C.cyan, { align = "center", width = 208 })
            c:text("or continue your game.", 0, 48, "desc", C.cyan, { align = "center", width = 208 })
        end),
    }
end

S.nav = nav
return S
