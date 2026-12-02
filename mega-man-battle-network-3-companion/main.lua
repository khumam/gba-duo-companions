-- Mega Man Battle Network 3 Blue (USA A3XE, Europe A3XP: same ROM tables and RAM) companion: the PET's Chip Folder, Library, MegaMan, E-mail and Key Items.
-- Addresses found with a headless mGBA run on the ROM and the player's save (2026-12-01); NOTES.md says how each was
-- proven. The save block sits 1:1 in EWRAM from 0x02000000.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local MAGIC     = 0x02001E00   -- (stamp only after a first save) "ROCKMANEXE3 20021002" once a file is loaded
local SEEN      = 0x02000330   -- Library: one bit per chip id, MSB first (0x80 = id 0)
local FOLDERS   = { { 0x02001410, "Fldr1" }, { 0x02001500, "Fldr2" }, { 0x02001488, "ApprFldr" } }   -- 30 x (u16 id, u16 code)
local STYLE     = 0x02001881   -- type << 3 | element (0x13 = AquaCust)
local HP, HPMAX = 0x020018A0, 0x020018A2
local ZENNY     = 0x020018F4   -- u32
local BUGFRAG   = 0x020018F8   -- u32
local ITEMCNT   = 0x020019C0   -- u8 count per item id: key items 0-95, HPMemory 96, SubMem 101 (= subchip limit), subchips 112-117
local MAILORD   = 0x020051A0   -- received mail ids, oldest first, 0x80 = empty

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local CODE      = mem.read(0x080000AC, 4)
local CHIPS     = 0x08011514   -- 32 bytes per chip: +2 element, +5 rarity (0-4), +6 MB, +8 u16 attack, +10 u16 Library No.,
                               -- +16 icon, +20 picture (64x56), +24 its palette
local NAMES     = { 0x087043EC, 0x08704E14 }   -- chip names, ids 0-255 and 256+: u16 offsets from the table, 0xE7 ends
local DESCS     = { 0x087052F4, 0x08707660 }   -- chip descriptions, same shape
local ITEMNAMES = 0x08711CAC                    -- key items, subchips and styles
local ITEMDESCS = 0x08712318                    -- LZ77: the Key Item / SubChip screens' texts, u16 offsets per item id
local MAILHDR   = 0x087E8BAC                    -- LZ77: u16 offsets; per mail id four fields: from, to, subject, (next sender)
local ICON_PAL  = 0x086A65D4                    -- the chip icons' palette (BG bank 7 on the Folder screen)
local CHIP_MAX  = 384

local ELEMENTS = { [0] = "", "Elec", "Heat", "Aqua", "Wood" }
local ELEMENT_COLOR = { [0] = "#292929", "#f7d600", "#ef5a21", "#3994ef", "#31a521" }
local SUBCHIPS = { 112, 113, 114, 115, 116, 117 }

-- ---- text: space 00, digits 01-0A, A 0B .. Z 24, a 25 .. z 3E ---------------------------------------------------
local PUNCT = { [0x3F] = "-", [0x42] = ":", [0x43] = "+", [0x47] = "!", [0x48] = "?", [0x4B] = ",", [0x4D] = ".",
                [0x50] = "'", [0x4C] = "...", [0x51] = "\"", [0x58] = "V2", [0x59] = "V3", [0x5A] = "V4", [0x5B] = "V5", [0x61] = " " }

local function ch(b)
  if b == 0 then return " " end
  if b >= 1 and b <= 10 then return tostring(b - 1) end
  if b >= 0x0B and b <= 0x24 then return string.char(65 + b - 0x0B) end
  if b >= 0x25 and b <= 0x3E then return string.char(97 + b - 0x25) end
  return PUNCT[b]
end

local SKIP = { [0xEC] = 2, [0xF1] = 1, [0xF2] = 1, [0xED] = 2, [0xF5] = 2, [0xE9] = 0 }
local function readText(a, max)
  local out, i, stop = {}, 0, max or 64
  while i < stop do
    local b = mem.u8(a + i)
    if b == 0xE7 or b == 0xEA or b == 0xEB or b == 0xFF then break end
    if b == 0xE8 then out[#out + 1] = " "; i = i + 1
    elseif SKIP[b] then i = i + 1 + SKIP[b]
    else out[#out + 1] = ch(b) or ""; i = i + 1 end
  end
  return (table.concat(out):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end
local function fromTable(base, id, max) return readText(base + mem.u16(base + 2 * id), max) end

local nameCache, descCache, itemCache = {}, {}, {}
local function chipName(id)
  local n = nameCache[id]
  if not n then n = id < 256 and fromTable(NAMES[1], id, 16) or fromTable(NAMES[2], id - 256, 16); nameCache[id] = n end
  return n
end
local function chipDesc(id)
  local d = descCache[id]
  if not d then d = id < 256 and fromTable(DESCS[1], id, 120) or fromTable(DESCS[2], id - 256, 120); descCache[id] = d end
  return d
end
local function itemName(id)
  local n = itemCache[id]
  if not n then n = fromTable(ITEMNAMES, id, 16); itemCache[id] = n end
  return n
end
local descData
local function itemDesc(id)
  if not descData then
    local ok, d = pcall(lz77, ITEMDESCS)
    descData = (ok and type(d) == "string") and d or ""
  end
  local d = descData
  if #d < 4 then return "" end
  local function u8(i) return d:byte(i + 1) or 0 end
  local p = u8(2 * id) | (u8(2 * id + 1) << 8)
  -- each entry starts with layout codes; the text follows the last F7 xx or EE 02 xx xx before it
  local st, i = p, p
  while i < p + 40 do
    local b = u8(i)
    if b == 0xE7 or b == 0xEA or b == 0xFF then break end
    if b == 0xF7 then st = i + 2 elseif b == 0xEE and u8(i + 1) == 0x02 then st = i + 4 end
    i = i + 1
  end
  local out = {}
  for j = st, st + 160 do
    local b = u8(j)
    if b == 0xE7 or b == 0xEA or b == 0xEB or b == 0xFF then break end
    if b == 0xE8 then out[#out + 1] = " " elseif b < 0x62 then out[#out + 1] = ch(b) or "" end
  end
  return (table.concat(out):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function letter(code) if code == 26 then return "*" end if code < 26 then return string.char(65 + code) end return "?" end

-- ---- chips -------------------------------------------------------------------------------------------------------
local function rec(id) return CHIPS + 32 * id end
local function icon(id)
  local t = mem.u32(rec(id) + 16)
  if t < 0x08000000 or t >= 0x0A000000 then return nil end
  local ok, img = pcall(gfx.decode, { tiles = t, palette = ICON_PAL, width = 16, height = 16 })
  return ok and img or nil
end
local function picture(id)
  local t, p = mem.u32(rec(id) + 20), mem.u32(rec(id) + 24)
  if t < 0x08000000 or t >= 0x0A000000 then return nil end
  local ok, img = pcall(gfx.decode, { tiles = t, palette = p, width = 64, height = 56 })
  return ok and img or nil
end
local function seen(id) return (mem.u8(SEEN + (id >> 3)) & (0x80 >> (id & 7))) ~= 0 end

local function chipInfo(id)
  local r = rec(id)
  local atk, e = mem.u16(r + 8), mem.u8(r + 2)
  return {
    id = id, name = chipName(id), atk = atk, atkText = (atk > 0 and atk < 1000) and tostring(atk) or "",
    elem = ELEMENTS[e] or "", elemColor = ELEMENT_COLOR[e] or "#292929", hasElem = (e > 0 and e < 5),
    mb = mem.u8(r + 6), stars = string.rep("*", math.min(mem.u8(r + 5) + 1, 5)), lib = mem.u16(r + 10), icon = icon(id),
  }
end

-- ---- pages -------------------------------------------------------------------------------------------------------
local function folderPage(ui, out)
  local f = tonumber(ui.folder) or 1
  if not FOLDERS[f] then f = 1 end
  local base = FOLDERS[f][1]
  local rows, mb = {}, 0
  local sel = tonumber(ui.slot) or 0
  for k = 0, 29 do
    local id, code = mem.u16(base + 4 * k), mem.u16(base + 4 * k + 2)
    if id > CHIP_MAX then id = 0 end
    local c = chipInfo(id)
    c.slot, c.code, c.on, c.odd = k, letter(code), (k == sel), (k % 2 == 1)
    mb = mb + c.mb
    rows[#rows + 1] = c
  end
  local s = rows[sel + 1] or rows[1]
  s.picture, s.desc = picture(s.id), chipDesc(s.id)
  out.folder, out.chip, out.folderName, out.folderMb = rows, s, FOLDERS[f][2], mb
  out.f1on, out.f2on, out.f3on = f == 1, f == 2, f == 3
end

local libOrder
local function libraryOrder()
  if libOrder then return libOrder end
  local t = {}
  for id = 1, CHIP_MAX do
    local n = mem.u16(rec(id) + 10)
    if n > 0 and n < 400 and chipName(id) ~= "" then t[#t + 1] = { id = id, n = n } end
  end
  table.sort(t, function(a, b) if a.n ~= b.n then return a.n < b.n end return a.id < b.id end)
  libOrder = t
  return t
end

local function libraryPage(ui, out)
  local want = tonumber(ui.lib)
  local rows, nSeen, sel = {}, 0, nil
  for k, e in ipairs(libraryOrder()) do
    local isSeen = seen(e.id)
    local row = { id = e.id, no = tostring(e.n), seen = isSeen, unseen = not isSeen, odd = (k % 2 == 0), count = "" }
    if isSeen then
      nSeen = nSeen + 1
      local c = chipInfo(e.id)
      row.name, row.icon, row.stars, row.hasIcon = c.name, c.icon, c.stars, c.icon ~= nil
      if want == e.id then sel = row end
    else
      row.name, row.stars, row.hasIcon = "?", "", false
    end
    row.on = (want == e.id)
    rows[#rows + 1] = row
  end
  if not sel then for _, r in ipairs(rows) do if r.seen then sel = r; r.on = true; break end end end
  out.library, out.libSeen, out.libTotal = rows, nSeen, #rows
  if sel then
    local c = chipInfo(sel.id)
    c.picture, c.desc, c.no = picture(sel.id), chipDesc(sel.id), sel.no
    out.lchip = c
  end
  out.hasLchip = sel ~= nil
end

local function megamanPage(ui, out)
  local s = mem.u8(STYLE)
  local typ, el = (s >> 3) & 7, s & 7
  out.style = itemName(128 + 5 * typ + el)
  if out.style == "" then out.style = "Normal" end
  out.styleElem = ELEMENTS[el] or ""
  out.styleColor = ELEMENT_COLOR[el] or "#292929"
  out.hpMem = mem.u8(ITEMCNT + 96)
  out.regUp = mem.u8(ITEMCNT + 98) + mem.u8(ITEMCNT + 99) + mem.u8(ITEMCNT + 100)
  out.subMax = mem.u8(ITEMCNT + 101)
  out.bugfrag = tostring(mem.u32(BUGFRAG))
end

local function itemsPage(ui, out)
  local want = tonumber(ui.item)
  local rows, sel = {}, nil
  for id = 0, 95 do
    if mem.u8(ITEMCNT + id) > 0 then
      local nm = itemName(id)
      if nm ~= "" and not nm:find("^ITEM") then
        local row = { id = id, name = nm, on = (want == id) }
        rows[#rows + 1] = row
        if want == id then sel = row end
      end
    end
  end
  local subs, cap = {}, mem.u8(ITEMCNT + 101)
  for _, id in ipairs(SUBCHIPS) do
    local c = mem.u8(ITEMCNT + id)
    if c > 0 then
      local row = { id = id, name = itemName(id), count = c .. "/" .. cap, on = (want == id) }
      subs[#subs + 1] = row
      if want == id then sel = row end
    end
  end
  if not sel and rows[1] then sel = rows[1]; rows[1].on = true end
  out.items, out.subchips, out.itemCount, out.hasSubs = rows, subs, #rows, #subs > 0
  local hp, hpMax = mem.u16(HP), mem.u16(HPMAX)
  local s = sel or {}
  local usable = (s.id == 112 or s.id == 113) and mem.u8(ITEMCNT + (s.id or 0)) > 0
  out.sel = { id = s.id or 0, name = s.name or "", count = s.count or "", desc = s.id and itemDesc(s.id) or "",
              canUse = usable and hp < hpMax, full = usable and hp >= hpMax }
end

local hdr
local function mailHeaders()
  if hdr then return hdr end
  hdr = {}
  local ok, data = pcall(lz77, MAILHDR)
  if not ok or type(data) ~= "string" or #data < 4 then return hdr end
  local function u8(i) return data:byte(i + 1) or 0 end
  local function u16(i) return u8(i) | (u8(i + 1) << 8) end
  local function field(k)
    local p, t = u16(2 * k), {}
    for j = 0, 40 do
      local b = u8(p + j)
      if b == 0xE7 or b == 0x60 or b >= 0xE0 then break end
      t[#t + 1] = ch(b) or ""
    end
    return (table.concat(t):gsub("%s+$", ""))
  end
  local n = u16(0) // 2
  for id = 0, n // 4 do
    if 4 * id + 2 < n then hdr[id] = { sender = field(4 * id), to = field(4 * id + 1), subject = field(4 * id + 2) } end
  end
  return hdr
end

local function mailPage(ui, out)
  local h = mailHeaders()
  local ids = {}
  for i = 0, 63 do
    local id = mem.u8(MAILORD + i)
    if id >= 0x80 then break end
    ids[#ids + 1] = id
  end
  local rows, want, sel = {}, tonumber(ui.mail), nil
  for k = #ids, 1, -1 do
    local m = h[ids[k]] or { sender = "?", to = "", subject = "" }
    local row = { id = ids[k], no = tostring(k), sender = m.sender, to = m.to, subject = m.subject,
                  odd = (#rows % 2 == 1), on = (want == ids[k]) }
    rows[#rows + 1] = row
    if row.on then sel = row end
  end
  if not sel and rows[1] then sel = rows[1]; rows[1].on = true end
  out.mails, out.mailCount, out.noMail = rows, #rows, #rows == 0
  out.mail = sel or { no = "", sender = "", to = "", subject = "" }
end

-- ---- alerts: a new mail or a newly seen chip (ignored on the first tick and after a load, when many change at once) ----
local lastMail, lastSeen, alert, alertTicks = nil, nil, nil, 0
local function seenCount()
  local n = 0
  for i = 0, 47 do
    local b = mem.u8(SEEN + i)
    while b > 0 do n = n + (b & 1); b = b >> 1 end
  end
  return n
end
local function watch()
  local nm = 0
  for i = 0, 63 do if mem.u8(MAILORD + i) >= 0x80 then break end nm = i + 1 end
  local ns = seenCount()
  if lastMail and nm > lastMail and nm - lastMail <= 2 then
    local m = mailHeaders()[mem.u8(MAILORD + nm - 1)]
    alert = { text = "New mail from " .. (m and m.sender or "?") .. ": " .. (m and m.subject or ""), page = "mail" }
    alertTicks = 24
  elseif lastSeen and ns > lastSeen and ns - lastSeen <= 2 then
    alert = { text = "New chip data in the Library!", page = "library" }
    alertTicks = 24
  end
  lastMail, lastSeen = nm, ns
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update ------------------------------------------------------------------------------------------------------
local function baseUpdate(ui)
  local hp, hpMax = mem.u16(HP), mem.u16(HPMAX)
  -- No save needed: the file's "ROCKMANEXE3" stamp is only written by the first save, but a new game already
  -- keeps live HP / Zenny / folders in the block (HP 0 / 0xFFFF before a game runs).
  if hpMax == 0 or hpMax > 3000 then lastMail, lastSeen = nil, nil; return { waiting = true, ready = false } end
  watch()
  local out = { waiting = false, ready = true }
  out.alertText = alert and alert.text or ""
  out.alertMail, out.alertLib = alert ~= nil and alert.page == "mail", alert ~= nil and alert.page == "library"
  out.hp, out.hpMax, out.hpPct = hp, hpMax, hp / hpMax
  out.zenny = tostring(mem.u32(ZENNY)) .. "z"
  local page = ui.page or "folder"
  if page == "folder" then folderPage(ui, out)
  elseif page == "library" then libraryPage(ui, out)
  elseif page == "megaman" then megamanPage(ui, out)
  elseif page == "mail" then mailPage(ui, out)
  elseif page == "items" then itemsPage(ui, out) end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then r["nav_" .. (ui.page or "folder")] = true end
  return r
end

-- ---- taps that change the game (memory-write; checked in the game's own SubChip screen, 2026-12-01) ----------------
actions = {}
-- use a MiniEnrg (50 HP) or FullEnrg (max HP) as the SubChip menu does: heal, then one fewer
function actions.useSub(id)
  id = tonumber(id)
  if id ~= 112 and id ~= 113 then return end
  local n, hp, hpMax = mem.u8(ITEMCNT + id), mem.u16(HP), mem.u16(HPMAX)
  if n < 1 or hp >= hpMax or hpMax == 0 or hpMax > 3000 then return end
  mem.write16(HP, id == 112 and math.min(hpMax, hp + 50) or hpMax)
  mem.write8(ITEMCNT + id, n - 1)
end

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  if CODE ~= "A3XE" and CODE ~= "A3XP" then
    return false, "This pack is made for Mega Man Battle Network 3 Blue (USA or Europe). This ROM is " .. tostring(game and game.code) .. "."
  end
  if readText(NAMES[1] + mem.u16(NAMES[1] + 2), 8) ~= "Cannon" or mem.u16(CHIPS + 32 + 8) ~= 40 then
    return false, "This copy of Battle Network 3 isn't one the pack was made for: it may be a translation or a romhack."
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

-- ---- MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (app 1.0.5) ---------------------
-- Found 2026-12-01 with the harness (NOTES.md "Map"). Battle Network keeps the whole area's BG tilemaps in EWRAM: a map
-- struct (u8 width, u8 height in tiles; +4 / +6 s16 camera tile, relative to the area's middle; +0xC u32 pointer to a
-- block whose header +4 / +8 / +0xC are the offsets of three u16 tilemaps, width x height each). The field reads them
-- into BG1-3 (tiles in VRAM at each BG's char base, BG palette RAM). The pack hands them to gfx.tilemap's `layers`,
-- shrunk to at most 512 px, only while the field is on screen (BG1-3 control registers as in the field), so the PET's
-- own screens never get drawn as a map. The camera follows Lan / MegaMan: the marker is the camera's middle.
local MAP_STRUCT = 0x0200C700
local MAP_LAYERS = { { 2, 2 }, { 3, 3 } }   -- { tilemap 1-3 in the block, BG it is drawn on }, bottom first
local MAP_FIELD = { [1] = 0x1D03, [2] = 0x3E02, [3] = 0x3F05 }   -- BG1-3 control registers in the field
local MAP_BOXW, MAP_BOXH = 500, 310                     -- the map window's inside, in CSS px
local mapLast = nil

local function rgbHex(c) return string.format("#%02x%02x%02x", (c & 31) << 3, ((c >> 5) & 31) << 3, ((c >> 10) & 31) << 3) end

local function mapPage(out)
  local s = MAP_STRUCT
  local w, h, blk = mem.u8(s), mem.u8(s + 1), mem.u32(s + 0xC)
  local ok = w >= 8 and h >= 8 and blk >= 0x02000000 and blk < 0x02040000
  local offs = {}
  if ok then
    for k = 1, 3 do offs[k] = mem.u32(blk + 4 * k) end
    ok = offs[2] - offs[1] == w * h * 2 and offs[3] - offs[2] == w * h * 2
  end
  local field = ok
  if ok then
    for _, l in ipairs(MAP_LAYERS) do
      if mem.u16(0x04000008 + 2 * l[2]) ~= MAP_FIELD[l[2]] then field = false end
    end
  end
  if field then
    -- the PET's own screens reuse the BGs: the field is up only when BG2's buffer in IWRAM (0x03001000, 32 x 32)
    -- holds a piece of the area's BG2 tilemap
    local layer = mem.read(blk + offs[2], w * h * 2)
    local seen = nil
    for row = 4, 28, 6 do
      local line = mem.read(0x03001000 + row * 64, 64)
      for col = 0, 48, 16 do
        local chunk = line:sub(col + 1, col + 16)
        local distinct = {}
        for i = 1, 16, 2 do distinct[chunk:sub(i, i + 1)] = true end
        local n = 0
        for _ in pairs(distinct) do n = n + 1 end
        if n >= 3 then
          local at = layer:find(chunk, 1, true)
          seen = (at ~= nil and at % 2 == 1)
          break
        end
      end
      if seen ~= nil then break end
    end
    if seen == false then field = false end
  end
  if field then
    local W, H = w * 8, h * 8
    local scale = math.max(1, math.ceil(math.max(W, H) / 512))
    local layers = {}
    for _, l in ipairs(MAP_LAYERS) do
      local cnt = mem.u16(0x04000008 + 2 * l[2])
      layers[#layers + 1] = { tiles = 0x06000000 + ((cnt >> 2) & 3) * 0x4000, map = blk + offs[l[1]], stride = w }
    end
    local okd, img = pcall(gfx.tilemap, { width = W, height = H, scale = scale, palette = 0x05000000, layers = layers })
    local k = math.min(MAP_BOXW / W, MAP_BOXH / H)
    local cx, cy = mem.s16(s + 4), mem.s16(s + 6)
    local px, py = (cx + w // 2) * 8, (cy + h // 2) * 8
    mapLast = {
      img = okd and img or nil, failed = not okd,
      boxW = string.format("%.1f", W * k), boxH = string.format("%.1f", H * k),
      backdrop = rgbHex(mem.u16(0x05000000)), smooth = scale > 1,
      meX = string.format("%.2f", px * 100 / W), meY = string.format("%.2f", py * 100 / H),
      vX = string.format("%.2f", (px - 120) * 100 / W), vY = string.format("%.2f", (py - 80) * 100 / H),
      vW = string.format("%.2f", 240 * 100 / W), vH = string.format("%.2f", 160 * 100 / H),
      size = w .. " x " .. h,
    }
  end
  local m = mapLast
  out.map = m or {}
  out.hasMap = m ~= nil and m.img ~= nil
  out.mapFailed = m ~= nil and m.failed
  out.noMap = m == nil
  out.mapPaused = m ~= nil and not field   -- the PET / a battle is on screen: the last map stays
end

do
  local realUpdate = update
  function update(ui)
    local out = realUpdate(ui)
    if type(out) == "table" and out.ready and ui and ui.page == "map" then
      local okm, err = pcall(mapPage, out)
      if not okm and log then log("map: " .. tostring(err)) end
    end
    return out
  end
end
