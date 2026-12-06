local supported = game.code == "B8CE" or game.code == "B8CP"
local Data = supported and pack.require("game_data")
local WorldMap = supported and pack.require("world_map")
local started, wasWaiting = false, false
local battle, missed, enterBattle = nil, 0, false
local lastPage = "status"

local function decks(ui, out, sets, stats)
    local index = math.floor(tonumber(ui.deck) or stats.equipped)
    if index < 1 or index > 3 then index = 1 end
    out.deck = sets[index]
    for _, set in ipairs(sets) do
        set.selected = set.index == index
    end
    out.decks = sets
    local cards = Data.deckCards(index)
    local pageSize = 9
    local pages = math.max(1, (#cards + pageSize - 1) // pageSize)
    local page = math.max(1, math.min(pages, math.floor(tonumber(ui.cardPage) or 1)))
    local first, last = (page - 1) * pageSize + 1, math.min(page * pageSize, #cards)
    local selected = tonumber(ui.cardSlot)
    for position = first, last do
        if cards[position].slot == selected then out.card = cards[position] end
    end
    out.card = out.card or cards[first]
    out.deckCards = {}
    for position = first, last do
        local entry = cards[position]
        entry.selected = entry == out.card
        entry.filled = true
        entry.art = Data.cardArt(entry.id)
        out.deckCards[#out.deckCards + 1] = entry
    end
    out.hasCard = out.card ~= nil
    out.emptyDeck = not out.hasCard
    if out.hasCard then
        for slot = #out.deckCards + 1, pageSize do
            out.deckCards[slot] = {filled = false}
        end
    end
    out.cardPage = page .. " / " .. pages
    out.hasMultiplePages = pages > 1
    out.hasPrevious, out.hasNext = page > 1, page < pages
    out.prevCardPage, out.nextCardPage = page - 1, page + 1
end

local function mapCards(ui, out)
    local rows, total = Data.mapCards()
    out.mapTotal = total
    local selected = tonumber(ui.mapCard)
    for _, row in ipairs(rows) do
        if row.id == selected then out.mapCard = row end
    end
    out.mapCard = out.mapCard or rows[1]
    for _, row in ipairs(rows) do row.selected = row == out.mapCard end
    out.mapCards = rows
    out.hasMapCard = out.mapCard ~= nil
    out.emptyMap = not out.hasMapCard
    if out.mapCard then
        out.mapCard = Data.mapDetail(out.mapCard)
        local counts = out.mapCard.counts
        out.mapLow = {table.unpack(counts, 1, 5)}
        out.mapHigh = {table.unpack(counts, 6, 10)}
    end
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
    out.activeBattle = battle ~= nil
    out.battleInactive = battle == nil
    local stats = Data.stats()
    if battle then stats.hp, stats.maxHp = battle.hp, battle.maxHp end
    out.stats = stats
    if out.statusPage then
        local sets = Data.decks()
        out.equipped = sets[stats.equipped]
        out.sora = Data.sora()
        out.hpWidth = hpBar(stats.hp, stats.maxHp)
    elseif out.decksPage then
        decks(ui, out, Data.decks(), stats)
    elseif out.mapPage then
        mapCards(ui, out)
    elseif out.worldPage then
        local art, x, y, ratio, floor, room = WorldMap.view()
        out.worldArt, out.worldX, out.worldY, out.worldRatio = art, x, y, ratio
        out.worldHasArt, out.worldEmpty, out.worldHasMarker = art ~= nil, art == nil, x ~= nil
        out.worldCaption = floor and ("Floor " .. floor) or ""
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
        out.hasRemaining = battle.remaining ~= nil
        out.hasCurrent = battle.current ~= nil
        out.hasUpcoming = battle.upcoming ~= nil
        out.battleHpWidth = hpBar(battle.hp, battle.maxHp)
        out.hasBattleCards = battle.cards ~= nil
        out.waitBattleCards = not out.hasBattleCards
    end
    return out
end
