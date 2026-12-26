-- Mega Man Battle Network 3 Blue (A3XE, A3XP) and White (A6BE, A6BP) companion: same RAM, tables per version: the PET's Chip Folder, Library, MegaMan, E-mail and Key Items.
-- Addresses found with a headless mGBA run on the ROM and the player's save (2026-12-01); NOTES.md says how each was
-- proven. The save block sits 1:1 in EWRAM from 0x02000000.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
local MAGIC     = 0x02001E00   -- (stamp only after a first save) "ROCKMANEXE3 20021002" once a file is loaded
local SEEN      = 0x02000330   -- Library: one bit per chip id, MSB first (0x80 = id 0)
local FOLDERS   = { { 0x02001410, "Fldr1" }, { 0x02001500, "Fldr2" }, { 0x02001488, "Extra" } }   -- 30 x (u16 id, u16 code)
local STYLE     = 0x02001881   -- type << 3 | element (0x13 = AquaCust)
local HP, HPMAX = 0x020018A0, 0x020018A2
local ZENNY     = 0x020018F4   -- u32
local BUGFRAG   = 0x020018F8   -- u32
local ITEMCNT   = 0x020019C0   -- u8 count per item id: key items 0-95, HPMemory 96, SubMem 101 (= subchip limit), subchips 112-117
local MAILORD   = 0x020051A0   -- received mail ids, oldest first, 0x80 = empty
-- the game numbers the folders in address order: Fldr1 = 0, the third (borrowed) folder = 1, Fldr2 = 2
-- (FOLDERS above is in the order of the game's Folder screen). The third one can be used, not edited.
local GAMESLOT  = { 0, 2, 1 }
local EQUIPPED  = 0x02001882   -- game slot of the equipped folder
local REGMEM    = 0x02001897   -- Regular memory in MB
local REGCUR    = 0x0200189C   -- REG position of the equipped folder (0xFF none)
local REGOF     = 0x0200189D   -- REG position per folder, + game slot
local BUSTER    = 0x02005778   -- Attack, Speed, Charge: 0 = LV1 (rebuilt by the game: read only)
local NCPARTS   = 0x02001300   -- 25 x 8 bytes: +0 program id * 4 + variant
local NCGRID    = 0x02001D90   -- 5 x 5, row by row: part record + 1, 0 = empty

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local CODE      = mem.read(0x080000AC, 4)
local CHIPS     = 0x08011514   -- 32 bytes per chip: +2 element, +5 rarity (0-4), +6 MB, +8 u16 attack, +10 u16 Library No.,
                               -- +16 icon, +20 picture (64x56), +24 its palette (same address in both versions)
-- chip names / descriptions: ids 0-255 and 256+, u16 offsets from the table, 0xE7 ends. ITEMNAMES: key items,
-- subchips and styles. ITEMDESCS (LZ77): the Key Item / SubChip screens' texts. MAILHDR (LZ77): per mail id four
-- fields: from, to, subject, next sender. ICON_PAL: the chip icons' palette (BG bank 7 on the Folder screen).
local BLUE = { NAMES = { 0x087043EC, 0x08704E14 }, DESCS = { 0x087052F4, 0x08707660 }, ITEMNAMES = 0x08711CAC,
               ITEMDESCS = 0x08712318, MAILHDR = 0x087E8BAC, ICON_PAL = 0x086A65D4, NCPNAMES = 0x087EB00D }
local WHITE = { NAMES = { 0x08704A00, 0x08705428 }, DESCS = { 0x08705908, 0x08707C74 }, ITEMNAMES = 0x087122C0,
                ITEMDESCS = 0x0871292C, MAILHDR = 0x087E8FBC, ICON_PAL = 0x086A64C8, NCPNAMES = 0x087EB41D }
local ROMS = { A3XE = BLUE, A3XP = BLUE, A6BE = WHITE, A6BP = WHITE }
local R = ROMS[CODE] or BLUE
local NAMES, DESCS, ITEMNAMES, ITEMDESCS, MAILHDR, ICON_PAL = R.NAMES, R.DESCS, R.ITEMNAMES, R.ITEMDESCS, R.MAILHDR, R.ICON_PAL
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
local function chipId(base, k)
  local id = mem.u16(base + 4 * k)
  if id > CHIP_MAX then id = 0 end
  return id
end
-- a folder the player has: every one of its 30 places holds a chip
local function fullFolder(f)
  for k = 0, 29 do if chipId(FOLDERS[f][1], k) == 0 then return false end end
  return true
end
-- Regular chip: a Standard chip (Library No. 1-200) that fits the Regular memory
local function regOk(id)
  local lib = mem.u16(rec(id) + 10)
  return id > 0 and lib >= 1 and lib <= 200 and mem.u8(rec(id) + 6) <= mem.u8(REGMEM)
end
local function canEdit(f) return f == 1 or f == 2 end   -- the third folder is borrowed: use it, don't edit it

local function folderPage(ui, out)
  local eq = mem.u8(EQUIPPED)
  local has = { true, fullFolder(2), chipId(FOLDERS[3][1], 0) > 0 }
  local f = tonumber(ui.folder)
  if not f then f = 1; for i = 1, 3 do if GAMESLOT[i] == eq then f = i end end end
  if not FOLDERS[f] or not has[f] then f = 1 end
  local base = FOLDERS[f][1]
  local reg = mem.u8(REGOF + GAMESLOT[f])
  local rows, mb, n = {}, 0, 0
  local sel = tonumber(ui.slot) or 0
  for k = 0, 29 do
    local id, code = chipId(base, k), mem.u16(base + 4 * k + 2)
    local c = chipInfo(id)
    c.slot, c.code, c.on, c.odd = k, letter(code), (k == sel), (k % 2 == 1)
    c.reg = (k == reg and id > 0)
    mb = mb + c.mb
    if id > 0 then n = n + 1 end
    rows[#rows + 1] = c
  end
  local s = rows[sel + 1] or rows[1]
  s.picture, s.desc = picture(s.id), chipDesc(s.id)
  out.folder, out.chip, out.folderName, out.folderMb, out.folderCount = rows, s, FOLDERS[f][2], mb, n
  out.fno = f
  out.f1on, out.f2on, out.f3on = f == 1, f == 2, f == 3
  out.f1eq, out.f2eq, out.f3eq = eq == GAMESLOT[1], eq == GAMESLOT[2], eq == GAMESLOT[3]
  out.hasF2, out.hasF3 = has[2], has[3]
  out.regMem = mem.u8(REGMEM)
  out.canEquip = eq ~= GAMESLOT[f] and fullFolder(f)
  out.isEquipped = eq == GAMESLOT[f]
  out.canReg = canEdit(f) and not s.reg and regOk(s.id)
  out.isReg = s.reg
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

-- the game's four Library tabs, by Library No.
local LIBTABS = { { 1, 200 }, { 201, 285 }, { 286, 307 }, { 308, 399 } }

local function libraryPage(ui, out)
  local want = tonumber(ui.lib)
  local tab = tonumber(ui.libTab) or 1
  if not LIBTABS[tab] then tab = 1 end
  for i = 1, 4 do out["lt" .. i] = (i == tab) end
  local rows, nSeen, sel = {}, 0, nil
  local list = {}
  for _, e in ipairs(libraryOrder()) do
    if e.n >= LIBTABS[tab][1] and e.n <= LIBTABS[tab][2] then list[#list + 1] = e end
  end
  for k, e in ipairs(list) do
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
  out.hasLchip, out.noLchip = sel ~= nil, sel == nil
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
  out.atkLv, out.spdLv, out.chgLv = mem.u8(BUSTER) + 1, mem.u8(BUSTER + 1) + 1, mem.u8(BUSTER + 2) + 1
  out.regMem = mem.u8(REGMEM)
end

-- Navi Cust: the 5 x 5 memory map and the programs on it. The game's colour table isn't mapped, so each program gets
-- its own colour here (the screen says so).
local NCCOLORS = { "#e07000", "#e58fc0", "#e6d800", "#d9d9d9", "#3994ef", "#31a521", "#d64545", "#9a6ae0" }
local ncNames
local function ncName(id)
  if not ncNames then
    ncNames = {}
    local a = R.NCPNAMES
    for i = 1, 63 do
      local len = 0
      while len < 16 and mem.u8(a + len) ~= 0xE7 do len = len + 1 end
      if len >= 16 then break end
      ncNames[i] = readText(a, len + 1)
      a = a + len + 1
    end
  end
  return ncNames[id] or "?"
end

local function navicustPage(ui, out)
  local grid, used, onLine = {}, {}, {}
  for i = 0, 24 do
    local v = mem.u8(NCGRID + i)
    if v > 25 then v = 0 end
    grid[i] = v
    if v > 0 then
      used[v] = (used[v] or 0) + 1
      if i >= 10 and i <= 14 then onLine[v] = true end
    end
  end
  local parts, want, sel = {}, tonumber(ui.ncp), nil
  for k = 1, 25 do
    local b = mem.u8(NCPARTS + 8 * (k - 1))
    if used[k] and b >= 4 then
      local p = { n = k, name = ncName(b >> 2), color = NCCOLORS[(k - 1) % #NCCOLORS + 1], blocks = used[k],
                  line = onLine[k] and "On the command line" or "Off the command line", on = (want == k) }
      parts[#parts + 1] = p
      if p.on then sel = p end
    end
  end
  if not sel and parts[1] then sel = parts[1]; sel.on = true end
  local cells = {}
  for i = 0, 24 do
    local v, color = grid[i], "#27435c"
    if v > 0 then color = NCCOLORS[(v - 1) % #NCCOLORS + 1] end
    cells[#cells + 1] = { n = v, color = color, on = sel ~= nil and v == sel.n }
  end
  out.cells, out.parts, out.ncCount = cells, parts, #parts
  out.hasPart, out.noPart = sel ~= nil, sel == nil
  out.part = sel or { name = "", blocks = 0, line = "", color = "#27435c" }
end

local function itemsPage(ui, out)
  local want = tonumber(ui.item)
  local tab = ui.itemTab == "key" and "key" or "sub"
  local rows, sel = {}, nil
  local keys, subs, cap = {}, {}, mem.u8(ITEMCNT + 101)
  for id = 0, 95 do
    if mem.u8(ITEMCNT + id) > 0 then
      local nm = itemName(id)
      if nm ~= "" and not nm:find("^ITEM") then keys[#keys + 1] = { id = id, name = nm, count = "", big = "" } end
    end
  end
  for _, id in ipairs(SUBCHIPS) do
    local c = mem.u8(ITEMCNT + id)
    if c > 0 then subs[#subs + 1] = { id = id, name = itemName(id), count = "x" .. c, big = c .. " / " .. cap } end
  end
  rows = tab == "key" and keys or subs
  for _, r in ipairs(rows) do r.on = (want == r.id); if r.on then sel = r end end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.items, out.noItems = rows, #rows == 0
  out.subTab, out.keyTab = tab == "sub", tab == "key"
  out.subMax, out.keyCount = cap, #keys
  out.noText = tab == "sub" and "No SubChips yet." or "No key items yet."
  local hp, hpMax = mem.u16(HP), mem.u16(HPMAX)
  local s = sel or {}
  local usable = (s.id == 112 or s.id == 113) and mem.u8(ITEMCNT + (s.id or 0)) > 0
  out.hasSel = sel ~= nil
  out.sel = { id = s.id or 0, name = s.name or "", big = s.big or "", desc = s.id and itemDesc(s.id) or "",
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
local function morePage(ui, out)
  megamanPage(ui, out)
  navicustPage(ui, out)
end

local TABOF = { navicust = "megaman", map = "more" }

local function baseUpdate(ui)
  local hp, hpMax = mem.u16(HP), mem.u16(HPMAX)
  -- No save needed: the file's "ROCKMANEXE3" stamp is only written by the first save, but a new game already
  -- keeps live HP / Zenny / folders in the block (HP 0 / 0xFFFF before a game runs).
  if hpMax == 0 or hpMax > 3000 then lastMail, lastSeen = nil, nil; return { waiting = true, ready = false } end
  watch()
  local out = { waiting = false, ready = true }
  out.alertsOff = ui.alerts == "off"
  out.alertsLabel = out.alertsOff and "OFF" or "ON"
  out.alertsNext = out.alertsOff and "on" or "off"
  if out.alertsOff then alert, alertTicks = nil, 0 end
  out.alertText = alert and alert.text or ""
  out.alertMail, out.alertLib = alert ~= nil and alert.page == "mail", alert ~= nil and alert.page == "library"
  out.hp, out.hpMax, out.hpPct = hp, hpMax, hp / hpMax
  out.zenny = tostring(mem.u32(ZENNY)) .. "z"
  local page = ui.page or "folder"
  if page == "folder" then folderPage(ui, out)
  elseif page == "library" then libraryPage(ui, out)
  elseif page == "megaman" then megamanPage(ui, out)
  elseif page == "mail" then mailPage(ui, out)
  elseif page == "items" then itemsPage(ui, out)
  elseif page == "navicust" then navicustPage(ui, out)
  elseif page == "more" then morePage(ui, out) end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r and r.ready then
    local page = ui.page or "folder"
    r["nav_" .. (TABOF[page] or page)] = true
  end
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

-- equip a folder: the slot, and that folder's Regular chip as the current one (as the game's Folder menu does)
function actions.equipFolder(f)
  f = tonumber(f)
  if not f or not FOLDERS[f] or not fullFolder(f) then return end
  local hpMax = mem.u16(HPMAX)
  if hpMax == 0 or hpMax > 3000 then return end
  mem.write8(EQUIPPED, GAMESLOT[f])
  mem.write8(REGCUR, mem.u8(REGOF + GAMESLOT[f]))
end
-- make the chip at place k (0-29) the folder's Regular chip
function actions.setReg(f, k)
  f, k = tonumber(f), tonumber(k)
  if not f or not k or not canEdit(f) or k < 0 or k > 29 or k % 1 ~= 0 then return end
  local hpMax = mem.u16(HPMAX)
  if hpMax == 0 or hpMax > 3000 or not regOk(chipId(FOLDERS[f][1], k)) then return end
  mem.write8(REGOF + GAMESLOT[f], k)
  if mem.u8(EQUIPPED) == GAMESLOT[f] then mem.write8(REGCUR, k) end
end

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  if not ROMS[CODE] then
    return false, "This pack is made for Mega Man Battle Network 3 Blue or White (USA or Europe). This ROM is " .. tostring(game and game.code) .. "."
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
    if type(out) == "table" and out.ready and ui and (ui.page == "map" or ui.page == "more") then
      local okm, err = pcall(mapPage, out)
      if not okm and log then log("map: " .. tostring(err)) end
    end
    return out
  end
end
