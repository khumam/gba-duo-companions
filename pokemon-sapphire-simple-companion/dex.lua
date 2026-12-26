-- The Pokedex, drawn like the game's: the list with its three pictures, and the entry page with its two pages of
-- text. Drawn from the player's ROM and checked against the game's screens.

local G = pack.require("gfx")
local D = pack.require("data")
local R = pack.require("rom")

local ENTRY_SIZE = 0x24 -- per national number: category[12], u16 height, u16 weight, two description pointers

local P = {}

-- national number -> species, and the Hoenn list's order (both built once)
local toSpecies, hoennNat = {}, {}

-- ---- the list the game builds ---------------------------------------------------------------------------------------

local function bit(flags, n)
  return (flags:byte((n - 1) // 8 + 1) >> ((n - 1) % 8)) & 1 == 1
end

-- nat = the national dex is had (its colours and two counts); national = the list is in national order
local cached
local function read()
  local sb2 = R.SB2
  local nat = mem.u8(sb2 + 0x1A) == 0xDA
  local national = nat and mem.u8(sb2 + 0x19) == 1
  local own, seen = mem.read(sb2 + 0x28, 52), mem.read(sb2 + 0x5C, 52)
  local sig = (nat and "1" or "0") .. (national and "1" or "0") .. own .. seen
  if cached and cached.sig == sig then return cached end

  local d = { sig = sig, nat = nat, national = national, own = own, seen = seen, list = {}, count = 0,
    hoennSeen = 0, hoennOwn = 0, natSeen = 0, natOwn = 0 }
  for h = 1, 202 do
    local n = hoennNat[h]
    if n and bit(seen, n) then d.hoennSeen = d.hoennSeen + 1 end
    if n and bit(own, n) then d.hoennOwn = d.hoennOwn + 1 end
  end
  for n = 1, 386 do
    if bit(seen, n) then d.natSeen = d.natSeen + 1 end
    if bit(own, n) then d.natOwn = d.natOwn + 1 end
  end
  if national then
    -- from the first Pokemon seen to the last
    local started = false
    for n = 1, 386 do
      started = started or bit(seen, n)
      if started then
        d.list[#d.list + 1] = n
        if bit(seen, n) then d.count = #d.list end
      end
    end
  else
    for h = 1, 202 do
      d.list[h] = hoennNat[h]
      if hoennNat[h] and bit(seen, hoennNat[h]) then d.count = h end
    end
  end
  cached = d
  return d
end

-- entry `i` (0-based) of the list: its national number, species, printed number, seen and caught
local function entry(d, i)
  if i < 0 or i >= d.count then return nil end
  local n = d.list[i + 1]
  return { nat = n, species = toSpecies[n], number = d.national and n or i + 1, seen = bit(d.seen, n),
    own = bit(d.own, n) }
end

local function clamp(d, i)
  return math.max(0, math.min(d.count - 1, i or 0))
end

-- the next seen entry from `i`, going `step` at a time and round the ends
local function nextSeen(d, i, step)
  for k = 1, d.count do
    local j = (i + k * step) % d.count
    if bit(d.seen, d.list[j + 1]) then return j end
  end
  return i
end

function P.row(k, sel)
  local d = read()
  sel = clamp(d, sel)
  local e = entry(d, sel + k)
  if not e then return nil end
  return sel + k, k == 0 and e.seen
end

function P.jump(step, sel)
  local d = read()
  return clamp(d, clamp(d, sel) + step)
end

function P.next(sel)
  local d = read()
  return nextSeen(d, clamp(d, sel), 1)
end

-- ---- shared drawing -------------------------------------------------------------------------------------------------

local function bankColour(pal, bank, i)
  return string.unpack("<I2", pal, (bank * 16 + i) * 2 + 1)
end

local bgPals = {}
-- `plain`: the game's entry page for a Pokemon not caught paints bank 3 (the description's frame) like bank 0
local function bgPalette(nat, plain)
  local k = (nat and 2 or 1) + (plain and 2 or 0)
  local p = bgPals[k]
  if not p then
    p = G.rom(nat and R.DEX_NAT_PAL or R.DEX_HOENN_PAL, 192)
    if plain then p = p:sub(1, 98) .. p:sub(3, 32) .. p:sub(129) end
    bgPals[k] = p
  end
  return p
end

-- canvas colours: letter, shadow, then the list's own of the background palette for "No" and the ball
local INK, SHADOW, BLACK, BALL_2, BALL_3, NO_2 = 1, 2, 3, 4, 5, 6
local textPals = {}
local function textPalette(nat)
  local k = nat and 2 or 1
  if not textPals[k] then
    local bg = bgPalette(nat)
    textPals[k] = G.bank{ [INK] = G.rgb("#4a4a4a"), [SHADOW] = G.rgb("#d6d6ce"), [BLACK] = bankColour(bg, 0, 15),
      [BALL_2] = bankColour(bg, 0, 11), [BALL_3] = bankColour(bg, 0, 1), [NO_2] = bankColour(bg, 0, 3) }
  end
  return textPals[k]
end

local function tilemap(map, nat, height, opaque, plain)
  return gfx.tilemap{ tiles = G.lz(R.DEX_TILES), map = map, palette = bgPalette(nat, plain), stride = 32, width = 240,
    height = height or 160, opaque = opaque }
end

local function picture(species)
  return G.lz(mem.u32(R.FRONT_PICS + species * 8)):sub(1, 2048), G.lz(mem.u32(R.PALETTES + species * 8)):sub(1, 32)
end

-- the pictures above and below are squeezed by the game's affine sprites: 362/256 rows of picture a row of screen
local ROW0 = string.rep("\0", 4)
local squeezed, squeezedCount = {}, 0
local function squeeze(species)
  local hit = squeezed[species]
  if hit then return hit end
  local art = picture(species)
  local out = {}
  for ty = 0, 7 do
    for tx = 0, 7 do
      for y = 0, 7 do
        local t = 32 + (362 * (ty * 8 + y - 32)) // 256
        if t >= 0 and t < 64 then
          local at = ((t // 8) * 8 + tx) * 32 + (t % 8) * 4
          out[#out + 1] = art:sub(at + 1, at + 4)
        else
          out[#out + 1] = ROW0
        end
      end
    end
  end
  if squeezedCount > 40 then squeezed, squeezedCount = {}, 0 end
  hit = table.concat(out)
  squeezed[species], squeezedCount = hit, squeezedCount + 1
  return hit
end

local function shown(e)
  return e.seen and e.species or 0
end

local function number(n)
  return G.enc(string.format("%03d", n))
end

-- ---- the list -------------------------------------------------------------------------------------------------------

local function pictures(d, sel)
  local obj = G.obj()
  local e = entry(d, sel)
  if not e then return "" end
  local art, pal = picture(shown(e))
  obj:add(art, pal, 64, 48, 64, 64)
  local below = entry(d, sel + 1)
  if below then
    local _, p = picture(shown(below))
    obj:add(squeeze(shown(below)), p, 64, 101, 64, 64)
  end
  local above = entry(d, sel - 1)
  if above then
    local _, p = picture(shown(above))
    obj:add(squeeze(shown(above)), p, 64, -5, 64, 64)
  end
  return obj:image()
end

local function uiSprites(d, sel)
  local obj = G.obj()
  local art, pal = G.lz(R.DEX_UI), G.rom(R.DEX_HOENN_PAL, 32)
  local function add(tile, x, y, w, h, vflip)
    obj:add(art:sub(tile * 32 + 1, tile * 32 + w * h // 2), pal, x, y, w, h, false, vflip)
  end
  if sel > 0 then add(1, 176, 1, 16, 8) end
  if sel < d.count - 1 then add(1, 176, 152, 16, 8, true) end
  add(3, 230, 16 + (d.count > 1 and sel * 120 // (d.count - 1) or 0), 8, 8)
  -- the game's two hints (the menu and the search aren't part of the pack)
  add(32, -16, 122, 64, 32)
  add(128, 16, 122, 64, 32)
  add(96, -16, 142, 64, 32)
  add(64, 16, 142, 64, 32)
  -- SEEN and OWN, of the list on screen: the Hoenn one, or all of them
  local function count(value, y)
    local started = false
    for i, div in ipairs({ 100, 10, 1 }) do
      local digit = value // div % 10
      started = started or digit ~= 0 or div == 1
      if started then add(0xE0 + digit * 2, 24 + (i - 1) * 6, y, 8, 16) end
    end
  end
  add(0xA0, 0, 24, 64, 32)
  add(0xC0, 0, 56, 64, 32)
  count(d.national and d.natSeen or d.hoennSeen, 40)
  count(d.national and d.natOwn or d.hoennOwn, 72)
  return obj:image()
end

local UNSEEN = "----------"
local noMap = { [15] = BLACK, [3] = NO_2 }
local ballMap = { [15] = BLACK, [11] = BALL_2, [1] = BALL_3 }

local function paintList(c, d, sel)
  local marks = G.lz(R.DEX_MARKS)
  for k = -5, 5 do
    local e = entry(d, sel + k)
    if e then
      local y = 72 + k * 16
      if e.own then c:blit(136, y, marks, 2, 1, 2, ballMap) end
      c:blit(144, y, marks, 0, 1, 2, noMap)
      c:text(152, y, number(e.number), "normal", INK, SHADOW)
      c:text(172, y, e.seen and D.speciesName(e.species) or G.enc(UNSEEN), "normal", INK, SHADOW)
    end
  end
end

-- st: { sel = entry of the list under the cursor }
function P.list(st)
  local d = read()
  local sel = clamp(d, st.sel)
  return {
    bg = tilemap(G.lz(R.DEX_LIST_BACK), d.nat, 160, true),
    box = pictures(d, sel),
    txt = G.picture("dexList", d.sig .. sel, 240, 160, textPalette(d.nat), function(c) paintList(c, d, sel) end),
    obj = tilemap(G.lz(R.DEX_LIST_FRAME), d.nat),
    win = uiSprites(d, sel),
    sel = sel,
    any = d.count > 0,
  }
end

-- ---- one entry ------------------------------------------------------------------------------------------------------

-- the header's tabs as the game lights them on this page: PAGE and the B button (bank 2), the rest not (bank 4)
local tabMap
local function tabs()
  if not tabMap then
    local raw = G.lz(R.DEX_ENTRY_TABS)
    local cells = {}
    for i = 0, #raw // 2 - 1 do
      local v = string.unpack("<I2", raw, i * 2 + 1)
      local row, col = i // 32, i % 32
      if row < 2 and ((col >= 6 and col <= 20) or (col >= 25 and col <= 29)) then v = (v & 0x0FFF) | 0x4000 end
      cells[#cells + 1] = string.pack("<I2", v)
    end
    tabMap = table.concat(cells)
  end
  return tabMap
end

-- the entry's background, with the number of the page of text shown
local entryMaps = {}
local function entryMap(desc)
  local m = entryMaps[desc]
  if not m then
    m = G.lz(R.DEX_ENTRY_BACK)
    if desc == 1 then
      for _, y in ipairs({ 11, 12 }) do
        local at = (y * 32 + 5) * 2
        local v = string.unpack("<I2", m, at + 1) + 1
        m = m:sub(1, at) .. string.pack("<I2", v) .. m:sub(at + 3)
      end
    end
    entryMaps[desc] = m
  end
  return m
end

-- the game's integer arithmetic: inches to the nearest tenth up, pounds too
local function feet(height)
  local inches = height * 10000 // 254
  if inches % 10 >= 5 then inches = inches + 10 end
  return inches // 120, (inches % 120) // 10
end

local function pounds(weight)
  local lbs = weight * 100000 // 4536
  if lbs % 10 >= 5 then lbs = lbs + 10 end
  return string.format("%d.%d", lbs // 100, lbs % 100 // 10)
end

local function paintFoot(c, species)
  local bits = mem.read(mem.u32(R.FOOTPRINTS + species * 4), 32)
  for t = 0, 3 do
    for y = 0, 7 do
      local row = bits:byte(t * 8 + y + 1)
      for x = 0, 7 do
        if (row >> x) & 1 == 1 then c:plot(200 + (t % 2) * 8 + x, 64 + (t // 2) * 8 + y, INK) end
      end
    end
  end
end

local function paintEntry(c, e, desc)
  local function put(x, y, codes) return c:text(x, y, codes, "normal", INK, SHADOW) end
  local function putRight(right, y, codes) return put(right - G.width(codes, "normal"), y, codes) end
  local at = R.DEX_ENTRIES + e.nat * ENTRY_SIZE
  put(104, 24, number(e.number))
  put(128, 24, D.speciesName(e.species))
  local category = {}
  for _, code in ipairs(e.own and G.str(at, 12) or G.enc("?????")) do category[#category + 1] = code end
  for _, code in ipairs(G.enc(" POKéMON")) do category[#category + 1] = code end
  putRight(199, 40, category)
  local ft, inch = "??", "??"
  if e.own then
    local a, b = feet(mem.u16(at + 12))
    ft, inch = tostring(a), string.format("%02d", b)
  end
  -- G.enc's answers are kept and shared: join them into a new list, never add to one
  local height = {}
  for _, part in ipairs({ G.enc(ft), { 0xB4 }, G.enc(inch), { 0xB2 } }) do
    for _, code in ipairs(part) do height[#height + 1] = code end
  end
  putRight(173, 56, height)
  putRight(161, 72, G.enc(e.own and pounds(mem.u16(at + 14)) or "????.?"))
  put(164, 72, G.enc("lbs."))
  if e.own then
    for i, line in ipairs(G.lines(mem.u32(at + 16 + 4 * desc), 256)) do
      if i > 3 then break end
      put(16, 104 + (i - 1) * 16, line)
    end
    paintFoot(c, e.species)
  end
end

-- st: { sel = entry of the list, desc = which page of text, 0 or 1 }
function P.entry(st)
  local d = read()
  local sel = clamp(d, st.sel)
  local e = entry(d, sel)
  if not (e and e.seen) then return nil end
  local desc = st.desc == 1 and 1 or 0
  local art, pal = picture(e.species)
  local obj = G.obj()
  obj:add(art, pal, 16, 24, 64, 64)
  return {
    bg = tilemap(entryMap(desc), d.nat, 160, true, not e.own),
    box = obj:image(),
    txt = G.picture("dexEntry", table.concat({ e.species, e.number, e.own and 1 or 0, desc }, ","), 240, 160,
      textPalette(d.nat), function(c) paintEntry(c, e, desc) end),
    obj = tilemap(tabs(), d.nat, 24),
    sel = sel, desc = desc,
  }
end

-- can the entry of this list position be opened?
function P.open(sel)
  local d = read()
  local e = entry(d, clamp(d, sel))
  return e ~= nil and e.seen
end

function P.load()
  local nat, hoenn = mem.read(R.NAT_DEX, 822), mem.read(R.HOENN_DEX, 822)
  for s = 1, 411 do
    local n = string.unpack("<I2", nat, s * 2 - 1)
    if n >= 1 and n <= 386 then
      toSpecies[n] = s
      local h = string.unpack("<I2", hoenn, s * 2 - 1)
      if h >= 1 and h <= 202 then hoennNat[h] = n end
    end
  end
  for _, a in ipairs({ R.DEX_TILES, R.DEX_LIST_FRAME, R.DEX_LIST_BACK, R.DEX_ENTRY_TABS, R.DEX_ENTRY_BACK, R.DEX_UI,
    R.DEX_MARKS }) do
    G.lz(a)
  end
  G.warm("normal", "0123456789-HTWTlbs.POKéMON?")
end

return P
