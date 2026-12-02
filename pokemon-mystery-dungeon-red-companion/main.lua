-- Pokémon Mystery Dungeon: Red Rescue Team (Europe, B24P) companion, 2026-12-01.
-- Every address was found with the headless harness and the player's save; NOTES.md lists the proof. Names and texts
-- come from the player's ROM in the language the game is set to (EN / DE / FR / IT / ES).

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local LANG      = 0x0203D240   -- u32: 0 English, 1 German, 2 French, 3 Italian, 4 Spanish
local RECRUITS  = 0x0203D704   -- u32 pointer to the recruits: 413 x 0x58 bytes (0x02031480 on this build)
local NREC, RSZ = 413, 0x58
-- recruit record: +0 u16 flags (bit0 used, bit1 in the team), +2 leader, +3 level, +8 u16 species, +0x14 u16 IQ,
-- +0x16 u16 max HP, +0x18 Atk, +0x19 Sp.Atk, +0x1A Def, +0x1B Sp.Def, +0x1C u32 Exp, +0x28 held item id,
-- +0x2C four moves of 8 bytes (u16 flags: bit0 used, bit2 linked to the next; u16 move id), +0x4C name (10 bytes)
local TOOLBOX   = 0x0203AA20   -- 20 x 4 bytes {flags (bit0 used), quantity, item id, 0}
local STORAGE   = 0x0203AA70   -- 240 x u16: Kangaskhan Storage count per item id
local MONEY     = 0x0203AC80   -- u32 money carried ("Soldi")
local BANK      = 0x0203AC84   -- u32 Felicity Bank savings
local TEAMNAME  = 0x0203AC88   -- 10 bytes ASCII
local POINTS    = 0x0203AC94   -- u32 rescue points
local PLAYTIME  = 0x0203ACF0   -- u16 hours, u8 minutes, u8 seconds
local JOBS      = 0x0203B7EC   -- u32 missions done

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local SPECIES   = 0x082101C8   -- 5 languages x 424 name pointers (0x6A0 bytes a language)
local MONSTERS  = 0x085FAC7C   -- 0x48 bytes per species: +0x13 / +0x14 types
local ITEMNAME, ITEMDESC = 0x08565CA8, 0x08565CBC   -- one pointer per language to an array of 240 string pointers
local MOVENAME, MOVEDESC = 0x08565CF0, 0x08565D18   -- the same for 413 moves
local RANK_AT = { 0, 50, 500, 1500, 3000, 7500, 15000 }

-- ---- the pack's own words, in the game's language ---------------------------------------------------------------
local L = {
  [0] = { leader = "Leader", rescues = "rescues", total = "Total", best = "Best", team = "Team", friends = "Friends", items = "Items", base = "Base", lv = "Lv.", hp = "HP", atk = "Atk", def = "Def",
    spa = "SpA", spd = "SpD", iq = "IQ", exp = "Exp.", item = "Item", toolbox = "Toolbox", storage = "Storage",
    take = "TAKE", store = "STORE", rank = "Rank", points = "pts.", money = "Money", bank = "Bank", jobs = "Jobs done",
    time = "Play time", recruits = "Friends", next = "to the next rank", max = "Top rank", none = "-", members = "Members",
    full = "The Toolbox is full.", thrown = "Thrown items: take them at Kangaskhan Storage.", tapmove = "Tap a move to read it.",
    ranks = { "Normal Rank", "Bronze Rank", "Silver Rank", "Gold Rank", "Platinum Rank", "Diamond Rank", "Lucario Rank" },
    types = { "Normal", "Fire", "Water", "Grass", "Electric", "Ice", "Fighting", "Poison", "Ground", "Flying", "Psychic", "Bug",
      "Rock", "Ghost", "Dragon", "Dark", "Steel" } },
  [1] = { leader = "Anführer", rescues = "Rettungen", total = "Geld + Bank", best = "Bester", team = "Team", friends = "Freunde", items = "Items", base = "Basis", lv = "Lv.", hp = "KP", atk = "Ang", def = "Vert",
    spa = "Sp.Ang", spd = "Sp.Vert", iq = "IQ", exp = "EP", item = "Item", toolbox = "Beutel", storage = "Lager",
    take = "NEHMEN", store = "LAGERN", rank = "Rang", points = "P.", money = "Geld", bank = "Bank", jobs = "Aufträge",
    time = "Spielzeit", recruits = "Freunde", next = "bis zum nächsten Rang", max = "Höchster Rang", none = "-", members = "Team",
    full = "Der Beutel ist voll.", thrown = "Wurfitems: im Kangama-Lager nehmen.", tapmove = "Tippe auf eine Attacke.",
    ranks = { "Normal-Rang", "Bronze-Rang", "Silber-Rang", "Gold-Rang", "Platin-Rang", "Diamant-Rang", "Lucario-Rang" },
    types = { "Normal", "Feuer", "Wasser", "Pflanze", "Elektro", "Eis", "Kampf", "Gift", "Boden", "Flug", "Psycho", "Käfer",
      "Gestein", "Geist", "Drachen", "Unlicht", "Stahl" } },
  [2] = { leader = "Chef", rescues = "sauvetages", total = "Argent + banque", best = "Meilleur", team = "Équipe", friends = "Amis", items = "Objets", base = "Base", lv = "N.", hp = "PV", atk = "Att", def = "Déf",
    spa = "Att.Spé", spd = "Déf.Spé", iq = "QI", exp = "Exp.", item = "Objet", toolbox = "Sac", storage = "Dépôt",
    take = "PRENDRE", store = "RANGER", rank = "Grade", points = "pts", money = "Argent", bank = "Banque", jobs = "Missions",
    time = "Temps de jeu", recruits = "Amis", next = "avant le grade suivant", max = "Grade maximum", none = "-", members = "Équipe",
    full = "Le Sac est plein.", thrown = "Objets à lancer : à prendre au Dépôt.", tapmove = "Touchez une capacité.",
    ranks = { "Grade Normal", "Grade Bronze", "Grade Argent", "Grade Or", "Grade Platine", "Grade Diamant", "Grade Lucario" },
    types = { "Normal", "Feu", "Eau", "Plante", "Electrik", "Glace", "Combat", "Poison", "Sol", "Vol", "Psy", "Insecte",
      "Roche", "Spectre", "Dragon", "Ténèbres", "Acier" } },
  [3] = { leader = "Capo", rescues = "salvataggi", total = "Soldi + banca", best = "Migliore", team = "Squadra", friends = "Amici", items = "Strumenti", base = "Base", lv = "Liv.", hp = "PS", atk = "Att", def = "Dif",
    spa = "Att.Sp", spd = "Dif.Sp", iq = "QI", exp = "Esp.", item = "Strum.", toolbox = "Portastrumenti", storage = "Deposito",
    take = "PRENDI", store = "DEPOSITA", rank = "Rango", points = "pt.", money = "Soldi", bank = "Banca", jobs = "Missioni",
    time = "Tempo di gioco", recruits = "Amici", next = "al rango successivo", max = "Rango massimo", none = "-", members = "Squadra",
    full = "Il Portastrumenti è pieno.", thrown = "Strumenti da lancio: prendili al Deposito.", tapmove = "Tocca una mossa.",
    ranks = { "Rango Normale", "Rango Bronzo", "Rango Argento", "Rango Oro", "Rango Platino", "Rango Diamante", "Rango Lucario" },
    types = { "Normale", "Fuoco", "Acqua", "Erba", "Elettro", "Ghiaccio", "Lotta", "Veleno", "Terra", "Volante", "Psico", "Coleott.",
      "Roccia", "Spettro", "Drago", "Buio", "Acciaio" } },
  [4] = { leader = "Líder", rescues = "rescates", total = "Dinero + banco", best = "Mejor", team = "Equipo", friends = "Amigos", items = "Objetos", base = "Base", lv = "Nv.", hp = "PS", atk = "Ataq", def = "Def",
    spa = "At.Esp", spd = "Def.Esp", iq = "CI", exp = "Exp.", item = "Objeto", toolbox = "Caja", storage = "Depósito",
    take = "COGER", store = "GUARDAR", rank = "Rango", points = "ptos.", money = "Dinero", bank = "Banco", jobs = "Misiones",
    time = "Tiempo", recruits = "Amigos", next = "para el siguiente rango", max = "Rango máximo", none = "-", members = "Equipo",
    full = "La Caja está llena.", thrown = "Objetos arrojadizos: cógelos en el Depósito.", tapmove = "Toca un movimiento.",
    ranks = { "Rango Normal", "Rango Bronce", "Rango Plata", "Rango Oro", "Rango Platino", "Rango Diamante", "Rango Lucario" },
    types = { "Normal", "Fuego", "Agua", "Planta", "Eléctr.", "Hielo", "Lucha", "Veneno", "Tierra", "Volador", "Psíquico", "Bicho",
      "Roca", "Fantas.", "Dragón", "Siniest.", "Acero" } },
}
local TYPECOL = { "#a8a878", "#f08030", "#6890f0", "#78c850", "#f8d030", "#98d8d8", "#c03028", "#a040a0", "#e0c068",
  "#a890f0", "#f85888", "#a8b820", "#b8a038", "#705898", "#7038f8", "#705848", "#b8b8d0" }

-- ---- text from the ROM ------------------------------------------------------------------------------------------
-- The game's strings are Latin-1 with control codes: #cX colour on, #r colour off, #n new line, ~XX a hex character,
-- and a two-byte icon code (0x87 + letter) in front of orbs and TMs.
local function latin1(s)
  return (s:gsub("[\128-\255]", function(c)
    local b = c:byte()
    return string.char(0xC0 | (b >> 6), 0x80 | (b & 0x3F))
  end))
end

local function cstr(a, max)
  local t = {}
  for i = 0, (max or 200) - 1 do
    local b = mem.u8(a + i)
    if b == 0 then break end
    t[#t + 1] = string.char(b)
  end
  return table.concat(t)
end

local function clean(s)
  s = s:gsub("\135.", ""):gsub("#c.", ""):gsub("#r", ""):gsub("#n", " "):gsub("#.", "")
  s = s:gsub("~(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
  s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return latin1(s)
end

local cache = {}
local function text(dir, lang, id, max)
  local key = dir .. ":" .. lang .. ":" .. id
  local v = cache[key]
  if v then return v end
  local arr = mem.u32(dir + lang * 4)
  v = clean(cstr(mem.u32(arr + id * 4), max or 40))
  cache[key] = v
  return v
end

local function speciesName(lang, id)
  local key = "sp:" .. lang .. ":" .. id
  if not cache[key] then cache[key] = clean(cstr(mem.u32(SPECIES + lang * 0x6A0 + id * 4), 20)) end
  return cache[key]
end

local function nick(a)
  local t = {}
  for i = 0, 9 do
    local b = mem.u8(a + i)
    if b == 0 then break end
    t[#t + 1] = string.char(b)
  end
  return latin1(table.concat(t))
end

local SEP = "."
local function comma(n)
  local s = tostring(n)
  while true do
    local k
    s, k = s:gsub("^(%d+)(%d%d%d)", "%1" .. SEP .. "%2")
    if k == 0 then break end
  end
  return s
end

-- ---- the game's own art (needs app 1.0.5: gfx.* taking byte strings) ---------------------------------------------
-- The ROM keeps its graphics in a file table (name pointer, data pointer): "ax001".."ax423" are the dungeon sprites,
-- "kao<species>" the 73 portraits, "palet" the sprites' RGBA palettes. Sprites are raw 4bpp pieces (OAM-style
-- records); portraits are AT4PX-compressed. Both are unpacked here and handed to gfx.sprite / gfx.decode as strings.
local FILES, NFILES = 0x08800018, 497
local SIZES = { [0] = { 8, 8 }, { 16, 16 }, { 32, 32 }, { 64, 64 }, { 16, 8 }, { 32, 8 }, { 32, 16 }, { 64, 32 },
  { 8, 16 }, { 8, 32 }, { 16, 32 }, { 32, 64 } }
local fileAt
local function file(name)
  if not fileAt then
    fileAt = {}
    for k = 0, NFILES - 1 do fileAt[cstr(mem.u32(FILES + k * 8), 12)] = mem.u32(FILES + k * 8 + 4) end
  end
  return fileAt[name]
end

local function rgbaPalette(a)      -- 16 colours of r, g, b, 0x80 -> 32 bytes of BGR555
  local t = {}
  for i = 0, 15 do
    local r, g, b = mem.u8(a + i * 4), mem.u8(a + i * 4 + 1), mem.u8(a + i * 4 + 2)
    t[#t + 1] = string.pack("<I2", (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10))
  end
  return table.concat(t)
end

local spriteArgs = {}
-- The first frame of a species' dungeon sprite on a w x h canvas, its feet at (fx, fy).
local function spriteFor(species, w, h, fx, fy)
  local key = species .. ":" .. w .. ":" .. h
  local args = spriteArgs[key]
  if args ~= nil then return args end
  args = false
  local f = file(string.format("ax%03d", species))
  local palet = file("palet")
  if f and palet then
    local hdr = mem.u32(f + 4)
    local frames, imgs = mem.u32(hdr), mem.u32(hdr + 12)
    local p = mem.u32(frames)
    local tiles, parts, tile = {}, {}, 0
    for k = 0, 31 do
      local r = p + k * 10
      local img, a0, a1 = mem.u16(r), mem.u16(r + 4), mem.u16(r + 6)
      local size = SIZES[(a0 >> 14) * 4 + (a1 >> 14)]
      if not size then break end
      local pw, ph = size[1], size[2]
      local y = a0 & 0xFF
      if y >= 128 then y = y - 256 end
      local x = (a1 & 0x1FF) - 256
      local data, ip = {}, mem.u32(imgs + img * 4)
      for _ = 1, 64 do
        local cp, ln = mem.u32(ip), mem.u32(ip + 4)
        if (cp == 0 and ln == 0) or ln > 8192 then break end
        data[#data + 1] = cp == 0 and string.rep("\0", ln) or mem.read(cp, ln)
        ip = ip + 8
      end
      local bytes = table.concat(data)
      local need = pw * ph // 2
      if #bytes < need then bytes = bytes .. string.rep("\0", need - #bytes) end
      tiles[#tiles + 1] = bytes:sub(1, need)
      parts[#parts + 1] = { x = fx + x, y = fy + y, w = pw, h = ph, tile = tile, bank = 0,
        hflip = a1 & 0x1000 ~= 0, vflip = a1 & 0x2000 ~= 0 }
      tile = tile + need // 32
      if a1 & 0x800 ~= 0 then break end
    end
    if #parts > 0 then
      local bank = mem.u8(MONSTERS + species * 0x48 + 8)
      args = { tiles = table.concat(tiles), palette = rgbaPalette(palet + bank * 64), width = w, height = h, parts = parts }
    end
  end
  spriteArgs[key] = args
  return args
end

-- AT4PX: 9 flag nibbles; a set control bit copies a byte, a clear one is either a 4-nibble pattern (high nibble is a
-- flag) or a copy from 0x1000 back (high nibble + 3 bytes).
local function at4px(a)
  if mem.read(a, 5) ~= "AT4PX" then return nil end
  local clen, dlen = mem.u16(a + 5), mem.u16(a + 16)
  local src = mem.read(a, clen)
  local flag = {}
  for i = 0, 8 do
    local v = src:byte(8 + i)
    if flag[v] == nil then flag[v] = i end
  end
  local out, n, p = {}, 0, 19
  while n < dlen and p <= clen do
    local ctl = src:byte(p); p = p + 1
    for bit = 7, 0, -1 do
      if n >= dlen or p > clen then break end
      if ctl & (1 << bit) ~= 0 then
        n = n + 1; out[n] = src:byte(p); p = p + 1
      else
        local b = src:byte(p); p = p + 1
        local hi, lo = b >> 4, b & 15
        local i = flag[hi]
        if i then
          local q = { lo, lo, lo, lo }
          if i >= 1 and i <= 4 then q[i] = (lo - 1) & 15 elseif i >= 5 then q[i - 4] = (lo + 1) & 15 end
          out[n + 1] = (q[1] << 4) | q[2]; out[n + 2] = (q[3] << 4) | q[4]; n = n + 2
        else
          local base = n + ((lo << 8) | src:byte(p)) - 0x1000; p = p + 1
          for k = 1, hi + 3 do n = n + 1; out[n] = out[base + k] or 0 end
        end
      end
    end
  end
  local chars = {}
  for i = 1, n do chars[i] = string.char(out[i]) end
  return table.concat(chars)
end

local portraitArgs = {}
local function portraitFor(species)
  local args = portraitArgs[species]
  if args ~= nil then return args end
  args = false
  local f = file("kao" .. species)
  if f then
    local hdr = mem.u32(f + 4)
    local ok, tiles = pcall(at4px, mem.u32(hdr + 4))
    if ok and tiles and #tiles >= 800 then
      args = { tiles = tiles, palette = rgbaPalette(mem.u32(hdr)), width = 40, height = 40 }
    end
  end
  portraitArgs[species] = args
  return args
end

local newThisTick = 0
local drawn = {}
local function draw(fn, args, id)
  if not args then return nil end
  if not drawn[id] then
    if newThisTick >= 6 then return nil end   -- spread first draws over ticks (each pixel costs an instruction)
    newThisTick = newThisTick + 1
    drawn[id] = true
  end
  local ok, img = pcall(fn, args)
  if ok then return img end
  drawn[id] = nil
  return nil
end
local function sprite(species, w, h, fx, fy) return draw(gfx.sprite, spriteFor(species, w, h, fx, fy), "s" .. species .. ":" .. w .. ":" .. h) end
local function portrait(species) return draw(gfx.decode, portraitFor(species), "p" .. species) end

-- ---- the recruits ------------------------------------------------------------------------------------------------
local function readRecruit(base, slot)
  local a = base + slot * RSZ
  local flags = mem.u16(a)
  if flags & 1 == 0 then return nil end
  local level, species = mem.u8(a + 3), mem.u16(a + 8)
  if level == 0 or level > 100 or species == 0 or species > 423 then return nil end
  return { slot = slot, a = a, flags = flags, team = flags & 2 == 2, leader = mem.u8(a + 2) == 1, level = level,
           species = species, name = nick(a + 0x4C) }
end

local function rankOf(points)
  local r = 1
  for i, at in ipairs(RANK_AT) do if points >= at then r = i end end
  return r
end

-- ---- alerts ------------------------------------------------------------------------------------------------------
local seen, alert, alertTicks, alertPage = nil, nil, 0, "team"
local function watch(points, nrec, levels, words, names)
  if seen then
    local r0, r1 = rankOf(seen.points), rankOf(points)
    if r1 > r0 then alert, alertPage = words.ranks[r1] .. "!", "base"
    elseif nrec == seen.nrec + 1 then
      for slot, name in pairs(names) do
        if not seen.levels[slot] then alert, alertPage = "+1 " .. words.friends .. ": " .. name, "friends" end
      end
    else
      for slot, lv in pairs(levels) do
        local old = seen.levels[slot]
        if old and lv == old + 1 then alert, alertPage = words.lv .. " " .. lv .. "!", "team" end
      end
    end
    if alert and alert ~= seen.alert then alertTicks = 24 end
  end
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
  seen = seen or {}
  seen.points, seen.nrec, seen.levels, seen.alert = points, nrec, levels, alert
end

-- ---- MAP: the world map (from the ROM) and the dungeon floor (from RAM) -------------------------------------------
-- World map: three files of the title archive, AT4P-compressed like the decomp's DecompressAT: "wmp2font" = 1024 4bpp
-- tiles, "wmp2mcc" = two 64 x 64 u16 maps (BG3 the land, BG2 the overlay), "wmp2pal" = 256 RGBA colours. The map is
-- 480 x 320 px; the pack draws it as 2 x 2 quarters of 240 x 160 (gfx images stop at 256), each two layers.
-- Dungeon floor: gDungeon (u32 at 0x0203D580, 0 outside a dungeon) -> +0x644 dungeon id, +0x645 floor; +0x3A18 the
-- 56 x 32 tiles of 0x18 bytes (+0 terrain flags: bits 0-1 wall / floor / water / chasm, 0x200 stairs; +4 visibility:
-- bit 0 seen with a Luminous Orb, bit 1 visited; +9 room, 0xFF corridor); +0x1357C 4 team entities, +0x1358C 16 wild,
-- +0x1361C 64 items, +0x1371C 64 traps (u32 pointers; entity +0 type 1 monster / 2 trap / 3 item, +4 s16 x, +6 s16 y,
-- +0x20 visible: a trap the team has found).
-- Which dungeons are open: the script variables at 0x02000A88: +150 RESCUE_SCENARIO_JOB_LIST (a job taken there),
-- +158 RESCUE_SCENARIO_CONQUEST_LIST (cleared), one bit per rescue dungeon. Names: per language, a run of records
-- {u16 size in halfwords, text} two per dungeon id (no pointer table); coordinates from the decomp's world_map.c.
local DUNGEON_PTR = 0x0203D580
local SCRIPTVARS  = 0x02000A88
local WMAP = { font = 0x0862D344, mcc = 0x086330AC, pal = 0x0863461C }
local DNAMES = { [0] = 0x080C4E0C, 0x08119704, 0x080EDE84, 0x081441FC, 0x0816E7C0 }   -- EN DE FR IT ES
-- rescue dungeon -> dungeon id (rescue 13 is the game's dummy)
local RESCUE = { [0] = 0, 1, 2, 3, 4, 5, 7, 8, 9, 11, 13, 15, 17, false, 42, 53, 19, 20, 21, 7, 34, 37, 35, 60, 23, 29, 28, 27,
  26, 13, 40, 31, 32, 33, 36, 38, 41, 56, 57, 58, 59, 62, 43, 44, 45, 46 }
local COORD = { [0] = {172,174}, {171,111}, {242,126}, {232,181}, {263,155}, {298,159}, {299,142}, {203,255}, {385,166},
  {388,126}, {389,109}, {417,112}, {422,101}, {432,85}, {436,69}, {442,150}, {446,163}, {365,27}, {352,12}, {133,238},
  {129,143}, {344,105}, {427,62}, {27,211}, {246,315}, {443,6}, {32,279}, {404,262}, {194,63}, {159,46}, {441,310},
  {231,235}, {169,287}, {441,273}, {64,87}, {80,54}, {431,225}, {27,94}, {354,298}, {336,253}, {287,222}, {63,163},
  {275,111}, {202,232}, {268,302}, {336,260}, {110,79}, {225,314}, {206,314}, {11,307}, {472,25}, {250,8}, {187,190},
  {205,111}, {474,6}, {183,9}, {367,214}, {278,273}, {68,305}, {270,33}, {33,39}, {217,8}, {69,280}, {192,183} }
-- a peak / summit / pit belongs to the dungeon below it on the world map
local PARENT = { [6] = 5, [10] = 9, [12] = 11, [14] = 13, [16] = 15, [18] = 17, [22] = 13 }
local MW = {
  [0] = { map = "Map", world = "World", dungeon = "Dungeon", floor = "Floor", cleared = "Cleared", open = "Job taken",
    here = "You are here", outside = "Enter a dungeon: its floor is drawn here as you explore.",
    oldapp = "Update GBA Duo (1.0.5) to see the world map.", loading = "Unpacking the map...",
    items = "Items", foes = "Foes", stairs = "Stairs" },
  [1] = { map = "Karte", world = "Welt", dungeon = "Dungeon", floor = "Ebene", cleared = "Abgeschlossen", open = "Auftrag offen",
    here = "Du bist hier", outside = "Betritt ein Dungeon: seine Ebene wird hier beim Erkunden gezeichnet.",
    oldapp = "Aktualisiere GBA Duo (1.0.5) für die Weltkarte.", loading = "Karte wird entpackt...",
    items = "Items", foes = "Gegner", stairs = "Treppe" },
  [2] = { map = "Carte", world = "Monde", dungeon = "Donjon", floor = "Étage", cleared = "Terminé", open = "Mission en cours",
    here = "Vous êtes ici", outside = "Entrez dans un donjon : l'étage se dessine ici pendant l'exploration.",
    oldapp = "Mettez GBA Duo à jour (1.0.5) pour la carte du monde.", loading = "Chargement de la carte...",
    items = "Objets", foes = "Ennemis", stairs = "Escalier" },
  [3] = { map = "Mappa", world = "Mondo", dungeon = "Dungeon", floor = "Piano", cleared = "Completato", open = "Missione in corso",
    here = "Sei qui", outside = "Entra in un dungeon: il piano si disegna qui mentre esplori.",
    oldapp = "Aggiorna GBA Duo (1.0.5) per la mappa del mondo.", loading = "Caricamento della mappa...",
    items = "Strumenti", foes = "Nemici", stairs = "Scale" },
  [4] = { map = "Mapa", world = "Mundo", dungeon = "Mazmorra", floor = "Piso", cleared = "Superada", open = "Misión pendiente",
    here = "Estás aquí", outside = "Entra en una mazmorra: el piso se dibuja aquí mientras exploras.",
    oldapp = "Actualiza GBA Duo (1.0.5) para ver el mapa del mundo.", loading = "Cargando el mapa...",
    items = "Objetos", foes = "Enemigos", stairs = "Escalera" },
}

local dnameCache = {}
local function dungeonName(lang, id)
  local key = lang .. ":" .. id
  if dnameCache[key] then return dnameCache[key] end
  local a = DNAMES[lang] or DNAMES[0]
  for _ = 1, id * 2 do
    local n = mem.u16(a)
    if n < 2 or n > 40 then return "?" end
    a = a + n * 2
  end
  local v = latin1(cstr(a + 2, 40))
  dnameCache[key] = v
  return v
end

-- AT4P/AT3P unpacked a slice at a time (the world map is 48 KB of output: too much for one tick's budget).
local function atStart(a)
  local is4 = mem.read(a, 4) == "AT4P"
  local clen = mem.u16(a + 5)
  local src = mem.read(a, clen)
  local fl = {}
  for k = 0, 8 do fl[k] = src:byte(8 + k) + 3 end
  return { src = src, clen = clen, i = (is4 and 0x12 or 0x10) + 1, fl = fl, out = {}, n = 0, cb = 8, cur = 0, done = false }
end
local PAT = { [0x1f] = { 0, 0, 0, 0 }, [0x1e] = { 0, 1, 1, 1 }, [0x1d] = { 0, -1, 0, 0 }, [0x1c] = { 0, 0, -1, 0 },
  [0x1b] = { 0, 0, 0, -1 }, [0x1a] = { 0, -1, -1, -1 }, [0x19] = { 0, 1, 0, 0 }, [0x18] = { 0, 0, 1, 0 }, [0x17] = { 0, 0, 0, 1 } }
local function atStep(st, budget)
  local s, i, out, n, cb, cur, fl, clen = st.src, st.i, st.out, st.n, st.cb, st.cur, st.fl, st.clen
  local stop = n + budget
  while i <= clen and n < stop do
    if cb == 8 then cur = s:byte(i); i = i + 1; cb = 0 end
    if cur & 0x80 == 0 then
      local b = s:byte(i)
      local cmd = (b >> 4) + 3
      for k = 0, 8 do if cmd == fl[k] then cmd = 0x1f - k end end
      if cmd >= 0x17 then
        local c, p = b & 15, PAT[cmd]
        out[n + 1] = (((c + p[1]) & 15) << 4) | ((c + p[2]) & 15)
        out[n + 2] = (((c + p[3]) & 15) << 4) | ((c + p[4]) & 15)
        n = n + 2; i = i + 1
      else
        local from = (((b & 15) << 8) | s:byte(i + 1)) - 0x1000 + n
        i = i + 2
        for _ = 1, cmd do n = n + 1; out[n] = out[from + 1] or 0; from = from + 1 end
      end
    else
      n = n + 1; out[n] = s:byte(i); i = i + 1
    end
    cb = cb + 1; cur = (cur << 1) & 0xFF
  end
  st.i, st.n, st.cb, st.cur = i, n, cb, cur
  if i > clen then
    local parts = {}
    for k = 1, n, 4096 do parts[#parts + 1] = string.char(table.unpack(out, k, math.min(n, k + 4095))) end
    st.bytes, st.out, st.done = table.concat(parts), nil, true
  end
  return st.done
end

local world = nil   -- { font, mcc, pal, land, over } once unpacked
local worldJob = nil
local function worldReady()
  if world then return true end
  if not worldJob then
    worldJob = { font = atStart(WMAP.font), mcc = atStart(WMAP.mcc) }
  end
  local budget = 6000
  for _, k in ipairs({ "font", "mcc" }) do
    local st = worldJob[k]
    if not st.done then
      atStep(st, budget)
      return false
    end
  end
  local t = {}
  for i = 0, 255 do
    local r, g, b = mem.u8(WMAP.pal + i * 4), mem.u8(WMAP.pal + i * 4 + 1), mem.u8(WMAP.pal + i * 4 + 2)
    t[#t + 1] = string.pack("<I2", (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10))
  end
  local mcc = worldJob.mcc.bytes
  world = { font = worldJob.font.bytes, pal = table.concat(t), land = mcc:sub(1, 0x2000), over = mcc:sub(0x2001, 0x4000) }
  worldJob = nil
  return true
end

local quarterDrawn = {}
local worldFailed = false   -- an app older than 1.0.5: gfx.tilemap takes no strings
local function worldQuarters()
  local q, budget = {}, 2   -- each quarter layer is 38,400 px to draw the first time
  for k = 0, 3 do
    local x, y = (k % 2) * 30, (k // 2) * 20
    local row = {}
    for li, layer in ipairs({ "land", "over" }) do
      local id = k .. layer
      local img
      if quarterDrawn[id] or budget > 0 then
        if not quarterDrawn[id] then budget = budget - 1 end
        local ok, r = pcall(gfx.tilemap, { tiles = world.font, map = world[layer], palette = world.pal, stride = 64,
          x = x, y = y, width = 240, height = 160, opaque = li == 1 })
        if ok then img, quarterDrawn[id] = r, true else worldFailed = true end
      end
      row[layer] = img or ""
      row["has" .. layer] = img ~= nil
    end
    q[#q + 1] = row
  end
  return q
end

local function bitOn(base, i) return mem.u8(base + (i >> 3)) >> (i & 7) & 1 == 1 end

-- the floor picture: 56 x 32 cells of 4 x 4 px = 224 x 128, 4bpp tiles row by row for gfx.decode
local FLOOR_PAL = (function()
  -- 0 none, 1 floor (the pack's light navy), 2 edge (the game's white map lines), 3 floor seen with a Luminous Orb,
  -- 4 its edge, 5 water / lava, 6 stairs (green), 7 stairs shade, 8 chasm
  local cols = { 0x000000, 0x2f6390, 0xf8f8f8, 0x1d3f5c, 0x8fb0c8, 0x3f7fd0, 0x5aff5a, 0x10c618, 0x52525a }
  local t = {}
  for i = 1, 16 do
    local c = cols[i] or 0
    local r, g, b = c >> 16, (c >> 8) & 0xFF, c & 0xFF
    t[i] = string.pack("<I2", (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10))
  end
  return table.concat(t)
end)()
local cellRows = {}
local function cellRow(code, r)   -- 4 px of one cell row as 2 bytes
  local key = code * 4 + r
  local v = cellRows[key]
  if v then return v end
  local kind, edges = code >> 4, code & 15   -- edges: 1 N, 2 E, 4 S, 8 W
  local px = {}
  for c = 0, 3 do
    local i = 0
    if kind == 1 or kind == 2 or kind == 3 or kind == 5 then
      local fill = ({ 1, 3, 5, [5] = 1 })[kind] or 1
      local edge = kind == 2 and 4 or 2
      i = fill
      if (r == 0 and edges & 1 ~= 0) or (c == 3 and edges & 2 ~= 0) or (r == 3 and edges & 4 ~= 0) or (c == 0 and edges & 8 ~= 0) then
        i = edge
      end
      if kind == 5 and c + r >= 3 then i = (c + r == 3) and 7 or 6 end   -- stairs: a little staircase
    elseif kind == 4 then
      i = (c + r) % 2 == 0 and 8 or 0
    end
    px[c] = i
  end
  v = string.char(px[0] | (px[1] << 4), px[2] | (px[3] << 4))
  cellRows[key] = v
  return v
end

local floorSig, floorImg
local function floorPicture(G)
  local raw = mem.read(G + 0x3A18, 56 * 32 * 0x18)
  local kind = {}
  local sig = {}
  for y = 0, 31 do
    for x = 0, 55 do
      local o = (y * 56 + x) * 0x18 + 1
      local tf, vis = string.unpack("<I2", raw, o), raw:byte(o + 4)
      local k = 0
      if vis & 3 ~= 0 then
        local terr = tf & 3
        if tf & 0x200 ~= 0 then k = 5
        elseif terr == 1 then k = vis & 2 ~= 0 and 1 or 2
        elseif terr == 2 then k = 3
        elseif terr == 3 then k = 4 end
      end
      kind[y * 56 + x] = k
      sig[#sig + 1] = k
    end
  end
  local s = table.concat(sig)
  if s == floorSig and floorImg then return floorImg, raw, kind end
  local function walk(x, y)
    if x < 0 or y < 0 or x > 55 or y > 31 then return false end
    local k = kind[y * 56 + x]
    return k == 1 or k == 2 or k == 3 or k == 5
  end
  local code = {}
  for y = 0, 31 do
    for x = 0, 55 do
      local k = kind[y * 56 + x]
      local e = 0
      if k ~= 0 and k ~= 4 then
        if not walk(x, y - 1) then e = e | 1 end
        if not walk(x + 1, y) then e = e | 2 end
        if not walk(x, y + 1) then e = e | 4 end
        if not walk(x - 1, y) then e = e | 8 end
      end
      code[y * 56 + x] = (k << 4) | e
    end
  end
  local out = {}
  for ty = 0, 15 do
    for tx = 0, 27 do
      for cy = 0, 1 do
        local a, b = code[(ty * 2 + cy) * 56 + tx * 2], code[(ty * 2 + cy) * 56 + tx * 2 + 1]
        for r = 0, 3 do out[#out + 1] = cellRow(a, r) .. cellRow(b, r) end
      end
    end
  end
  local ok, img = pcall(gfx.decode, { tiles = table.concat(out), palette = FLOOR_PAL, width = 224, height = 128 })
  if ok then floorSig, floorImg = s, img end
  return ok and img or nil, raw, kind
end

local function mapUpdate(out, ui, lang, leader)
  local w = MW[lang] or MW[0]
  out.M = w
  local G = mem.u32(DUNGEON_PTR)
  local inDungeon = G >= 0x02000000 and G < 0x02040000
  local did, floor = -1, 0
  if inDungeon then
    did, floor = mem.u8(G + 0x644), mem.u8(G + 0x645)
    if did > 63 or floor == 0 or floor > 99 then inDungeon = false end
  end
  local mode = tostring(ui.mapMode or "")
  if mode ~= "world" and mode ~= "dungeon" then mode = inDungeon and "dungeon" or "world" end
  out.modeWorld, out.modeDungeon = mode == "world", mode == "dungeon"
  out.inDungeon = inDungeon
  out.here = inDungeon and dungeonName(lang, did) or ""
  out.floorText = inDungeon and (w.floor .. " " .. floor) or ""

  if mode == "world" then
    local ready = worldReady()
    out.worldReady, out.worldLoading = ready, not ready
    local quarters = ready and worldQuarters() or {}
    for k = 1, 4 do   -- flat fields: the layout can't index a list
      local q = quarters[k] or {}
      out["q" .. k .. "land"], out["q" .. k .. "over"] = q.land or "", q.over or ""
      out["q" .. k .. "hasland"], out["q" .. k .. "hasover"] = q.hasland or false, q.hasover or false
    end
    out.worldFailed = worldFailed
    local pick = tonumber(ui.wsel)
    local dots, sel = {}, nil
    local hereId = inDungeon and (PARENT[did] or did) or -1
    for r = 0, 45 do
      local d = RESCUE[r]
      if d then
        local job, done = bitOn(SCRIPTVARS + 150, r), bitOn(SCRIPTVARS + 158, r)
        if job or done then
          local c = COORD[d]
          local dot = { id = d, x = string.format("%.2f", c[1] / 4.8), y = string.format("%.2f", c[2] / 3.2), cleared = done,
            job = job and not done, on = pick == d, here = d == hereId }
          local dup = false
          for _, o in ipairs(dots) do
            if o.id == d then o.cleared = o.cleared or dot.cleared; o.job = (o.job or dot.job) and not o.cleared; dup = true end
          end
          if not dup then dots[#dots + 1] = dot end
        end
      end
    end
    for _, dot in ipairs(dots) do if dot.on then sel = dot end end
    if not sel and hereId >= 0 then
      for _, dot in ipairs(dots) do if dot.here then sel = dot end end
    end
    out.dots, out.nOpen = dots, #dots
    local nClear = 0
    for _, dot in ipairs(dots) do if dot.cleared then nClear = nClear + 1 end end
    local nJob = 0
    for _, dot in ipairs(dots) do if dot.job then nJob = nJob + 1 end end
    out.hasKeys, out.stairsFound = false, false
    if worldFailed then
      out.mapTitle, out.mapSub, out.mapInfo = w.world, "", w.oldapp
    elseif sel then
      out.mapTitle = dungeonName(lang, sel.id)
      out.mapSub = sel.here and out.floorText or ""
      out.mapInfo = (sel.here and (w.here .. ".  ") or "") .. (sel.cleared and w.cleared or w.open)
    else   -- the key: yellow = cleared, cyan = a job waiting
      out.mapTitle, out.mapSub, out.mapInfo = w.world, "", ""
      out.hasKeys, out.keyA, out.keyB, out.keyC = ready, w.cleared .. " " .. nClear, w.open .. " " .. nJob, ""
    end
    out.hasMapSub, out.hasMapInfo = out.mapSub ~= "", out.mapInfo ~= ""
    out.hasChip = out.hasMapInfo or out.hasKeys
    -- the leader stands on the dungeon being explored, or at home (the spot the game's world map starts from,
    -- the decomp's OUT_ON_RESCUE coordinate: Pokémon Square and the base)
    local c = hereId >= 0 and COORD[hereId] or COORD[63]
    out.hasMe = c and true or false
    if c then
      out.meX, out.meY = string.format("%.2f", c[1] / 4.8), string.format("%.2f", c[2] / 3.2)
      out.meImg = leader and sprite(leader.species, 32, 32, 16, 30) or nil
      out.hasMeImg = out.meImg ~= nil
      out.noMeImg = not out.hasMeImg
    end
    return
  end

  -- dungeon mode
  out.mapTitle, out.mapSub = inDungeon and out.here or w.dungeon, out.floorText
  out.hasMapSub, out.hasMapInfo, out.hasKeys, out.hasChip = out.mapSub ~= "", false, false, false
  if not inDungeon then
    out.noFloor, out.hasFloor = true, false
    return
  end
  out.noFloor, out.hasFloor = false, true
  local img, raw, kind = floorPicture(G)
  out.floorImg, out.hasFloorImg = img or "", img ~= nil
  local function tileAt(x, y)
    if x < 0 or y < 0 or x > 55 or y > 31 then return nil end
    return (y * 56 + x) * 0x18 + 1
  end
  local function shown(x, y) local k = kind[y * 56 + x]; return k and k ~= 0 end
  local function pos(e) return mem.s16(e + 4), mem.s16(e + 6) end
  local marks = {}
  local lx, ly, lroom
  local team = {}
  for i = 0, 3 do
    local e = mem.u32(G + 0x1357C + i * 4)
    if e ~= 0 and mem.u32(e) == 1 and mem.u8(e + 0x20) ~= 0 then
      local x, y = pos(e)
      if x >= 0 and x < 56 and y >= 0 and y < 32 then
        if not lx then lx, ly = x, y; lroom = raw:byte(tileAt(x, y) + 9) else team[#team + 1] = { x, y } end
      end
    end
  end
  local function addMark(kindName, x, y)
    marks[#marks + 1] = { x = string.format("%.3f", (x + 0.5) * 100 / 56), y = string.format("%.3f", (y + 0.5) * 100 / 32),
      team = kindName == "team", foe = kindName == "foe", item = kindName == "item", trap = kindName == "trap" }
  end
  local nItems, nFoes = 0, 0
  for i = 0, 63 do
    local e = mem.u32(G + 0x1361C + i * 4)
    if e ~= 0 and mem.u32(e) == 3 then
      local x, y = pos(e)
      -- as the game's map: an item shows on a visited tile (bit 1 of the tile's flags)
      if x >= 0 and x < 56 and y >= 0 and y < 32 and raw:byte(tileAt(x, y) + 4) & 2 ~= 0 then
        addMark("item", x, y); nItems = nItems + 1
      end
    end
  end
  for i = 0, 15 do
    local e = mem.u32(G + 0x1358C + i * 4)
    if e ~= 0 and mem.u32(e) == 1 and mem.u8(e + 0x20) ~= 0 and lx then
      local x, y = pos(e)
      if x >= 0 and x < 56 and y >= 0 and y < 32 then
        local room = raw:byte(tileAt(x, y) + 9)
        local near = math.abs(x - lx) <= 2 and math.abs(y - ly) <= 2
        if near or (room ~= 0xFF and room == lroom) then addMark("foe", x, y); nFoes = nFoes + 1 end
      end
    end
  end
  for i = 0, 63 do   -- traps the team has found (the game shows them as small dots)
    local e = mem.u32(G + 0x1371C + i * 4)
    if e ~= 0 and mem.u32(e) == 2 and mem.u8(e + 0x20) ~= 0 then
      local x, y = pos(e)
      if x >= 0 and x < 56 and y >= 0 and y < 32 and shown(x, y) then addMark("trap", x, y) end
    end
  end
  for _, t in ipairs(team) do addMark("team", t[1], t[2]) end
  out.marks = marks
  local stairs = false
  for _, k in pairs(kind) do if k == 5 then stairs = true; break end end
  out.hasMapInfo, out.hasKeys, out.hasChip = false, true, true
  out.keyA, out.keyB, out.keyC, out.stairsFound = w.items .. " " .. nItems, w.foes .. " " .. nFoes, w.stairs, stairs
  out.hasMe = lx ~= nil
  if lx then
    out.meX, out.meY = string.format("%.3f", (lx + 0.5) * 100 / 56), string.format("%.3f", (ly + 0.5) * 100 / 32)
    out.meImg = leader and sprite(leader.species, 32, 32, 16, 30) or nil
    out.hasMeImg = out.meImg ~= nil
    out.noMeImg = not out.hasMeImg
  end
end


-- ---- update ------------------------------------------------------------------------------------------------------
local lastPage
local function baseUpdate(ui)
  newThisTick = 0
  local page = ui.page or "team"
  if page ~= lastPage then drawn, lastPage = {}, page end   -- the image cache may have dropped them meanwhile
  local lang = mem.u32(LANG)
  local base = mem.u32(RECRUITS)
  local points = mem.u32(POINTS)
  if lang > 4 or base < 0x02000000 or base > 0x0203F000 or points > 99999999 or mem.u8(TEAMNAME) == 0 then
    return { waiting = true, ready = false }
  end
  -- The pack is in English whatever language the game is set to (the player's wish, 2026-12-01): every ROM table is
  -- read in English (language 0); the game's own setting only tells that a save is loaded.
  lang = 0
  local w = L[lang]
  SEP = ","
  local out = { waiting = false, ready = true, L = w }

  -- recruits
  local recs, team, leader, levels = {}, {}, nil, {}
  for s = 0, NREC - 1 do
    local r = readRecruit(base, s)
    if r then
      recs[#recs + 1] = r
      levels[s] = r.level
      if r.team then team[#team + 1] = r end
      if r.leader then leader = r end
    end
  end
  if #recs == 0 then return { waiting = true, ready = false } end
  leader = leader or team[1] or recs[1]
  table.sort(team, function(x, y) if x.leader ~= y.leader then return x.leader end return x.slot < y.slot end)

  -- the member shown on TEAM
  local want = tonumber(ui.member)
  local sel
  for _, r in ipairs(recs) do if r.slot == want then sel = r end end
  sel = sel or leader
  local a = sel.a
  local t1, t2 = mem.u8(MONSTERS + sel.species * 0x48 + 0x13), mem.u8(MONSTERS + sel.species * 0x48 + 0x14)
  local types = {}
  for _, t in ipairs({ t1, t2 }) do
    if t >= 1 and t <= 17 then types[#types + 1] = { name = w.types[t], col = TYPECOL[t] } end
  end
  local held = mem.u8(a + 0x28)
  local mvSel = tonumber(ui.move)
  local moves, mvDesc = {}, w.tapmove
  for m = 0, 3 do
    local f, id = mem.u16(a + 0x2C + m * 8), mem.u16(a + 0x2E + m * 8)
    if f & 1 == 1 and id > 0 and id < 413 then
      local on = mvSel == m
      moves[#moves + 1] = { i = m, name = text(MOVENAME, lang, id), linked = f & 4 == 4, on = on }
      if on then mvDesc = text(MOVEDESC, lang, id, 300) end
    end
  end
  out.sel = {
    slot = sel.slot, name = sel.name, species = speciesName(lang, sel.species), level = sel.level,
    hp = mem.u16(a + 0x16), atk = mem.u8(a + 0x18), spa = mem.u8(a + 0x19), def = mem.u8(a + 0x1A), spd = mem.u8(a + 0x1B),
    iq = mem.u16(a + 0x14), exp = comma(mem.u32(a + 0x1C)), item = held > 0 and held < 240 and text(ITEMNAME, lang, held) or w.none,
    hasItem = held > 0 and held < 240, types = types, leader = sel.leader, team = sel.team,
  }
  do   -- one picture, drawn on every page so TEAM opens with it
    out.sel.face = portrait(sel.species)
    out.sel.body = not out.sel.face and sprite(sel.species, 48, 40, 24, 38) or nil
    out.sel.hasFace, out.sel.hasBody = out.sel.face ~= nil, out.sel.body ~= nil
  end
  out.moves, out.mvDesc = moves, mvDesc
  local chips = {}
  for _, r in ipairs(team) do chips[#chips + 1] = { slot = r.slot, name = r.name, on = r.slot == sel.slot, leader = r.leader } end
  out.members, out.notMember = chips, not sel.team

  -- friends: the team first, then by level
  local list = {}
  for _, r in ipairs(recs) do list[#list + 1] = r end
  table.sort(list, function(x, y)
    if x.team ~= y.team then return x.team end
    if x.level ~= y.level then return x.level > y.level end
    return x.slot < y.slot
  end)
  local rows = {}
  for i, r in ipairs(list) do
    local icon = page == "friends" and sprite(r.species, 48, 32, 24, 31) or nil
    rows[#rows + 1] = { slot = r.slot, name = r.name, species = speciesName(lang, r.species), level = r.level,
      team = r.team, on = r.slot == sel.slot, odd = i % 2 == 1, icon = icon, hasIcon = icon ~= nil }
  end
  out.friends, out.nFriends = rows, #recs

  -- items
  local pick = tostring(ui.item or "")
  local tb, nTool = {}, 0
  for i = 0, 19 do
    local b = TOOLBOX + i * 4
    if mem.u8(b) & 1 == 1 then
      nTool = nTool + 1
      local id, q = mem.u8(b + 2), mem.u8(b + 1)
      tb[#tb + 1] = { key = "t" .. i, name = text(ITEMNAME, lang, id), qty = q > 0 and tostring(q) or "", on = pick == "t" .. i,
        id = id }
    end
  end
  local st = {}
  for id = 1, 239 do
    local c = mem.u16(STORAGE + id * 2)
    if c > 0 and c < 1000 then
      st[#st + 1] = { key = "s" .. id, name = text(ITEMNAME, lang, id), qty = tostring(c), on = pick == "s" .. id, id = id }
    end
  end
  out.toolbox, out.storage, out.nTool, out.nStore = tb, st, nTool, #st
  out.toolEmpty, out.storeEmpty = nTool == 0, #st == 0
  local isel
  for _, it in ipairs(tb) do if it.on then isel = it end end
  for _, it in ipairs(st) do if it.on then isel = it end end
  if isel then
    local fromStore = isel.key:sub(1, 1) == "s"
    local thrown = isel.id < 10
    out.isel = { name = isel.name, desc = text(ITEMDESC, lang, isel.id, 300), key = isel.key,
      canTake = fromStore and not thrown and nTool < 20, canStore = not fromStore and not thrown,
      note = fromStore and (thrown and w.thrown or (nTool >= 20 and w.full or "")) or "" }
    out.hasIsel = true
  else
    out.isel, out.hasIsel = { name = "", desc = "", key = "" }, false
  end

  -- base
  local r = rankOf(points)
  local nextAt = RANK_AT[r + 1]
  local segs = {}
  local frac = nextAt and (points - RANK_AT[r]) / (nextAt - RANK_AT[r]) or 1
  for i = 1, 12 do segs[#segs + 1] = { on = i <= math.floor(frac * 12 + 0.0001) } end
  out.teamName = latin1(cstr(TEAMNAME, 10))
  out.rankName, out.rankNo, out.points = w.ranks[r], r, comma(points)
  out.toNext = nextAt and (comma(nextAt - points) .. " " .. w.points .. " " .. w.next) or w.max
  out.rankSegs = segs
  out.money, out.bank = comma(mem.u32(MONEY)), comma(mem.u32(BANK))
  out.jobs = comma(mem.u32(JOBS))
  out.time = string.format("%d:%02d:%02d", mem.u16(PLAYTIME), mem.u8(PLAYTIME + 2), mem.u8(PLAYTIME + 3))
  out.leaderName = leader.name
  out.teamSize = #team
  if page == "base" then
    out.total = comma(mem.u32(MONEY) + mem.u32(BANK))
    out.banker = sprite(53, 48, 40, 24, 38)   -- Persian, who keeps the Felicity Bank
    out.hasBanker = out.banker ~= nil
    local best
    for _, rr in ipairs(recs) do if not best or rr.level > best.level then best = rr end end
    out.bestName, out.bestLv = best and best.name or "", best and best.level or 0
    local crew = {}
    for _, m in ipairs(team) do
      local img = sprite(m.species, 64, 48, 32, 46)
      if img then crew[#crew + 1] = { img = img } end
    end
    out.crew, out.hasCrew = crew, #crew > 0
  end
  if page == "items" then
    out.keeper = sprite(115, 48, 40, 24, 38)   -- Kangaskhan, who keeps the storage
    out.hasKeeper = out.keeper ~= nil
  end
  if page == "map" then mapUpdate(out, ui, lang, leader) end
  out.Lmap = (MW[lang] or MW[0]).map

  -- alerts
  local names = {}
  for _, rr in ipairs(recs) do names[rr.slot] = rr.name end
  watch(points, #recs, levels, w, names)
  out.alertText, out.hasAlert = alert or "", alert ~= nil
  out.alertTeam, out.alertFriends, out.alertBase = alert ~= nil and alertPage == "team", alert ~= nil and alertPage == "friends",
    alert ~= nil and alertPage == "base"
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then r["nav_" .. (ui.page or "team")] = true end
  return r
end

-- ---- taps that change the game: Kangaskhan Storage <-> Toolbox (memory-write) -------------------------------------
-- A toolbox entry written this way showed up in the game's own Toolbox menu (harness, 2026-12-01). Thrown items
-- (ids 1-9) carry a quantity and are left to the game.
actions = {}
local function compact()
  local items = {}
  for i = 0, 19 do
    local b = TOOLBOX + i * 4
    if mem.u8(b) & 1 == 1 then items[#items + 1] = { mem.u8(b), mem.u8(b + 1), mem.u8(b + 2), mem.u8(b + 3) } end
  end
  for i = 0, 19 do
    local b, it = TOOLBOX + i * 4, items[i + 1] or { 0, 0, 0, 0 }
    for k = 0, 3 do if mem.u8(b + k) ~= it[k + 1] then mem.write8(b + k, it[k + 1]) end end
  end
end

function actions.take(key)
  local id = tonumber(tostring(key):match("^s(%d+)$"))
  if not id or id < 10 or id > 239 then return end
  local c = mem.u16(STORAGE + id * 2)
  if c == 0 or c > 999 then return end
  for i = 0, 19 do
    local b = TOOLBOX + i * 4
    if mem.u8(b) & 1 == 0 then
      mem.write8(b + 1, 0); mem.write8(b + 2, id); mem.write8(b + 3, 0); mem.write8(b, 1)
      mem.write16(STORAGE + id * 2, c - 1)
      return
    end
  end
end

function actions.store(key)
  local i = tonumber(tostring(key):match("^t(%d+)$"))
  if not i or i < 0 or i > 19 then return end
  local b = TOOLBOX + i * 4
  if mem.u8(b) & 1 == 0 then return end
  local id = mem.u8(b + 2)
  if id < 10 or id > 239 then return end
  local c = mem.u16(STORAGE + id * 2)
  if c >= 999 then return end
  mem.write16(STORAGE + id * 2, c + 1)
  mem.write8(b, 0); mem.write8(b + 1, 0); mem.write8(b + 2, 0); mem.write8(b + 3, 0)
  compact()
end

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  local code = mem.read(0x080000AC, 4)
  if code ~= "B24P" then
    return false, "This pack reads the European Pokémon Mystery Dungeon: Red Rescue Team (B24P). This ROM is " .. tostring(code) .. "."
  end
  if cstr(mem.u32(SPECIES + 4), 12) ~= "Bulbasaur" or cstr(mem.u32(SPECIES + 0x6A0 + 4), 12) ~= "Bisasam" then
    return false, "This copy of Red Rescue Team isn't one the pack was made for: it may be a translation or a romhack."
  end
  return true
end

-- ---- OPEN on the waiting screen ----------------------------------------------------------------------------------
do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.waiting and ui and tostring(ui.openEarly) == "1" then
      out.waiting, out.ready, out.notReady = false, true, true
    end
    return out
  end
end
