-- This address map is verified for the unmodified AY5E USA ROM.
local supported = game.code == "AY5E"
local Data = supported and pack.require("game_data")
local Calendar = supported and pack.require("calendar")
local Screens = supported and pack.require("screens")
local lastDuel, arenaMissing = nil, 0
local browsePage, wasWaiting, enterBattle = "cards", false, false
local ARENA_GRACE_TICKS = 4
local PAGE_SIZE = 48
local INVENTORY_GRACE_TICKS = 4
local filtered = {}
local lastInventory, lastTotals, lastRecords, inventoryMissing = nil, nil, nil, 0

local function ownedDetail(id, amounts)
    local detail = Data.detail(id)
    detail.trunk = amounts[1]
    detail.main = amounts[2]
    detail.side = amounts[3]
    detail.fusion = amounts[4]
    return detail
end

local function catalogue(ui, out, inventory, totals)
    local scope = tonumber(ui.scope) or (totals[1] > 0 and 1 or 2)
    if scope < 1 or scope > 4 or scope % 1 ~= 0 then scope = 1 end
    local query = (ui.query or ""):lower():match("^%s*(.-)%s*$")
    if inventory ~= filtered.inventory or scope ~= filtered.scope or query ~= filtered.query then
        local matches = {}
        for id = 1, 820 do
            local counts = inventory[id]
            if counts and counts[scope] > 0 and (query == "" or Data.searchName(id):find(query, 1, true)) then
                matches[#matches + 1] = id
            end
        end
        filtered = { inventory = inventory, scope = scope, query = query, matches = matches }
    end
    local matches = filtered.matches
    local pages = math.max(1, (#matches + PAGE_SIZE - 1) // PAGE_SIZE)
    local requested = tonumber(ui.cardPage) or 1
    if (ui.cardPageQuery or "") ~= query and requested ~= 1 then
        requested = 1
        out.ui = out.ui or {}
        out.ui.set = {cardPage = 1, cardPageQuery = query}
    end
    local page = math.max(1, math.min(pages, math.floor(requested)))
    out.cardQuery = query
    out.trunk, out.main, out.side, out.fusion = table.unpack(totals)
    out.scopeTrunk, out.scopeMain, out.scopeSide, out.scopeFusion = scope == 1, scope == 2, scope == 3, scope == 4
    out.result = #matches == 1 and "1 entry" or (#matches .. " entries")
    out.cardPage, out.hasPrevious, out.hasNext = page .. " / " .. pages, page > 1, page < pages
    out.prevCardPage = page > 1 and page - 1 or page
    out.nextCardPage = page < pages and page + 1 or page
    local first = (page - 1) * PAGE_SIZE + 1
    local last = math.min(#matches, first + PAGE_SIZE - 1)
    local selected
    for index = first, last do
        if matches[index] == tonumber(ui.card) then selected = matches[index] end
    end
    selected = selected or matches[first]
    out.cards = {}
    for index = first, last do
        local id = matches[index]
        out.cards[#out.cards + 1] = { id = id, name = Data.cardName(id), face = Data.face(id), qty = inventory[id][scope], selected = id == selected }
    end
    out.card = selected and ownedDetail(selected, inventory[selected])
    out.emptyCards = selected == nil
    out.cardMessage = query ~= "" and "No cards match your search." or "There are no cards here yet."
    out.hasCard = selected ~= nil
end

local function duelDetails(handSlot, duel, out)
    out.duel = duel
    out.lowLp = duel.lp <= 2000
    out.lowOpponentLp = duel.opponentLp <= 2000
    out.handCards = {}
    local selected = math.max(1, math.min(#duel.hand, math.floor(tonumber(handSlot) or 1)))
    for slot, id in ipairs(duel.hand) do
        out.handCards[slot] = { slot = slot, name = Data.cardName(id), face = Data.face(id), selected = slot == selected }
    end
    out.selectedSlot = selected
    out.slots = {}
    for slot = 1, #duel.hand do out.slots["s" .. slot] = true end
    out.showHand = #duel.hand > 0
    out.noHand = not out.showHand
    out.handCard = out.showHand and Data.detail(duel.hand[selected])
end

local function readScreen(ui)
    ui = ui or {}
    if not supported then return { unsupported = true } end

    local page = ui.page or "cards"
    local duel = Data.duel(lastDuel ~= nil, page == "battle" or not lastDuel or enterBattle)
    local viewingCard = not duel and Data.cardView()
    local hasCards = false
    -- Inventory is irrelevant while the duel page is the active view.
    if not duel or page ~= "battle" then
        local inventory, totals = Data.inventory()
        -- Blank RAM initially contains 0xFF, which looks like thousands of cards.
        hasCards = totals[2] <= 60 and totals[3] <= 15
            and totals[1] + totals[2] + totals[3] + totals[4] > 0
        if hasCards then lastInventory, lastTotals = inventory, totals end
    end
    if hasCards or duel or (viewingCard and lastInventory) then
        inventoryMissing = 0
    else
        inventoryMissing = inventoryMissing + 1
        if inventoryMissing >= INVENTORY_GRACE_TICKS then
            lastInventory, lastTotals, lastRecords = nil, nil, nil
        end
    end
    if not lastInventory and not duel and not lastDuel then
        arenaMissing, browsePage, wasWaiting, enterBattle = 0, "cards", true, false
        return { ready = false }
    end

    local out = { ready = true }
    if wasWaiting and not duel and page ~= "cards" then
        page = "cards"
        out.ui = { navigate = page }
    end
    wasWaiting = false
    if page == "battle" then
        enterBattle = false
    elseif not enterBattle then
        browsePage = page
    end
    local handSlot = ui.handSlot
    if duel then
        if not lastDuel then enterBattle = page ~= "battle" end
        duel.hand = duel.hand or (lastDuel and lastDuel.hand) or {}
        lastDuel, arenaMissing = duel, 0
    elseif lastDuel and viewingCard then
        arenaMissing = 0
    elseif lastDuel then
        arenaMissing = arenaMissing + 1
        if arenaMissing >= (Data.duelExited() and ARENA_GRACE_TICKS or 12) then lastDuel, enterBattle = nil, false end
    end
    if enterBattle then
        page, handSlot = "battle", 1
        out.ui = { navigate = page, set = { handSlot = 1 } }
    elseif not lastDuel and page == "battle" then
        page = browsePage
        out.ui = { navigate = page }
    end

    out.activeBattle = lastDuel ~= nil
    out.battleInactive = lastDuel == nil
    out.cardsPage, out.battlePage, out.recordPage = page == "cards", page == "battle", page == "record"
    out.calendarPage = page == "calendar"
    if page == "calendar" then
        out.calendar = Calendar.read(ui)
    elseif page == "cards" then
        catalogue(ui, out, lastInventory or {}, lastTotals or {0, 0, 0, 0})
    elseif page == "record" then
        if hasCards or not lastRecords then lastRecords = Data.records() end
        out.records = lastRecords
    elseif out.battlePage then
        duelDetails(handSlot, lastDuel, out)
    end
    -- The card view opens over the deck and duel pages only.
    out.viewCard = ui.view == "card" and (page == "cards" and out.card ~= nil or page == "battle" and out.handCard ~= nil) or nil
    return out
end


function init()
    if supported then pcall(Screens.prepare) end
end

-- Pictures for what [screen] shows. They're cached, so asking again every tick is cheap.
local function draw(screen, ui)
    if screen.unsupported then return end
    if not screen.ready then
        screen.v = { wait = Screens.waiting() }
        return
    end
    local page = screen.cardsPage and "cards" or screen.battlePage and "battle" or screen.recordPage and "record"
        or "calendar"
    local v = { nav = Screens.nav(page, screen.activeBattle) }
    if page == "cards" then
        v.cards = Screens.cards(screen, ui)
    elseif page == "battle" and screen.duel then
        v.duel = Screens.duel(screen)
    elseif page == "record" then
        v.record = Screens.record(screen)
    elseif page == "calendar" and screen.calendar then
        v.calendar = Screens.calendar(screen)
    end
    if screen.viewCard then
        v.view = Screens.cardView(screen.card or screen.handCard, screen.card ~= nil)
    end
    screen.v = v
end

local lastScreen
function update(ui)
    ui = ui or {}
    local ok, screen = pcall(readScreen, ui)
    if ok then
        -- Publish the metadata before attempting optional artwork. A slow
        -- decode may leave the image blank for this tick, but not the page.
        local detail = screen.card or screen.handCard
        if detail then
            local drawn, art = pcall(Data.cardArt, detail.id)
            if drawn and art then detail.art = art end
        end
        if supported then
            local painted, problem = pcall(draw, screen, ui)
            if not painted then
                screen.v = lastScreen and lastScreen.v
                log("draw: " .. tostring(problem))
            end
        end
        lastScreen = screen
        return lastScreen
    end
    -- A missed update, including an artwork budget overrun, must leave the
    -- last coherent screen in place and must not replay a navigation action.
    log("update: " .. tostring(screen))
    if lastScreen then
        lastScreen.ui = nil
        return lastScreen
    end
    return { ready = false }
end
