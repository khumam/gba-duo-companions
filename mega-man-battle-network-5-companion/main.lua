-- Mega Man Battle Network 5: Team Colonel and Team ProtoMan (USA). Every address and how it was checked: NOTES.md.
-- Live from RAM through the game's pointer table: no save needed. Writes only on a tap, on the field.

local TOOLKIT = 0x0200A43C                    -- +offset = a pointer into the save block (same offsets as BN4)
local MAIL_LIST, SCREEN = 0x02007320, 0x0200B160
-- Delete Time: 18 u16 slots. 0..5 Team ProtoMan's navis, 6..11 Team Colonel's, 12..17 both games'
local MYTIME, TOTALTIME = 0x02000ED2, 0x02002672

-- the two teams differ in where the ROM keeps its tables and in which navis are theirs
local VERSIONS = {
  BRKE = {
    team = 6, art = "ui/",
    -- "ef 05 ff NN" in a mail: Colonel reads entry NN in its place, ProtoMan reads on
    mailJump = true,
    -- the library numbers the Std / Mega / Giga tabs count
    tabs = { { { 1, 180 } }, { { 181, 201 }, { 220, 258 } }, { { 268, 273 } } },
    CHIPS = 0x0801E210, ICON_PAL = 0x0874BDBC, ELEM = 0x086FA788, ELEMPAL = 0x086E82D0,
    NAMES = { 0x08736084, 0x08736AB8 }, DESCS = { 0x08737018, 0x08739744 },
    ITEMNAMES = 0x08759B0C, SUBDESCS = 0x086EB548, NCNAMES = 0x0875A6BC, NCDESCS = 0x0875A8A0, KEYDESCS = 0x08759E6C,
    MAILHDR = 0x086ED954, MAILBODY = 0x086EBEAC, TIERS = 0x0800E934, NAVIATK = 0x0801D290,
    MUGS = 0x08032EFC, MAILFACE = 0x0812FCCA, NCPARTS = 0x0813D628, FOLDERNAMES = 0x086EAB5C,
  },
  BRBE = {
    team = 0, art = "ui/pm/", mailJump = false,
    tabs = { { { 1, 180 } }, { { 181, 219 }, { 238, 258 } }, { { 262, 267 } } },
    CHIPS = 0x0801E214, ICON_PAL = 0x0874AAB8, ELEM = 0x086F94CC, ELEMPAL = 0x086E700C,
    NAMES = { 0x08734DC8, 0x087357FC }, DESCS = { 0x08735D5C, 0x08738488 },
    ITEMNAMES = 0x08758808, SUBDESCS = 0x086EA290, NCNAMES = 0x087593B8, NCDESCS = 0x0875959C, KEYDESCS = 0x08758B68,
    MAILHDR = 0x086EC69C, MAILBODY = 0x086EABF4, TIERS = 0x0800E93C, NAVIATK = 0x0801D294,
    MUGS = 0x08032EF8, MAILFACE = 0x0812FBE2, NCPARTS = 0x0813D540, FOLDERNAMES = 0x086E98A4,
  },
}
local CODE = mem.read(0x080000AC, 4)
local R = VERSIONS[CODE] or VERSIONS.BRKE
local CHIP_MAX, PACK_MAX = 339, 150
local OWNED_MAX = 319                           -- the chip count table ends here: the item counts follow it
local FACES, FACE_MEGAMAN, FACE_MAILS = 92, 48, 38   -- the mail face table stops at mail 37
local FOLDERS = 3
local FOLDERIDS = 0x020026A0                    -- u8 per folder, low nibble: its name in R.FOLDERNAMES
local SUB_FIRST, SUB_LAST, SUBMAX_ITEM = 112, 117, 101

-- ---- pointers -----------------------------------------------------------------------------------------------------
local function inEwram(p) return p >= 0x02000000 and p < 0x0203F000 end
local function pointers()
  local P = {}
  for _, o in ipairs({ 0x40, 0x48, 0x4C, 0x50, 0x54, 0x5C, 0x60, 0x78 }) do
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
  local hp, max = mem.u16(P[0x78] + 0x40), mem.u16(P[0x78] + 0x42)
  if max == 0 or max > 3000 or hp > max then return nil end
  return P, hp, max
end
local function onField() return mem.u8(SCREEN) == 4 end

-- ---- text: space 00, digits 01-0A, A-Z 0B-24, * 25, a-z 26-3F; E9 new line -----------------------------------------
local PUNCT = { [0x93] = "-", [0x96] = ":", [0x98] = "?", [0x99] = "+", [0x9D] = "!", [0x9E] = "SP", [0x9F] = "DS",
                [0x95] = "=", [0xA0] = "&", [0xA1] = ",", [0xA3] = ".", [0xA6] = "'", [0xA7] = "\"", [0xA9] = "/" }
local function ch(b)
  if b == 0 then return " " end
  if b <= 10 then return tostring(b - 1) end
  if b <= 0x24 then return string.char(65 + b - 0x0B) end
  if b == 0x25 then return "*" end
  if b <= 0x3F then return string.char(97 + b - 0x26) end
  return PUNCT[b] or ""
end
local function tidy(t) return (t:gsub(" +", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
-- `get(i)` is the i-th byte of one entry. Pages end E7 xx; F2 starts the next one; E4 xx is a two-byte glyph (2E the
-- ellipsis); EB / EC are 4-byte commands in the middle of a text; any other command ends it
local function decode(get, max)
  local out, i = {}, 0
  while i < max do
    local b = get(i)
    if b == 0xE4 then
      if get(i + 1) == 0x2E then out[#out + 1] = "..." end
      i = i + 1
    elseif b == 0xEB or b == 0xEC then i = i + 3
    elseif b == 0xE9 then out[#out + 1] = " "
    elseif b == 0xE7 then
      if get(i + 2) ~= 0xF2 then break end
      out[#out + 1], i = " ", i + 2
    elseif b >= 0xE0 then break
    else out[#out + 1] = ch(b) end
    i = i + 1
  end
  return tidy(table.concat(out))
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
  local function start(n) return 4 + (u8(4 + 2 * n) | (u8(5 + 2 * n) << 8)) end
  local p = start(id)
  if u8(p) == 0xEA then p = p + 4 end   -- a flag check in front
  -- "ef 05 ff NN": a jump to entry NN, taken by Team Colonel only
  if u8(p) == 0xEF and u8(p + 1) == 0x05 and u8(p + 2) == 0xFF then p = R.mailJump and start(u8(p + 3)) or p + 4 end
  p = p + (skip and skip(u8(p)) or 0)
  return decode(function(i) return u8(p + i) end, max)
end

local function chipText(tables, id) if id < 256 then return entry(tables[1], id) end return entry(tables[2], id - 256) end
local function chipName(id) return cached("cn", id, function(i) return romText(chipText(R.NAMES, i), 16) end) end
local function chipDesc(id)
  return cached("cd", id, function(i)
    local a = chipText(R.DESCS, i)
    if mem.u8(a) == 0xE8 then a = a + 7 end   -- layout codes in front
    return romText(a, 90)
  end)
end
local function itemName(id) return cached("in", id, function(i) return romText(entry(R.ITEMNAMES, i), 16) end) end
local function subDesc(id)
  return cached("sd", id, function(i) return blockText(R.SUBDESCS, i - SUB_FIRST, 60) end)
end
local function keyDesc(id)
  return cached("kd", id, function(i)
    return blockText(R.KEYDESCS, i, 200, function(b) return b == 0xF7 and 16 or 0 end)
  end)
end
local function ncName(id) return cached("nn", id, function(i) return romText(entry(R.NCNAMES, i), 16) end) end
local function ncDesc(id)
  return cached("nd", id, function(i)
    return blockText(R.NCDESCS, i, 80, function(b) return b == 0xE8 and 5 or 0 end)
  end)
end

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
  if e > 12 then return nil end
  return image({ tiles = R.ELEM + 128 * e, palette = elemPal(), width = 16, height = 16 })
end
local function picture(id)
  local t, p = mem.u32(rec(id) + 36), mem.u32(rec(id) + 40)
  if not (romPtr(t) and romPtr(p)) then return nil end
  return image({ tiles = t, palette = p, width = 56, height = 48 })
end
local function attack(id) local a = mem.u16(rec(id) + 26) return a < 1000 and a or 0 end
local function letter(c) if c == 26 then return "*" end if c < 26 then return string.char(65 + c) end return "" end
local function card(id)
  if not id or id < 1 then return { atk = "", desc = "" } end
  local a = attack(id)
  return { picture = picture(id), el = element(id), atk = a > 0 and tostring(a) or "", desc = chipDesc(id) }
end

-- ---- faces: a sprite per face, [header][+4: offsets of tiles, palettes, ...]; 40 x 48 in four parts -----------------
local FACEPARTS = { { x = 0, y = 0, w = 32, h = 32, tile = 0, bank = 0 }, { x = 32, y = 0, w = 8, h = 32, tile = 16, bank = 0 },
                    { x = 0, y = 32, w = 32, h = 16, tile = 20, bank = 0 }, { x = 32, y = 32, w = 8, h = 16, tile = 28, bank = 0 } }
local function face(k)
  if not k or k >= FACES then return nil end
  local a = mem.u32(R.MUGS + 4 * k)
  if a >> 24 ~= 0x08 then return nil end
  local tiles, pal, after = a + 4 + mem.u32(a + 8), a + 4 + mem.u32(a + 12), a + 4 + mem.u32(a + 16)
  -- a block with two palettes is drawn with the second
  local ok, img = pcall(gfx.sprite, { tiles = tiles + 4, palette = pal + (after - pal >= 0x44 and 36 or 4),
                                      width = 40, height = 48, parts = FACEPARTS })
  return ok and img or nil
end

-- ---- folders: 3 x 30 x u16 (id | code << 9) -----------------------------------------------------------------------
local function storage(P, f)
  local t = {}
  for k = 0, 29 do t[k + 1] = mem.u16(P[0x4C] + 0x3C * (f - 1) + 2 * k) end
  return t
end
local function validChip(w) local id = w & 0x1FF return id >= 1 and id <= CHIP_MAX end
local function fullFolder(P, f)
  for _, w in ipairs(storage(P, f)) do if not validChip(w) then return false end end
  return true
end
local function equipped(P)
  local e = mem.u8(P[0x78] + 0x2D) + 1
  return e <= FOLDERS and e or 1
end

local function folderName(f)
  return cached("fn", mem.u8(FOLDERIDS + f - 1) & 0xF, function(i) return romText(entry(R.FOLDERNAMES, i), 12) end)
end

local function folderPage(ui, P, out)
  local eq = equipped(P)
  local has = { true, fullFolder(P, 2), fullFolder(P, 3) }
  local f = tonumber(ui.folder) or eq
  if not has[f] then f = 1 end
  local list = storage(P, f)
  local sel = math.floor(tonumber(ui.slot) or 0)
  if sel < 0 or sel > 29 then sel = 0 end
  local rows = {}
  for k = 0, 29 do
    local w = list[k + 1]
    local row = { slot = k, name = "---", code = "", on = (k == sel) }
    if validChip(w) then
      local id = w & 0x1FF
      local mb = mem.u8(rec(id) + 8)
      row.name, row.code, row.icon, row.el = chipName(id), letter(w >> 9), icon(id), element(id)
      row.mb1 = mb >= 10 and ("asset:ui/n-" .. (mb // 10) .. ".png") or nil
      row.mb2 = "asset:ui/n-" .. (mb % 10) .. ".png"
    end
    rows[#rows + 1] = row
  end
  local w = list[sel + 1]
  out.folder, out.chip = rows, card(validChip(w) and (w & 0x1FF) or 0)
  out.folderName, out.folderEq = folderName(f), eq == f
  out.f1on, out.f2on, out.f3on = f == 1, f == 2, f == 3
  out.hasF3 = has[3]
  out.fno = f
  out.canEquip = onField() and eq ~= f
  out.plainPack = not out.canEquip
end

-- ---- Chip Pack: owned copies per chip and code, less the ones in any folder ----------------------------------------
local SORTS = {
  id = function(a, b) if a.libno ~= b.libno then return a.libno < b.libno end return a.key < b.key end,
  abc = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end,
  code = function(a, b) if a.codeNo ~= b.codeNo then return a.codeNo < b.codeNo end return a.key < b.key end,
  atk = function(a, b) if a.atk ~= b.atk then return a.atk > b.atk end return a.key < b.key end,
  mb = function(a, b) if a.mb ~= b.mb then return a.mb < b.mb end return a.key < b.key end,
  qty = function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.key < b.key end,
}

local function packList(P)
  local data = mem.read(P[0x50], 12 * (OWNED_MAX + 1))
  local used = {}
  for f = 1, 3 do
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
    if sort == "id" then e.libno = mem.u16(rec(e.id) + 28)
    elseif sort == "abc" then e.name = chipName(e.id)
    elseif sort == "atk" then e.atk = attack(e.id)
    elseif sort == "mb" then e.mb = mem.u8(rec(e.id) + 8) end
  end
  table.sort(list, SORTS[sort])
  local want, sel, rows = tonumber(ui.pk), nil, {}
  for _, e in ipairs(list) do
    if #rows < PACK_MAX or e.key == want then
      rows[#rows + 1] = { slot = e.key, id = e.id, name = chipName(e.id), code = letter(e.codeNo), icon = icon(e.id),
                          el = element(e.id), count = tostring(e.qty), on = e.key == want }
      if e.key == want then sel = rows[#rows] end
    end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.pack, out.chip = rows, card(sel and sel.id or 0)
  out.packMore = #list > #rows and (#rows .. " of " .. #list) or ""
  out["so_" .. sort] = true
end

-- ---- Library ------------------------------------------------------------------------------------------------------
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
  for t, ranges in ipairs(R.tabs) do
    local l = {}
    for _, r in ipairs(ranges) do
      for n = r[1], r[2] do if byNo[n] then l[#l + 1] = byNo[n] end end
    end
    libLists[t] = l
  end
  return libLists
end
local function seenBits(P) return mem.read(P[0x48] + 0x2D0, 48) end
local function seen(bits, id) return ((bits:byte((id >> 3) + 1) or 0) & (0x80 >> (id & 7))) ~= 0 end

local function libraryPage(ui, P, out)
  local lists, bits = libraryLists(), seenBits(P)
  local tab = tonumber(ui.libTab) or 1
  if not lists[tab] then tab = 1 end
  local want, rows, sel, n = tonumber(ui.lib), {}, nil, 0
  for k, id in ipairs(lists[tab]) do
    local row = { id = id, no = tostring(k), name = "??", on = false }
    if seen(bits, id) then
      n = n + 1
      row.name, row.icon = chipName(id), icon(id)
      row.stars = "asset:ui/stars-" .. math.min(mem.u8(rec(id) + 5) + 1, 5) .. ".png"
      if want == id then sel = row end
    end
    rows[#rows + 1] = row
  end
  if not sel then for _, r in ipairs(rows) do if r.icon then sel = r; break end end end
  if sel then sel.on = true end
  out.library, out.libName, out.libCount = rows, TABNAMES[tab], n .. "/" .. #lists[tab]
  out["lt" .. tab] = true
  out.lchip = card(sel and sel.id or 0)
end

-- ---- Delete Time --------------------------------------------------------------------------------------------------
-- record slot k is attack row k; names are the navis' chips
local NAVICHIP = { [0] = 239, 224, 230, 227, 233, 236, 245, 248, 242, 251, 254, 257, 260, 263, 266, 269, 272, 275 }
local HIDDEN = 12                                 -- ShadeMan: the game lists it only once it has a time
-- the list's order: this game's team, then the shared navis with ShadeMan after BlizMan
local ORDER = {}
for k = R.team, R.team + 5 do ORDER[#ORDER + 1] = k end
for _, k in ipairs({ 13, 12, 14, 15, 16, 17 }) do ORDER[#ORDER + 1] = k end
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
    local met = has(my) or has(total)
    if met or k ~= HIDDEN then
      -- a navi with no time yet stays unnamed
      rows[#rows + 1] = { name = met and chipName(NAVICHIP[k]) or "????????", mine = timeText(my), rs = timeText(total),
                          atk = met and tostring(mem.u16(R.NAVIATK + 22 * k + 2 * tier(total))) or "" }
    end
  end
  return rows
end
local function recordsPage(ui, P, out) out.records = recordRows() end

-- ---- MegaMan: HP, buster levels, NaviCust --------------------------------------------------------------------------
-- the game's six program colours { fill, shade }: white, yellow, pink, red, blue, green
local COLOURS = {
  { "#dedede", "#bdbdbd" }, { "#dede00", "#bdbd00" }, { "#de8cc6", "#bd6ba5" },
  { "#de1000", "#bd0000" }, { "#2984de", "#0863bd" }, { "#18c600", "#00a500" },
}
local GREY, EMPTY = { "#94949c", "#6b6b73" }, { "#185273", "#10425a" }
local LEGEND = 0x020001E8                       -- the four colour numbers over the grid, in the game's order
-- R.NCPARTS: 16 bytes a (program * 4 + variant): +1 = 1 for a plus part (textured), +3 = colour 1..6
local function partStyle(b)
  local e = R.NCPARTS + 16 * b
  return COLOURS[mem.u8(e + 3)] or GREY, mem.u8(e + 1) == 1
end

local function navicust(P, want)
  local grid, used = {}, {}
  for i = 0, 24 do
    local v = mem.u8(P[0x5C] + i)
    if v > 25 then v = 0 end
    grid[i] = v
    if v > 0 then used[v] = true end
  end
  local parts, color, plus, sel = {}, {}, {}, nil
  for k = 1, 25 do
    local b = mem.u8(P[0x60] + 8 * (k - 1))
    if used[k] and b >= 4 then
      color[k], plus[k] = partStyle(b)
      local p = { n = k, id = b >> 2, name = ncName(b >> 2), color = color[k][1], on = want == k }
      parts[#parts + 1] = p
      if p.on then sel = p end
    end
  end
  local cells = {}
  for i = 0, 24 do
    local v = grid[i]
    local c = v > 0 and (color[v] or GREY) or EMPTY
    cells[#cells + 1] = { color = c[1], edge = c[2], tex = plus[v] and "asset:ui/nc-tex.png" or "" }
  end
  return cells, parts, sel
end

local function megamanPage(ui, P, out, hp, max)
  local n = P[0x78]
  out.hpText = hp .. "/" .. max
  out.atkLv, out.spdLv, out.chgLv = mem.u8(n + 1) + 1, mem.u8(n + 2) + 1, mem.u8(n + 3) + 1
  out.cells = navicust(P)
  out.naviArt = face(FACE_MEGAMAN)
  out.hasNavi = true
  local rows = recordRows()
  out.records5 = { rows[1], rows[2], rows[3], rows[4], rows[5] }
end

local function navicustPage(ui, P, out)
  local cells, parts, sel = navicust(P, tonumber(ui.ncp))
  if not sel and parts[1] then sel = parts[1]; sel.on = true end
  out.cells, out.parts, out.hasNavi = cells, parts, true
  for i = 1, 4 do
    local c = COLOURS[mem.u8(LEGEND + i - 1)]
    out["leg" .. i] = c and c[2] or "transparent"
  end
  out.part = { desc = sel and ncDesc(sel.id) or "" }
end

-- ---- SubChips and key items ----------------------------------------------------------------------------------------
local function itemCount(P, id) return mem.u8(P[0x54] + id) end

local function itemsPage(ui, P, out, hp, max)
  local want = tonumber(ui.item)
  local cap = math.min(itemCount(P, SUBMAX_ITEM), 9)
  local subs, keys, sel = {}, {}, nil
  for id = SUB_FIRST, SUB_LAST do
    local c = math.min(itemCount(P, id), 9)
    if c > 0 then
      local r = { id = id, name = itemName(id), c1 = "asset:ui/n-" .. c .. ".png", c2 = "asset:ui/n-" .. cap .. ".png",
                  on = want == id }
      subs[#subs + 1] = r
      if r.on then sel = r end
    end
  end
  if not sel and subs[1] then sel = subs[1]; sel.on = true end
  for id = 0, 95 do
    if itemCount(P, id) > 0 then
      local name = itemName(id)
      if name ~= "" then
        keys[#keys + 1] = { id = id, name = name, on = want == id }
      end
    end
  end
  local key
  for _, r in ipairs(keys) do if r.on then key = r end end
  if key then
    for _, r in ipairs(subs) do r.on = false end
    out.hpText, out.subs, out.keys = hp .. "/" .. max, subs, keys
    out.sel = { id = key.id, name = key.name, desc = keyDesc(key.id), canUse = false }
    return
  end
  local id = sel and sel.id or 0
  out.hpText = hp .. "/" .. max
  out.subs, out.keys = subs, keys
  out.sel = {
    id = id, name = sel and sel.name or "", desc = sel and subDesc(id) or "",
    canUse = (id == SUB_FIRST or id == SUB_FIRST + 1) and onField() and hp < max,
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
local function mailBody(id) return cached("mb", id, function(i) return blockText(R.MAILBODY, i, 1500) end) end

local function mailPage(ui, P, out)
  local ids, want = mailIds(), tonumber(ui.mail)
  local rows, sel = {}, nil
  for k, id in ipairs(ids) do
    rows[#rows + 1] = { id = id, subject = subject(id), on = want == id, odd = k % 2 == 0 }
    if want == id then sel = rows[#rows] end
  end
  if not sel and rows[1] then sel = rows[1]; sel.on = true end
  out.mails = rows
  if not sel then out.mail = { sender = "", body = "" } return end
  local k = sel.id < FACE_MAILS and mem.u8(R.MAILFACE + sel.id) or nil
  out.mail = { sender = sender(sel.id), body = mailBody(sel.id), face = face(k) }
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
  ART[n] = "asset:" .. R.art .. "bg-" .. n .. ".png"
end
ART.etag = "asset:" .. R.art .. "etag.png"

local function blank()
  return {
    art = ART, pm = R.team == 0, leg1 = "transparent", leg2 = "transparent", leg3 = "transparent",
    leg4 = "transparent",
    title = "BATTLE NETWORK 5", packMore = "", folderName = "", libName = "", libCount = "", hpText = "", alertText = "",
    atkLv = "-", spdLv = "-", chgLv = "-",
    chip = { atk = "", desc = "" }, lchip = { atk = "", desc = "" }, mail = { sender = "", body = "" },
    sel = { desc = "", name = "" }, part = { desc = "" }, plainPack = true,
    folder = {}, pack = {}, library = {}, cells = {}, records = {}, records5 = {}, mails = {}, subs = {}, keys = {},
    parts = {},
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
  if not VERSIONS[CODE] or chipName(1) ~= "Cannon" or mem.u32(R.TIERS) ~= 0x1000 then
    return false, "This pack reads Mega Man Battle Network 5: Team Colonel or Team ProtoMan (USA)."
  end
  return true
end

-- ---- taps that change the game (memory-write), only on the field or the PET's first screen --------------------------
actions = {}
-- use a MiniEnrg (50 HP) or a FullEnrg (max HP): heal, then one fewer
function actions.useSub(id)
  id = tonumber(id)
  if id ~= SUB_FIRST and id ~= SUB_FIRST + 1 then return end
  local P, hp, max = live()
  if not P or not onField() then return end
  local n = itemCount(P, id)
  if n < 1 or hp >= max then return end
  mem.write16(P[0x78] + 0x40, id == SUB_FIRST and math.min(max, hp + 50) or max)
  mem.write8(P[0x54] + id, n - 1)
end

function actions.equipFolder(f)
  f = tonumber(f)
  local P = live()
  if not P or not onField() or not f or f < 1 or f > FOLDERS or not fullFolder(P, f) then return end
  mem.write8(P[0x78] + 0x2D, math.floor(f) - 1)
end
