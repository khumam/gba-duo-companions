-- Mega Man Battle Network 6: Cybeast Gregar (Europe). Every address and how it was checked: NOTES.md.
-- Live from RAM through the game's pointer table: no save needed. Writes only on a tap, on the field.

local TOOLKIT = 0x020093B0                    -- +offset = a pointer into the save block
local MAIL_LIST, LEGEND, FOLDERNAMES = 0x02006530, 0x02000090, 0x02001850
local MYTIME, TOTALTIME = 0x02000260, 0x020018C0   -- u16 frames, one a navi (see NAVICHIP)

local R = {
  CHIPS = 0x08021DA8, ICON_PAL = 0x0872AED0, ELEM = 0x086E1B20, ELEMPAL = 0x086C79F0,
  NAMES = { 0x086E88D0, 0x086E92D8 }, DESCS = { 0x086E983C, 0x086EC050 },
  ITEMNAMES = 0x0873B938, ITEMDESCS = 0x0873BD88, SUBDESCS = 0x086CDA7C,
  NCNAMES = 0x0873C98C, NCDESCS = 0x0873CC04, NCPARTS = 0x0813B22C,
  MAILHDR = 0x086D10D8, MAILBODY = 0x086CE598,
  TIERS = 0x08010B2C, NAVIATK = 0x08020E54, MUGS = 0x08032594,
}
-- the library numbers the Std / Mega / Giga tabs count; the other team's navi chips are not Gregar's
local TABS = { { { 1, 200 } }, { { 221, 241 }, { 257, 274 } }, { { 301, 305 } } }
local CHIP_MAX, OWNED_MAX, PACK_MAX = 319, 319, 150
local FACE_MEGAMAN = 56
local FOLDERS = 3
local SUB_FIRST, SUB_LAST, SUBMAX_ITEM = 128, 133, 117

-- ---- pointers -----------------------------------------------------------------------------------------------------
local function inEwram(p) return p >= 0x02000000 and p < 0x0203F000 end
local function pointers()
  local P = {}
  for _, o in ipairs({ 0x00, 0x18, 0x3C, 0x44, 0x48, 0x4C, 0x50, 0x58, 0x5C, 0x74 }) do
    local p = mem.u32(TOOLKIT + o)
    if not inEwram(p) then return nil end
    P[o] = p
  end
  return P
end
-- a running game: sane HP (0/0 at the title, 100/100 as soon as a new game starts)
local function live()
  local P = pointers()
  if not P then return nil end
  local hp, max = mem.u16(P[0x74] + 0x40), mem.u16(P[0x74] + 0x42)
  if max == 0 or max > 3000 or hp > max then return nil end
  return P, hp, max
end
-- the screen byte stays 4 in battle too: the battle record says 4 from the chip select to the result, 8 after
local function onField(P) return mem.u8(P[0x00]) == 4 and mem.u8(P[0x18]) ~= 4 end

-- ---- text: space 00, digits 01-0A, A-Z 0B-24, * 25, a-z 26-3F; E9 new line -----------------------------------------
local PUNCT = { [0x98] = "-", [0x9A] = ":", [0x9B] = ":", [0x9D] = "?", [0x9E] = "+", [0xA1] = "-", [0xA2] = "!", [0xA3] = "&",
                [0xA4] = ",", [0xA6] = ".", [0xA7] = "x", [0xA9] = "'", [0xAA] = "\"", [0xAC] = "/", [0xB4] = "L", [0xB5] = "B", [0xB6] = "R", [0xB7] = "A" }    -- B4..B7 are button icons
local function ch(b)
  if b == 0 then return " " end
  if b <= 10 then return tostring(b - 1) end
  if b <= 0x24 then return string.char(65 + b - 0x0B) end
  if b == 0x25 then return "*" end
  if b <= 0x3F then return string.char(97 + b - 0x26) end
  return PUNCT[b] or ""
end
local function tidy(t) return (t:gsub(" +", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
-- `get(i)` is the i-th byte of one entry. Pages end E7 xx; F2 starts the next one; E4 xx is a two-byte glyph; FA 00
-- xx 00 prints item xx's name (other FA forms print a number); any other command ends it. Also returns that byte.
local function decode(get, max)
  local out, i, stop = {}, 0, nil
  while i < max do
    local b = get(i)
    if b == 0xE4 then i = i + 1
    elseif b == 0xE9 then out[#out + 1] = " "
    elseif b == 0xE7 then
      if get(i + 2) ~= 0xF2 then break end
      out[#out + 1], i = " ", i + 2
    elseif b == 0xFA then
      if get(i + 1) == 0 then
        local a = R.ITEMNAMES + mem.u16(R.ITEMNAMES + 2 * get(i + 2))
        out[#out + 1] = decode(function(k) return mem.u8(a + k) end, 16)
      end
      i = i + 3
    elseif b >= 0xE0 then stop = b break
    else out[#out + 1] = ch(b) end
    i = i + 1
  end
  return tidy(table.concat(out)), stop
end
local function romText(a, max) return decode(function(i) return mem.u8(a + i) end, max) end
local function entry(base, id) return base + mem.u16(base + 2 * id) end

local cache = {}
local function cached(key, id, fn)
  local c = cache[key]
  if not c then c = {}; cache[key] = c end
  local v = c[id]
  if v == nil then v = fn(id); c[id] = v end
  return v
end

-- LZ77 blocks of texts: [u32 size][u16 offsets from there][strings]
local blocks = {}
local function blockText(addr, id, max, skip)
  local s = blocks[addr]
  if not s then
    local ok, d = pcall(lz77, addr)
    s = (ok and type(d) == "string") and d or ""
    blocks[addr] = s
  end
  local function u8(i) return s:byte(i + 1) or 0xE6 end
  local p = 4 + (u8(4 + 2 * id) | (u8(5 + 2 * id) << 8))
  if skip then p = skip(u8, p) end
  return decode(function(i) return u8(p + i) end, max)
end
-- layout codes in front of a text
local function lead(u8, p)
  if u8(p) == 0xEF then p = p + 4 end
  return p + (u8(p) == 0xF7 and 16 or u8(p) == 0xE8 and 5 or 0)
end

local function chipText(tables, id) if id < 256 then return entry(tables[1], id) end return entry(tables[2], id - 256) end
-- the names of the EX and SP navi chips end in a one-glyph mark (42 / 43)
local function chipName(id)
  return cached("cn", id, function(i)
    local a, out = chipText(R.NAMES, i), {}
    for k = 0, 11 do
      local b = mem.u8(a + k)
      if b >= 0xE0 then break end
      out[#out + 1] = b == 0x42 and "EX" or b == 0x43 and "SP" or ch(b)
    end
    return tidy(table.concat(out))
  end)
end
local function chipDesc(id)
  return cached("cd", id, function(i)
    local a = chipText(R.DESCS, i)
    if mem.u8(a) == 0xE8 then a = a + 7 end
    return romText(a, 90)
  end)
end
local function itemName(id) return cached("in", id, function(i) return romText(entry(R.ITEMNAMES, i), 16) end) end
local function itemDesc(id) return cached("id", id, function(i) return blockText(R.ITEMDESCS, i, 400, lead) end) end
local function subDesc(id)
  return cached("sd", id, function(i) return blockText(R.SUBDESCS, i - SUB_FIRST, 60, lead) end)
end
local function ncName(id) return cached("nn", id, function(i) return romText(entry(R.NCNAMES, i), 16) end) end
local function ncDesc(id) return cached("nd", id, function(i) return blockText(R.NCDESCS, i, 80, lead) end) end

-- ---- chips: 44 bytes, +0 codes, +5 stars-1, +6 element, +7 class, +8 MB, +26 attack, +28 library no, +32.. art ----
local function rec(id) return R.CHIPS + 44 * id end
local function romPtr(p) return p >= 0x08000000 and p < 0x0A000000 end
local function image(args)
  local ok, img = pcall(gfx.decode, args)
  return ok and img or nil
end
local function icon(id)
  local t = mem.u32(rec(id) + 32)
  if not romPtr(t) then return nil end
  return image({ tiles = t, palette = R.ICON_PAL, width = 16, height = 16 })
end
-- the element icons' palette (the folder screen's BG palette 10) is inside an LZ77 block of the ROM
local elemPalette
local function elemPal()
  if not elemPalette then
    local ok, d = pcall(lz77, R.ELEMPAL)
    if ok and type(d) == "string" and #d >= 68 then elemPalette = d:sub(37, 68) end
  end
  return elemPalette
end
local function element(id)
  local e = mem.u8(rec(id) + 6)
  if e > 10 then return nil end
  return image({ tiles = R.ELEM + 128 * e, palette = elemPal(), width = 16, height = 16 })
end
local function picture(id)
  local t, p = mem.u32(rec(id) + 36), mem.u32(rec(id) + 40)
  if not (romPtr(t) and romPtr(p)) then return nil end
  return image({ tiles = t, palette = p, width = 56, height = 48 })
end
local function attack(id) local a = mem.u16(rec(id) + 26) return a < 1000 and a or 0 end
local function letter(c) if c == 26 then return "*" end if c < 26 then return string.char(65 + c) end return "" end
local function card(id, code)
  if not id or id < 1 then return { atk = "", desc = "", code = "" } end
  local a = attack(id)
  return { picture = picture(id), el = element(id), atk = a > 0 and tostring(a) or "", desc = chipDesc(id),
           code = code or "" }
end

-- ---- faces: a sprite per face, [header][+4: offsets of tiles, palettes, ...]; 40 x 48 in four parts -----------------
local FACEPARTS = { { x = 0, y = 0, w = 32, h = 32, tile = 0, bank = 0 }, { x = 0, y = 32, w = 32, h = 16, tile = 16, bank = 0 },
                    { x = 32, y = 0, w = 8, h = 32, tile = 24, bank = 0 }, { x = 32, y = 32, w = 8, h = 16, tile = 28, bank = 0 } }
local function face(k)
  local a = mem.u32(R.MUGS + 4 * k)
  if a >> 24 ~= 0x08 then return nil end
  local tiles, pal = a + 4 + mem.u32(a + 8), a + 4 + mem.u32(a + 12)
  local ok, img = pcall(gfx.sprite, { tiles = tiles + 4, palette = pal + 4, width = 40, height = 48, parts = FACEPARTS })
  return ok and img or nil
end

-- ---- folders: 3 x 30 x u16 (id | code << 9) -----------------------------------------------------------------------
local function storage(P, f)
  local t = {}
  for k = 0, 29 do t[k + 1] = mem.u16(P[0x48] + 0x3C * (f - 1) + 2 * k) end
  return t
end
local function validChip(w) local id = w & 0x1FF return id >= 1 and id <= CHIP_MAX end
local function fullFolder(P, f)
  for _, w in ipairs(storage(P, f)) do if not validChip(w) then return false end end
  return true
end
local function equipped(P)
  local e = mem.u8(P[0x74] + 0x2D) + 1
  return e <= FOLDERS and e or 1
end
-- typed by the player (CHG NAME): 8 characters, two bytes each
local function folderName(f)
  local out = {}
  for k = 0, 7 do
    local b = mem.u8(FOLDERNAMES + 0x20 * (f - 1) + 2 * k)
    if b >= 0xE0 then break end
    out[#out + 1] = ch(b)
  end
  local n = tidy(table.concat(out))
  return n ~= "" and n or ("Folder" .. f)
end

local function folderPage(ui, P, out)
  local eq = equipped(P)
  local has = { true, fullFolder(P, 2), fullFolder(P, 3) }
  local f = tonumber(ui.folder) or eq
  if not has[f] then f = 1 end
  local list = storage(P, f)
  local sel = math.floor(tonumber(ui.slot) or 0)
  if sel < 0 or sel > 29 then sel = 0 end
  local n = P[0x74]
  local reg = mem.u8(n + 0x2E + f - 1)
  local tag1, tag2 = mem.u8(n + 0x56 + 2 * (f - 1)), mem.u8(n + 0x57 + 2 * (f - 1))
  if tag1 > 29 or tag2 > 29 then tag1, tag2 = 255, 255 end
  local rows = {}
  for k = 0, 29 do
    local w = list[k + 1]
    local row = { slot = k, name = "---", code = "", on = (k == sel), reg = k == reg, tag = k == tag1 or k == tag2 }
    if validChip(w) then
      local id = w & 0x1FF
      local mb = mem.u8(rec(id) + 8)
      row.name, row.code, row.icon, row.el = chipName(id), letter(w >> 9), icon(id), element(id)
      row.long = #row.name > 8
      row.mb1 = mb >= 10 and ("asset:ui/n-" .. (mb // 10) .. ".png") or nil
      row.mb2 = "asset:ui/n-" .. (mb % 10) .. ".png"
    end
    rows[#rows + 1] = row
  end
  local w = list[sel + 1]
  out.folder = rows
  out.chip = card(validChip(w) and (w & 0x1FF) or 0, validChip(w) and letter(w >> 9) or "")
  out.folderName, out.regMem = folderName(f), mem.u8(n + 0x09) .. "MB"
  for i = 1, FOLDERS do
    out["f" .. i .. "has"] = has[i]
    out["f" .. i .. "name"] = has[i] and folderName(i) or ""
    out["f" .. i .. "on"] = f == i
    out["f" .. i .. "eq"] = has[i] and eq == i
  end
  out.fno = f
  out.canEquip = onField(P) and eq ~= f
  out.plainPack = not out.canEquip
end

-- ---- Chip Pack: owned copies per chip and code, less the ones in any folder ----------------------------------------
local SORTS = {
  id = function(a, b) if a.libno ~= b.libno then return a.libno < b.libno end return a.key < b.key end,
  abc = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end,
  code = function(a, b)
    if a.codeNo ~= b.codeNo then return a.codeNo < b.codeNo end
    if a.libno ~= b.libno then return a.libno < b.libno end
    return a.key < b.key
  end,
  atk = function(a, b) if a.atk ~= b.atk then return a.atk > b.atk end return a.key < b.key end,
  mb = function(a, b) if a.mb ~= b.mb then return a.mb < b.mb end return a.key < b.key end,
  qty = function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.key < b.key end,
}

local function packList(P)
  local data = mem.read(P[0x4C], 12 * (OWNED_MAX + 1))
  local used = {}
  for f = 1, FOLDERS do
    for _, w in ipairs(storage(P, f)) do used[w] = (used[w] or 0) + 1 end
  end
  local list = {}
  for id = 1, OWNED_MAX do
    local a, b, c, d = data:byte(12 * id + 1, 12 * id + 4)
    -- class 0..2: Standard, Mega, Giga (the rest are Program Advances and unused records)
    if a + b + c + d > 0 and mem.u8(rec(id) + 7) <= 2 and chipName(id) ~= "" then
      local counts = { a, b, c, d }
      for k = 1, 4 do
        local code = counts[k] > 0 and mem.u8(rec(id) + k - 1) or 255
        local qty = code <= 26 and counts[k] - (used[id | code << 9] or 0) or 0
        if qty > 0 then
          list[#list + 1] = { id = id, key = id * 4 + k - 1, codeNo = code, qty = qty }
        end
      end
    end
  end
  return list
end

local function packPage(ui, P, out)
  local sort = SORTS[ui.sort] and ui.sort or "id"
  local list = packList(P)
  for _, e in ipairs(list) do
    if sort == "id" or sort == "code" then e.libno = mem.u16(rec(e.id) + 28)
    elseif sort == "abc" then e.name = chipName(e.id)
    elseif sort == "atk" then e.atk = attack(e.id)
    elseif sort == "mb" then e.mb = mem.u8(rec(e.id) + 8) end
  end
  table.sort(list, SORTS[sort])
  -- a late game owns several hundred chip and code pairs: PACK_MAX of them a page
  local pages = math.max(1, (#list + PACK_MAX - 1) // PACK_MAX)
  local at = math.floor(tonumber(ui.pkPage) or 0) % pages
  local want, sel, rows = tonumber(ui.pk), nil, {}
  for i = at * PACK_MAX + 1, math.min(#list, (at + 1) * PACK_MAX) do
    local e = list[i]
    local mb = mem.u8(rec(e.id) + 8)
    rows[#rows + 1] = { slot = e.key, id = e.id, name = chipName(e.id), code = letter(e.codeNo), icon = icon(e.id),
                        el = element(e.id), count = tostring(e.qty), on = e.key == want,
                        mb1 = mb >= 10 and ("asset:ui/n-" .. (mb // 10) .. ".png") or nil,
                        mb2 = "asset:ui/n-" .. (mb % 10) .. ".png" }
    rows[#rows].long = #rows[#rows].name > 8
    if e.key == want then sel = rows[#rows] end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.pack, out.chip = rows, card(sel and sel.id or 0, sel and sel.code or "")
  out.morePages, out.packNext = pages > 1, (at + 1) % pages
  out.packMore = pages > 1 and ((at * PACK_MAX + 1) .. "-" .. (at * PACK_MAX + #rows) .. " >") or ""
  out["so_" .. sort] = true
end

-- ---- Library: three bit arrays; a chip in any of them is named, one in the first was owned (icon) ------------------
local TABNAMES = { "StdChip", "MegaChip", "GigaChip" }
local libLists
local function libraryLists()
  if libLists then return libLists end
  local byNo = {}
  for id = 1, CHIP_MAX do
    local n = mem.u16(rec(id) + 28)
    if n > 0 and mem.u8(rec(id) + 7) <= 2 and not byNo[n] then byNo[n] = id end
  end
  libLists = {}
  for t, ranges in ipairs(TABS) do
    local l = {}
    for _, r in ipairs(ranges) do
      for n = r[1], r[2] do if byNo[n] then l[#l + 1] = byNo[n] end end
    end
    libLists[t] = l
  end
  return libLists
end
local function libBits(P)
  local a = P[0x44] + 0x3C4
  return mem.read(a, 64), mem.read(a + 0x40, 64), mem.read(a + 0x80, 64)
end
local function bit(s, id) return ((s:byte((id >> 3) + 1) or 0) & (0x80 >> (id & 7))) ~= 0 end

local function libraryPage(ui, P, out)
  local lists = libraryLists()
  local got, b, c = libBits(P)
  local tab = tonumber(ui.libTab) or 1
  if not lists[tab] then tab = 1 end
  local want, rows, sel, n = tonumber(ui.lib), {}, nil, 0
  for k, id in ipairs(lists[tab]) do
    local known = bit(got, id) or bit(b, id) or bit(c, id)
    if known or tab < 3 then                       -- the GigaChip tab lists only what you know of
      local row = { id = id, no = tostring(tab < 3 and k or #rows + 1), name = "??", on = false }
      if known then
        n = n + 1
        row.name = chipName(id)
        row.long = #row.name > 8
        row.icon = bit(got, id) and icon(id) or nil
        row.stars = "asset:ui/stars-" .. math.min(mem.u8(rec(id) + 5) + 1, 5) .. ".png"
        if want == id then sel = row end
      end
      rows[#rows + 1] = row
    end
  end
  if not sel then for _, r in ipairs(rows) do if r.name ~= "??" then sel = r; break end end end
  if sel then sel.on = true end
  out.library, out.libName = rows, TABNAMES[tab]
  out.libCount = tab < 3 and (n .. "/" .. #lists[tab]) or tostring(n)
  out["lt" .. tab] = true
  out.noLib = #rows == 0
  out.lchip = card(sel and sel.id or 0)
end

-- ---- Delete Time --------------------------------------------------------------------------------------------------
-- record slot k is attack row k; names are the navis' chips. 16 is a navi no screen of the game has shown
local NAVICHIP = { [0] = 227, 230, 233, 236, 239, 242, 245, 248, 251, 254, 224, 257, 260, 263, 266, 269, false, 272 }
local ORDER = { 0, 1, 2, 3, 4, 11, 12, 13, 14, 15, 10, 17, 5, 6, 7, 8, 9 }
local function has(f) return f > 0 and f < 0xFFFF end
local function timeText(f)
  if not has(f) then return "-:--:--" end
  return string.format("%d:%02d:%02d", f // 3600, f // 60 % 60, f % 60 * 100 // 60)
end
local function tier(f)
  if not has(f) then return 10 end
  local function bcd(v) return (v // 10) * 16 + v % 10 end
  local key = bcd(math.min(f // 60, 99)) * 256 + bcd(f % 60 * 100 // 60)
  for i = 0, 9 do if key <= mem.u32(R.TIERS + 4 * i) then return i end end
  return 10
end
local function recordRows()
  local rows = {}
  for _, k in ipairs(ORDER) do
    local my, total = mem.u16(MYTIME + 2 * k), mem.u16(TOTALTIME + 2 * k)
    -- only navis with a time: the others stay unnamed
    if (has(my) or has(total)) and NAVICHIP[k] then
      local name = chipName(NAVICHIP[k])
      rows[#rows + 1] = { name = name, long = #name > 8, mine = timeText(my), rs = timeText(total),
                          atk = tostring(mem.u16(R.NAVIATK + 22 * k + 2 * tier(total))) }
    end
  end
  return rows
end
local function recordsPage(ui, P, out)
  out.records = recordRows()
  out.noRecords = #out.records == 0
end

-- ---- MegaMan: HP, buster levels, NaviCust --------------------------------------------------------------------------
-- the game's six program colours { fill, shade }: white, yellow, pink, red, blue, green
local COLOURS = {
  { "#dedede", "#bdbdbd" }, { "#dede00", "#bdbd00" }, { "#de8cc6", "#bd6ba5" },
  { "#de1000", "#bd0000" }, { "#2984de", "#0863bd" }, { "#18c600", "#00a500" },
}
local GREY, EMPTY = { "#94949c", "#6b6b73" }, { "#10526b", "#08425a" }
-- R.NCPARTS: 16 bytes a (program * 4 + variant): +1 = 1 for a plus part (textured), +3 = colour 1..6
local function partStyle(b)
  local e = R.NCPARTS + 16 * b
  return COLOURS[mem.u8(e + 3)] or GREY, mem.u8(e + 1) == 1
end

-- the grid is 7 x 7 in RAM: the memory map sits at rows / columns 1.. inside a ring parts may hang into. ExpMemry
-- (item 113) widens it: 0 = 4 x 4, 1 = 5 x 4, 2 = 5 x 5
local EXPMEM_ITEM = 113
local function navicust(P, want)
  local exp = mem.u8(P[0x50] + EXPMEM_ITEM)
  local w, h = exp >= 1 and 5 or 4, exp >= 2 and 5 or 4
  local grid, used = {}, {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local v = mem.u8(P[0x58] + (y + 1) * 7 + x + 1)
      if v > 25 then v = 0 end
      grid[y * w + x] = v
    end
  end
  for i = 0, 48 do
    local v = mem.u8(P[0x58] + i)
    if v >= 1 and v <= 25 then used[v] = true end
  end
  local parts, color, plus, sel = {}, {}, {}, nil
  for k = 1, 25 do
    local b = mem.u8(P[0x5C] + 8 * (k - 1))
    if used[k] and b >= 4 then
      color[k], plus[k] = partStyle(b)
      local p = { n = k, id = b >> 2, name = ncName(b >> 2), color = color[k][1], on = want == k }
      parts[#parts + 1] = p
      if p.on then sel = p end
    end
  end
  local cells = {}
  for i = 0, w * h - 1 do
    local v = grid[i]
    local c = v > 0 and (color[v] or GREY) or EMPTY
    cells[#cells + 1] = { color = c[1], edge = c[2], tex = plus[v] and "asset:ui/nc-tex.png" or "" }
  end
  return cells, parts, sel, w, h
end

local function setBoard(out, w, h) out["nc" .. w .. h] = true end

local function megamanPage(ui, P, out, hp, max)
  local n = P[0x74]
  out.hpText = hp .. "/" .. max
  out.atkLv, out.spdLv, out.chgLv = mem.u8(n + 1) + 1, mem.u8(n + 2) + 1, mem.u8(n + 3) + 1
  local cells, _, _, w, h = navicust(P)
  out.cells = cells
  setBoard(out, w, h)
  out.naviArt = face(FACE_MEGAMAN)
  out.regMem, out.megaMax, out.gigaMax = mem.u8(n + 0x09) .. "MB", tostring(mem.u8(n + 0x0B)), tostring(mem.u8(n + 0x0C))
end

local function navicustPage(ui, P, out)
  local cells, parts, sel, w, h = navicust(P, tonumber(ui.ncp))
  setBoard(out, w, h)
  if not sel and parts[1] then sel = parts[1]; sel.on = true end
  out.cells, out.parts = cells, parts
  for i = 1, 4 do
    local c = COLOURS[mem.u8(LEGEND + i - 1)]
    out["leg" .. i] = c and c[2] or "transparent"
  end
  out.part = { desc = sel and ncDesc(sel.id) or "" }
end

-- ---- SubChips and key items ----------------------------------------------------------------------------------------
local function itemCount(P, id) return mem.u8(P[0x50] + id) end

local function itemsPage(ui, P, out, hp, max)
  local want = tonumber(ui.item)
  local cap = math.min(itemCount(P, SUBMAX_ITEM), 9)
  local subs, keys, sel, key = {}, {}, nil, nil
  for id = SUB_FIRST, SUB_LAST do
    local c = math.min(itemCount(P, id), 9)
    local r = { id = id, name = itemName(id), c1 = "asset:ui/n-" .. c .. ".png", c2 = "asset:ui/n-" .. cap .. ".png",
                on = want == id }
    subs[#subs + 1] = r
    if r.on then sel = r end
  end
  -- ids from 108 up are memories and counts, not key items
  for id = 0, 107 do
    if itemCount(P, id) > 0 then
      local name = itemName(id)
      if name ~= "" then
        keys[#keys + 1] = { id = id, name = name, on = want == id }
        if want == id then key = keys[#keys] end
      end
    end
  end
  out.hpText, out.subs, out.keys = hp .. "/" .. max, subs, keys
  if key then
    local desc = itemDesc(key.id)
    if desc:find("In%-Hand:$") then desc = desc .. " " .. itemCount(P, key.id) end
    out.sel = { id = key.id, name = key.name, desc = desc, canUse = false }
    return
  end
  if not sel then sel = subs[1]; sel.on = true end
  local id = sel.id
  out.sel = {
    id = id, name = sel.name, desc = subDesc(id),
    canUse = (id == SUB_FIRST or id == SUB_FIRST + 1) and itemCount(P, id) > 0 and onField(P) and hp < max,
  }
end

-- ---- E-mail ---------------------------------------------------------------------------------------------------------
local function mailIds()
  local ids = {}
  for i = 0, 127 do
    local v = mem.u8(MAIL_LIST + i)
    if v >= 0x80 then break end
    ids[#ids + 1] = v
  end
  return ids                                       -- newest first, like the game's list
end
local function sender(id) return cached("ms", id, function(i) return blockText(R.MAILHDR, 2 * i, 20) end) end
local function subject(id) return cached("mt", id, function(i) return blockText(R.MAILHDR, 2 * i + 1, 24) end) end
-- a body can be a jump to another one (F0 00 xx), and its words come after the script that sets the sender up (E8 10)
local function mailStart(u8, p)
  if u8(p) == 0xF0 and u8(p + 1) == 0 then
    local to = u8(p + 2)
    p = 4 + (u8(4 + 2 * to) | (u8(5 + 2 * to) << 8))
  end
  for q = p, p + 31 do
    if u8(q) == 0xE8 and u8(q + 1) == 0x10 then return q + 2 end
  end
  return p
end
local function mailBody(id)
  return cached("mb", id, function(i)
    local text, stop = blockText(R.MAILBODY, i, 1500, mailStart)
    -- F1 opens a choice menu only the game can run
    if stop == 0xF1 then text = text .. " Open this mail in the game to pick a topic." end
    return text
  end)
end

local function mailPage(ui, P, out)
  local ids, want = mailIds(), tonumber(ui.mail)
  local rows, sel = {}, nil
  for k, id in ipairs(ids) do
    rows[#rows + 1] = { id = id, subject = subject(id), from = sender(id), on = want == id, odd = k % 2 == 0 }
    if want == id then sel = rows[#rows] end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.mails = rows
  out.noMails = #rows == 0
  if not sel then out.mail = { sender = "", body = "" } return end
  out.mail = { sender = sel.from, body = mailBody(sel.id) }
end

-- ---- alerts: a new mail or a newly owned chip (not on the first tick, nor when a load changes many at once) --------
local lastMail, lastSeen, alert, alertTicks = nil, nil, nil, 0
local function watch(P)
  local ids = mailIds()
  local nm, ns = #ids, 0
  local got = libBits(P)
  for i = 1, #got do
    local b = got:byte(i)
    while b > 0 do ns = ns + (b & 1); b = b >> 1 end
  end
  if lastMail and nm > lastMail and nm - lastMail <= 2 then
    alert, alertTicks = { text = "New mail from " .. sender(ids[1]) .. "!", page = "mail" }, 24
  elseif lastSeen and ns > lastSeen and ns - lastSeen <= 2 then
    alert, alertTicks = { text = "New chip data in the Library!", page = "library" }, 24
  end
  lastMail, lastSeen = nm, ns
  if alertTicks > 0 then alertTicks = alertTicks - 1 else alert = nil end
end

-- ---- update ---------------------------------------------------------------------------------------------------------
local TABOF = { pack = "folder", navicust = "megaman", records = "megaman" }
local PAGEFN = { folder = folderPage, pack = packPage, library = libraryPage, megaman = megamanPage, mail = mailPage,
                 items = itemsPage, navicust = navicustPage, records = recordsPage }

-- every key the layout binds, so a page that is not live yet shows empty windows rather than raw {names}
local ART = {}
for _, n in ipairs({ "folder", "pack", "library", "megaman", "mail", "items", "navicust", "records", "settings", "waiting" }) do
  ART[n] = "asset:ui/bg-" .. n .. ".png"
end

local function blank()
  return {
    art = ART, leg1 = "transparent", leg2 = "transparent", leg3 = "transparent", leg4 = "transparent",
    title = "BATTLE NETWORK 6", packMore = "", packNext = 0, folderName = "", regMem = "", f1name = "", f2name = "", f3name = "",
    libName = "", libCount = "", hpText = "", alertText = "", atkLv = "-", spdLv = "-", chgLv = "-",
    megaMax = "", gigaMax = "",
    chip = { atk = "", desc = "", code = "" }, lchip = { atk = "", desc = "", code = "" },
    mail = { sender = "", body = "" }, sel = { desc = "", name = "" }, part = { desc = "" }, plainPack = true,
    folder = {}, pack = {}, library = {}, cells = {}, records = {}, mails = {}, subs = {}, keys = {}, parts = {},
  }
end

local function baseUpdate(ui)
  local page = (PAGEFN[ui.page] or ui.page == "settings") and ui.page or "folder"
  local out = blank()
  local alerts = ui.alerts ~= "off"
  out.alertsOn, out.alertsLabel, out.alertsNext = alerts, alerts and "ON" or "OFF", alerts and "off" or "on"
  local P, hp, max = live()
  if not P then
    lastMail, lastSeen, alert, alertTicks = nil, nil, nil, 0
    local open = tostring(ui.openEarly) == "1"
    out.waiting, out.ready = not open, open
  else
    out.waiting, out.ready = false, true
    watch(P)
    if not alerts then alert, alertTicks = nil, 0 end
    out.alertText = alert and alert.text or ""
    out.alertMail, out.alertLib = alert ~= nil and alert.page == "mail", alert ~= nil and alert.page == "library"
    if PAGEFN[page] then PAGEFN[page](ui, P, out, hp, max) end
  end
  if out.ready then out["nav_" .. (TABOF[page] or page)] = true end
  return out
end

local lastGood
function update(ui)
  local ok, r = pcall(baseUpdate, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood
  end
  return r
end

-- another build with the same game code would read garbage
function probe()
  if mem.read(0x080000AC, 4) ~= "BR5P" or chipName(1) ~= "Cannon" or mem.u32(R.TIERS) ~= 0x1000 then
    return false, "This pack reads Mega Man Battle Network 6: Cybeast Gregar (Europe)."
  end
  return true
end

-- ---- taps that change the game (memory-write), only on the field or the PET's first screen, never in battle --------------------------
actions = {}
-- use a MiniEnrg (50 HP) or a FullEnrg (max HP): heal, then one fewer
function actions.useSub(id)
  id = tonumber(id)
  if id ~= SUB_FIRST and id ~= SUB_FIRST + 1 then return end
  local P, hp, max = live()
  if not P or not onField(P) then return end
  local n = itemCount(P, id)
  if n < 1 or hp >= max then return end
  mem.write16(P[0x74] + 0x40, id == SUB_FIRST and math.min(max, hp + 50) or max)
  mem.write8(P[0x50] + id, n - 1)
end

function actions.equipFolder(f)
  f = tonumber(f)
  local P = live()
  if not P or not onField(P) or not f or f < 1 or f > FOLDERS or not fullFolder(P, f) then return end
  mem.write8(P[0x74] + 0x2D, math.floor(f) - 1)
end
