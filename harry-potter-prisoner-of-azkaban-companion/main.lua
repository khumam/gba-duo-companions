-- Harry Potter and the Prisoner of Azkaban (BHTE) companion: Status/Equip, Items, Folio Universitas, Folio Bruti.
-- NOTES.md lists the addresses and how each was checked. Text and graphics are read from the player's ROM.

-- ---- RAM ----------------------------------------------------------------------------------------------------------
local PARTY    = 0x030024F4   -- 0x48 per member: 0 Harry, 1 Hermione, 2 Ron
local PSIZE    = 0x48
local EQUIP    = 0x03003834   -- 6 per member: belt, accessory, gloves, boots, hat, robe; 0xFF empty
local BAG      = 0x030037B0   -- count per item id (worn items not counted)
local SICKLES  = 0x03003180
local BRUTI    = 0x03003190   -- 68: 0 unknown, 1 seen, 3 scanned
local CARDS    = 0x030031D8   -- 10 per category, 51 in all
local ACTORS   = 0x0300338C   -- three party actors, leader first
-- folio screen tiles (packed) and their palettes
local MARKS, MARKPAL = 0x08DEEDD4, 0x08DEE71E
local PIPS, FLAMEPAL, UNLITPAL = 0x08DEF5F4, 0x08DEF062, 0x08DEF042
local PIP_STEP = 700
local FIELD    = 0x0300338F   -- chosen field spell: row of FIELDT
local OBJECTIVE = 0x030027B9  -- string 2340 + this
local TEXT     = 0x030033C0   -- u32 data, offsets, Huffman tree

-- ---- ROM ----------------------------------------------------------------------------------------------------------
local ITEMS    = 0x08060EE4   -- 52 per item
local NITEMS   = 79
local LEVELS   = { [0] = 0x0804FE50, 0x080507B0, 0x08050300 }   -- 12 per level: max SP, max MP, exp, agility byte
local CART     = 0x0804E6B4   -- 32 per creature: +0x10 tiles, header, palette
local CSTATS   = 0x0804F410   -- 24 per creature
local EFFOFF   = { 10, 12, 11, false, 13, false, 15, 14 }   -- spell order Flipendo..Glacius; false = always 100
local FIELDT   = 0x08060BAC   -- 9 x 8: spell, member, required spell level
local HUDT     = 0x08060B2C   -- 16 per field spell: tiles, header, palette

local ACTOR_MEMBER = { [0] = 0, 1, 2, 0, 0, 0, 1, 2 }
local SHORT = { [0] = "Ha", "He", "Ro" }
local CATS = { "Jinx", "Defense", "General", "Hogwarts", "Quidditch", "Special" }
local CATL = { "J", "D", "G", "H", "Q", "S" }
local SLOTS = { "Belt", "Accessory", "Gloves", "Boots", "Hat", "Robe" }
local PEOPLE = { [60] = "Cr", [61] = "Dr", [62] = "Go", [63] = "Lu" }   -- creature entries that are people
local HIDDEN = "?????????"
local NCREATURES = 68

local u8, u16, u32 = mem.u8, mem.u16, mem.u32

-- ---- text (Huffman coded, one set per language) -------------------------------------------------------------------
local strings, stringsFor = {}, nil
-- the font's own codes (not Latin-1), read off the eight languages' text
local GLYPH = {}
do
  local runs = {
    [0x83] = "Ä Å Æ Ç È É", [0x8C] = "Ì Í", [0x95] = "Ö Ø", [0x98] = "Ú Ü ß à á â ã ä å æ ç è é ê ë ì í î ï",
    [0xAB] = "ñ ò ó ô õ ö ø ù ú û ü", [0xB8] = "… ™ œ ®", [0x7B] = "© |", [0x7D] = "¡ ¿",
  }
  for first, chars in pairs(runs) do
    local code = first
    for ch in chars:gmatch("%S+") do GLYPH[code], code = ch, code + 1 end
  end
  GLYPH[0x7C], GLYPH[0xBC] = nil, " "
end

local function str(i)
  local data, offs, tree = u32(TEXT), u32(TEXT + 4), u32(TEXT + 8)
  if data < 0x08000000 or offs < 0x08000000 or tree < 0x08000000 then return "" end
  if stringsFor ~= data then strings, stringsFor = {}, data end
  local s = strings[i]
  if s then return s end
  local p = data + u32(offs + 4 * i)
  local node, bit, byte, out = 0x100, 0, u8(p), {}
  for _ = 1, 4000 do
    node = u16(tree + node * 4 - 0x400 + 2 * ((byte >> bit) & 1))
    bit = bit + 1
    if bit == 8 then bit = 0; p = p + 1; byte = u8(p) end
    if node <= 0xFF then
      if node == 0 then break end
      out[#out + 1] = GLYPH[node] or utf8.char(node)
      node = 0x100
      if #out >= 300 then break end
    end
  end
  s = table.concat(out)
  strings[i] = s
  return s
end

-- ---- graphics -----------------------------------------------------------------------------------------------------
-- Two wrappers: 0x30 = BIOS RLE behind a second header, 0x70 = the game's own LZ + RLE.
local function unpackGfx(p)
  local head = u32(p)
  local kind, size = head & 0xFF, head >> 8
  if size < 32 or size > 0x2000 then return nil end
  local src = mem.read(p + 4, size + size // 4 + 64)
  local out, n, i = {}, 0, 1
  local byte = string.byte
  if kind == 0x30 then
    i = 5
    while n < size do
      local f = byte(src, i); i = i + 1
      if f >= 0x80 then
        local v = byte(src, i); i = i + 1
        for _ = 1, (f & 0x7F) + 3 do n = n + 1; out[n] = v end
      else
        for k = i, i + f do n = n + 1; out[n] = byte(src, k) end
        i = i + f + 1
      end
    end
  elseif kind == 0x70 then
    while n < size do
      local c = byte(src, i); i = i + 1
      if not c or c == 0 then break end
      if c >= 0x80 then
        local b = byte(src, i); i = i + 1
        local len, dist = (b & 31) + 2, (b >> 5) | ((c & 0x7F) << 3)
        if len == 2 then
          local v = byte(src, i); i = i + 1
          for _ = 1, dist + 66 do n = n + 1; out[n] = v end
        else
          for _ = 1, len do n = n + 1; out[n] = out[n - dist] end
        end
      elseif c >= 0x40 then
        local v = byte(src, i); i = i + 1
        for _ = 1, (c & 0x3F) + 3 do n = n + 1; out[n] = v end
      else
        for k = i, i + c - 1 do n = n + 1; out[n] = byte(src, k) end
        i = i + c
      end
    end
  else
    return nil
  end
  local s = {}
  for k = 1, math.min(n, size), 64 do s[#s + 1] = string.char(table.unpack(out, k, math.min(k + 63, n, size))) end
  return table.concat(s)
end

local cache = {}
local budget = 0   -- bytes of art still allowed this tick; the rest appears on the next ticks
local function art(key, make)
  local v = cache[key]
  if v == nil then
    if budget <= 0 then return nil end
    local ok, img = pcall(make)
    v = ok and img or false
    cache[key] = v
  end
  return v or nil
end

local function itemInfo(id)
  local a = ITEMS + 52 * id
  return { name = u16(a), pal = u32(a + 4), tiles = u32(a + 8), head = u32(a + 12), cat = u8(a + 24),
           mask = u8(a + 28), def = mem.s32(a + 36), agi = mem.s32(a + 40), mdef = mem.s32(a + 48) }
end

local POW2 = { [8] = true, [16] = true, [32] = true, [64] = true }

-- the drawn part of a w x h picture stored row by row in 8x8 tiles
local function bounds(data, w, h)
  local x0, y0, x1, y1 = w, h, -1, -1
  local tw = w // 8
  for t = 0, tw * (h // 8) - 1 do
    local ox, oy = (t % tw) * 8, (t // tw) * 8
    for y = 0, 7 do
      local row = string.unpack("<I4", data, t * 32 + y * 4 + 1)
      if row ~= 0 then
        if oy + y < y0 then y0 = oy + y end
        if oy + y > y1 then y1 = oy + y end
        for x = 0, 7 do
          if (row >> (4 * x)) & 15 ~= 0 then
            if ox + x < x0 then x0 = ox + x end
            if ox + x > x1 then x1 = ox + x end
          end
        end
      end
    end
  end
  if x1 < 0 then return 0, 0, w, h end
  return x0, y0, x1 - x0 + 1, y1 - y0 + 1
end

-- { img, w, h } of an item icon, cut to what is drawn
local function itemArt(id)
  return art("i" .. id, function()
    local it = itemInfo(id)
    local w, h = u8(it.head), u8(it.head + 1)
    local data = unpackGfx(it.tiles)
    budget = budget - #data
    if POW2[w] and POW2[h] and #data >= w * h // 2 then
      local x, y, bw, bh = bounds(data, w, h)
      local ok, img = pcall(gfx.sprite, { tiles = data, palette = it.pal, width = bw, height = bh,
                                          parts = { { x = -x, y = -y, w = w, h = h, tile = 0, bank = 0 } } })
      if ok and img then return { img = img, w = bw, h = bh } end
    end
    return { img = gfx.decode({ tiles = data, palette = it.pal, width = w, height = h }), w = w, h = h }
  end)
end

local function segments(n)
  local out = {}
  while n > 0 do
    local p = 64
    while p > n do p = p // 2 end
    out[#out + 1] = p; n = n - p
  end
  return out
end

-- creature pictures are OBJ pieces stacked column by column
local function creatureArt(i)
  return art("c" .. i, function()
    local a = CART + 32 * i + 0x10
    local tiles, head, pal = u32(a), u32(a + 4), u32(a + 8)
    local w, h = u8(head), u8(head + 1)
    local data = unpackGfx(tiles)
    budget = budget - #data
    local parts, off, x = {}, 0, 0
    for _, pw in ipairs(segments(w)) do
      local y = 0
      for _, ph in ipairs(segments(h)) do
        parts[#parts + 1] = { x = x, y = y, w = pw, h = ph, tile = off // 32, bank = 0 }
        off = off + pw * ph // 2
        y = y + ph
      end
      x = x + pw
    end
    return { img = gfx.sprite({ tiles = data, palette = pal, width = w, height = h, parts = parts }), w = w, h = h }
  end)
end

local function spellArt(spell)
  return art("s" .. spell, function()
    local a = HUDT + 16 * spell
    local data = unpackGfx(u32(a))
    budget = budget - #data
    return gfx.sprite({ tiles = data, palette = u32(a + 8), width = 24, height = 24,
                        parts = { { x = 0, y = 0, w = 32, h = 32, tile = 0, bank = 0 } } })
  end)
end

-- ---- the folio screens' own marks -----------------------------------------------------------------------------------
-- Their tiles use a third packer (a pucrunch variant, run from IWRAM by the game). It is slow in Lua, so a block is
-- unpacked a slice a tick: the decoder keeps its place between calls.
local function puDecoder(addr)
  local head = mem.read(addr, 4)
  local n, esc, xoff, eb = head:byte(1, 4)
  local table_ = mem.read(addr + 4, n)
  local src, chunk, at = addr + 4 + n, "", 1
  local word, left = 0, 0
  local out, len = {}, 0

  local function bit()
    if left == 0 then
      if at > #chunk then chunk, at = mem.read(src, 256), 1; src = src + 256 end
      word, at, left = string.unpack("<I4", chunk, at), at + 4, 32
    end
    left = left - 1
    return (word >> left) & 1
  end
  local function bits(k, v)
    v = v or 0
    for _ = 1, k do v = (v << 1) | bit() end
    return v
  end
  local function gamma()
    local k = 0
    while k < 7 and bit() == 1 do k = k + 1 end
    return bits(k, 1)
  end
  local function put(v) len = len + 1; out[len] = v end
  local function copy(count, dist)
    for _ = 1, count do len = len + 1; out[len] = out[len - dist] end
  end

  -- unpacks until [want] bytes are out or [tokens] are spent; true once [want] are there
  return function(want, tokens)
    while len < want and tokens > 0 do
      tokens = tokens - 1
      local v = bits(eb)
      if v ~= esc then
        put(bits(8 - eb, v) & 255)
      else
        local g = gamma()
        if g > 1 then
          local hi = gamma()
          if hi == 255 then return true, out, len end
          hi = hi - 1
          if xoff > 0 then hi = bits(xoff, hi) end
          copy(g + 1, ((hi << 8) | bits(8)) + 1)
        elseif bit() == 0 then
          copy(2, bits(8) + 1)
        elseif bit() == 0 then
          local old = esc
          esc = bits(eb)
          put(bits(8 - eb, old) & 255)
        else
          local count, hi = gamma(), 0
          if count >= 128 then
            count = ((count << 1) | bit()) & 255
            hi = gamma() - 1
          end
          local c = gamma()
          c = c < 32 and table_:byte(c) or bits(3, c) & 255
          for _ = 1, count + 1 + (hi << 8) do put(c) end
        end
      end
    end
    return len >= want, out, len
  end
end

local function tileAt(out, off)
  return string.char(table.unpack(out, off + 1, off + 32))
end

local marks = {}   -- flame, unlit, spell[1..8]
local MARK_BANK = { 8, 8, 5, 7, 9, 5, 7, 9 }
local pipRun

local function unpackMarks()
  if not marks.spell then
    local ok, out = puDecoder(MARKS)(416, 1000)
    if ok then
      local list = {}
      for k = 1, 8 do
        list[k] = gfx.decode({ tiles = tileAt(out, 0xA0 + 32 * (k - 1)), palette = MARKPAL + 32 * MARK_BANK[k],
                               width = 8, height = 8 })
      end
      marks.spell = list
    end
  end
  if marks.flame == nil then
    pipRun = pipRun or puDecoder(PIPS)
    local ok, out = pipRun(0x3D80, PIP_STEP)
    if ok then
      -- the unlit pip is part of the panel: keep its two own colours (13 body, 14 rim)
      local dark = tileAt(out, 0x1020):gsub(".", function(c)
        local lo, hi = c:byte() & 15, c:byte() >> 4
        if lo ~= 13 and lo ~= 14 then lo = 0 end
        if hi ~= 13 and hi ~= 14 then hi = 0 end
        return string.char(lo | (hi << 4))
      end)
      marks.unlit = gfx.decode({ tiles = dark, palette = UNLITPAL, width = 8, height = 8 })
      marks.flame = gfx.decode({ tiles = tileAt(out, 0x3D60), palette = FLAMEPAL, width = 8, height = 8 })
      pipRun = nil
    end
  end
end

local function flame() return marks.flame or "asset:img/pip-on.png" end
local function unlit() return marks.unlit or "asset:img/pip-off.png" end

-- picture fields for a row: as big as fits [box] px, in half steps up to 3x
local function pic(row, a, box)
  if not a then return row end
  local k = math.min(3, math.floor(math.min(box / a.w, box / a.h) * 2) / 2)
  if k < 1 then k = math.min(1, box / a.w, box / a.h) end
  row.img, row.iw, row.ih = a.img, math.floor(a.w * k), math.floor(a.h * k)
  return row
end

-- ---- game state ---------------------------------------------------------------------------------------------------
local function member(m)
  local a = PARTY + PSIZE * m
  return { sp = u16(a), mp = u16(a + 2), nxt = u16(a + 4), lv = u8(a + 6) + 1, spell = u8(a + 7),
           msp = u16(a + 0x1C), mmp = u16(a + 0x1E) }
end

local function inParty()
  local present, leader = {}, nil
  for k = 0, 2 do
    local m = ACTOR_MEMBER[u8(ACTORS + k)]
    if m then
      present[m] = true
      leader = leader or m
    end
  end
  if not leader then present[0], leader = true, 0 end
  return present, leader
end

local function gear(m)
  local g = {}
  for s = 0, 5 do
    local id = u8(EQUIP + 6 * m + s)
    g[s] = id < NITEMS and id or 255
  end
  return g
end

local function agilityBase(m, lv)
  return 255 - u8(LEVELS[m] + 12 * (lv - 1) + 6)
end

-- the game's own totals: Def = sum of half each piece's defence
local function totals(m, lv, g)
  local def, agi, mdef = 0, agilityBase(m, lv), 0
  for s = 0, 5 do
    if g[s] ~= 255 then
      local it = itemInfo(g[s])
      def, agi, mdef = def + it.def // 2, agi + it.agi, mdef + it.mdef
    end
  end
  return def, agi, mdef
end

local function experience(m, p)
  local sum = 0
  for i = 0, p.lv - 1 do sum = sum + u16(LEVELS[m] + 12 * i + 4) end
  return math.max(0, sum - p.nxt)
end

local function commas(n)
  local s = tostring(n)
  while true do
    local t, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
    s = t
    if k == 0 then return s end
  end
end

local function ready()
  local p = member(0)
  if p.msp == 0 or p.msp > 999 or p.sp > p.msp or p.mp > p.mmp or p.mmp > 999 or p.lv > 99 then return false end
  return u32(TEXT) >= 0x08000000 and u32(TEXT) < 0x0A000000
end

local function fieldSpells(leader)
  local rows = {}
  local lvl = member(leader).spell
  local cur = u8(FIELD)
  for k = 0, 8 do
    local a = FIELDT + 8 * k
    local spell, who, need = u8(a), u8(a + 4), u8(a + 5)
    if who == leader and lvl >= need and spell <= 6 then
      rows[#rows + 1] = { k = k, name = str(1307 + spell), img = spellArt(spell), on = k == cur }
    end
  end
  return rows
end

local function count(addr, n)
  local have = 0
  for i = 0, n - 1 do
    if u8(addr + i) > 0 then have = have + 1 end
  end
  return have
end

local function scanned()
  local n = 0
  for i = 0, NCREATURES - 1 do
    if u8(BRUTI + i) >= 3 then n = n + 1 end
  end
  return n
end

local function cardCount(c) return c < 5 and 10 or 1 end

-- ---- alerts -------------------------------------------------------------------------------------------------------
local seen, alert, alertTicks = nil, nil, 0
local note, noteTicks = "", 0   -- what the last tap did, shown in the header for a few seconds
local function watch()
  local now = { cards = {}, bruti = {}, lv = {} }
  for i = 0, 50 do now.cards[i] = u8(CARDS + i) end
  for i = 0, NCREATURES - 1 do now.bruti[i] = u8(BRUTI + i) end
  for m = 0, 2 do now.lv[m] = member(m).lv end
  if seen then
    local found, n = nil, 0
    for i = 0, 50 do
      if seen.cards[i] == 0 and now.cards[i] > 0 then
        n = n + 1
        found = { tag = "NEW CARD", text = str(1042 + i), isCard = true, value = i }
      end
    end
    for i = 0, NCREATURES - 1 do
      if seen.bruti[i] < 3 and now.bruti[i] >= 3 then
        n = n + 1
        found = { tag = "SCANNED", text = str(1186 + i), isBeast = true, value = i }
      end
    end
    for m = 0, 2 do
      if now.lv[m] == seen.lv[m] + 1 then
        n = n + 1
        found = { tag = "LEVEL UP", text = str(2284 + m) .. "  Lv " .. now.lv[m], isLevel = true, value = m }
      end
    end
    -- a loaded save changes many at once: say nothing then
    if found and n <= 3 then alert, alertTicks = found, 40 end
  end
  seen = now
end

-- ---- pages --------------------------------------------------------------------------------------------------------
local function members(out, sel, present)
  local rows = {}
  for m = 0, 2 do
    rows[#rows + 1] = { i = m, name = str(2284 + m), short = SHORT[m], on = m == sel, away = not present[m], here = present[m] or false }
  end
  out.members = rows
end

local function chosenMember(ui, present, leader)
  local m = tonumber(ui.member)
  if m and present[m] then return m end
  return leader
end

local function statusPage(out, ui, present, leader)
  local m = chosenMember(ui, present, leader)
  members(out, m, present)
  local p, g = member(m), gear(m)
  local def, agi, mdef = totals(m, p.lv, g)
  out.who, out.short, out.sickles = str(2284 + m), SHORT[m], commas(u32(SICKLES))
  out.lv, out.exp, out.nxt = p.lv, commas(experience(m, p)), p.nxt
  out.sp, out.msp, out.mp, out.mmp = p.sp, p.msp, p.mp, p.mmp
  out.def, out.agi, out.mdef = def, agi, mdef
  local slot = tonumber(ui.slot) or 2
  local slots = {}
  for s = 0, 5 do
    local row = { i = s, on = s == slot, empty = g[s] == 255, name = SLOTS[s + 1] }
    if g[s] ~= 255 then pic(row, itemArt(g[s]), 40) end
    slots[#slots + 1] = row
  end
  out.slots = slots
  out.spells = fieldSpells(m == leader and leader or m)
  out.spellNote = m ~= leader and "Leader only" or ""
  local obj = u8(OBJECTIVE)
  local shown = tostring(ui.hint) == tostring(obj) or tostring(ui.spoil) == "1"
  local line = str(2340 + obj)
  out.hasObjective = line ~= "" and not out.hasAlert
  out.objective = shown and line or HIDDEN
  out.hintKey, out.hintLabel = shown and "" or tostring(obj), shown and "HIDE" or "HINT"
end

local function equipPage(out, ui, present, leader)
  local m = chosenMember(ui, present, leader)
  local p, g = member(m), gear(m)
  local slot = tonumber(ui.slot) or 2
  if slot < 0 or slot > 5 then slot = 2 end
  out.who, out.slotName = str(2284 + m), SLOTS[slot + 1]
  local tabs = {}
  for s = 0, 5 do
    local row = { i = s, on = s == slot, empty = g[s] == 255 }
    if g[s] ~= 255 then pic(row, itemArt(g[s]), 48) end
    tabs[#tabs + 1] = row
  end
  out.slots = tabs
  local ids = {}
  if g[slot] ~= 255 then ids[1] = g[slot] end
  for id = NITEMS - 1, 0, -1 do
    local it = itemInfo(id)
    if id ~= g[slot] and it.cat == slot and u8(BAG + id) > 0 and (it.mask & ({ 1, 4, 2 })[m + 1]) ~= 0 then
      ids[#ids + 1] = id
    end
  end
  local pick = tonumber(ui.pick)
  local valid = false
  for _, id in ipairs(ids) do valid = valid or id == pick end
  if not valid then pick = ids[1] end
  local rows = {}
  for _, id in ipairs(ids) do
    local row = { id = id, name = str(itemInfo(id).name), on = id == pick, worn = id == g[slot] }
    row.count = row.worn and "Worn" or ("x" .. u8(BAG + id))
    rows[#rows + 1] = pic(row, itemArt(id), 48)
  end
  out.gear = rows
  out.noGear = #rows == 0
  out.hasPick = pick ~= nil
  out.member, out.slot = m, slot
  out.canEquip = pick ~= nil and pick ~= g[slot]
  out.canRemove = g[slot] ~= 255
  out.offEquip, out.offRemove = not out.canEquip, not out.canRemove
  local def, agi, mdef = totals(m, p.lv, g)
  local new = {}
  for s = 0, 5 do new[s] = g[s] end
  if pick then new[slot] = pick end
  local d2, a2, m2 = totals(m, p.lv, new)
  local function diff(label, a, b)
    return { label = label, a = a, b = b, up = b > a, down = b < a }
  end
  out.diffs = { diff("Def", def, d2), diff("Agi", agi, a2), diff("M.Def", mdef, m2) }
  out.pickId = pick or 255
  if pick then
    out.pick = pic({ name = str(itemInfo(pick).name) }, itemArt(pick), 72)
  else
    out.pick = { name = "Nothing to wear" }
  end
end

local function itemText(it, id)
  if it.cat == 6 then
    if it.def == 1 then return "Restores " .. it.agi .. " Stamina" end
    if it.def == 2 then return "Restores " .. it.agi .. " Magic" end
    return "For magical encounters"
  end
  return "You can't use this item now"
end

local function itemsPage(out, ui, present, leader)
  local filter = tonumber(ui.cat) or 0
  out.catAll, out.catPotions, out.catMisc = filter == 0, filter == 1, filter == 2
  out.catName = ({ "All", "Potions", "Miscellaneous" })[filter + 1] or "All"
  local ids = {}
  for id = 0, NITEMS - 1 do
    if u8(BAG + id) > 0 then
      local c = itemInfo(id).cat
      if c >= 6 and (filter == 0 or (filter == 1 and c == 6) or (filter == 2 and c > 6)) then ids[#ids + 1] = id end
    end
  end
  local sel = tonumber(ui.item)
  local valid = false
  for _, id in ipairs(ids) do valid = valid or id == sel end
  if not valid then sel = ids[1] end
  local rows = {}
  for _, id in ipairs(ids) do
    rows[#rows + 1] = pic({ id = id, name = str(itemInfo(id).name), count = "x" .. u8(BAG + id), on = id == sel },
                          itemArt(id), 44)
  end
  out.items = rows
  out.noItems = #rows == 0
  out.hasItem = sel ~= nil
  local it = sel and itemInfo(sel)
  if sel then
    out.item = pic({ name = str(it.name), note = itemText(it, sel) }, itemArt(sel), 72)
  else
    out.item = { name = "No items", note = "" }
  end
  local drink = it and it.cat == 6 and (it.def == 1 or it.def == 2)
  local target = tonumber(ui.target)
  if not (target and present[target]) then target = leader end
  local who = {}
  for m = 0, 2 do
    local p = member(m)
    local mp = it and it.def == 2 and it.cat == 6
    who[#who + 1] = { i = m, name = str(2284 + m), short = SHORT[m], on = m == target and present[m] or false,
                      away = not present[m], here = present[m] or false,
                      value = mp and p.mp or p.sp, max = mp and p.mmp or p.msp,
                      line = (mp and p.mp or p.sp) .. "/" .. (mp and p.mmp or p.msp), blue = mp or false }
  end
  out.who3 = who
  local p = member(target)
  local full = it and ((it.def == 1 and p.sp >= p.msp) or (it.def == 2 and p.mp >= p.mmp))
  out.itemId, out.targetId = sel or 255, target
  out.canUse = (drink and not full) or false
  out.offUse = not out.canUse
  out.useLabel = not drink and "CAN'T USE" or (full and "FULL" or "USE")
end

local function cardRows(out, ui)
  local sel = tonumber(ui.card) or 0
  if sel < 0 or sel > 50 then sel = 0 end
  local sc, sk = sel // 10, sel % 10
  local spoil = tostring(ui.spoil) == "1"
  local rows = {}
  for c = 0, 5 do
    local pips = {}
    for k = 0, cardCount(c) - 1 do
      local i = c * 10 + k
      pips[#pips + 1] = { i = i, img = u8(CARDS + i) > 0 and flame() or unlit(), on = i == sel, gap = k % 3 == 0 and k > 0 }
    end
    rows[#rows + 1] = { name = CATS[c + 1], on = c == sc, pips = pips,
                        count = count(CARDS + c * 10, cardCount(c)) .. "/" .. cardCount(c) }
  end
  out.cardRows = rows
  out.cardTotal = count(CARDS, 51) .. "/51"
  local n = u8(CARDS + sel)
  out.card = sel
  out.cardName = (n > 0 or spoil) and str(1042 + sel) or HIDDEN
  out.cardCat, out.cardLetter = CATS[sc + 1], CATL[sc + 1]
  out.cardCount = "x" .. n
  out.cardHave, out.cardNone = n > 0, n == 0
  out.cardBio = (n > 0 or spoil) and str(1093 + sel) or "You don't have this card yet."
  local combo = sc == 5 and 15 or (sk < 9 and sc * 3 + sk // 3 or nil)
  local group = {}
  local first = (sc < 5 and sk < 9) and sc * 10 + (sk // 3) * 3 or sel
  local size = (sc < 5 and sk < 9) and 3 or 1
  local whole = true
  for k = 0, size - 1 do
    local i = first + k
    local have = u8(CARDS + i)
    whole = whole and have > 0
    group[#group + 1] = { i = i, letter = CATL[sc + 1], have = have > 0, no = have == 0, on = i == sel, count = "x" .. have,
                          name = (have > 0 or spoil) and str(1042 + i) or HIDDEN }
  end
  out.group = group
  local known = combo and (whole or spoil)
  out.hasCombo = combo ~= nil
  out.comboName = not combo and "No combo" or (known and str(1144 + combo) or HIDDEN)
  out.comboText = not combo and "This card has no combo."
      or (known and str(1160 + combo) or "Collect all the cards of this set to learn it.")
end

local function creaturesPage(out, ui)
  local sel = tonumber(ui.creature) or 0
  if sel < 0 or sel >= NCREATURES then sel = 0 end
  local spoil = tostring(ui.spoil) == "1"
  local cells = {}
  for i = 0, NCREATURES - 1 do
    local state = u8(BRUTI + i)
    local cell = { i = i, on = i == sel, done = state >= 3, seenOnly = state > 0 and state < 3, mark = flame() }
    local show = (state > 0 or spoil) and i ~= 53
    if show and PEOPLE[i] then
      cell.person = PEOPLE[i]
    elseif show then
      local a = creatureArt(i)
      if a then
        local k = math.min(1, 48 / a.w, 48 / a.h)
        cell.img, cell.iw, cell.ih = a.img, math.floor(a.w * k), math.floor(a.h * k)
      end
    else
      cell.unknown = true
    end
    cells[#cells + 1] = cell
  end
  out.creatures = cells
  out.brutiTotal = scanned() .. "/68"
  local state = u8(BRUTI + sel)
  local known = state >= 3 or spoil
  local det = { name = known and str(1186 + sel) or HIDDEN,
                desc = known and str(1254 + sel)
                    or (state > 0 and "Cast Informus on it to fill in this page." or "Not met yet.") }
  if (state > 0 or spoil) and sel ~= 53 then
    if PEOPLE[sel] then
      det.person = PEOPLE[sel]
    else
      local a = creatureArt(sel)
      if a then
        local k = (a.w <= 40 and a.h <= 40) and 2 or 1
        det.img, det.iw, det.ih = a.img, a.w * k, a.h * k
      end
    end
  else
    det.unknown = true
  end
  out.beast = det
  local bars = {}
  for k = 1, 8 do
    local off = EFFOFF[k]
    local v = off and u8(CSTATS + 24 * sel + off) or 100
    bars[#bars + 1] = { spell = str(1175 + k), icon = marks.spell and marks.spell[k] or "asset:img/sp" .. k .. ".png",
                        value = known and v or 0, text = known and tostring(v) or "?",
                        low = known and v < 50, high = known and v >= 50 }
  end
  out.bars = bars
end

-- ---- update -------------------------------------------------------------------------------------------------------
local lastGood
local function build(ui)
  if not ready() then
    seen, alert = nil, nil
    return { waiting = true, ready = false }
  end
  local out = { waiting = false, ready = true }
  budget = 3000
  if tostring(ui.alerts) ~= "0" then watch() else seen, alert = nil, nil end
  if alert then
    alertTicks = alertTicks - 1
    if alertTicks <= 0 or tostring(ui.dismiss) == alert.tag .. alert.value then
      alert = nil
    else
      out.alert = { tag = alert.tag, text = alert.text, value = alert.value, id = alert.tag .. alert.value,
                    isCard = alert.isCard, isBeast = alert.isBeast, isLevel = alert.isLevel }
    end
  end
  out.hasAlert = out.alert ~= nil

  local page = ui.page or "status"
  -- start early so the folios are ready when opened; a failure keeps the stand-ins
  if not marks.dead and not pcall(unpackMarks) then marks.dead = true end
  local present, leader = inParty()
  if page == "status" then statusPage(out, ui, present, leader)
  elseif page == "equip" then equipPage(out, ui, present, leader)
  elseif page == "items" then itemsPage(out, ui, present, leader)
  elseif page == "cards" or page == "card" then cardRows(out, ui)
  elseif page == "creatures" then creaturesPage(out, ui)
  elseif page == "settings" then
    local alerts, spoil = tostring(ui.alerts) ~= "0", tostring(ui.spoil) == "1"
    out.alertsLabel, out.alertsNext = alerts and "ON" or "OFF", alerts and "0" or "1"
    out.spoilLabel, out.spoilNext = spoil and "SHOWN" or "HIDDEN", spoil and "0" or "1"
  end
  if noteTicks > 0 then noteTicks = noteTicks - 1 end
  out.msg = noteTicks > 0 and note or ""
  return out
end

function update(ui)
  ui = ui or {}
  local ok, r = pcall(build, ui)
  if ok then lastGood = r else
    if log then log("update error: " .. tostring(r)) end
    r = lastGood or { waiting = true, ready = false }
  end
  if r.ready then
    local page = ui.page or "status"
    local tab = ({ equip = "status", card = "cards" })[page] or page
    r["nav_" .. tab] = true
    r.gearIdle = tab ~= "settings"
  end
  if r.waiting and tostring(ui.openEarly) == "1" then r.waiting, r.ready = false, true end
  return r
end

function probe()
  if mem.read(0x080000AC, 4) ~= "BHTE" then
    return false, "Made for Harry Potter and the Prisoner of Azkaban (USA, Europe). This ROM is "
        .. tostring(game and game.code) .. "."
  end
  return true
end

-- ---- actions (memory-write) ---------------------------------------------------------------------------------------
actions = {}
local DENIED = "Turn on GAME CHANGES in Settings"
local function msg(t) note, noteTicks = t, 16 end
local function num(v) return math.tointeger(tonumber(v)) end

function actions.use(id, m)
  id, m = num(id), num(m)
  if not (ready() and id and m and id < NITEMS and m >= 0 and m <= 2) then return end
  local present = inParty()
  local it, have = itemInfo(id), u8(BAG + id)
  if not present[m] or it.cat ~= 6 or have == 0 or (it.def ~= 1 and it.def ~= 2) then return end
  local p = member(m)
  local off = it.def == 1 and 0 or 2
  local value, max = it.def == 1 and p.sp or p.mp, it.def == 1 and p.msp or p.mmp
  if value >= max then return msg("Already full") end
  if not mem.write16(PARTY + PSIZE * m + off, math.min(max, value + it.agi)) then return msg(DENIED) end
  mem.write8(BAG + id, have - 1)
  return msg("Used " .. str(it.name))
end

-- the game only rebuilds these totals in its own menu
local function writeTotals(m)
  local p = member(m)
  local def, agi, mdef = totals(m, p.lv, gear(m))
  local a = PARTY + PSIZE * m
  mem.write8(a + 0x22, math.max(0, 255 - agi))
  mem.write8(a + 0x26, math.max(0, 100 - def))
  mem.write8(a + 0x27, math.max(0, 100 - mdef))
end

local function swap(m, slot, id)
  local old = u8(EQUIP + 6 * m + slot)
  if not mem.write8(EQUIP + 6 * m + slot, id) then return msg(DENIED) end
  if id ~= 255 then mem.write8(BAG + id, u8(BAG + id) - 1) end
  if old ~= 255 and old < NITEMS then mem.write8(BAG + old, math.min(99, u8(BAG + old) + 1)) end
  writeTotals(m)
  return msg(id == 255 and "Removed" or ("Wearing " .. str(itemInfo(id).name)))
end

function actions.equip(m, slot, id)
  m, slot, id = num(m), num(slot), num(id)
  if not (ready() and m and slot and id and id < NITEMS and slot >= 0 and slot <= 5 and m >= 0 and m <= 2) then return end
  local present = inParty()
  local it = itemInfo(id)
  if not present[m] or it.cat ~= slot or u8(BAG + id) == 0 or (it.mask & ({ 1, 4, 2 })[m + 1]) == 0 then return end
  return swap(m, slot, id)
end

function actions.remove(m, slot)
  m, slot = num(m), num(slot)
  if not (ready() and m and slot and slot >= 0 and slot <= 5 and m >= 0 and m <= 2) then return end
  local present = inParty()
  if not present[m] or u8(EQUIP + 6 * m + slot) == 255 then return end
  return swap(m, slot, 255)
end

function actions.field(k)
  k = num(k)
  if not (ready() and k and k >= 0 and k <= 8) then return end
  local _, leader = inParty()
  local a = FIELDT + 8 * k
  if u8(a + 4) ~= leader or member(leader).spell < u8(a + 5) then return end
  if not mem.write8(FIELD, k) then return msg(DENIED) end
  return msg("The game shows it after its next redraw")
end
