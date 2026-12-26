-- Donkey Kong Country 2 (GBA, USA "B2DE"). Addresses and how they were found: NOTES.md.
local TIME, NAME, LIVES = 0x030005D8, 0x030005DC, 0x030005E4
local PLACE = 0x03000050     -- level table id: a level, 56 + world on the map, 0 before a game
local LEVEL = 0x03000024     -- level table id while in a level, 255 on the maps
local WORLD = 0x03000638     -- 0..7; 8 on the island overview and before a game
local SLOTS = 0x03000640     -- 2 bits per level, slot = id - 1; 2 and up = cleared
local BANANA_COINS = 0x0300065A
local SPENT = 0x030006E0       -- 4 bytes: golden feathers paid per animal
local KREM, DK, FEATHER = 0x0300065B, 0x03000665, 0x0300066F -- bit lists: 75, 68 and 40 long
local PHOTOS_AT = 0x03000674 -- 40 bits, in Scrapbook order
local SCREEN = 0x030006BA    -- 1 on the title, 2 on the Start menu

local WORLDS = {
  "Gangplank Galleon", "Crocodile Cauldron", "Krem Quay", "Krazy Kremland", "Gloomy Gulch", "K. Rool's Keep",
  "The Flying Krock", "The Lost World",
}
-- per world: level table id and name; "boss" levels hold no DK Coin and no Golden Feather
local LEVELS = {
  { { 1, "Pirate Panic" }, { 2, "Mainbrace Mayhem" }, { 3, "Gangplank Galley" }, { 4, "Lockjaw's Locker" },
    { 5, "Topsail Trouble" }, { 6, "Krow's Nest", boss = true } },
  { { 7, "Hot-Head Hop" }, { 8, "Kannon's Klaim" }, { 9, "Lava Lagoon" }, { 10, "Red-Hot Ride" },
    { 11, "Squawks's Shaft" }, { 12, "Kleever's Kiln", boss = true } },
  { { 13, "Barrel Bayou" }, { 14, "Glimmer's Galleon" }, { 15, "Krockhead Klamber" }, { 16, "Rattle Battle" },
    { 17, "Slime Climb" }, { 18, "Bramble Blast" }, { 19, "Kudgel's Kontest", boss = true } },
  { { 20, "Hornet Hole" }, { 21, "Target Terror" }, { 22, "Bramble Scramble" }, { 23, "Rickety Race" },
    { 24, "Mudhole Marsh" }, { 25, "Rambi Rumble" }, { 26, "King Zing Sting", boss = true } },
  { { 27, "Ghostly Grove" }, { 28, "Haunted Hall" }, { 29, "Gusty Glade" }, { 30, "Parrot Chute Panic" },
    { 31, "Web Woods" }, { 32, "Kreepy Krow", boss = true } },
  { { 33, "Arctic Abyss" }, { 34, "Windy Well" }, { 35, "Castle Crush" }, { 36, "Clapper's Cavern" },
    { 37, "Chain Link Chamber" }, { 38, "Toxic Tower" }, { 39, "Stronghold Showdown", boss = true } },
  { { 40, "Screech's Sprint" }, { 41, "K. Rool Duel", boss = true } },
  { { 42, "Jungle Jinx" }, { 43, "Black Ice Battle" }, { 44, "Klobber Karnage" }, { 45, "Fiery Furnace" },
    { 46, "Animal Antics" }, { 146, "Krocodile Kore", slot = 46, boss = true } },
}
local BY_ID, TOTAL_LEVELS = {}, 0
local ordinal = 0 -- counts the levels that hold a coin and a feather
for w, list in ipairs(LEVELS) do
  for _, l in ipairs(list) do
    l.id, l.name, l.world = l[1], l[2], w
    l.slot = l.slot or l.id - 1
    if not l.boss then ordinal = ordinal + 1 l.ord = ordinal end
    BY_ID[l.id], TOTAL_LEVELS = l, TOTAL_LEVELS + 1
  end
end
for id = 47, 50 do BY_ID[id] = BY_ID[46] end -- the other Animal Antics rooms

-- bonus rooms per level id, as bit numbers: the ROM's bonus table at 0x0854E298 (40 bytes a room).
-- Lost World rooms give a DK Coin instead of a Kremkoin, so those are bits of the DK Coin list
local BONUS = {[1]={0,41}, [2]={1,42,56}, [3]={2,3}, [4]={4}, [5]={5,40}, [7]={6,7,57}, [8]={8,9,10}, [9]={43}, [10]={44,58}, [11]={11,12,45}, [13]={13,46}, [14]={14,15}, [15]={47}, [16]={16,17,59}, [17]={48,60}, [18]={18,19}, [20]={20,21,22}, [21]={23,49}, [22]={61}, [23]={50}, [24]={51,62}, [25]={24,52}, [27]={25,26}, [28]={27,28,63}, [29]={29,64}, [30]={30,53}, [31]={31,65}, [33]={32,66}, [34]={54,67}, [35]={33,55}, [36]={34,35}, [37]={36,37}, [38]={38}, [40]={39}}
local BONUS_DK = {[42]={34}, [43]={35}, [44]={36}, [45]={37}, [46]={38}}

--PHOTOS--

local AP = 2.168
local view = { world = 1, pick = nil, page = 1, photo = nil, note = "" }

local function bit(base, i) return (mem.u8(base + (i >> 3)) >> (i & 7)) & 1 == 1 end
local function count(base, n)
  local c = 0
  for i = 0, n - 1 do if bit(base, i) then c = c + 1 end end
  return c
end
local function cleared(l) return (mem.u8(SLOTS + (l.slot >> 2)) >> ((l.slot & 3) * 2)) & 3 >= 2 end
local function hasDk(l) return l.ord ~= nil and bit(DK, l.ord - 1) end
local function hasFeather(l) return l.ord ~= nil and bit(FEATHER, l.ord) end

-- bonus and warp rooms (level table ids), by the level they belong to; from the ROM's own names
local ROOMS = {[65]=1, [66]=1, [67]=1, [69]=2, [70]=2, [71]=2, [72]=2, [73]=3, [74]=3, [75]=3, [76]=4, [77]=4, [78]=5, [79]=5, [80]=5, [81]=7, [82]=7, [83]=7, [84]=8, [85]=8, [86]=8, [87]=9, [88]=9, [89]=10, [90]=10, [91]=10, [92]=11, [93]=11, [94]=11, [95]=11, [96]=13, [97]=13, [98]=14, [99]=14, [100]=15, [101]=16, [103]=16, [104]=16, [105]=17, [106]=17, [107]=18, [108]=18, [109]=20, [110]=20, [111]=20, [112]=21, [113]=21, [114]=22, [115]=23, [116]=24, [117]=24, [118]=25, [119]=25, [120]=27, [121]=27, [122]=28, [123]=28, [124]=28, [125]=29, [126]=29, [127]=30, [128]=30, [130]=31, [131]=31, [132]=33, [133]=33, [134]=34, [135]=34, [136]=35, [137]=35, [138]=36, [139]=36, [140]=37, [141]=37, [157]=38, [158]=40, [159]=42, [160]=43, [161]=44, [162]=45, [163]=46, [167]=7, [211]=8}

-- zero everywhere before a game. Quit Game leaves its values behind on the title, the Start menu and the file select
local function playing()
  local place, screen, world = mem.u8(PLACE), mem.u8(SCREEN), mem.u8(WORLD)
  if place == 0 or mem.u8(NAME) == 0 or world > 8 then return false end
  if place >= 56 and place <= 64 then
    if screen == 1 or screen == 2 then return false end
    if screen == 30 and world == 8 then return false end
  end
  return true
end

-- nil on the island overview
local function curWorld()
  local w = mem.u8(WORLD)
  return w <= 7 and w + 1 or nil
end
local function curLevel()
  local id = mem.u8(LEVEL)
  return BY_ID[id] or BY_ID[ROOMS[id]]
end
local function lives()
  local n = mem.u8(LIVES)
  return n <= 99 and n or 0
end

-- found and total bonus rooms of a level
local function bonus(l)
  local list, base = BONUS[l.id], KREM
  if not list then list, base = BONUS_DK[l.id], DK end
  if not list then return 0, 0 end
  local n = 0
  for _, b in ipairs(list) do if bit(base, b) then n = n + 1 end end
  return n, #list
end
local function bonusText(l)
  local n, max = bonus(l)
  return max > 0 and n .. "/" .. max or "-"
end

-- a level's name shows once it is cleared, holds something of yours, or you're in it
local function known(l) return cleared(l) or hasDk(l) or hasFeather(l) or bonus(l) > 0 or l == curLevel() end

local function seenWorld(w)
  if w == curWorld() or w == 1 then return true end
  for _, l in ipairs(LEVELS[w]) do if known(l) then return true end end
  return false
end

local function px(v) return string.format("%.2fpx", v * AP) end

actions = {}
function actions.world(d)
  for _ = 1, #WORLDS do
    view.world = (view.world - 1 + tonumber(d)) % #WORLDS + 1
    if seenWorld(view.world) then break end
  end
end
function actions.openWorld(w)
  w = tonumber(w)
  if not seenWorld(w) then return end
  view.world = w
  return { navigate = "levels" }
end
function actions.openCurrent()
  view.world = curWorld() or view.world
  return { navigate = "levels" }
end
function actions.pickLevel(id)
  local l = BY_ID[tonumber(id)]
  if l and known(l) then view.pick = l end
end
function actions.turn(d) view.page = (view.page - 1 + tonumber(d)) % #PAGES + 1 end
function actions.openPhoto(n)
  for _, p in ipairs(PAGES[view.page]) do
    if p.n == tonumber(n) and bit(PHOTOS_AT, p.n) then view.photo = p end
  end
end
function actions.closePop() view.pick, view.photo = nil, nil end
function actions.maxLives()
  if not playing() then return end
  if lives() >= 99 then view.note = "You already have 99" return end
  local ok = mem.write8(LIVES, 99)
  view.note = ok and "99 lives ready" or "Turn on Game Changes first"
end

local function heading(out, w)
  out.worldName = WORLDS[w]
  out.hasTitle, out.noTitle = w <= 7, w > 7
  out.titleSrc = w <= 7 and string.format("asset:ui/world%d.png", w - 1) or "asset:ui/world0.png"
end

local function levelRows()
  local rows = {}
  for _, l in ipairs(LEVELS[view.world]) do
    local row = { id = l.id, name = "??????????????", bonus = "?", dk = "?", feather = "?", here = l == curLevel() }
    if known(l) then
      row.name = l.name
      row.bonus = bonusText(l)
      row.dk = l.boss and "-" or (hasDk(l) and "Yes" or "No")
      row.feather = l.boss and "-" or (hasFeather(l) and "Yes" or "No")
      local n, max = bonus(l)
      row.perfect = cleared(l) and n == max and (l.boss or (hasDk(l) and hasFeather(l)))
    end
    rows[#rows + 1] = row
  end
  return rows
end

function update(ui)
  if not playing() then
    view.pick, view.photo, view.note = nil, nil, ""
    return { waiting = true, ready = false }
  end
  local page = ui.page or "status"
  if page ~= view.page_ then
    view.page_, view.pick, view.photo, view.note = page, nil, nil, ""
  end
  local now = curWorld()
  if now and view.world_ ~= now then view.world_, view.world = now, now end
  if ui.pvWorld then view.world = tonumber(ui.pvWorld) end
  if ui.pvPage then view.page = tonumber(ui.pvPage) end
  if ui.pvLevel then view.pick = BY_ID[tonumber(ui.pvLevel)] end
  if ui.pvPhoto then actions.openPhoto(ui.pvPhoto) end

  local done = 0
  for _, list in ipairs(LEVELS) do
    for _, l in ipairs(list) do if cleared(l) then done = done + 1 end end
  end
  local out = { waiting = false, ready = true, lives = tostring(lives()), cleared = done .. "/" .. TOTAL_LEVELS }

  if page == "status" then
    local w, id, l = curWorld(), mem.u8(LEVEL), curLevel()
    if w then
      heading(out, w)
    else
      out.worldName, out.hasTitle, out.noTitle, out.titleSrc = "Gyrocopter", true, false, "asset:ui/title-gyro.png"
    end
    out.place = l and l.name or not w and "Crocodile Isle" or (id == 255 or id == 0) and "World Map" or ""
    local minutes = mem.u32(TIME) // 3600
    out.time = string.format("%02d:%02d", minutes // 60, minutes % 60)
    out.who = mem.read(NAME, 3):match("^%Z*")
    out.dk = tostring(count(DK, 68))
    out.banana = tostring(mem.u8(BANANA_COINS))
    out.krem = count(KREM, 75) .. "/75"
    local spent = 0
    for i = 0, 3 do spent = spent + mem.u8(SPENT + i) end
    out.feather = tostring(math.max(0, count(FEATHER, 40) - spent))
  elseif page == "levels" then
    local seen = 0
    for w = 1, #WORLDS do if seenWorld(w) then seen = seen + 1 end end
    heading(out, view.world)
    out.canTurn, out.rows = seen > 1, levelRows()
    local l = view.pick
    if l then
      out.popOn, out.popName, out.popWorld = true, l.name, WORLDS[l.world]
      out.popBonus = bonusText(l)
      out.popDk = l.boss and "-" or (hasDk(l) and "Yes" or "No")
      out.popFeather = l.boss and "-" or (hasFeather(l) and "Yes" or "No")
      out.popState = cleared(l) and "Level cleared" or "Not cleared yet"
    end
  elseif page == "island" then
    out.worlds = {}
    for w, list in ipairs(LEVELS) do
      local n = 0
      for _, l in ipairs(list) do if cleared(l) then n = n + 1 end end
      local seen = seenWorld(w)
      out.worlds[w] = { w = w, name = seen and WORLDS[w] or "?????????", done = seen and (n .. "/" .. #list) or "--",
        here = w == curWorld() }
    end
    out.totalDk = count(DK, 68) .. "/68"
    out.totalKrem = count(KREM, 75) .. "/75"
    out.totalFeather = count(FEATHER, 40) .. "/40"
  elseif page == "scrap" then
    out.found, out.pageText = count(PHOTOS_AT, 40) .. "/40", view.page .. "/" .. #PAGES
    out.pageSrc = string.format("asset:photo/page%02d.png", view.page)
    out.photos = {}
    for _, p in ipairs(PAGES[view.page]) do
      if bit(PHOTOS_AT, p.n) then
        out.photos[#out.photos + 1] = { n = p.n, x = px(p.x), y = px(p.y), w = px(p.w), h = px(p.h),
          src = string.format("asset:photo/%02d.png", p.n) }
      end
    end
    local p = view.photo
    if p then
      out.popPhoto = string.format("asset:photo/%02d.png", p.n)
      out.popW, out.popH = px(p.fw), px(p.fh)
      out.popX, out.popY = px((248 - p.fw) // 2), px((216 - p.fh) // 2)
    end
  elseif page == "set" then
    out.note = view.note
  end
  return out
end
