-- Mega Man Battle Network 2 (Europe AM2P, USA AE2E) companion: the PET's Folder, Library, MegaMan, Mail and Key Items.
-- Addresses found with a headless mGBA run on the ROM and the player's save (2026-12-01); NOTES.md says how each
-- one was proven. The save block sits 1:1 in EWRAM from 0x02000000.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local MAGIC     = 0x02001198   -- (stamp only after a first save) "ROCKMANEXE2 20011016" once a file is loaded
local SEEN      = 0x02000060   -- Library: one bit per chip id, MSB first (0x80 = id 0)
local FOLDERS   = 0x02000AB0   -- two folders, 30 x (u16 chip id, u16 code); code 0 = A ... 25 = Z, 26 = *
local FOLDER_SZ = 120
local EQUIPPED  = 0x02000DC2   -- 0 = Folder 1, 1 = Folder 2 (the E mark)
local STYLE     = 0x02000DC1   -- (version - 1) << 6 | type << 3 | element
local POWER     = 0x02000DD4   -- ATTACK, RAPID, CHARGE for the current style, 0-based (the pips minus one)
local HP, HPMAX = 0x02000DE0, 0x02000DE2   -- live HP, what the PET menu shows (2026-12-01: writing here changed it)
local HP_SAVE   = 0x02001130               -- the copy the save file keeps; kept equal when the pack heals
local ZENNY     = 0x02000E34   -- u32
local ITEMCNT   = 0x02000E80   -- u8 count per item id: key items 0-91, subchips 112-117, styles 128-153 (= version)
local SUBMAX    = 0x02000EE5   -- the subchip limit (SubMem raises it)
local PACK      = 0x020011B0   -- 18 bytes per chip id: six code counts, then six u16 the pack doesn't need
local PACK_N    = 271
local MAILORD   = 0x02003980   -- received mail ids, oldest first, 0x80 = empty

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local CODE      = mem.read(0x080000AC, 4)
-- USA (AE2E): RAM and every table are the same as Europe's except the chip records, 12 bytes earlier (2026-12-01)
local CHIPS     = (CODE == "AE2E") and 0x0800E454 or 0x0800E460   -- 32 bytes per chip: +2 element, +5 rarity (0-4), +6 MB, +7 bit 0x40 Navi chip,
                               -- +8 u16 attack, +10 u16 Library number, +16 icon, +20 picture (64x56), +24 its palette
local NAMES     = { 0x08728570, 0x08728FC4 }   -- chip names, ids 0-255 and 256+: u16 offsets from the table, 0xE7 ends
local DESCS     = { 0x0872942C, 0x0872B8F4 }   -- chip descriptions, same shape
local ITEMNAMES = 0x08733874                    -- key items, subchips and styles
local ITEMDESCS = 0x08733D68
local MAILHDR   = 0x087D8D90                    -- LZ77: u16 offsets, then "Sender    Subject" per mail id
local ICON_PAL  = 0x086C0CE8                    -- the chip icons' palette

local ELEMENTS = { [0] = "", "Elec", "Heat", "Aqua", "Wood" }
local ELEMENT_COLOR = { [0] = "#292929", "#e7c600", "#ef5a21", "#3994ef", "#31a521" }
local STYLE_TYPES = { [0] = "Normal", "Guts", "Custom", "Team", "Shield", "Hub" }
local SUBCHIPS = { 112, 113, 114, 115, 116, 117 }

-- ---- text: space 00, digits 01-0A, a 0B .. z 24, A 25 .. Z 3E ---------------------------------------------------
local PUNCT = { [0x3F] = "V2", [0x40] = "V3", [0x41] = "-", [0x45] = "?", [0x46] = "+", [0x4A] = "!", [0x4E] = ",",
                [0x50] = ".", [0x53] = "'", [0x54] = "\"", [0x4D] = "&", [0x42] = "x" }

local function ch(b)
  if b == 0 then return " " end
  if b >= 1 and b <= 10 then return tostring(b - 1) end
  if b >= 0x0B and b <= 0x24 then return string.char(97 + b - 0x0B) end
  if b >= 0x25 and b <= 0x3E then return string.char(65 + b - 0x25) end
  return PUNCT[b]
end

-- a string of the ROM's text; at most `max` bytes; controls are skipped, 0xE8 is a line break
local SKIP = { [0xEC] = 2, [0xF1] = 1, [0xF2] = 1, [0xED] = 2, [0xF5] = 2, [0xE9] = 0 }
local function readText(a, max, sep)
  local out = {}
  local i, stop = 0, max or 64
  while i < stop do
    local b = mem.u8(a + i)
    if b == 0xE7 or b == 0xEA or b == 0xEB or b == 0xFF then break end
    if b == 0xE8 then out[#out + 1] = sep or " "; i = i + 1
    elseif SKIP[b] then i = i + 1 + SKIP[b]
    else out[#out + 1] = ch(b) or ""; i = i + 1 end
  end
  return (table.concat(out):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function fromTable(base, id, max, sep)
  return readText(base + mem.u16(base + 2 * id), max, sep)
end

local nameCache, descCache, itemCache = {}, {}, {}
local function chipName(id)
  local n = nameCache[id]
  if not n then
    n = id < 256 and fromTable(NAMES[1], id, 16) or fromTable(NAMES[2], id - 256, 16)
    nameCache[id] = n
  end
  return n
end
local function chipDesc(id)
  local d = descCache[id]
  if not d then
    d = id < 256 and fromTable(DESCS[1], id, 120) or fromTable(DESCS[2], id - 256, 120)
    descCache[id] = d
  end
  return d
end
local function itemName(id)
  local n = itemCache[id]
  if not n then n = fromTable(ITEMNAMES, id, 16); itemCache[id] = n end
  return n
end
local itemDescCache = {}
local function itemDesc(id)
  local d = itemDescCache[id]
  if not d then d = fromTable(ITEMDESCS, id, 160); itemDescCache[id] = d end
  return d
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
local function packCount(id)
  if id < 0 or id >= PACK_N then return 0 end
  local s = 0
  for k = 0, 5 do local v = mem.u8(PACK + 18 * id + k) if v ~= 0xFF then s = s + v end end
  return s
end

local function chipInfo(id)
  local r = rec(id)
  local atk = mem.u16(r + 8)
  local e = mem.u8(r + 2)
  local stars = mem.u8(r + 5) + 1
  return {
    id = id, name = chipName(id), atk = atk, atkText = (atk > 0 and atk < 1000) and tostring(atk) or "",
    elem = ELEMENTS[e] or "", elemColor = ELEMENT_COLOR[e] or "#292929", hasElem = e > 0,
    mb = mem.u8(r + 6), stars = string.rep("*", math.min(stars, 5)), lib = mem.u16(r + 10),
    navi = (mem.u8(r + 7) & 0x40) ~= 0, icon = icon(id),
  }
end

-- ---- pages -------------------------------------------------------------------------------------------------------
local function folderPage(ui, out)
  local eq = mem.u8(EQUIPPED)
  local f = tonumber(ui.folder) or eq
  if f ~= 0 and f ~= 1 then f = 0 end
  local base = FOLDERS + f * FOLDER_SZ
  local rows, mb = {}, 0
  local sel = tonumber(ui.slot) or 0
  for k = 0, 29 do
    local id, code = mem.u16(base + 4 * k), mem.u16(base + 4 * k + 2)
    local c = chipInfo(id)
    c.slot, c.code, c.on, c.odd = k, letter(code), (k == sel), (k % 2 == 1)
    mb = mb + c.mb
    rows[#rows + 1] = c
  end
  local s = rows[sel + 1] or rows[1]
  s.picture = picture(s.id)
  s.desc = chipDesc(s.id)
  s.packN = packCount(s.id)
  out.folder, out.chip = rows, s
  out.folderNo = f + 1
  out.folderEq = (f == eq)
  out.f1on, out.f2on = (f == 0), (f == 1)
  out.f1eq, out.f2eq = (eq == 0), (eq == 1)
  out.folderMb = mb
end

local libOrder
local function libraryOrder()
  if libOrder then return libOrder end
  local t = {}
  for id = 1, PACK_N - 1 do
    local n = mem.u16(rec(id) + 10)
    if n > 0 and n < 400 then t[#t + 1] = { id = id, n = n } end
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
    local row = { id = e.id, no = tostring(e.n), seen = isSeen, unseen = not isSeen, odd = (k % 2 == 0) }
    if isSeen then
      nSeen = nSeen + 1
      local c = chipInfo(e.id)
      row.name, row.icon, row.stars, row.hasIcon = c.name, c.icon, c.stars, c.icon ~= nil
      local n = packCount(e.id)
      row.count = n > 0 and ("x" .. n) or ""
      if want == e.id then sel = row end
    else
      row.name, row.stars, row.count, row.hasIcon = "?", "", "", false
    end
    row.on = (want == e.id)
    rows[#rows + 1] = row
  end
  if not sel then
    for _, r in ipairs(rows) do if r.seen then sel = r; r.on = true; break end end
  end
  -- the game counts the 260 standard chips ("261/260" once a secret one is seen too); count seen ones up to No. 260
  local std = 0
  for _, r in ipairs(rows) do if r.seen and tonumber(r.no) <= 260 then std = std + 1 end end
  out.library, out.libSeen, out.libTotal = rows, std, 260
  if sel then
    local c = chipInfo(sel.id)
    c.picture, c.desc, c.packN, c.no = picture(sel.id), chipDesc(sel.id), packCount(sel.id), sel.no
    out.lchip = c
  end
  out.hasLchip = sel ~= nil
end

local function megamanPage(ui, out)
  local s = mem.u8(STYLE)
  local ver, typ, el = (s >> 6) + 1, (s >> 3) & 7, s & 7
  local nameId = 128 + 5 * typ + el
  out.style = itemName(nameId)
  out.styleV = typ > 0 and typ < 5 and ("V" .. ver) or ""
  out.styleElem = ELEMENTS[el] or ""
  out.styleColor = ELEMENT_COLOR[el] or "#292929"
  local stats = {}
  for i, label in ipairs({ "ATTACK", "RAPID", "CHARGE" }) do
    local v = math.min(mem.u8(POWER + i - 1) + 1, 10)
    local pips = {}
    for p = 1, 10 do pips[#pips + 1] = { on = p <= v } end
    stats[#stats + 1] = { label = label, value = v, pips = pips }
  end
  out.power = stats
  -- styles the player has learned (item counts 128-153 hold their version)
  local styles = {}
  for id = 128, 153 do
    local v = mem.u8(ITEMCNT + id)
    if v > 0 and v < 5 then
      local n = itemName(id)
      local dup = false
      for _, x in ipairs(styles) do if x.name == n then dup = true end end
      if not dup then styles[#styles + 1] = { name = n, v = (id == 128 or id == 153) and "" or ("V" .. v), on = (id == nameId) } end
    end
  end
  out.styles = styles
  local chips = 0
  for id = 0, PACK_N - 1 do chips = chips + packCount(id) end
  out.packTotal = chips
end

local function itemsPage(ui, out)
  local want = tonumber(ui.item)
  local rows, sel = {}, nil
  for id = 0, 91 do
    local c = mem.u8(ITEMCNT + id)
    if c > 0 then
      local nm = itemName(id)
      if nm ~= "" then
        local row = { id = id, name = nm, on = (want == id), odd = (#rows % 2 == 1) }
        rows[#rows + 1] = row
        if want == id then sel = row end
      end
    end
  end
  local subs, cap = {}, mem.u8(SUBMAX)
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
  out.sel = { id = s.id or 0, name = s.name or "", desc = s.id and itemDesc(s.id) or "", count = s.count or "",
              canUse = usable and hp < hpMax, full = usable and hp >= hpMax }
end

local hdr
local function mailHeaders()
  if hdr then return hdr end
  local ok, data = pcall(lz77, MAILHDR)
  hdr = {}
  if not ok or type(data) ~= "string" or #data < 4 then return hdr end
  local function u8(i) return data:byte(i + 1) or 0 end
  local function u16(i) return u8(i) | (u8(i + 1) << 8) end
  local n = u16(0) // 2
  for id = 0, n - 1 do
    local p, t = u16(2 * id), {}
    for k = 0, 40 do
      local b = u8(p + k)
      if b == 0xE7 or b >= 0xE0 then break end
      t[#t + 1] = ch(b) or ""
    end
    local s = table.concat(t)
    hdr[id] = { sender = (s:sub(1, 10):gsub("%s+$", "")), subject = (s:sub(11):gsub("^%s+", "")) }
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
  for k = #ids, 1, -1 do   -- newest first, as the game lists them
    local m = h[ids[k]] or { sender = "?", subject = "" }
    local row = { id = ids[k], no = tostring(k), sender = m.sender, subject = m.subject, odd = (#rows % 2 == 1), on = (want == ids[k]) }
    rows[#rows + 1] = row
    if row.on then sel = row end
  end
  if not sel and rows[1] then sel = rows[1]; rows[1].on = true end
  out.mails, out.mailCount, out.noMail = rows, #rows, #rows == 0
  out.mail = sel or { no = "", sender = "", subject = "" }
end

-- ---- alerts: a new mail or newly seen chip data (ignored on the first tick and when many change at once) ---------
local lastMail, lastSeen, alert, alertTicks = nil, nil, nil, 0
local function seenCount()
  local n = 0
  for i = 0, 33 do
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
  -- No save needed: the file's "ROCKMANEXE2" stamp is only written by the first save, but a new game already
  -- keeps live HP / Zenny / folders in the block (HP 0 / 0xFFFF before a game runs).
  if hpMax == 0 or hpMax > 2000 then lastMail, lastSeen = nil, nil; return { waiting = true, ready = false } end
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

-- ---- taps that change the game (memory-write; replayed in the harness, 2026-12-01) ------------------------------
actions = {}
-- use a MiniEnrg (50 HP) or FullEnrg (max HP) as the Subchips menu does: heal, then one fewer
function actions.useSub(id)
  id = tonumber(id)
  if id ~= 112 and id ~= 113 then return end
  local n, hp, hpMax = mem.u8(ITEMCNT + id), mem.u16(HP), mem.u16(HPMAX)
  if n < 1 or hp >= hpMax or hpMax == 0 or hpMax > 2000 then return end
  local new = id == 112 and math.min(hpMax, hp + 50) or hpMax
  mem.write16(HP, new)
  mem.write16(HP_SAVE, new)
  mem.write8(ITEMCNT + id, n - 1)
end

-- ---- probe: the Europe release this pack was mapped on --------------------------------------------------------
function probe()
  local code = mem.read(0x080000AC, 4)
  if code ~= "AM2P" and code ~= "AE2E" then
    return false, "This pack is made for Mega Man Battle Network 2 (USA or Europe). This ROM is " .. tostring(game and game.code) .. "."
  end
  -- "Cannon" is chip name 1 and its record's attack is 40
  if readText(NAMES[1] + mem.u16(NAMES[1] + 2), 8) ~= "Cannon" or mem.u16(CHIPS + 32 + 8) ~= 40 then
    return false, "This copy of Battle Network 2 isn't one the pack was made for: it may be a translation or a romhack."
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
local MAP_STRUCT = 0x0200C1F0
local MAP_LAYERS = { { 1, 1 }, { 2, 2 }, { 3, 3 } }   -- { tilemap 1-3 in the block, BG it is drawn on }, bottom first
local MAP_FIELD = { [1] = 0x1D03, [2] = 0x3E02, [3] = 0x3F05 }   -- BG1-3 control registers in the field
local MAP_BOXW, MAP_BOXH = 500, 310                     -- the map window's inside, in CSS px
local mapLast = nil
local backdropMemo = {}   -- area key -> true when tilemap 1 is only the net's full-screen backdrop pattern

-- The net's BG1 tilemap is a full-fill stripe pattern (every cell set, a handful of tile ids) that the game shows only
-- behind the area; shrunk into the map it would paint a grey block. Real-world areas use BG1 for the floor and the room's
-- shell (cells left empty), so they keep it. Decided once per area (the struct's ROM pointer + size), not every tick.
local function backdropOnly(s, blk, off, w, h)
  local key = string.format("%x:%x:%d:%d", mem.u32(s + 8), blk, w, h)
  local v = backdropMemo[key]
  if v ~= nil then return v end
  local t = mem.read(blk + off, w * h * 2)
  local full, at, n = true, 1, 0
  while true do
    at = t:find("\0\0", at, true)
    if not at then break end
    if at % 2 == 1 then full = false break end   -- an empty cell
    at = at + 1
    n = n + 1
    if n > 64 then full = false break end        -- many misaligned hits: a sparse map
  end
  local distinct, count = {}, 0
  if full then
    local step = math.max(1, (w * h) // 400)
    for i = 0, w * h - 1, step do
      local c = t:sub(2 * i + 1, 2 * i + 2)
      if not distinct[c] then distinct[c] = true count = count + 1 end
    end
  end
  v = full and count <= 16
  backdropMemo[key] = v
  return v
end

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
      if not (l[1] == 1 and backdropOnly(s, blk, offs[1], w, h)) then
        local cnt = mem.u16(0x04000008 + 2 * l[2])
        layers[#layers + 1] = { tiles = 0x06000000 + ((cnt >> 2) & 3) * 0x4000, map = blk + offs[l[1]], stride = w }
      end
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
