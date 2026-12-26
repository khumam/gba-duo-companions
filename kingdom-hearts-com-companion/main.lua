local supported = game.code == "B8CE" or game.code == "B8CP"
local Data = supported and pack.require("game_data")
local WorldMap = supported and pack.require("world_map")
local Tables = supported and pack.require("tables")
local started, wasWaiting = false, false
local battle, missed, enterBattle = nil, 0, false
local lastPage = "status"

-- Window art per card kind (Attack, Magic, Item, Enemy) and per map card colour.
local cardFrames = {"red", "blue", "green", "black"}
local mapFrames = {Red = "red", Green = "green", Blue = "blue", Key = "yellow"}

local function frame(name)
    return "asset:ui/" .. name .. ".png"
end

local PAGE_SIZE = 12

-- One tray page of rows; also fills the scrollbar's fields. track is the scrollbar's height in game pixels.
local function paginate(out, rows, wanted, track)
    track = track or 111
    local pages = math.max(1, (#rows + PAGE_SIZE - 1) // PAGE_SIZE)
    local page = math.max(1, math.min(pages, math.floor(tonumber(wanted) or 1)))
    local shown = {}
    for position = (page - 1) * PAGE_SIZE + 1, math.min(page * PAGE_SIZE, #rows) do
        shown[#shown + 1] = rows[position]
    end
    out.hasPages = pages > 1
    out.hasPrevious, out.hasNext = page > 1, page < pages
    out.prevPage, out.nextPage = page - 1, page + 1
    -- The thumb travels the track minus its own height (14).
    out.scrollTop = string.format("%.1f%%", pages > 1 and (page - 1) * (track - 14) / track * 100 / (pages - 1) or 0)
    return shown
end

-- Which tray tab is chosen: 0 is ALL, 1-4 the types or colours.
local function chosenTab(out, wanted)
    local kind = math.floor(tonumber(wanted) or 0)
    if kind < 1 or kind > 4 then kind = 0 end
    out.tabs = {kall = kind == 0, k1 = kind == 1, k2 = kind == 2, k3 = kind == 3, k4 = kind == 4}
    return kind
end

local function decks(ui, out, sets, stats)
    local index = math.floor(tonumber(ui.deck) or stats.equipped)
    if index < 1 or index > 3 then index = 1 end
    out.deck = sets[index]
    for _, set in ipairs(sets) do
        set.selected = set.index == index
        set.dim = not set.selected
        set.frame = frame("deck" .. set.index .. (set.selected and "-on" or "-off"))
    end
    out.decks = sets
    local kind = chosenTab(out, ui.deckKind)
    local kinds, cards = {0, 0, 0, 0}, {}
    for _, entry in ipairs(Data.deckCards(index)) do
        if kinds[entry.categoryId] then kinds[entry.categoryId] = kinds[entry.categoryId] + 1 end
        if kind == 0 or entry.categoryId == kind then cards[#cards + 1] = entry end
    end
    out.kinds = {
        attack = string.format("%02d", kinds[1]), magic = string.format("%02d", kinds[2]),
        item = string.format("%02d", kinds[3]), enemy = string.format("%02d", kinds[4]),
    }
    out.deckCards = paginate(out, cards, ui.cardPage)
    local picked
    for _, entry in ipairs(out.deckCards) do
        if entry.slot == tonumber(ui.cardSlot) then picked = entry end
    end
    picked = picked or out.deckCards[1]
    for _, entry in ipairs(out.deckCards) do
        entry.selected = entry == picked
        entry.filled = true
        entry.art = Data.miniArt(entry.id)
    end
    out.hasCard = picked ~= nil
    out.emptyDeck = not out.hasCard
    if picked then
        -- The detail window shows the full 32x32 face, the tray the small one.
        out.card = {
            name = picked.name, category = picked.category, value = picked.value,
            art = Data.cardArt(picked.id), frame = frame("card-" .. (cardFrames[picked.categoryId] or "black")),
        }
    end
end

-- Map card tabs, in the game's order: red, green, blue, gold (key cards).
local roomColors = {"Red", "Green", "Blue", "Key"}

local function mapCards(ui, out)
    local all, total = Data.mapCards()
    -- The game counts room cards out of 99; an overfilled (cheated) save just shows the number.
    out.mapTotal = total <= 99 and total .. "/99" or tostring(total)
    local kind = chosenTab(out, ui.roomKind)
    local colors, rows = {Red = 0, Green = 0, Blue = 0}, {}
    for _, row in ipairs(all) do
        if colors[row.color] then colors[row.color] = colors[row.color] + row.stock end
        if kind == 0 or row.color == roomColors[kind] then rows[#rows + 1] = row end
    end
    out.kinds = {red = colors.Red, green = colors.Green, blue = colors.Blue, total = total}
    out.mapCards = paginate(out, rows, ui.roomPage)
    local picked
    for _, row in ipairs(out.mapCards) do
        if row.id == tonumber(ui.mapCard) then picked = row end
    end
    picked = picked or out.mapCards[1]
    for _, row in ipairs(out.mapCards) do row.selected = row == picked end
    out.hasMapCard = picked ~= nil
    out.emptyMap = not out.hasMapCard
    if picked then
        out.mapCard = Data.mapDetail(picked)
        out.mapCard.frame = frame("desc-" .. (mapFrames[picked.color] or "black"))
        local counts = out.mapCard.counts
        out.mapLow = {table.unpack(counts, 1, 5)}
        out.mapHigh = {table.unpack(counts, 6, 10)}
    end
end

local function status(ui, out, stats)
    local sets = Data.decks()
    out.equipped = sets[stats.equipped]
    out.sora = Data.sora()
    -- padded the way the game prints them
    out.level = string.format("%02d", stats.level)
    out.exp, out.nextExp = string.format("%06d", stats.exp), string.format("%06d", stats.nextExp)

    local kind = chosenTab(out, ui.sleightKind)
    if kind > 3 then kind = 0 end
    local rows = {}
    for _, row in ipairs(Data.sleights()) do
        if kind == 0 or row.kind == kind then rows[#rows + 1] = row end
    end
    out.sleights = paginate(out, rows, ui.sleightPage, 130)
    out.noSleights = #rows == 0
    local picked
    for _, row in ipairs(out.sleights) do
        row.key = row.id + 1
        row.selected = row.key == tonumber(ui.sleight)
        row.toggle = row.selected and 0 or row.key
        row.fresh = row.new
        row.name = Data.sleightName(row.id)
        if row.selected then picked = row end
    end
    if picked then
        local description, requirement = Data.sleightText(picked.id)
        local asked = tonumber(ui.sleightReq) == 1
        out.sleight = {
            frame = frame("sleight-" .. picked.kind), name = picked.name,
            lines = asked and requirement or description,
            key = frame("key-r-" .. (asked and "on" or "off")), other = asked and 0 or 1,
        }
    end

    -- A friend's slot opens their Friend Card page, once the Journal has it.
    local friendEntry = {[240] = 1, [250] = 2, [330] = 3, [350] = 4, [340] = 5, [360] = 6, [370] = 7}
    local unlocked = Data.journalState()
    local friends = Data.friends()
    local bits = Tables.journal[5].bits
    for n = 1, 3 do
        local friend = friends[n]
        if friend then
            local entry = friendEntry[friend.card]
            friend.entry = entry and Data.bit(unlocked, bits[entry]) and entry or 0
        end
        out["friend" .. n] = friend
    end
end

-- Grid order, top row first: the game snakes its floors up from the bottom right.
local floorOrder = {12, 11, 10, 9, 5, 6, 7, 8, 4, 3, 2, 1}

local function floors(ui, out)
    local worlds = Data.floors()
    local here = WorldMap.floor()
    -- link1 joins 1F and 2F, and so on: only between two floors that both have a world.
    for floor = 1, 11 do
        out["link" .. floor] = worlds[floor] ~= nil and worlds[floor + 1] ~= nil
    end
    local function tag(floor)
        return floor .. (floor < 10 and " F" or "F")
    end
    local chosen = math.floor(tonumber(ui.floor) or 0)
    if not worlds[chosen] then
        chosen = here
        if not worlds[chosen] then
            chosen = nil
            for floor = 12, 1, -1 do
                if worlds[floor] then chosen = floor break end
            end
        end
    end
    local cells = {}
    for index, floor in ipairs(floorOrder) do
        local id = worlds[floor]
        local selected = floor == chosen
        cells[index] = {
            floor = floor, filled = id ~= nil, label = tag(floor), open = selected and 1 or 0,
            chip = frame(floor == here and (selected and "floor-chip-on" or "floor-chip-here")
                or (selected and "floor-chip-sel" or "floor-chip")),
            art = id and Data.worldArt(id),
        }
    end
    out.floorCells = cells
    out.noFloors = chosen == nil
    if chosen then
        local id = worlds[chosen]
        out.pick = {label = tag(chosen), name = Data.worldName(id), art = Data.worldArt(id)}
        if tonumber(ui.floorOpen) == 1 then
            out.big = {art = Data.worldArt(id, true), lines = Data.worldDescription(id)}
        end
    end
end

local ENTRIES, TEXT_LINES = 12, 12
local unknown = "?????????"

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

-- Previous and next for a pager: nil when there is nowhere to go.
local function step(to)
    return to and {to = to} or false
end

-- The crown the game puts round a card's picture, by journal section; map cards take their group's colour.
local crowns = {attack = "red", magic = "blue", item = "green", friend = "green", enemy = "black"}
local mapCrowns = {Green = "green", Red = "red", Blue = "blue", Key = "yellow"}

local function journal(ui, out)
    local unlocked, fresh = Data.journalState()
    local index = clamp(math.floor(tonumber(ui.jcat) or 1), 1, #Tables.journal)
    local chosen = Tables.journal[index]
    local cats, have = {}, 0
    for i, category in ipairs(Tables.journal) do
        local found = 0
        for _, bitIndex in ipairs(category.bits) do
            if Data.bit(unlocked, bitIndex) then found = found + 1 end
        end
        if i == index then have = found end
        cats[i] = {index = i, label = category.label, count = found .. "/" .. #category.bits,
            selected = i == index, frame = frame("cat-" .. (i == index and "on" or "off"))}
    end
    out.cats, out.catTitle, out.catCount = cats, chosen.label, have .. "/" .. #chosen.bits

    local position = math.floor(tonumber(ui.jentry) or 0)
    local bitIndex = chosen.bits[position]
    local open = bitIndex ~= nil and Data.bit(unlocked, bitIndex)
    out.jList, out.jEntry = not open, open

    if not open then
        local pages = math.max(1, (#chosen.bits + ENTRIES - 1) // ENTRIES)
        local page = clamp(math.floor(tonumber(ui.jpage) or 1), 1, pages)
        local rows = {}
        for i = (page - 1) * ENTRIES + 1, math.min(page * ENTRIES, #chosen.bits) do
            local known = Data.bit(unlocked, chosen.bits[i])
            rows[#rows + 1] = {
                title = known and Data.journalTitle(chosen.first + i - 1) or unknown, locked = not known,
                fresh = known and Data.bit(fresh, chosen.bits[i]), open = known and i or 0,
            }
        end
        out.jrows = rows
        out.jPrev, out.jNext = step(page > 1 and page - 1), step(page < pages and page + 1)
        out.jPages = page .. "/" .. pages
        return
    end

    local record = chosen.first + position - 1
    local count = Data.journalLineCount(record)
    local pages = math.max(1, (count + TEXT_LINES - 1) // TEXT_LINES)
    local page = clamp(math.floor(tonumber(ui.jline) or 1), 1, pages)
    local lines = {}
    for i = (page - 1) * TEXT_LINES, math.min(page * TEXT_LINES, count) - 1 do
        lines[#lines + 1] = {text = Data.journalLine(record, i)}
    end
    out.entry = {title = Data.journalTitle(record), lines = lines, art = Data.journalPicture(record),
        number = string.format("%03d/%03d", position, #chosen.bits)}
    local crown = crowns[chosen.key]
    if chosen.key == "map" then crown = mapCrowns[Data.mapColor(position - 1)] end
    if crown and out.entry.art then out.entry.card = frame("jcard-" .. crown) end
    -- The game heads an entry with its section, not with JOURNAL.
    out.entryHead = frame("title-" .. (index == 1 and "story" or index <= 8 and "cards" or "characters"))
    out.linePrev, out.lineNext = step(page > 1 and page - 1), step(page < pages and page + 1)
    out.linePages = pages > 1 and (page .. "/" .. pages) or ""
    -- The next written entry either way, skipping the ones not found yet.
    local previous, following
    for i = position - 1, 1, -1 do
        if Data.bit(unlocked, chosen.bits[i]) then previous = i break end
    end
    for i = position + 1, #chosen.bits do
        if Data.bit(unlocked, chosen.bits[i]) then following = i break end
    end
    out.entryPrev, out.entryNext = step(previous), step(following)
    out.prevKey = frame("page-l-" .. (previous and "on" or "off"))
    out.nextKey = frame("page-r-" .. (following and "on" or "off"))
end

local function hpBar(hp, maxHp)
    return math.floor(100 * math.min(hp, maxHp) / maxHp) .. "%"
end

function update(ui)
    ui = ui or {}
    local live = supported and Data.battle()
    local ready = supported and Data.ready(started, live)
    if not ready then
        started, wasWaiting, battle, missed, enterBattle, lastPage = false, true, nil, 0, false, "status"
        return {ready = false, waiting = true, waitMessage = supported and "Waiting for Sora’s stats and cards…" or
            "Use the USA or Europe release of Chain of Memories."}
    end

    started = true
    local page = ui.page or "status"
    local out = {ready = true}
    if wasWaiting and not live and page ~= "status" then
        page = "status"
        out.ui = {navigate = page}
    end
    wasWaiting = false
    if page == "battle" then
        enterBattle = false
    elseif not enterBattle then
        lastPage = page
    end
    if live then
        if not battle then enterBattle = page ~= "battle" end
        if battle then
            live.cards, live.remaining = battle.cards, battle.remaining
            live.current, live.upcoming = battle.current, battle.upcoming
        end
        battle, missed = live, 0
    elseif battle then
        missed = missed + 1
        if missed >= (Data.battleExited() and 4 or 10) then
            battle, enterBattle = nil, false
        end
    end
    if enterBattle then
        page = "battle"
        out.ui = {navigate = page}
    end
    if not battle and page == "battle" then
        page = lastPage
        out.ui = {navigate = page}
    end

    out.statusPage, out.decksPage, out.mapPage, out.battlePage =
        page == "status", page == "decks", page == "map", page == "battle"
    out.worldPage = page == "world"
    out.statusTab = out.statusPage or page == "journal"
    out.worldTab = out.worldPage or page == "floors"
    out.activeBattle = battle ~= nil
    out.battleInactive = battle == nil
    local stats = Data.stats()
    if battle then stats.hp, stats.maxHp = battle.hp, battle.maxHp end
    out.stats = stats
    if out.statusPage then
        status(ui, out, stats)
    elseif page == "journal" then
        journal(ui, out)
    elseif page == "floors" then
        floors(ui, out)
    elseif out.decksPage then
        decks(ui, out, Data.decks(), stats)
        local used, owned = Data.cardsInUse()
        out.inUse = string.format("%03d/%03d", used, owned)
    elseif out.mapPage then
        mapCards(ui, out)
    elseif out.worldPage then
        local art, x, y, ratio, floor, room = WorldMap.view()
        out.worldArt, out.worldX, out.worldY, out.worldRatio = art, x, y, ratio
        out.worldHasArt, out.worldEmpty, out.worldHasMarker = art ~= nil, art == nil, x ~= nil
        out.worldFloorShort = floor and (floor .. " F") or nil
        out.worldRoom = Data.roomName(room)
        out.worldHasRoom = out.worldRoom ~= nil
        out.sora = Data.sora()
    elseif out.battlePage then
        if live then
            local art, remaining, current, upcoming = Data.battleCards()
            if art then battle.cards, battle.remaining, battle.current, battle.upcoming = art, remaining, current, upcoming end
        end
        out.sora = Data.sora()
        out.battle = battle
        out.hasCurrent = battle.current ~= nil
        out.hasUpcoming = battle.upcoming ~= nil
        out.battleHpWidth = hpBar(battle.hp, battle.maxHp)
        out.hasBattleCards = battle.cards ~= nil
        out.waitBattleCards = not out.hasBattleCards
    end
    return out
end
