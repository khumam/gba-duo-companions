-- Mega Man Battle Network 4 Red Sun (B4WE USA, B4WP Europe) and Blue Moon (B4BE USA, B4BP Europe) companion: the
-- PET's Chip Folder and pack, Library, MegaMan (with Navi Cust and Delete Time), E-mail, SubChips and Key Items.
-- Addresses found with headless mGBA runs on the ROMs: the player's save is a Blue Moon one, Red Sun used a converted
-- copy of it. RAM is the same in both versions; NOTES.md says how each address was proven.

-- ---- RAM ---------------------------------------------------------------------------------------------------------
-- The save data moves around EWRAM: the game keeps pointers to its parts at TOOLKIT + 0x40.. Read them every time.
local TOOLKIT   = 0x02009E70
local MAILORD   = 0x02006EC0   -- received mail ids, oldest first, 0x80 = end
local MYTIME    = 0x02007230   -- u16 per navi: your delete time in frames, 0xFFFF none
local VERTIME   = 0x02001610   -- u16 per navi: the record in the "RS RECORD" / "BM RECORD" column

-- ---- ROM ---------------------------------------------------------------------------------------------------------
local CODE = mem.read(0x080000AC, 4)
local USA = {
  CHIPS = 0x080197EC, ICON_PAL = 0x086FA36C, NAMES = { 0x087481D8, 0x08748C14 }, DESCS = { 0x0874CBE0, 0x0874F03C },
  ITEMNAMES = 0x087571A0, SUBDESCS = 0x086DEFFC, KEYDESCS = 0x086E601C, KEYORDER = 0x08032CDC,
  MAILHDR = 0x086E42B8, MAILBODY = 0x086E4570, NCNAMES = 0x086E7FC8, NCDESCS = 0x086E81A4, NCCOLOR = 0x0804563F,
  PLACES = 0x086E8770, PLACEREAL = 0x0802DEF4, PLACENET = 0x0802DF00, ENEMIES = 0x0874A780,
  CHARGEKIND = 0x0803433C, CHARGETEXT = 0x08034358, TIERS = 0x080194F0, NAVIATK = 0x08018B48,
}
local EUR = {
  CHIPS = 0x080197E4, ICON_PAL = 0x086FA34C, NAMES = { 0x087481B8, 0x08748BF4 }, DESCS = { 0x0874CBC0, 0x0874F01C },
  ITEMNAMES = 0x08757180, SUBDESCS = 0x086DEFFC, KEYDESCS = 0x086E5FFC, KEYORDER = 0x08032CE4,
  MAILHDR = 0x086E4298, MAILBODY = 0x086E4550, NCNAMES = 0x086E7FA8, NCDESCS = 0x086E8184, NCCOLOR = 0x08045647,
  PLACES = 0x086E8750, PLACEREAL = 0x0802DEFC, PLACENET = 0x0802DF08, ENEMIES = 0x0874A760,
  CHARGEKIND = 0x08034344, CHARGETEXT = 0x08034360, TIERS = 0x080194E8, NAVIATK = 0x08018B40,
}
-- Blue Moon: the same tables, moved
local BMUSA = {
  CHIPS = 0x080197EC, ICON_PAL = 0x086F9EC0, NAMES = { 0x08747CCC, 0x08748708 }, DESCS = { 0x0874C670, 0x0874EACC },
  ITEMNAMES = 0x08756C30, SUBDESCS = 0x086DEAF0, KEYDESCS = 0x086E5B10, KEYORDER = 0x08032CE0,
  MAILHDR = 0x086E3DAC, MAILBODY = 0x086E4064, NCNAMES = 0x086E7ABC, NCDESCS = 0x086E7C98, NCCOLOR = 0x08045647,
  PLACES = 0x086E8264, PLACEREAL = 0x0802DEF8, PLACENET = 0x0802DF04, ENEMIES = 0x0874A274,
  CHARGEKIND = 0x08034340, CHARGETEXT = 0x0803435C, TIERS = 0x080194F0, NAVIATK = 0x08018B48,
}
local BMEUR = {
  CHIPS = 0x080197E4, ICON_PAL = 0x086F9EA0, NAMES = { 0x08747CAC, 0x087486E8 }, DESCS = { 0x0874C650, 0x0874EAAC },
  ITEMNAMES = 0x08756C10, SUBDESCS = 0x086DEAF0, KEYDESCS = 0x086E5AF0, KEYORDER = 0x08032CE8,
  MAILHDR = 0x086E3D8C, MAILBODY = 0x086E4044, NCNAMES = 0x086E7A9C, NCDESCS = 0x086E7C78, NCCOLOR = 0x0804564F,
  PLACES = 0x086E8244, PLACEREAL = 0x0802DF00, PLACENET = 0x0802DF0C, ENEMIES = 0x0874A254,
  CHARGEKIND = 0x08034348, CHARGETEXT = 0x08034364, TIERS = 0x080194E8, NAVIATK = 0x08018B40,
}
local ROMS = { B4WE = USA, B4WP = EUR, B4BE = BMUSA, B4BP = BMEUR }
local R = ROMS[CODE] or USA
-- what the version changes on screen: the PET's colours (style class "bm"), its mark, title and record column
local BM = CODE == "B4BE" or CODE == "B4BP"
local VER = BM and { title = "BATTLE NETWORK 4 BLUE MOON", rec = "BM RECORD", emblem = "asset:ui/emblem-bm.png", hole = "#3a0c7a" }
  or { title = "BATTLE NETWORK 4 RED SUN", rec = "RS RECORD", emblem = "asset:ui/emblem.png", hole = "#6b1010" }
local CHIP_MAX = 388
local PACK_IDS = 319 -- the count table holds 320 records; the item table starts right after it
local SUBCHIPS = { 176, 177, 178, 179, 180, 181 }
local FOLDERNAMES = { "Fldr1", "Fldr2", "Xfolder" }

-- ---- pointers ----------------------------------------------------------------------------------------------------
local function inEwram(p) return p >= 0x02000000 and p < 0x0203F000 end
local function ptr(off) return mem.u32(TOOLKIT + off) end
local function pointers()
  local P = {}
  for _, o in ipairs({ 0x40, 0x48, 0x4C, 0x50, 0x54, 0x5C, 0x60, 0x78 }) do
    local p = ptr(o)
    if not inEwram(p) then return nil end
    P[o] = p
  end
  return P
end
-- a running game: sane HP (there is no need for a save)
local function live()
  local P = pointers()
  if not P then return nil end
  local hp, max = mem.u16(P[0x40] + 0x20), mem.u16(P[0x40] + 0x22)
  if max == 0 or max > 3000 or hp > max then return nil end
  return P, hp, max
end
-- 4 = the field or the PET's first screen; 0x1C = a PET sub screen; 8 = battle
local function state()
  local p = mem.u32(TOOLKIT)
  if not inEwram(p) then return 0 end
  return mem.u8(p)
end

-- ---- text: space 00, digits 01-0A, A-Z 0B-24, * 25, a-z 26-3F ---------------------------------------------------
local PUNCT = { [0x40] = "-", [0x43] = ":", [0x45] = "?", [0x46] = "+", [0x4A] = "!", [0x4C] = ",", [0x4E] = ".",
                [0x51] = "'", [0x52] = "\"", [0x54] = "/", [0x5D] = "?", [0x64] = "...", [0x67] = "\"", [0x68] = "\"" }
local function ch(b)
  if b == 0 then return " " end
  if b <= 10 then return tostring(b - 1) end
  if b <= 0x24 then return string.char(65 + b - 0x0B) end
  if b == 0x25 then return "*" end
  if b <= 0x3F then return string.char(97 + b - 0x26) end
  return PUNCT[b] or ""
end
local function tidy(t) return (t:gsub(" +", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
-- text from ROM until the end code (E5, E6, ED, FF); E8 is a new line, shown as a space
local function readText(a, max)
  local out = {}
  for i = 0, (max or 24) - 1 do
    local b = mem.u8(a + i)
    if b >= 0xE9 or b == 0xE5 or b == 0xE6 then break end
    out[#out + 1] = b == 0xE8 and " " or ch(b)
  end
  return tidy(table.concat(out))
end
local function entry(base, id) return base + mem.u16(base + 2 * id) end

local cache = {}
local function cached(key, id, fn)
  local c = cache[key]
  if not c then c = {}; cache[key] = c end
  local v = c[id]
  if v == nil then v = fn(id); c[id] = v end
  return v
end
local function chipText(tables, id) if id < 256 then return entry(tables[1], id) end return entry(tables[2], id - 256) end
local function chipName(id) return cached("cn", id, function(i) return readText(chipText(R.NAMES, i), 16) end) end
local function chipDesc(id)
  return cached("cd", id, function(i)
    local a = chipText(R.DESCS, i)
    if mem.u8(a) == 0xE7 then a = a + 5 end
    return readText(a, 80)
  end)
end
local function itemName(id) return cached("in", id, function(i) return readText(entry(R.ITEMNAMES, i), 16) end) end
local function subDesc(id) return cached("sd", id, function(i) return readText(entry(R.SUBDESCS, i - 136), 60) end) end
local function ncName(id) return cached("nn", id, function(i) return readText(entry(R.NCNAMES, i), 16) end) end
local function ncDesc(id)
  return cached("nd", id, function(i)
    local a = entry(R.NCDESCS, i)
    if mem.u8(a) == 0xE7 then a = a + 5 end
    return readText(a, 60)
  end)
end
local function naviName(k)
  return cached("nv", k, function(i) return readText(entry(R.ENEMIES, i < 17 and 128 + 4 * i or 208 + 4 * (i - 17)), 12) end)
end

-- LZ77 blocks of texts: u16 offsets, then the strings
local blocks = {}
local function block(addr)
  local b = blocks[addr]
  if not b then
    local ok, d = pcall(lz77, addr)
    b = (ok and type(d) == "string") and d or ""
    blocks[addr] = b
  end
  return b
end
local function u8s(s, i) return s:byte(i + 1) or 0xE5 end
local function at(s, i) return u8s(s, 2 * i) | (u8s(s, 2 * i + 1) << 8) end
-- a paragraph text from a block: begins after the layout codes `lead`, E8 new line, E6 new page
local function longText(s, p, lead)
  local j = s:find(lead, p + 1, true)
  local i = (j and j <= p + 48) and (j - 1 + #lead) or p
  local out = {}
  for _ = 1, 900 do
    local b = u8s(s, i)
    if b == 0xE6 then
      out[#out + 1] = "\n\n"
      if u8s(s, i + 1) == 0 then i = i + 1 end
      if u8s(s, i + 1) == 0xF1 then i = i + 1 end
    elseif b == 0xE8 then out[#out + 1] = " "
    elseif b >= 0xE0 then break
    else out[#out + 1] = ch(b) end
    i = i + 1
  end
  return tidy((table.concat(out):gsub("[ \n]+$", "")))
end
local function keyDesc(id)
  return cached("kd", id, function(i)
    local s = block(R.KEYDESCS)
    return longText(s, at(s, i), "\xf4\x00\x40")
  end)
end
local function mailBody(id)
  return cached("mb", id, function(i)
    local s = block(R.MAILBODY)
    return longText(s, at(s, i), "\xde\x8b")
  end)
end
local function mailHeader(id)
  return cached("mh", id, function(i)
    local s = block(R.MAILHDR)
    local function field(k)
      local p, t = at(s, k), {}
      for j = 0, 30 do
        local b = u8s(s, p + j)
        if b >= 0xE0 then break end
        t[#t + 1] = ch(b)
      end
      return tidy(table.concat(t))
    end
    return { sender = field(3 * i), to = field(3 * i + 1), subject = field(3 * i + 2) }
  end)
end

local function letter(code) if code == 26 then return "*" end if code < 26 then return string.char(65 + code) end return "" end

-- ---- chips -------------------------------------------------------------------------------------------------------
-- 44 bytes: +0..3 codes, +5 rarity 0-4, +6 MB, +8 class (0 std, 1 mega, 2 giga, 3 none, 4 PA), +9 flags,
-- +26 u16 attack, +28 u16 Library No., +32 icon, +36 picture 56x48, +40 its palette
local function rec(id) return R.CHIPS + 44 * id end
local function romPtr(p) return p >= 0x08000000 and p < 0x0A000000 end
local function image(args)
  local ok, img = pcall(gfx.decode, args)
  return ok and img or nil
end
local function icon(id)
  local t = mem.u32(rec(id) + 32)
  if id == 0 or not romPtr(t) then return nil end
  return image({ tiles = t, palette = R.ICON_PAL, width = 16, height = 16 })
end
local function picture(id)
  local t, p = mem.u32(rec(id) + 36), mem.u32(rec(id) + 40)
  if id == 0 or not (romPtr(t) and romPtr(p)) then return nil end
  return image({ tiles = t, palette = p, width = 56, height = 48 })
end
local function chipInfo(id)
  local r = rec(id)
  local atk = (mem.u8(r + 9) & 0x02) ~= 0 and mem.u16(r + 26) or 0
  return {
    id = id, name = chipName(id), atk = atk, atkText = (atk > 0 and atk < 1000) and tostring(atk) or "",
    mb = mem.u8(r + 6), stars = string.rep("*", math.min(mem.u8(r + 5) + 1, 5)), class = mem.u8(r + 8), icon = icon(id),
  }
end
local function fullChip(id, code)
  local c = chipInfo(id)
  c.picture, c.desc, c.code = picture(id), chipDesc(id), code or ""
  c.line = c.mb .. " MB"
  return c
end

-- ---- folders -----------------------------------------------------------------------------------------------------
local function storage(P, f)
  local t = {}
  for k = 0, 29 do t[k + 1] = mem.u16(P[0x4C] + 0x3C * (f - 1) + 2 * k) end
  return t
end
local function regPos(P, f)
  if f > 2 then return nil end   -- the Xfolder has no Regular chip
  local v = mem.u8(P[0x40] + 0x1D + (f - 1))
  return v < 30 and v or nil
end
-- storage keeps the Regular chip first; the game's screen shows it at its place
local function screenOrder(s, reg)
  if not reg or reg == 0 then return s end
  local d = {}
  for i = 2, reg + 1 do d[#d + 1] = s[i] end
  d[#d + 1] = s[1]
  for i = reg + 2, 30 do d[#d + 1] = s[i] end
  return d
end
local function validChip(w) local id = w & 0x1FF return id >= 1 and id <= CHIP_MAX end
local function fullFolder(P, f)
  for _, w in ipairs(storage(P, f)) do if not validChip(w) then return false end end
  return true
end
local function regMemory(P) return mem.u8(P[0x78] + 0x11) + mem.u8(P[0x40] + 0x18) end
local function regOk(P, id)
  return id >= 1 and id <= CHIP_MAX and mem.u8(rec(id) + 8) == 0 and mem.u8(rec(id) + 6) <= regMemory(P)
end

-- while a game menu is open the game may hold a folder in another order: show what it last held outside menus
local folderCache = {}
local function folderRows(P, f, open)
  if open then
    folderCache[f] = { list = screenOrder(storage(P, f), regPos(P, f)), reg = regPos(P, f) }
  end
  local c = folderCache[f]
  if c then return c.list, c.reg end
  return storage(P, f), nil
end

local function folderPage(ui, P, out)
  local st = state()
  local eq = mem.u8(P[0x40] + 0x02) + 1
  local has = { true, fullFolder(P, 2), fullFolder(P, 3) }
  local f = tonumber(ui.folder) or eq
  if not FOLDERNAMES[f] or not has[f] then f = 1 end
  local list, reg = folderRows(P, f, st == 4)
  local sel = math.floor(tonumber(ui.slot) or 0)
  if sel < 0 or sel > 29 then sel = 0 end
  local rows, n, mb = {}, 0, 0
  for k = 0, 29 do
    local w = list[k + 1]
    local id = validChip(w) and (w & 0x1FF) or 0
    local c = id > 0 and chipInfo(id) or { id = 0, name = "---", mb = 0, atkText = "" }
    c.slot, c.code, c.on, c.reg = k, id > 0 and letter((w >> 9) & 0x1F) or "", (k == sel), (k == reg and id > 0)
    c.mbText = id > 0 and (c.mb .. "MB") or ""
    mb = mb + (c.mb or 0)
    if id > 0 then n = n + 1 end
    rows[#rows + 1] = c
  end
  local s = rows[sel + 1]
  local card = fullChip(s.id, s.code)
  if s.id == 0 then card.name, card.desc, card.line = "---", "", "" end
  out.folder, out.chip, out.folderCount, out.folderMb = rows, card, n .. " / 30", mb
  out.fno, out.slotNo = f, sel
  out.f1on, out.f2on, out.f3on = f == 1, f == 2, f == 3
  out.f1eq, out.f2eq, out.f3eq = eq == 1, eq == 2, eq == 3
  out.hasF2, out.hasF3 = has[2], has[3]
  out.regMem, out.megaMax, out.gigaMax = regMemory(P), mem.u8(P[0x78] + 0x13), mem.u8(P[0x78] + 0x14)
  local act = st == 4
  out.canEquip = act and eq ~= f and has[f]
  out.canReg = act and f <= 2 and s.id > 0 and not s.reg and regOk(P, s.id)
  out.menuOpen = not act
end

-- ---- pack: counts per chip and code ------------------------------------------------------------------------------
local SORTS = {
  -- the game's "ID" order is the library number, not the chip id
  id = function(a, b) if a.libno ~= b.libno then return a.libno < b.libno end return a.key < b.key end,
  abc = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end,
  code = function(a, b) if a.codeNo ~= b.codeNo then return a.codeNo < b.codeNo end return a.key < b.key end,
  atk = function(a, b) if a.atk ~= b.atk then return a.atk > b.atk end return a.key < b.key end,
  mb = function(a, b) if a.mb ~= b.mb then return a.mb < b.mb end return a.key < b.key end,
  qty = function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.key < b.key end,
}
local SORTNAMES = { "id", "abc", "code", "atk", "mb", "qty" }

local function packPage(ui, P, out)
  local sort = SORTS[ui.sort] and ui.sort or "id"
  local data = mem.read(P[0x50], 12 * (PACK_IDS + 1))
  -- the counts are every copy owned: the game's Pack list leaves out the ones sitting in any of the three folders
  local used = {}
  for f = 1, 3 do
    for _, w in ipairs(storage(P, f)) do used[w] = (used[w] or 0) + 1 end
  end
  local codes = {}
  local list = {}
  for id = 1, PACK_IDS do
    local a, b, c, d = data:byte(12 * id + 1, 12 * id + 4)
    if a + b + c + d > 0 then
      local counts = { a, b, c, d }
      codes[1], codes[2], codes[3], codes[4] = mem.u8(rec(id)), mem.u8(rec(id) + 1), mem.u8(rec(id) + 2), mem.u8(rec(id) + 3)
      for k = 1, 4 do
        local qty = codes[k] <= 26 and counts[k] - (used[id | codes[k] << 9] or 0) or 0
        if qty > 0 then
          local atk = (mem.u8(rec(id) + 9) & 0x02) ~= 0 and mem.u16(rec(id) + 26) or 0
          list[#list + 1] = { id = id, key = id * 4 + k - 1, name = chipName(id), codeNo = codes[k], qty = qty,
                              atk = atk < 1000 and atk or 0, mb = mem.u8(rec(id) + 6), libno = mem.u16(rec(id) + 28) }
        end
      end
    end
  end
  table.sort(list, SORTS[sort])
  local want, sel, total, rows = tonumber(ui.pack), nil, 0, {}
  for _, e in ipairs(list) do
    total = total + e.qty
    if #rows < 150 or e.key == want then
      local row = { key = e.key, id = e.id, name = e.name, code = letter(e.codeNo), count = "x" .. e.qty, icon = icon(e.id),
                    on = (e.key == want), qty = e.qty }
      rows[#rows + 1] = row
      if row.on then sel = row end
    end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.pack, out.packKinds, out.packTotal, out.noPack = rows, #list, total, #list == 0
  out.packMore = #list > #rows and ("First " .. #rows .. " of " .. #list .. ". Sort to see others.") or ""
  for _, s in ipairs(SORTNAMES) do out["so_" .. s] = (s == sort) end
  local card = sel and fullChip(sel.id, sel.code) or { name = "---", desc = "", code = "", atkText = "", line = "" }
  if sel then card.line = card.mb .. " MB  x" .. sel.qty end
  out.pchip = card
end

-- ---- Library -----------------------------------------------------------------------------------------------------
local libLists
local function libraryLists()
  if libLists then return libLists end
  local byNo = {}
  for id = 1, CHIP_MAX do
    local n = mem.u16(rec(id) + 28)
    if n > 0 and n < 400 and not byNo[n] and chipName(id) ~= "" then byNo[n] = id end
  end
  local function range(list, a, b) for n = a, b do if byNo[n] then list[#list + 1] = byNo[n] end end end
  local std, mega, giga, secret = {}, {}, {}, {}
  range(std, 1, 150)
  -- the ROMs number the same chips; each version lists its own six navis as MegaChips and its own five GigaChips.
  -- The other version's navis turn up under Secret (its GigaChips nowhere).
  if BM then
    range(mega, 201, 218); range(mega, 237, 278)
    range(giga, 286, 290)
    range(secret, 151, 200); range(secret, 219, 236)
  else
    range(mega, 201, 236); range(mega, 255, 278)
    range(giga, 281, 285)
    range(secret, 151, 200); range(secret, 237, 254)
  end
  range(secret, 279, 280)
  libLists = { std, mega, giga, secret }
  return libLists
end
local function seenBits(P) return mem.read(P[0x48] + 0x2D8, 56) end
local function seen(bits, id) return ((bits:byte((id >> 3) + 1) or 0) & (0x80 >> (id & 7))) ~= 0 end

local function libraryPage(ui, P, out)
  local lists, bits = libraryLists(), seenBits(P)
  local tab = tonumber(ui.libTab) or 1
  if not lists[tab] then tab = 1 end
  local counts = {}
  for t = 1, 4 do
    local n = 0
    for _, id in ipairs(lists[t]) do if seen(bits, id) then n = n + 1 end end
    counts[t] = n
    out["lt" .. t] = (t == tab)
    out["lc" .. t] = t == 4 and tostring(n) or (n .. "/" .. #lists[t])
  end
  local want, rows, sel = tonumber(ui.lib), {}, nil
  for k, id in ipairs(lists[tab]) do
    local isSeen = seen(bits, id)
    -- the Secret tab only lists chips already found, with no numbers
    if tab ~= 4 or isSeen then
      local row = { id = id, no = tab ~= 4 and tostring(k) or "", seen = isSeen, unseen = not isSeen, on = false, hasIcon = false,
                    name = "??", stars = "" }
      if isSeen then
        local c = chipInfo(id)
        row.name, row.icon, row.stars, row.hasIcon = c.name, c.icon, c.stars, c.icon ~= nil
        if want == id then sel = row end
      end
      rows[#rows + 1] = row
    end
  end
  if not sel then for _, r in ipairs(rows) do if r.seen then sel = r; break end end end
  out.library, out.libCount, out.noLib = rows, out["lc" .. tab], #rows == 0
  if sel then
    sel.on = true
    local codes = {}
    for k = 0, 3 do
      local c = mem.u8(rec(sel.id) + k)
      if c <= 26 then codes[#codes + 1] = letter(c) end
    end
    local c = fullChip(sel.id)
    c.no, c.codes = sel.no, table.concat(codes, " ")
    out.lchip = c
  end
  out.hasLchip, out.noLchip = sel ~= nil, sel == nil
end

-- ---- MegaMan, Navi Cust, Delete Time ------------------------------------------------------------------------------
local function chargeShot(P)
  local v, i = mem.u8(P[0x78] + 0x0A), 9
  for k = 0, 29 do if mem.u8(R.CHARGEKIND + k) == v then i = k; break end end
  return readText(entry(R.SUBDESCS, mem.u8(R.CHARGETEXT + 2 * i)), 24)
end

local function placeName(P)
  local a, sub = mem.u8(P[0x40] + 0x04), mem.u8(P[0x40] + 0x05)
  local base = a < 0x80 and mem.u8(R.PLACEREAL + a) or mem.u8(R.PLACENET + (a - 0x80))
  local i = base + sub
  if i >= 244 then return "" end
  local s = entry(R.PLACES, i)
  local out = {}
  for k = 0, 15 do
    local b = mem.u8(s + k)
    if b >= 0xE0 then break end
    if b ~= 0x5D and b ~= 0x63 then out[#out + 1] = ch(b) end   -- padding around the name
  end
  return tidy(table.concat(out))
end

local NCCOLORS = { "#e8e8e8", "#ffa5d6", "#ffef10", "#ff2910" }
local function navicustPage(ui, P, out)
  local grid, used = {}, {}
  for i = 0, 24 do
    local v = mem.u8(P[0x5C] + i)
    if v > 25 then v = 0 end
    grid[i] = v
    if v > 0 then
      used[v] = used[v] or { blocks = 0 }
      used[v].blocks = used[v].blocks + 1
      if i >= 10 and i <= 14 then used[v].line = true end
    end
  end
  local parts, want, sel, color = {}, tonumber(ui.ncp), nil, {}
  for k = 1, 25 do
    local b = mem.u8(P[0x60] + 8 * (k - 1))
    if used[k] and b >= 4 then
      color[k] = NCCOLORS[mem.u8(R.NCCOLOR + 16 * b)] or "#4a637b"
      local p = { n = k, name = ncName(b >> 2), color = color[k], desc = ncDesc(b >> 2), on = (want == k),
                  info = used[k].blocks .. " blocks, " .. (used[k].line and "on the command line" or "off the command line") }
      parts[#parts + 1] = p
      if p.on then sel = p end
    end
  end
  if not sel and parts[1] then sel = parts[1]; sel.on = true end
  local cells = {}
  for i = 0, 24 do
    local v = grid[i]
    cells[#cells + 1] = { color = v > 0 and (color[v] or "#4a637b") or VER.hole, on = sel ~= nil and v == sel.n }
  end
  out.cells, out.parts, out.ncCount, out.noPart = cells, parts, #parts, #parts == 0
  out.partsTop = { parts[1], parts[2], parts[3] } -- the MegaMan box holds three whole rows
  out.hasPart = sel ~= nil
  out.part = sel or { name = "", desc = "", info = "" }
end

local function timeText(f)
  if f >= 1200 * 60 then return "20:00" end
  local s, r = f // 60, f % 60
  local cc = r == 0 and 0 or (r * 100 - 1) // 60
  return string.format("%02d:%02d", s, cc)
end
-- the attack of a navi chip made from a delete time: the game's own tables
local function naviAtk(k, f)
  local s, r = f // 60, f % 60
  local cc = r == 0 and 0 or (r * 100 - 1) // 60
  local function bcd(v) v = math.min(v, 99) return (v // 10) * 16 + v % 10 end
  local key = (math.min(s, 99) // 10 * 16 + math.min(s, 99) % 10) * 256 + bcd(cc)
  local tier = 10
  for i = 0, 9 do if key <= mem.u32(R.TIERS + 4 * i) then tier = i; break end end
  return mem.u16(R.NAVIATK + 22 * k + 2 * tier)
end
local function recordRows()
  local rows = {}
  for k = 0, 19 do
    local my, rs = mem.u16(MYTIME + 2 * k), mem.u16(VERTIME + 2 * k)
    if my > 0 and my < 0xFFFF then
      local has = rs > 0 and rs < 0xFFFF
      rows[#rows + 1] = { name = naviName(k), mine = timeText(my), rs = has and timeText(rs) or "--",
                          atk = has and tostring(naviAtk(k, rs)) or "--" }
    end
  end
  return rows
end
local function recordsPage(ui, P, out)
  local rows = recordRows()
  out.records, out.noRecords, out.recCount = rows, #rows == 0, #rows
end

local function megamanPage(ui, P, out)
  out.atkLv, out.spdLv, out.chgLv = mem.u8(P[0x78] + 5) + 1, mem.u8(P[0x78] + 6) + 1, mem.u8(P[0x78] + 7) + 1
  out.chargeShot = chargeShot(P)
  out.regMem, out.megaMax, out.gigaMax = regMemory(P), mem.u8(P[0x78] + 0x13), mem.u8(P[0x78] + 0x14)
  navicustPage(ui, P, out)
end

local function morePage(ui, P, out)
  navicustPage(ui, P, out)
  local rows = recordRows()
  local r = rows[1]
  out.recTime, out.recName = r and r.mine or "--:--", r and r.name or "No records yet"
  out.bugfrag = tostring(mem.u32(P[0x40] + 0x78))
  out.place = placeName(P)
end

-- ---- SubChips and Key Items --------------------------------------------------------------------------------------
local function itemCount(P, id) return mem.u8(P[0x54] + id) end

local function itemsPage(ui, P, out, hp, hpMax)
  local want = tonumber(ui.item)
  local tab = ui.itemTab == "key" and "key" or "sub"
  local rows, sel = {}, nil
  local cap = itemCount(P, 165)
  if tab == "sub" then
    for _, id in ipairs(SUBCHIPS) do
      local c = itemCount(P, id)
      if c > 0 then rows[#rows + 1] = { id = id, name = itemName(id), count = "x" .. c, desc = subDesc(id) } end
    end
  else
    for i = 0, 149 do
      local id = mem.u8(R.KEYORDER + i)
      if itemCount(P, id) > 0 then rows[#rows + 1] = { id = id, name = itemName(id), count = "", desc = "" } end
    end
  end
  for _, r in ipairs(rows) do r.on = (want == r.id); if r.on then sel = r end end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.subTab, out.keyTab = tab == "sub", tab == "key"
  out.subMem = "SubMem " .. math.max(0, cap - 4)
  out.subs = tab == "sub" and rows or {}
  out.keys = tab == "key" and rows or {}
  out.noSubs, out.noKeys = tab == "sub" and #rows == 0, tab == "key" and #rows == 0
  local id = sel and sel.id or 0
  local heals = tab == "sub" and (id == 176 or id == 177)
  local act = state() == 4
  out.hasSel = sel ~= nil
  out.sel = {
    id = id, name = sel and sel.name or "", count = sel and sel.count or "",
    desc = sel and (tab == "sub" and sel.desc or keyDesc(id)) or "",
    canUse = heals and act and hp < hpMax, full = heals and act and hp >= hpMax,
    busy = heals and not act,
  }
end

-- ---- E-mail --------------------------------------------------------------------------------------------------------
local function mailIds()
  local ids = {}
  for i = 0, 63 do
    local id = mem.u8(MAILORD + i)
    if id >= 0x80 then break end
    ids[#ids + 1] = id
  end
  return ids
end
local function mailPage(ui, P, out)
  local ids = mailIds()
  local rows, want, sel = {}, tonumber(ui.mail), nil
  for k = #ids, 1, -1 do
    local h = mailHeader(ids[k])
    local row = { id = ids[k], no = tostring(k), sender = h.sender, to = h.to, subject = h.subject, on = (want == ids[k]) }
    rows[#rows + 1] = row
    if row.on then sel = row end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.mails, out.mailCount, out.noMail = rows, #rows, #rows == 0
  out.hasMail = sel ~= nil
  out.mail = sel and { no = sel.no, sender = sel.sender, to = sel.to, subject = sel.subject, body = mailBody(sel.id) }
    or { no = "", sender = "", to = "", subject = "", body = "" }
end

-- ---- alerts: a new mail or a newly seen chip (not on the first tick, nor when a load changes many at once) --------
local lastMail, lastSeen, alert, alertTicks = nil, nil, nil, 0
local function watch(P)
  local ids = mailIds()
  local nm, ns = #ids, 0
  local bits = seenBits(P)
  for i = 1, #bits do
    local b = bits:byte(i)
    while b > 0 do ns = ns + (b & 1); b = b >> 1 end
  end
  if lastMail and nm > lastMail and nm - lastMail <= 2 then
    local h = mailHeader(ids[nm])
    alert = { text = "New mail from " .. h.sender .. ": " .. h.subject, page = "mail" }
    alertTicks = 24
  elseif lastSeen and ns > lastSeen and ns - lastSeen <= 2 then
    alert = { text = "New chip data in the Library!", page = "library" }
    alertTicks = 24
  end
  lastMail, lastSeen = nm, ns
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update ------------------------------------------------------------------------------------------------------
local TABOF = { pack = "folder", navicust = "megaman", records = "megaman", map = "more" }
local PAGEFN = { folder = folderPage, pack = packPage, library = libraryPage, megaman = megamanPage, mail = mailPage,
                 navicust = navicustPage, records = recordsPage, more = morePage }

local function baseUpdate(ui)
  local P, hp, hpMax = live()
  if not P then
    lastMail, lastSeen, folderCache = nil, nil, {}
    return { waiting = true, ready = false }
  end
  watch(P)
  local out = { waiting = false, ready = true }
  out.alertsOff = ui.alerts == "off"
  out.alertsLabel = out.alertsOff and "OFF" or "ON"
  out.alertsNext = out.alertsOff and "on" or "off"
  if out.alertsOff then alert, alertTicks = nil, 0 end
  out.alertText = alert and alert.text or ""
  out.alertMail, out.alertLib = alert ~= nil and alert.page == "mail", alert ~= nil and alert.page == "library"
  out.hp, out.hpMax = hp, hpMax
  out.zenny = tostring(mem.u32(P[0x40] + 0x74)) .. "z"
  local page = ui.page or "folder"
  -- keep the folders' order fresh even while another page is open
  if state() == 4 then for f = 1, 3 do folderRows(P, f, true) end end
  if page == "items" then itemsPage(ui, P, out, hp, hpMax)
  elseif PAGEFN[page] then PAGEFN[page](ui, P, out) end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  if r then r.bm, r.title, r.recHead, r.emblem = BM, VER.title, VER.rec, VER.emblem end
  if r and r.ready then
    local page = ui.page or "folder"
    r["nav_" .. (TABOF[page] or page)] = true
  end
  return r
end

-- ---- taps that change the game (memory-write), only on the field or the PET's first screen ------------------------
actions = {}
-- use a MiniEnrg (50 HP) or FullEnrg (max HP): heal, then one fewer
function actions.useSub(id)
  id = tonumber(id)
  if id ~= 176 and id ~= 177 then return end
  local P, hp, hpMax = live()
  if not P or state() ~= 4 then return end
  local n = itemCount(P, id)
  if n < 1 or hp >= hpMax then return end
  mem.write16(P[0x40] + 0x20, id == 176 and math.min(hpMax, hp + 50) or hpMax)
  mem.write8(P[0x54] + id, n - 1)
end

function actions.equipFolder(f)
  f = tonumber(f)
  local P = live()
  if not P or state() ~= 4 or not f or not FOLDERNAMES[f] or not fullFolder(P, f) then return end
  mem.write8(P[0x40] + 0x02, f - 1)
end

-- make the chip at screen place k (0-29) the folder's Regular chip: the game keeps it first in storage
function actions.setReg(f, k)
  f, k = tonumber(f), tonumber(k)
  local P = live()
  if not P or state() ~= 4 or (f ~= 1 and f ~= 2) or not k or k < 0 or k > 29 or k % 1 ~= 0 then return end
  f, k = math.floor(f), math.floor(k)
  if not fullFolder(P, f) then return end
  local d = screenOrder(storage(P, f), regPos(P, f))
  local w = d[k + 1]
  if not regOk(P, w & 0x1FF) then return end
  local base = P[0x4C] + 0x3C * (f - 1)
  table.remove(d, k + 1)
  table.insert(d, 1, w)
  for i = 1, 30 do mem.write16(base + 2 * (i - 1), d[i]) end
  mem.write8(P[0x40] + 0x1D + (f - 1), k)
  folderCache = {}
end

-- ---- MAP: the area Lan / MegaMan is in, drawn whole from the game's own map data (needs an app with gfx.tilemap bpp = 8) --
-- Found 2026-12-12 with the harness (NOTES.md "Map"). Same field engine as Battle Network 1-3, but the area is two 8bpp
-- backgrounds: a map struct (u8 width, u8 height in tiles; +4 / +6 s16 camera tile, relative to the area's middle; +0xC
-- u32 pointer to a block whose header +4 / +8 are the offsets of two u16 tilemaps, width x height each) at 0x0200D8E0 on
-- all four ROMs. Tilemap 1 -> BG1, tilemap 2 -> BG2, both 256-colour tiles at the BG's char base in VRAM and BG palette
-- RAM. BG3 (the net's parallax backdrop) is not part of the area and is left out; the backdrop colour fills the rest.
-- The picture is shrunk to at most 512 px and drawn only while the field is up (scene byte 4, the BGs 256-colour, BG1's
-- IWRAM buffer holding a piece of the area's BG1 tilemap), so the PET's sub-screens and battles never become a map.
local MAP_STRUCT = 0x0200D8E0
local MAP_BGS = { 1, 2 }                               -- tilemap n of the block is drawn on BG n, bottom first
local MAP_BOXW, MAP_BOXH = 500, 310                    -- the map window's inside, in CSS px
local mapLast = nil
local map8 = nil

local function rgbHex(c) return string.format("#%02x%02x%02x", (c & 31) << 3, ((c >> 5) & 31) << 3, ((c >> 10) & 31) << 3) end

-- An app before 8bpp tilemaps ignores `bpp` and would draw the 256-colour tiles as 16-colour ones: ask once with a depth no
-- app accepts. The new engine refuses it ("bpp must be 4 or 8"), the old one answers.
local function engine8()
  if map8 == nil then
    map8 = not pcall(gfx.tilemap, { width = 8, height = 8, bpp = 7, palette = "", layers = { { tiles = "", map = "" } } })
  end
  return map8
end

local function mapPage(out)
  if not engine8() then
    out.map, out.hasMap, out.mapFailed, out.noMap, out.mapPaused = {}, false, true, false, false
    return
  end
  local s = MAP_STRUCT
  local w, h, blk = mem.u8(s), mem.u8(s + 1), mem.u32(s + 0xC)
  local ok = w >= 8 and h >= 8 and blk >= 0x02000000 and blk < 0x02040000
  local offs = {}
  if ok then
    for k = 1, 2 do offs[k] = mem.u32(blk + 4 * k) end
    ok = offs[2] - offs[1] == w * h * 2 and offs[1] + w * h * 2 <= 0x40000
  end
  local field = ok and state() == 4
  if field then
    for _, bg in ipairs(MAP_BGS) do
      if mem.u16(0x04000008 + 2 * bg) & 0x80 == 0 then field = false end   -- not 256-colour: not the area's backgrounds
    end
  end
  if field then
    -- a piece of BG1's 32 x 32 buffer in IWRAM (0x03000800) must be in the area's BG1 tilemap: tiles and buffer agree
    local layer = mem.read(blk + offs[1], w * h * 2)
    local seen = nil
    for row = 4, 28, 6 do
      local line = mem.read(0x03000800 + row * 64, 64)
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
    for _, bg in ipairs(MAP_BGS) do
      local cnt = mem.u16(0x04000008 + 2 * bg)
      layers[#layers + 1] = { tiles = 0x06000000 + ((cnt >> 2) & 3) * 0x4000, map = blk + offs[bg], stride = w, bpp = 8 }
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
  out.mapPaused = m ~= nil and not field   -- the PET's sub-screens / a battle is on screen: the last map stays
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

-- ---- probe -------------------------------------------------------------------------------------------------------
function probe()
  if not ROMS[CODE] then
    return false, "This pack is made for Mega Man Battle Network 4 Red Sun or Blue Moon (USA or Europe). This ROM is " .. tostring(game and game.code) .. "."
  end
  if readText(entry(R.NAMES[1], 1), 8) ~= "Cannon" or mem.u16(R.CHIPS + 44 + 26) ~= 40 then
    return false, "This copy of Battle Network 4 isn't one the pack was made for: it may be a translation or a romhack."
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
