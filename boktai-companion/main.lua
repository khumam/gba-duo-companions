-- Boktai: The Sun Is in Your Hand companion (USA U3IE, Europe U3IP). Addresses and text tables: see NOTES.md.
-- Names and descriptions are read from the player's own ROM when the pack starts (nothing of the game's text ships here).

local GAMES = { U3IE = true, U3IP = true }

-- live game state (EWRAM)
local NAME_AT   = 0x0203D828
local LIFE      = 0x0203D840
local LIFE_MAX  = 0x0203D8FA
local ENERGY    = 0x0203D848
local GRENADES  = 0x0203D80A      -- BOMB: remaining
local EQ_LENS, EQ_FRAME, EQ_GREN, EQ_BATT = 0x0203D88C, 0x0203D88E, 0x0203D890, 0x0203D892
local OWN_LENS, OWN_FRAME, OWN_GREN, OWN_BATT = 0x0203DCC4, 0x0203DCC8, 0x0203DCCC, 0x0203DCD0
local ITEM_N, ITEM_IDS, ITEM_QTY = 0x0203DC18, 0x0203DC1A, 0x0203DC6E
local CLOCK     = 0x0203F000
local AREA      = 0x0203DADC      -- area id: index into the ROM's list of 66 area names (wrote 5 -> the game's MAP footer read FIRE TOWER)
local SCENE     = 0x03002A9E      -- 255 once a map is up (intro dialogue, field, menus); 6 (US) / 4 (EU) on file, name, setup and intro text; 0 at boot
local ENERGY_FULL = 1500000       -- the sample's full gauge (not verified for other batteries, see NOTES.md)

-- ROM text (English). The Europe ROM holds five languages, so its English blocks sit elsewhere.
local ROMTEXT = {
  U3IE = {
    desc = { { 0x08E1BE1B, 0x1190, 0, 130 } },                       -- address, bytes, first index, last index
    lens = { 0x08E215A4, 24 }, frame = { 0x08E21DB3, 26 }, grenade = { 0x08E226C9, 2 },
    battery = { 0x08E22992, 7 }, item = { 0x08E25CD0, 34 }, emblem = { 0x08E25AD0, 7 },
    probe = 0x08E1C404,
    area = { 0x08E24B75, "%[(.-)%]" },
  },
  U3IP = {
    desc = { { 0x08E00E63, 0x0500, 0, 49 }, { 0x08E0286A, 0x1300, 50, 130 } },
    lens = { 0x08E199EB, 24 }, frame = { 0x08E1C39B, 26 }, grenade = { 0x08E1F150, 2 },
    battery = { 0x08E20110, 7 }, item = { 0x08E32250, 34 }, emblem = { 0x08E317F0, 7 },
    probe = 0x08E0286A,
    area = { 0x08E2336D, "<PAREN>(.-)</PAREN>" },
  },
}


local text = { ready = false }

local function clean(s)
  s = s:gsub("<VAR=%d>", "?"):gsub("</?WEIGHT>", ""):gsub("<UVMOJI>.-</UVMOJI>", ""):gsub("<[^>]*>", "")
  s = s:gsub("\128%)", "I"):gsub("\128%*", "II"):gsub("\128%+", "III"):gsub("\128\15", "x"):gsub("\\", "x")
  s = s:gsub("\128[\2\3\4]", ""):gsub("^\128", "")
  return s
end

local function take(spec, pattern)
  local blob = mem.read(spec[1], spec[2] * 0x70 + 0x40)
  local out = {}
  for n in blob:gmatch(pattern) do
    out[#out + 1] = n
    if #out == spec[2] then break end
  end
  return out
end

local function load_text()
  local R = ROMTEXT[game.code] or ROMTEXT.U3IE   -- looked up here: `game` exists by the time update() runs
  local P = "Got\n.-<WEIGHT>%[(.-)%]</WEIGHT>"
  local lens, frame, gren, batt = take(R.lens, P), take(R.frame, P), take(R.grenade, P), take(R.battery, P)
  local items = take(R.item, "Got\n<WEIGHT>%[(.-)%]</WEIGHT>!")
  local emblems = take(R.emblem, "The <WEIGHT>%[(.-)%]</WEIGHT>")
  if #lens < 24 or #frame < 26 or #gren < 2 or #batt < 7 or #items < 34 or #emblems < 7 then return false end
  local desc = {}
  for _, seg in ipairs(R.desc) do
    local blob = mem.read(seg[1], seg[2])
    local p = 1
    for i = seg[3], seg[4] do
      local e = blob:find("\0", p, true)
      if not e then break end
      desc[i] = blob:sub(p, e - 1)
      p = e + 1
    end
  end
  local t = { lens = {}, frame = {}, batt = {}, desc = desc, items = {} }
  for i = 0, 23 do t.lens[i] = clean(lens[i + 1]) end
  for i = 0, 25 do t.frame[i] = clean(frame[i + 1]) end
  t.frame[26] = clean(gren[2])             -- PINEAPPLE
  t.grenade = { [0] = "NO GRENADE", [1] = clean(gren[1]) }
  for i = 0, 6 do t.batt[i] = clean(batt[i + 1]) end
  for i = 0, 29 do t.items[i] = clean(items[i + 1]) end
  t.items[30] = "SILVER COIN"
  local keys = { "CIRCLE KEY", "TRIANGLE KEY", "SQUARE KEY", "HEART KEY" }
  for i = 1, 4 do t.items[30 + i] = keys[i] end
  for i = 0, 6 do t.items[35 + i] = clean(emblems[i + 1]) end
  t.area = {}
  for n in mem.read(R.area[1], 66 * 36):gmatch(R.area[2]) do
    t.area[#t.area + 1] = n
    if #t.area == 66 then break end
  end
  if #t.area < 66 then return false end
  t.ready = true
  return t
end

-- ---- pictures from the player's ROM: the gun, the item pictures, the list glyphs, the map marker ----------
-- The pack ships none of them. Offsets and positions were read off the game's own sprite list (NOTES.md "ROM art").
local ART = {
  U3IE = { gun = 0x08DFBEB0, gunHi = 0x08DFBEB0, pal = 0x08E0D6E4, dark = 0x08E0CE44, icon = 0x08DC89DC,
    me = 0x08DE4278, mePal = 0x08E0D4A4 },
  U3IP = { gun = 0x08DD66A4, gunHi = 0x08DD41B8, pal = 0x08DE2C18, dark = 0x08DE22F8, icon = 0x08D94A94,
    me = 0x08DBEFF8, mePal = 0x08DE2958 },
}
local GUN_SPLIT = 0x4150       -- offsets from here on live elsewhere in the Europe cartridge (the STAR lens antenna)

-- {shape, palette} per part id, and the shapes: x, y, w, h, tile offset, flip (generated from the game's sprite list)
local GUN_LENS = {[0]=
    {1,13}, {1,13}, {2,13}, {3,17}, {1,17}, {2,17}, {3,14}, {1,14},
    {2,14}, {3,16}, {1,16}, {2,16}, {3,18}, {1,18}, {2,18}, {3,15},
    {1,15}, {2,15}, {4,-69}, {5,-69}, {2,-69}, {6,-65}, {7,-65}, {8,-65} }
local GUN_FRAME = {[0]=
    {9,19}, {9,20}, {10,21}, {10,22}, {11,19}, {11,20}, {11,21}, {11,22},
    {12,19}, {12,20}, {12,21}, {12,22}, {13,19}, {13,20}, {13,21}, {13,22},
    {14,19}, {14,20}, {14,21}, {15,22}, {16,25}, {17,24}, {18,23}, {19,27} }
local GUN_GRENADE, GUN_GRIP = {20,19}, { [0] = {21,20}, {21,26} }
local GUN_SHAPES = {
  "40,40,16,16,12832,0 40,8,16,32,10784,0 64,24,8,8,11904,0 56,40,8,8,10592,0 32,8,8,32,10752,0 56,24,8,16,11872,0 56,8,16,16,10848,0",
  "32,32,32,16,13984,0 32,0,32,32,11936,0 40,48,16,8,15040,0 64,0,8,32,12064,0 24,8,8,32,12416,0",
  "40,40,16,16,10528,0 40,8,16,32,8480,0 32,8,8,32,8448,0 56,16,8,32,9056,0",
  "40,40,16,16,10528,0 56,16,8,32,9056,0 40,8,16,32,8480,0 32,8,8,32,8448,0",
  "56,40,8,8,10592,0 40,40,16,16,12832,0 64,24,8,8,11904,0 56,24,8,16,11872,0 56,8,16,16,10848,0 40,8,16,32,10784,0 32,8,8,32,10752,0",
  "66,4,8,32,32768,0 50,4,16,32,32704,0 40,40,16,16,10528,0 56,16,8,32,9056,0 40,8,16,32,8480,0 32,8,8,32,8448,0",
  "51,3,16,32,32704,0 67,3,8,32,32768,0 56,40,8,8,10592,0 40,40,16,16,12832,0 64,24,8,8,11904,0 56,24,8,16,11872,0 56,8,16,16,10848,0 40,8,16,32,10784,0 32,8,8,32,10752,0",
  "52,2,16,32,32704,0 68,2,8,32,32768,0 32,32,32,16,13984,0 32,0,32,32,11936,0 40,48,16,8,15040,0 64,0,8,32,12064,0 24,8,8,32,12416,0",
  "8,48,16,16,9632,0 0,48,8,8,9600,0 16,32,8,16,8640,0 0,32,16,16,8576,0 16,40,8,8,1888,0 8,64,32,8,3392,0 40,64,8,8,3520,0 32,32,16,8,1440,0 24,40,32,8,1920,0 56,40,16,16,448,0 0,48,8,16,2336,0 40,48,16,16,2496,0 8,48,32,16,2368,0",
  "48,56,8,8,4288,0 32,56,16,16,4224,0 32,40,32,16,3200,0 16,32,32,8,2624,0 16,40,16,32,3136,0 0,48,16,32,3584,0",
  "16,72,16,8,11680,0 16,56,16,16,10656,0 48,40,8,8,4000,0 16,64,32,8,5408,0 0,64,16,16,5344,0 16,40,32,8,3872,0 32,48,32,16,4448,0 0,48,32,16,4320,0",
  "0,32,32,16,10400,0 0,48,32,8,11424,0 48,40,8,8,4000,0 16,64,32,8,5408,0 0,64,16,16,5344,0 16,40,32,8,3872,0 32,48,32,16,4448,0 0,48,32,16,4320,0",
  "0,72,16,8,14848,0 0,56,16,16,13824,0 40,40,16,8,5760,0 48,64,8,8,7360,0 32,64,16,8,7296,0 16,64,16,16,7232,0 0,48,16,32,6144,0 56,40,8,8,5824,0 24,32,16,16,5184,0 16,48,32,16,6208,0 48,48,16,16,6336,0",
  "-8,72,8,8,15392,0 0,72,16,8,15424,0 0,56,16,16,14400,0 40,40,16,8,5760,0 48,64,8,8,7360,0 32,64,16,8,7296,0 16,64,16,16,7232,0 0,48,16,32,6144,0 56,40,8,8,5824,0 24,32,16,16,5184,0 16,48,32,16,6208,0 48,48,16,16,6336,0",
  "-8,72,8,8,15392,0 0,72,16,8,15424,0 0,56,16,16,14400,0 40,40,16,8,5760,0 48,64,8,8,7360,0 32,64,16,8,7296,0 16,64,16,16,7232,0 0,48,16,32,6144,0 56,40,8,8,5824,0 24,32,16,16,5184,0 48,48,16,16,6336,0 16,48,32,16,6208,0",
  "8,56,8,8,10144,0 16,32,8,16,8640,0 16,48,8,8,9664,0 0,48,16,8,13216,0 0,32,16,16,12192,0 16,40,8,8,1888,0 8,64,32,8,3392,0 40,64,8,8,3520,0 32,32,16,8,1440,0 24,40,32,8,1920,0 56,40,16,16,448,0 0,48,8,16,2336,0 40,48,16,16,2496,0 8,48,32,16,2368,0",
  "16,32,8,16,8640,0 16,48,8,8,9664,0 8,56,8,8,10144,0 0,48,16,8,12608,0 0,32,16,16,11584,0 16,40,8,8,1888,0 8,64,32,8,3392,0 40,64,8,8,3520,0 32,32,16,8,1440,0 24,40,32,8,1920,0 56,40,16,16,448,0 0,48,8,16,2336,0 40,48,16,16,2496,0 8,48,32,16,2368,0",
  "8,56,8,8,10144,0 8,48,16,8,14688,0 0,48,8,8,14656,0 16,32,8,16,13696,0 0,32,16,16,13632,0 16,40,8,8,1888,0 8,64,32,8,3392,0 40,64,8,8,3520,0 32,32,16,8,1440,0 24,40,32,8,1920,0 56,40,16,16,448,0 0,48,8,16,2336,0 40,48,16,16,2496,0 8,48,32,16,2368,0",
  "8,56,8,8,10144,0 16,48,8,8,15328,0 0,48,16,8,15264,0 16,32,8,16,14304,0 0,32,16,16,14240,0 16,40,8,8,1888,0 8,64,32,8,3392,0 40,64,8,8,3520,0 32,32,16,8,1440,0 24,40,32,8,1920,0 56,40,16,16,448,0 0,48,8,16,2336,0 40,48,16,16,2496,0 8,48,32,16,2368,0",
  "8,56,16,8,5920,0 24,64,8,16,6496,0 8,64,16,16,6432,0 0,80,32,16,7424,0",
  "64,64,8,16,1120,0 48,80,16,8,2080,0 48,48,16,32,32,0 40,48,8,16,0,0",
}
-- per item id: picture offset, palette, list glyph offset
local ITEM_ART = {[0]=
    {8192,4,-23520}, {8192,3,-23520}, {8192,5,-23520}, {12544,0,-23520}, {10368,5,-23520}, {8576,1,-23520},
    {8320,4,-23520}, {8320,5,-23520}, {10240,5,-23520}, {10240,1,-23520}, {10496,6,-23520}, {10496,2,-23520},
    {12416,3,-23520}, {12416,2,-23520}, {12416,4,-23520}, {12416,5,-23520}, {10624,0,-23520}, {384,4,-23520},
    {12288,5,-23520}, {12544,3,-23520}, {8448,5,-23520}, {8448,3,-23520}, {12544,4,-23520}, {12672,7,-23520},
    {0,7,-24544}, {128,7,-24544}, {256,7,-24544}, {6144,5,-23552}, {6144,2,-23552}, {6272,3,-23552},
    {4480,7,7584}, {14592,7,-24576}, {14464,2,-24576}, {14336,2,-24576}, {14720,2,-24576}, {2048,8,-23488},
    {4096,8,-23488}, {2176,10,-23488}, {2304,8,-23488}, {4224,8,-23488}, {2432,8,-23488}, {4352,8,-23488} }

local function paletteAt(A, n)          -- palette n, counted in 32-byte steps (the dark lenses' sit lower down)
  if n < -30 then return A.dark + (n + 69) * 32 end
  return A.pal + n * 32
end

-- the gun is one sprite of up to 32 pieces; each piece's tile rows are gathered from the ROM's 16-wide sheet
local function gunArgs(lens, frame, grenade, battery)
  local A = ART[game.code]
  local tiles, pals, banks, parts, at = {}, {}, {}, {}, 0
  local function add(ref)
    local shape, pal = ref[1], ref[2]
    local bank = banks[pal]
    if not bank then
      bank = #pals
      banks[pal] = bank
      pals[#pals + 1] = mem.read(paletteAt(A, pal), 32)
    end
    for x, y, w, h, off, flip in GUN_SHAPES[shape]:gmatch("(%-?%d+),(%-?%d+),(%d+),(%d+),(%-?%d+),(%d+)") do
      x, y, w, h, off, flip = tonumber(x), tonumber(y), tonumber(w), tonumber(h), tonumber(off), tonumber(flip)
      local src = (off < GUN_SPLIT and A.gun or A.gunHi) + off
      parts[#parts + 1] = { x = x + 8, y = y, w = w, h = h, tile = at, bank = bank, hflip = flip & 1 ~= 0, vflip = flip & 2 ~= 0 }
      for row = 0, h // 8 - 1 do tiles[#tiles + 1] = mem.read(src + row * 512, w * 4) end
      at = at + w * h // 64
    end
  end
  add(GUN_FRAME[frame] or GUN_FRAME[0])                   -- earlier pieces are drawn on top, as in the game
  if grenade > 0 then add(GUN_GRENADE) end
  add(GUN_LENS[lens] or GUN_LENS[0])
  add(GUN_GRIP[battery > 0 and 1 or 0])
  return { tiles = table.concat(tiles), palette = table.concat(pals), width = 88, height = 96, parts = parts }
end

local function itemPicture(id)
  local A, art = ART[game.code], ITEM_ART[id]
  if not art then return nil end
  local parts = {}
  for r = 0, 3 do parts[r + 1] = { x = 0, y = r * 8, w = 32, h = 8, tile = r * 16, bank = 0 } end
  return { tiles = A.icon + art[1], palette = paletteAt(A, art[2]), width = 32, height = 32, parts = parts }
end

local function itemGlyph(id)
  local A, art = ART[game.code], ITEM_ART[id]
  if not art then return nil end
  return { tiles = A.icon + art[3], palette = paletteAt(A, -3), width = 8, height = 16,
    parts = { { x = 0, y = 0, w = 8, h = 8, tile = 0, bank = 0 }, { x = 0, y = 8, w = 8, h = 8, tile = 16, bank = 0 } } }
end

local function markerArgs()
  local A = ART[game.code]
  return { tiles = A.me, palette = A.mePal, width = 16, height = 16,
    parts = { { x = 0, y = 0, w = 16, h = 8, tile = 0, bank = 0 }, { x = 0, y = 8, w = 16, h = 8, tile = 16, bank = 0 } } }
end

local function picture(args)             -- asked for every tick: the app caches the picture itself
  if not args then return "" end
  local ok, img = pcall(gfx.sprite, args)
  return ok and img or ""
end

local gunCache = {}
local function gunPicture(lens, frame, grenade, battery)
  local key = table.concat({ lens, frame, grenade, battery }, ":")
  if gunCache.key ~= key then
    gunCache.key, gunCache.args = key, gunArgs(lens, frame, grenade, battery)
  end
  return picture(gunCache.args)
end

local function itemKind(id)
  if id >= 35 then return "emblem" end
  if id >= 31 then return "key" end
  if id == 30 then return "coin" end
  if id >= 27 then return "card" end
  local n = text.items and text.items[id] or ""
  if n:find("NUT") then return "nut" end
  return "fruit"
end

local function bits(mask, limit)
  local out = {}
  for i = 0, limit do if (mask >> i) & 1 == 1 then out[#out + 1] = i end end
  return out
end

local view = { page = "item", cat = "lens", itemSel = nil, itemTop = 0, wSel = {}, wTop = {}, msg = "" }
local msgAt = 0
local prevSeen = nil
local live = false
local ticks = 0

local function say(s) view.msg = s; msgAt = ticks end

-- ---- lists ----------------------------------------------------------------------------------------------------------
local function itemList()
  local n = mem.u16(ITEM_N)
  if n > 42 then n = 0 end
  local rows = {}
  for pos = 0, n - 1 do
    local id = mem.u16(ITEM_IDS + 2 * pos)
    if id <= 41 then rows[#rows + 1] = { id = id, qty = mem.u16(ITEM_QTY + 2 * pos) } end
  end
  return rows
end

local function weaponList(cat)
  local rows = {}
  if cat == "lens" then
    for _, i in ipairs(bits(mem.u32(OWN_LENS), 23)) do rows[#rows + 1] = { id = i, name = text.lens[i], eq = mem.u16(EQ_LENS) == i } end
  elseif cat == "frame" then
    for _, i in ipairs(bits(mem.u32(OWN_FRAME), 26)) do rows[#rows + 1] = { id = i, name = text.frame[i], eq = mem.u16(EQ_FRAME) == i } end
  elseif cat == "battery" then
    for _, i in ipairs(bits(mem.u32(OWN_BATT), 6)) do rows[#rows + 1] = { id = i, name = text.batt[i], eq = mem.u16(EQ_BATT) == i } end
  else
    rows[1] = { id = 0, name = text.grenade[0], eq = mem.u16(EQ_GREN) == 0 }
    if mem.u32(OWN_GREN) & 1 == 1 or mem.u16(GRENADES) > 0 then
      rows[2] = { id = 1, name = text.grenade[1], eq = mem.u16(EQ_GREN) == 1 }
    end
  end
  return rows
end

local function weaponDesc(cat, id)
  local d = text.desc
  local s
  if cat == "lens" then s = d[50 + id]
  elseif cat == "frame" then s = d[74 + id]
  elseif cat == "battery" then s = d[108 + id]
  else s = (id == 0) and "No grenade\nis set." or d[100 + id] end
  s = clean(s or ""):gsub("%?", tostring(mem.u16(GRENADES)))
  return s
end

local function descOf(s)
  return clean(s or "")
end

-- the game breaks its descriptions into short lines itself; keep them, one text per line
local function lines(out, key, s)
  local i = 0
  for l in (s .. "\n"):gmatch("(.-)\n") do
    i = i + 1
    if i <= 4 then out[key .. i] = l end
  end
  for j = i + 1, 4 do out[key .. j] = "" end
end

-- ---- actions --------------------------------------------------------------------------------------------------------
actions = actions or {}

function actions.pickItem(n) view.itemSel = tonumber(n) end
function actions.scrollItems(d) view.itemTop = math.max(0, view.itemTop + d * 4) end
function actions.setCat(c) view.cat = c; view.wTop[c] = view.wTop[c] or 0 end
function actions.pickWeapon(n)
  n = tonumber(n)
  if view.wSel[view.cat] == n then return actions.equip() end
  view.wSel[view.cat] = n
end
function actions.scrollWeapons(d) view.wTop[view.cat] = math.max(0, (view.wTop[view.cat] or 0) + d * 2) end

function actions.equip()
  if not text.ready then return end
  local rows = weaponList(view.cat)
  local row = rows[view.wSel[view.cat] or 0]
  if not row then return say("Pick something first.") end
  if row.eq then return say(row.name .. " is already equipped.") end
  local at = ({ lens = EQ_LENS, frame = EQ_FRAME, battery = EQ_BATT, grenade = EQ_GREN })[view.cat]
  local ok, why = mem.write16(at, row.id)
  if not ok then return say("Allow GAME CHANGES in OPTIONS.") end
  say(row.name .. " equipped.")
end

-- ---- MAP: rebuilt from the ROM the way the game builds it (NOTES.md "Map") -----------------------------------------
local MAP_ROM = {
  U3IE = { tiles = 0x085B5A50, meta = 0x085B7A50, file = 0x085B554C, areas = 0x0858664E, marks = 0x085865D8,
    ranges = 0x08586644, pos = 0x08586554, pages = 0x08587250, pal14 = 0x08970154, pal15 = 0x08971E8C },
  U3IP = { tiles = 0x08574108, meta = 0x08576108, file = 0x08573C04, areas = 0x08564CD2, marks = 0x08564C5C,
    ranges = 0x08564CC8, pos = 0x08564BD8, pages = 0x085658D4, pal14 = 0x08937AE0, pal15 = 0x08939818 },
}
-- the story landmarks on the road maps are sprites the game places from code (NOTES.md "Map")
local SPRITES = {
  U3IE = { frames = 0x08DE3598, tiles = 0x08DE3678, pal = 0x08E0D484, q = 106 },
  U3IP = { frames = 0x08DBDB18, tiles = 0x08DBDBF8, pal = 0x08DE2938, q = 224 },
}
local STORY, TREE = 0x0203DAF0, 0x0203D8AC     -- u16 flag bits for the landmarks; s16 tree stage 0..3
-- frame offset from `frames` of each landmark: {done, not done}
local PLACES = { [0] = { { 6, 0x00, 0x08 }, { 7, 0x10, 0x18 } }, { { 8, 0x48, 0x50 }, { 9, 0x58, 0x60 } } }
local TREES = { [0] = 0x20, 0x28, 0x38, 0x40 }
-- unopened road ends ("?"): gone once this flag is set
local UNKNOWN = { [0] = { 1, { 272, 128 } }, { 2, { 312, 24 }, { 344, 56 }, { 440, 152 } }, { 3, { 240, 32 } } }

-- {x, y (map px, top left), frame offset} or {x, y, unknown = true}, in the game's order
local function landmarks(R, view)
  local S = SPRITES[game.code]
  local story, out = mem.u16(STORY), {}
  local function set(bit) return story & (1 << bit) ~= 0 end
  local function add(off)
    local _, x, y = string.unpack("<I2I2I2", mem.read(S.frames + off, 6))
    out[#out + 1] = { x = x, y = y, off = off }
  end
  if view == 2 then
    if set(4) then add(set(10) and 0x68 or 0x70); add(0x78) end
  elseif view == 3 then
    if set(5) then add(set(11) and 0x80 or 0x88); add(0x90) end
  else
    for _, p in ipairs(PLACES[view]) do add(set(p[1]) and p[2] or p[3]) end
    if view == 1 then add(TREES[mem.s16(TREE)] or 0x20) end
  end
  local u = UNKNOWN[view]
  if u and not set(u[1]) then
    for i = 2, #u do out[#out + 1] = { x = u[i][1], y = u[i][2], unknown = true } end
  end
  return out
end

-- gfx.sprite arguments: the sheet is 16 tiles wide, so a sprite is one part per tile row
local function spriteArgs(m)
  local S = SPRITES[game.code]
  local tile, bank, size = S.q, 0, 16
  if not m.unknown then
    local attr = mem.u16(S.frames + m.off + 6)
    tile, bank, size = attr & 1023, attr >> 12, 32
  end
  local parts = {}
  for r = 0, size // 8 - 1 do
    parts[r + 1] = { x = 0, y = r * 8, w = size, h = 8, tile = tile + r * 16, bank = bank }
  end
  return { tiles = S.tiles, palette = S.pal, width = 32, height = 32, parts = parts }
end

local FLOOR, PART = 0x0203DAE0, 0x0203DAE4     -- dungeon floor and the room Django is in
local SEEN, FLAGS = 0x0203D92C, 0x0203D928     -- u32 per map page: rooms entered; u32: places marked on the road map
local MAP_W, MAP_H = 248, 176                  -- the picture, 1 px = 1 game px
local mapCache = {}

local function roadView(area)                  -- the four road maps, split by area id like the game does
  if area <= 38 then return 0 elseif area <= 53 then return 1 elseif area <= 60 then return 2 end
  return 3
end

local function sizeEntry(R, i)
  local w, h, _, off = string.unpack("<I2I2I4I4", mem.read(R.file + 0x18 + i * 12, 12))
  return w, h, R.file + off
end

-- the metatile grid of one size entry: chunks of 16 x 16 u16, row by row
local function grid(R, i)
  local w, h, at = sizeEntry(R, i)
  if w < 16 or w > 64 or h < 16 or h > 64 then return nil end
  local raw = mem.read(at, w * h * 2)
  local function get(x, y)
    local ch = (y // 16) * (w // 16) + x // 16
    return (string.unpack("<I2", raw, (ch * 256 + (y % 16) * 16 + x % 16) * 2 + 1))
  end
  return w, h, get
end

-- what to draw now: size (metatiles), a metatile getter, the player (px), the floor and the marks
local function mapSource(R, area)
  if area >= 33 and area <= 65 then
    local view = roadView(area)
    local w, h, get = grid(R, view)
    if not w then return nil end
    local px, py = string.unpack("<I2I2", mem.read(R.pos + (area - 33) * 4, 4))
    local first, last = string.unpack("<I2I2", mem.read(R.ranges + view * 2, 4))
    local flags, marks = mem.u32(FLAGS), {}
    for i = first, last - 1 do
      if flags & (1 << (i + 6)) ~= 0 then
        local x, y, kind = string.unpack("BBB", mem.read(R.marks + i * 4, 3))
        local base = kind ~= 0 and 6 or 2
        marks[(y - 1) * 512 + x - 1] = base + 8
        marks[(y - 1) * 512 + x] = base + 9
        marks[y * 512 + x - 1] = base + 0x18
        marks[y * 512 + x] = base + 0x19
      end
    end
    -- the road maps fill only part of their grid (the rest is palette bank 13, blank): the camera stops at the drawing
    local usedW, usedH, blank = 0, 0, {}
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local m = get(x, y)
        if blank[m] == nil then blank[m] = mem.u16(R.meta + m * 8) >> 12 == 13 end
        if not blank[m] then usedW, usedH = math.max(usedW, x + 1), math.max(usedH, y + 1) end
      end
    end
    return { w = usedW, h = usedH, get = get, px = px, py = py, marks = marks, sprites = landmarks(R, view), floor = "", key = view .. ":" .. flags }
  end
  if area > 32 then return nil end
  local floor = mem.u32(FLOOR)
  if floor > 20 then return nil end
  local page = mem.u16(R.areas + area * 2) + floor
  if page >= mem.u16(R.areas + 33 * 2) then return nil end
  local label, count, size, ptr = string.unpack("<i2BBI4", mem.read(R.pages + page * 8, 8))
  if ptr < 0x08000000 or ptr >= 0x0A000000 or count > 32 then return nil end
  local w, h, get = grid(R, size)
  local _, _, fillAt = sizeEntry(R, 4)
  if not w then return nil end
  local fill = mem.u16(fillAt)
  local seen, here = mem.u32(SEEN + page * 4), mem.u32(PART)
  local rects, raw, at = {}, mem.read(ptr, 1024), 1
  local px, py
  for part = 0, count - 1 do
    local x0, y0, x1, y1 = 255, 255, 0, 0
    while at + 3 <= #raw and raw:byte(at) < 128 do
      local x, y, rw, rh = raw:byte(at, at + 3)
      at = at + 4
      x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + rw), math.max(y1, y + rh)
      if seen & (1 << part) ~= 0 then rects[#rects + 1] = { x, y, x + rw, y + rh } end
    end
    at = at + 1
    if part == here and x1 > 0 then px, py = (x0 + x1) * 8, (y0 + y1) * 8 end
  end
  local function shown(x, y)
    for _, r in ipairs(rects) do
      if x >= r[1] and x < r[3] and y >= r[2] and y < r[4] then return get(x, y) end
    end
    return fill
  end
  return { w = w, h = h, get = shown, px = px or w * 8, py = py or h * 8, marks = {}, floor = label == -1 and "B1"
    or (label >= 1 and label .. "F" or ""), key = page .. ":" .. seen .. ":" .. here }
end

local function drawMap(area)
  local R = MAP_ROM[game.code]
  -- the key is cheap: the picture is rebuilt only when what it shows changes
  local key = table.concat({ area, mem.u32(FLOOR), mem.u32(PART), mem.u32(FLAGS), mem.u16(STORY), mem.s16(TREE) }, ":")
  if area < 33 then
    local page = mem.u16(R.areas + area * 2) + (mem.u32(FLOOR) % 32)
    key = key .. ":" .. mem.u32(SEEN + page * 4)
  end
  if mapCache.key ~= key then
    local src = mapSource(R, area)
    mapCache = { key = key }
    if src then
      local tw, th = MAP_W // 8, MAP_H // 8
      local cx = math.max(0, math.min(src.px // 8 - tw // 2, src.w * 2 - tw))
      local cy = math.max(0, math.min(src.py // 8 - th // 2, src.h * 2 - th))
      local cells, n, last, entry = {}, 0, nil, nil
      for y = cy, cy + th - 1 do
        for x = cx, cx + tw - 1 do
          n = n + 1
          local mark = src.marks[y * 512 + x]
          if mark then
            cells[n] = string.pack("<I2", 0xF000 | mark)
          else
            local m = src.get(x // 2, y // 2)
            if m ~= last then last, entry = m, mem.read(R.meta + m * 8, 8) end
            local q = ((y % 2) * 2 + x % 2) * 2 + 1
            cells[n] = entry:sub(q, q + 1)
          end
        end
      end
      -- bank 13 is only used by empty tiles (all colour 0, outside the drawn area): paint them as bare parchment
      local black, sand = string.rep("\0", 32), string.rep(string.pack("<I2", 27647), 16)
      mapCache.args = { tiles = mem.read(R.tiles, 0x2000), map = table.concat(cells), stride = tw,
        width = MAP_W, height = MAP_H, opaque = true,
        palette = string.rep(black, 13) .. sand .. mem.read(R.pal14, 32) .. mem.read(R.pal15, 32) }
      mapCache.floor = src.floor
      mapCache.sprites = {}
      for _, m in ipairs(src.sprites or {}) do
        local x, y = m.x - cx * 8, m.y - cy * 8
        if x > -32 and y > -32 and x < MAP_W and y < MAP_H then
          mapCache.sprites[#mapCache.sprites + 1] = { args = spriteArgs(m),
            x = string.format("%.2f", x * 100 / MAP_W), y = string.format("%.2f", y * 100 / MAP_H) }
        end
      end
      mapCache.meX = string.format("%.2f", (src.px - cx * 8) * 100 / MAP_W)
      mapCache.meY = string.format("%.2f", (src.py - cy * 8) * 100 / MAP_H)
    end
  end
  if not mapCache.args then return nil end
  local ok, img = pcall(gfx.tilemap, mapCache.args)     -- asked for every tick: the app caches it
  if not ok then return nil end
  local out = { img = img, meX = mapCache.meX, meY = mapCache.meY, floor = mapCache.floor }
  for i, s in ipairs(mapCache.sprites) do
    local oks, pic = pcall(gfx.sprite, s.args)
    if oks then out["s" .. i] = { img = pic, x = s.x, y = s.y } end
  end
  return out
end

-- ---- update ---------------------------------------------------------------------------------------------------------
local function pct(v, full)
  if full <= 0 then return "0%" end
  return string.format("%.1f%%", math.max(0, math.min(1, v / full)) * 100)
end

function update(ui)
  ticks = ticks + 1
  ui = ui or {}
  if not GAMES[mem.read(0x080000AC, 4)] then return { ready = false, waiting = true } end
  -- the game's own MAP screen drops SCENE to 6 (the file screens' value): stay live once a map has been up, until the
  -- title (0) comes back
  local scene = mem.u8(SCENE)
  if scene == 255 then live = true elseif scene == 0 then live = false end
  if not live then return { ready = false, waiting = true } end
  local life, lifeMax = mem.u16(LIFE), mem.u16(LIFE_MAX)
  if lifeMax < 100 or lifeMax > 60000 or life > lifeMax then return { ready = false, waiting = true } end
  if not text.ready then
    local t = load_text()
    if not t then return { ready = false, waiting = true } end
    text = t
  end
  if view.msg ~= "" and ticks - msgAt > 20 then view.msg = "" end

  -- live alert: an item or weapon part that was not there a tick ago (a jump of more than 3 = save loaded, ignored)
  do
    local seen, fresh = {}, {}
    local n = mem.u16(ITEM_N)
    if n <= 60 then
      for i = 0, n - 1 do seen["i" .. mem.u16(ITEM_IDS + i * 2)] = true end
      for k, base in pairs({ l = OWN_LENS, f = OWN_FRAME, g = OWN_GREN, b = OWN_BATT }) do
        local m = mem.u32(base)
        for bit = 0, ({ l = 23, f = 26, g = 0, b = 6 })[k] do if m & (1 << bit) ~= 0 then seen[k .. bit] = true end end
      end
      if prevSeen then
        for k in pairs(seen) do if not prevSeen[k] then fresh[#fresh + 1] = k end end
        if #fresh > 0 and #fresh <= 3 then
          local k = fresh[1]
          local kind, id = k:sub(1, 1), tonumber(k:sub(2))
          local name = ({ i = text.items, l = text.lens, f = text.frame, g = text.grenade, b = text.batt })[kind][id]
          if name then say("Found " .. name .. "!") end
        end
      end
      prevSeen = seen
    end
  end

  local page = ui.page or "item"
  local out = { ready = true, waiting = false, onItem = page ~= "weapon" and page ~= "map" and page ~= "options", onWeapon = page == "weapon", onMap = page == "map", onOptions = page == "options", msg = view.msg, hasMsg = view.msg ~= "" }
  out.region = game.code == "U3IP" and "EUROPE" or "USA"
  out.areaCount = "Texts come from your ROM."
  local area = mem.u8(AREA)
  out.areaName = (text.area[area + 1] or "UNKNOWN AREA"):upper()
  out.areaNo = string.format("AREA %02d", area)
  out.areaFoot = out.areaName:upper()
  out.areaNote = "No map for this area."
  local map = page == "map" and drawMap(area) or nil
  out.hasMap, out.noMap = map ~= nil, map == nil
  out.map = map or { img = "", meX = "50", meY = "50", floor = "" }
  out.areaFloor = out.map.floor

  -- ITEM
  local items = itemList()
  if #items == 0 then view.itemSel = nil end
  if view.itemSel and view.itemSel > #items then view.itemSel = 1 end
  if not view.itemSel and #items > 0 then view.itemSel = 1 end
  view.itemTop = math.min(view.itemTop, math.max(0, #items - 10))
  local rows = {}
  for i = 1, 10 do
    local it = items[view.itemTop + i]
    if it then
      local kind = itemKind(it.id)
      local row = { n = view.itemTop + i, name = text.items[it.id] or "?", sel = view.itemSel == view.itemTop + i,
        hasCount = kind == "fruit" or kind == "nut" or kind == "coin", count = tostring(it.qty) }
      row.ico = picture(itemGlyph(it.id))
      rows[i] = row
    end
  end
  out.itemRows = rows
  local cur = view.itemSel and items[view.itemSel]
  out.hasItem = cur ~= nil
  if cur then
    out.big = picture(itemPicture(cur.id))
    lines(out, "itemDesc", descOf(text.desc[cur.id] or ""))
  else
    out.big = ""
    lines(out, "itemDesc", "No items\nyet.")
  end

  -- WEAPON
  local cat = view.cat
  out.cat = { [cat] = true }
  local wr = weaponList(cat)
  local selIdx = view.wSel[cat]
  if not selIdx or selIdx > #wr then      -- first visit: the equipped one, scrolled into view like the game's list
    selIdx = 1
    for i, r in ipairs(wr) do if r.eq then selIdx = i end end
    view.wSel[cat] = selIdx
    view.wTop[cat] = math.max(0, selIdx - 2)
  end
  local top = math.min(view.wTop[cat] or 0, math.max(0, #wr - 5))
  view.wTop[cat] = top
  local wrows = {}
  for i = 1, 5 do
    local r = wr[top + i]
    if r then wrows[i] = { n = top + i, name = r.name, eq = r.eq, sel = selIdx == top + i } end
  end
  out.wRows = wrows
  local sel = wr[selIdx]
  lines(out, "weaponDesc", sel and weaponDesc(cat, sel.id) or "")
  out.canEquip = sel ~= nil and not sel.eq
  out.equipHint = ""
  local lensId = mem.u16(EQ_LENS)
  out.gun = gunPicture(lensId, mem.u16(EQ_FRAME), mem.u16(EQ_GREN), mem.u16(EQ_BATT))
  out.meImg = picture(markerArgs())
  out.eqLens = text.lens[lensId] or "?"            -- ITEM page: what the gun carries now
  out.eqFrame = text.frame[mem.u16(EQ_FRAME)] or "?"

  -- HUD
  out.clock = string.format("%02d:%02d", mem.u16(CLOCK), mem.u16(CLOCK + 2))
  out.lifeW = pct(life, lifeMax)
  out.energyW = pct(mem.u32(ENERGY), ENERGY_FULL)
  return out
end

function probe()
  if not ROMTEXT[game.code] then
    return false, "This pack reads Boktai: The Sun Is in Your Hand (USA or Europe). This ROM is " .. game.code .. "."
  end
  if mem.read(ROMTEXT[game.code].probe, 11) ~= "Lens of the" then
    return false, "This copy of Boktai is not the one the pack was made for."
  end
  return true
end
