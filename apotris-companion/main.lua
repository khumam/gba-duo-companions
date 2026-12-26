-- Apotris v3.4.5 companion: the game's own menu window on the second screen. Addresses and how they were found: NOTES.md.

-- ---------------------------------------------------------------- addresses
local A = {
  gamePtr = 0x0300159C,   -- Tetris::Game *game (0 before the first game, keeps the last one after quitting)
  savePtr = 0x03001A98,   -- Save *savefile
  scenePtr = 0x03001A6C,  -- Scene *scene; its first word is the vtable
  canDraw = 0x03001A68,   -- 0 while paused or on the result screen
  gameScene = 0x08076650, -- vtable of the in-game scene
  pieceTiles = 0x06010000,   -- OBJ VRAM: 16 tiles per piece, I J L O S T Z, in the player's skin
  piecePalettes = 0x05000200, -- OBJ palette banks 0..6
  framePalettes = 0x0807EB5C, -- ROM: palette[2][16][16]
  gradeNames = 0x082671B4,   -- ROM: const char *masterGrades[36]
}

local MARATHON, SPRINT, DIG, BATTLE, ULTRA, BLITZ, COMBO, SURVIVAL, CLASSIC, MASTER, TRAINING = 1, 2, 3, 4, 5, 6, 7, 8, 9,
  10, 11

-- Record boards: offsets from the save, kind of value, the option rows of the game's mode window.
local MODES = {
  { name = "Marathon", game = MARATHON, typeLabel = "Type:", types = { "Normal", "Zone" }, goalLabel = "Lines:",
    goals = { "150", "200", "300", "Endless" }, goalValues = { 150, 200, 300, 0 } },
  { name = "Sprint", game = SPRINT, typeLabel = "Type:", types = { "Normal", "Attack" }, goalLabel = "Lines:",
    goals = { "20", "40", "100" }, goalValues = { 20, 40, 100 } },
  { name = "Dig", game = DIG, typeLabel = "Type:", types = { "Normal", "Efficiency" }, goalLabel = "Lines:",
    goals = { "10", "20", "100" }, goalValues = { 10, 20, 100 } },
  { name = "Ultra", game = ULTRA, goalLabel = "Minutes:", goals = { "3", "5", "10" },
    goalValues = { 3 * 3600, 5 * 3600, 10 * 3600 } },
  { name = "Blitz", game = BLITZ },
  { name = "Combo", game = COMBO },
  { name = "Survival", game = SURVIVAL, goalLabel = "Difficulty:", goals = { "EASY", "MEDIUM", "HARD" },
    goalValues = { 1, 2, 3 } },
  { name = "Classic", game = CLASSIC, typeLabel = "Type:", types = { "A-TYPE", "B-TYPE" } },
  { name = "Master", game = MASTER, typeLabel = "Rules:", types = { "Normal", "Classic" } },
}

local function board(mode, type_, goal) -- -> offset from the save, kind
  if mode == 1 then
    if type_ == 0 then return 640 + 80 * goal, "score" end
    return 2976 + 80 * goal, "score"
  elseif mode == 2 then
    if type_ == 0 then return 960 + 80 * goal, "time" end
    return 2160 + 80 * goal, "time"
  elseif mode == 3 then
    if type_ == 0 then return 1200 + 80 * goal, "time" end
    return 2400 + 80 * goal, "score"
  elseif mode == 4 then
    return 1440 + 80 * goal, "score"
  elseif mode == 5 then
    return 1680, "score"
  elseif mode == 6 then
    return 1840, "score"
  elseif mode == 7 then
    return 1920 + 80 * goal, "time"
  elseif mode == 8 then
    return 2640 + 80 * type_, "score"
  end
  return 2800 + 88 * type_, "grade"
end

-- Settings the pack can cycle: offset in Settings, kind, range. All of them are read live by the game.
local OPTIONS = {
  { key = "maxQueue", name = "Previews", off = 76, lo = 1, hi = 5 },
  { key = "shadow", name = "Ghost Piece", off = 44, lo = 0, hi = 4, plus = 1 },
  { key = "palette", name = "Frame Color", off = 40, lo = 0, hi = 7, plus = 1 },
  { key = "effects", name = "Board Effects", off = 4, bool = true },
  { key = "placeEffect", name = "Place Effect", off = 213, bool = true },
  { key = "shakeAmount", name = "Screen Shake", off = 68, lo = 0, hi = 4, percent = 25 },
  { key = "clearText", name = "Clear Text", off = 2, bool = true },
  { key = "announcer", name = "Announcer", off = 0, bool = true },
  { key = "volume", name = "Music", off = 8, lo = 0, hi = 10 },
  { key = "sfx", name = "SFX", off = 60, lo = 0, hi = 10 },
}
local OPTION_BY_KEY = {}
for _, o in ipairs(OPTIONS) do OPTION_BY_KEY[o.key] = o end

-- ---------------------------------------------------------------- reading
local function inRam(p)
  return (p >= 0x02000000 and p < 0x02040000) or (p >= 0x03000000 and p < 0x03008000)
end

local function cstr(addr, n)
  local s = mem.read(addr, n)
  return (s:match("^[^%z]*"))
end

local function trimmed(addr) -- a record's name: 8 characters padded with spaces
  return (cstr(addr, 9):gsub("%s+$", ""))
end

local function timeText(frames) -- the game's timeToString
  local t = math.floor(frames * 0.0167)
  return string.format("%02d:%02d:%02d", t // 60, t % 60, math.floor(frames * 1.67) % 100)
end

local function hoursText(frames) -- the game's timeToStringHours
  local t = math.floor(frames * 0.0167)
  return string.format("%02d:%02d", t // 3600, (t // 60) % 60)
end

local function ppsText(pieces, frames) -- the game's own fixed-point sum
  if frames <= 0 then return "0.00" end
  local fx = (pieces * 16384) // frames
  local f = (fx & 255) * 10
  local d1 = f >> 8
  f = (f & 255) * 10
  return string.format("%d.%d%d", fx >> 8, d1, f >> 8)
end

local gradeNames
local function grades()
  if not gradeNames then
    gradeNames = {}
    for i = 0, 32 do
      local p = mem.u32(A.gradeNames + 4 * i)
      gradeNames[i] = (p >= 0x08000000 and p < 0x08400000) and (cstr(p, 4):gsub("^%s+", "")) or "?"
    end
  end
  return gradeNames
end

local function savePointer()
  local p = mem.u32(A.savePtr)
  if p >= 0x02000000 and p < 0x0203C000 then return p end
end

local function readSettings()
  local save = savePointer()
  if not save then return nil end
  local s = save + 4
  local set = {
    announcer = mem.u8(s), clearText = mem.u8(s + 2), effects = mem.u8(s + 4), volume = mem.s32(s + 8),
    palette = mem.s32(s + 40), shadow = mem.s32(s + 44), lightMode = mem.u8(s + 48), sfx = mem.s32(s + 60),
    shakeAmount = mem.s32(s + 68), maxQueue = mem.s32(s + 76), colors = mem.s32(s + 80), placeEffect = mem.u8(s + 213),
    gradient = mem.u16(s + 228),
  }
  for _, o in ipairs(OPTIONS) do
    local v = set[o.key]
    local lo, hi = o.lo or 0, o.hi or 1
    if v < lo or v > hi then return nil end
  end
  if set.colors < 0 or set.colors > 6 then return nil end
  return set, save
end

-- ---------------------------------------------------------------- the player's colours
local function hex(r, g, b) return string.format("#%02x%02x%02x", r, g, b) end
local function up(v) return (v << 3) | (v >> 2) end
local function rgb(c) return hex(up(c & 31), up((c >> 5) & 31), up((c >> 10) & 31)) end

-- The menu backdrop is the gradient colour in eight bands, each a step lighter or darker; the window blends over it.
local function theme(set)
  local gradient = set and set.gradient or 0x7DC8
  local frame = set and set.palette or 5
  local colors = set and set.colors or 1 -- the game's default palette
  local light = set and set.lightMode == 1
  local t = {}
  local base = light and 206 or 24
  for i = 0, 7 do
    local a = 2 * (i + 1)
    local c = {}
    for k = 0, 2 do
      local c5 = (gradient >> (5 * k)) & 31
      c[k + 1] = up((c5 * (32 - a) + 16) // 32)
    end
    t["b" .. i] = hex(c[1], c[2], c[3])
    t["p" .. i] = hex(math.min(255, base + c[1] // 8), math.min(255, base + c[2] // 8), math.min(255, base + c[3] // 8))
  end
  local bank = frame + (frame > 6 and 2 or 0)
  local at = A.framePalettes + (colors < 2 and colors or 0) * 0x200 + bank * 32
  t.fd, t.fm, t.fl = rgb(mem.u16(at + 2)), rgb(mem.u16(at + 4)), rgb(mem.u16(at + 6))
  return t
end

-- ---------------------------------------------------------------- the pieces, from the game's sprites
local pieceCache = {}

-- A piece's 32 x 32 sprite (Classic draws it lower than the other modes): the drawn pixels, moved to the middle of
-- 32 x 16.
local function centred(raw)
  local px, x0, x1, y0, y1 = {}, 32, -1, 32, -1
  for t = 0, 15 do
    for y = 0, 7 do
      for x = 0, 7 do
        local b = raw:byte(t * 32 + y * 4 + x // 2 + 1)
        local v = (x % 2 == 0) and (b & 15) or (b >> 4)
        if v ~= 0 then
          local X, Y = (t % 4) * 8 + x, (t // 4) * 8 + y
          px[Y * 32 + X] = v
          if X < x0 then x0 = X end
          if X > x1 then x1 = X end
          if Y < y0 then y0 = Y end
          if Y > y1 then y1 = Y end
        end
      end
    end
  end
  if x1 < 0 then return nil end
  local dx, dy = (32 - (x1 - x0 + 1)) // 2 - x0, (16 - (y1 - y0 + 1)) // 2 - y0
  local out = {}
  for t = 0, 7 do
    for y = 0, 7 do
      for x = 0, 7, 2 do
        local Y = (t // 4) * 8 + y - dy
        local X = (t % 4) * 8 + x - dx
        local lo = (Y >= 0 and Y < 32 and X >= 0 and X < 32) and px[Y * 32 + X] or 0
        local hi = (Y >= 0 and Y < 32 and X + 1 >= 0 and X + 1 < 32) and px[Y * 32 + X + 1] or 0
        out[#out + 1] = string.char(lo | (hi << 4))
      end
    end
  end
  return table.concat(out)
end

local function piece(n) -- image key of piece n (0..6), or ""
  if not n or n < 0 or n > 6 then return "" end
  local raw = mem.read(A.pieceTiles + 512 * n, 512)
  local c = pieceCache[n]
  if not c or c.raw ~= raw then
    c = { raw = raw, tiles = centred(raw) }
    pieceCache[n] = c
  end
  if not c.tiles then return "" end
  local ok, key = pcall(gfx.decode, { tiles = c.tiles, palette = mem.read(A.piecePalettes + 32 * n, 32), width = 32,
    height = 16 })
  return ok and key or ""
end

-- ---------------------------------------------------------------- the game being played
local function readGame()
  local g = mem.u32(A.gamePtr)
  if g < 0x02000000 or not inRam(g) then return nil end
  if mem.s32(g + 380) ~= 10 or mem.s32(g + 384) ~= 40 then return nil end
  local mode = mem.s32(g + 732)
  if mode < MARATHON or mode > TRAINING then return nil end
  local d = {
    ptr = g, mode = mode, sub = mem.s32(g + 1052), goal = mem.s32(g + 872), held = mem.s32(g + 688),
    lines = mem.s32(g + 696), level = mem.s32(g + 700), score = mem.s32(g + 704), lost = mem.s32(g + 728) ~= 0,
    timer = mem.s32(g + 860), won = mem.s32(g + 868) ~= 0, finesse = mem.s32(g + 876), garbage = mem.s32(g + 880),
    attack = mem.s32(g + 900), pieces = mem.s32(g + 908), start = mem.s32(g + 984), igt = mem.s32(g + 1140),
    singles = mem.s32(g + 1012), doubles = mem.s32(g + 1016), triples = mem.s32(g + 1020), quads = mem.s32(g + 1024),
    tspins = mem.s32(g + 1028), perfect = mem.s32(g + 1032), streak = mem.s32(g + 1036), combo = mem.s32(g + 1040),
    holds = mem.s32(g + 1044), zoned = mem.s32(g + 1048), queue = {},
  }
  local node = mem.u32(g + 392)
  local size = math.min(mem.s32(g + 400), 5)
  for i = 1, size do
    if not inRam(node) then break end
    d.queue[i] = mem.s32(node + 8)
    node = mem.u32(node)
  end
  return d
end

local DIFFICULTY = { "Easy", "Medium", "Hard" }

local function modeTitle(d)
  local m = d.mode
  if m == MARATHON then
    return "Marathon " .. (d.sub ~= 0 and "Zone " or "") .. (d.goal > 0 and d.goal or "Endless")
  elseif m == SPRINT then
    return "Sprint " .. d.goal .. (d.sub ~= 0 and " Attack" or "")
  elseif m == DIG then
    return "Dig " .. d.goal .. (d.sub ~= 0 and " Efficiency" or "")
  elseif m == ULTRA then
    return "Ultra " .. d.goal // 3600 .. "min"
  elseif m == SURVIVAL then
    return "Survival " .. (DIFFICULTY[d.goal] or "")
  elseif m == CLASSIC then
    return "Classic " .. (d.sub ~= 0 and "B-Type" or "A-Type")
  elseif m == MASTER then
    return "Master" .. (d.sub ~= 0 and " Classic" or "")
  end
  return ({ [BATTLE] = "2P Battle", [BLITZ] = "Blitz", [COMBO] = "Combo", [TRAINING] = "Training" })[m]
end

local function ofLines(n, lines)
  if lines <= 0 then return "No lines cleared yet" end
  return string.format("%d%% of your lines", math.floor(n * 100 / lines + 0.5))
end

-- The pause screen's stats sheet, in its order.
local function sheet(d)
  local m = d.mode
  local rows = {}
  local function add(key, label, value, tip) rows[#rows + 1] = { key = key, label = label, value = tostring(value), tip = tip } end
  add("time", "Time", timeText(d.timer), "The clock the game shows")
  add("igt", "IGT", timeText(d.igt), "Time the pieces were in play")
  if m == MARATHON or m == BLITZ or m == CLASSIC then
    if m ~= BLITZ then add("start", "Start Level", d.start, "The level you started on") end
    add("level", "Final Level", d.level, "The level you are on now")
    add("score", "Score", d.score, "Points this game")
  elseif m == ULTRA then
    add("score", "Score", d.score, "Points this game")
  elseif m == MASTER then
    add("level", "Level", d.level, "The level you are on now")
  end
  add("lines", "Lines", d.lines, "Lines cleared this game")
  add("pieces", "Pieces", d.pieces, "Pieces placed this game")
  add("pps", "PPS", ppsText(d.pieces, d.timer), "Pieces placed per second")
  if m ~= CLASSIC then add("finesse", "Finesse", d.finesse, "Extra key presses over the best") end
  add("singles", "Singles", d.singles, ofLines(d.singles, d.lines))
  add("doubles", "Doubles", d.doubles, ofLines(2 * d.doubles, d.lines))
  add("triples", "Triples", d.triples, ofLines(3 * d.triples, d.lines))
  add("quads", "Quads", d.quads, ofLines(4 * d.quads, d.lines))
  add("tspins", "T-Spins", d.tspins, "Line clears made by spinning a T")
  add("perfect", "Perfect Clears", d.perfect, "Clears that emptied the board")
  add("streak", "Max Streak", d.streak, "Longest back-to-back run")
  add("combo", "Max Combo", d.combo, "Longest run of clearing pieces")
  add("holds", "Times Held", d.holds, "Pieces sent to hold")
  if d.zoned > 0 then add("zoned", "Max MultiClear", d.zoned, "Most lines cleared in one Zone") end
  return rows
end

-- the HUD shows no score in these modes, only the clock
local TIMED = { [SPRINT] = true, [DIG] = true, [COMBO] = true, [SURVIVAL] = true, [MASTER] = true }

-- ---------------------------------------------------------------- alerts
local seen       -- last tick's counters, per game
local alertText, alertLeft = "", 0

local function say(text) alertText, alertLeft = text, 24 end

local function watch(d, save)
  local tops = {}
  for _, at in ipairs({ 640, 720, 800, 880, 960, 1040, 1120, 1200, 1280, 1360, 1440, 1520, 1600, 1680, 1840, 1920, 2000,
    2080, 2160, 2240, 2320, 2400, 2480, 2560, 2640, 2720, 2800, 2888, 2976, 3056, 3136, 3216 }) do
    tops[#tops + 1] = mem.read(save + at, 16)
  end
  tops = table.concat(tops)
  local now = d and { ptr = d.ptr, pieces = d.pieces, quads = d.quads, tspins = d.tspins, perfect = d.perfect,
    level = d.level, over = d.lost or d.won, won = d.won } or {}
  now.tops = tops
  local was = seen
  seen = now
  if not was then return end
  if d and was.ptr == now.ptr and was.pieces and now.pieces >= was.pieces then
    if now.level > was.level then say("Level " .. now.level) end
    if now.quads > was.quads then say("Quad!") end
    if now.tspins > was.tspins then say("T-Spin!") end
    if now.perfect > was.perfect then say("Perfect Clear!") end
    if now.over and not was.over then say(now.won and "CLEAR!" or "GAME OVER") end
  end
  if now.tops ~= was.tops and was.tops and (now.over or was.over) then say("New Record!") end
end

-- ---------------------------------------------------------------- pages
local function track(pct, width) -- left edge of the slider block, in px (1ap = 2.168px)
  pct = math.max(0, math.min(1, pct))
  return string.format("%.2fpx", pct * (width - 8) * 2.168)
end

local function progress(d)
  local m = d.mode
  if d.goal and d.goal > 0 then
    if m == MARATHON or (m == CLASSIC) then return d.lines, d.goal end
    if m == SPRINT then return d.sub ~= 0 and d.attack or d.lines, d.goal end
    if m == DIG then return d.garbage, d.goal end
    if m == ULTRA or m == BLITZ then return d.timer, d.goal end
  end
end

local function statsPage(d, live, paused, set, ui)
  local out = { has = d ~= nil, hold = "", next = {}, left = {}, right = {} }
  local rows
  if d then
    rows = sheet(d)
    out.title = modeTitle(d)
    if not live then out.status = "Last game"
    elseif d.lost then out.status = "GAME OVER"
    elseif d.won then out.status = "CLEAR!"
    elseif paused then out.status = "PAUSE!"
    else out.status = "" end
    out.scoreLabel, out.score = "Score", d.score
    if TIMED[d.mode] then out.scoreLabel, out.score = "Time", timeText(d.timer) end
    out.level = d.level
    out.linesLabel = "Lines"
    out.lines = d.mode == DIG and d.garbage or d.lines
    if d.mode == SPRINT and d.sub ~= 0 then out.linesLabel, out.lines = "Attack", d.attack end
    local now, goal = progress(d)
    if now then
      out.bar = true
      out.block = track(now / goal, 112)
      if d.mode == ULTRA or d.mode == BLITZ then
        out.goal = timeText(math.max(0, goal - now)) .. " left"
      else
        out.goal = now .. " / " .. goal
      end
    end
  else
    out.title, out.status = "Stats", ""
    out.scoreLabel, out.score, out.level, out.lines, out.linesLabel = "Score", "-", "-", "-", "Lines"
    rows = sheet({ mode = MARATHON, timer = 0, igt = 0, start = 0, level = 0, score = 0, lines = 0, pieces = 0,
      finesse = 0, singles = 0, doubles = 0, triples = 0, quads = 0, tspins = 0, perfect = 0, streak = 0, combo = 0,
      holds = 0, zoned = 0 })
    for _, r in ipairs(rows) do r.value = "-" end
  end
  local half = math.ceil(#rows / 2)
  out.tip = d and "Tap a stat to see what it counts" or "Start a game from Play"
  for i, r in ipairs(rows) do
    r.on = ui.stat == r.key
    if r.on then out.tip = r.tip end
    local col = i <= half and out.left or out.right
    col[#col + 1] = r
  end
  -- hold box and next queue, like the HUD
  out.holdBox = not (d and d.mode == CLASSIC) -- Classic has no hold
  if d and out.holdBox then out.hold = piece(d.held) end
  local show = set and set.maxQueue or 5
  if d and d.mode == CLASSIC then show = 1 elseif d and d.mode == MASTER then show = math.min(show, 3) end
  for i = 1, 5 do
    local img = (d and i <= show) and piece(d.queue[i]) or ""
    out.next[i] = { img = img, has = img ~= "" }
  end
  out.nextHeight = string.format("%.2fpx", (20 * math.max(1, math.min(show, 5)) + 8) * 2.168) -- as tall as the queue
  out.hasHold = out.hold ~= ""
  return out
end

local function entry(save, at, kind, i)
  local e = save + at + 16 * i
  local v = mem.s32(e + 12)
  if v <= 0 then return nil end
  local name = trimmed(e)
  if kind == "score" then return name, tostring(v), v end
  if kind == "time" then return name, timeText(v), v end
  local g = mem.s8(save + at + 80 + i)
  return name, (grades()[math.max(0, math.min(32, g))] or "?") .. " " .. timeText(v), v
end

local function indexOf(list, v)
  for i, x in ipairs(list or {}) do if x == v then return i - 1 end end
  return 0
end

local function recordChoice(d, ui)
  local mode, type_, goal = tonumber(ui.mode), tonumber(ui.ra), tonumber(ui.rb)
  if not mode then
    mode, type_, goal = 1, 0, 0
    for i, m in ipairs(MODES) do
      if d and m.game == d.mode then
        mode = i
        type_ = m.types and math.min(math.max(d.sub, 0), 1) or 0
        goal = indexOf(m.goalValues, d.goal)
      end
    end
  end
  local m = MODES[mode] or MODES[1]
  if not m.types then type_ = 0 end
  if not m.goals then goal = 0 end
  return mode, math.max(0, math.min(type_ or 0, 1)), math.max(0, math.min(goal or 0, #(m.goals or { 1 }) - 1))
end

local PIECE_OF_MODE = { 5, 0, 6, 3, 1, 4, 2, 3, 5 }

local function recordsPage(save, d, ui)
  local mode, type_, goal = recordChoice(d, ui)
  local m = MODES[mode]
  local out = { title = m.name, modes = {}, types = {}, goals = {}, rows = {}, hasTypes = m.types ~= nil,
    hasGoals = m.goals ~= nil, bare = m.types == nil and m.goals == nil,
    withRows = m.types ~= nil or m.goals ~= nil, typeLabel = m.typeLabel or "", goalLabel = m.goalLabel or "" }
  for i, x in ipairs(MODES) do out.modes[i] = { name = x.name, id = i, on = i == mode, ra = 0, rb = 0 } end
  for i, x in ipairs(m.types or {}) do
    out.types[i] = { name = x, id = i - 1, on = type_ == i - 1, off = type_ ~= i - 1, mode = mode, rb = goal }
  end
  for i, x in ipairs(m.goals or {}) do
    out.goals[i] = { name = x, id = i - 1, on = goal == i - 1, off = goal ~= i - 1, mode = mode, ra = type_ }
  end
  local at, kind = board(mode, type_, goal)
  local values = {}
  local sel = tonumber(ui.rank) or 0
  out.empty = true
  for i = 0, 4 do
    local name, text, v
    if save then name, text, v = entry(save, at, kind, i) end
    values[i] = v
    if name then out.empty = false end
    out.rows[i + 1] = { rank = (i + 1) .. ".", name = name or "", value = text or "", id = i, on = sel == i and name ~= nil,
      mode = mode, ra = type_, rb = goal }
  end
  if out.empty then
    out.detail = "No records yet"
  elseif values[sel] and sel > 0 and values[0] and kind ~= "grade" then -- grades have no single gap to show
    local gap = values[0] - values[sel]
    if kind == "time" and mode ~= 7 then
      out.detail = timeText(-gap) .. " behind 1st"
    elseif kind == "time" then
      out.detail = timeText(gap) .. " short of 1st"
    else
      out.detail = gap .. " behind 1st"
    end
  else
    out.detail = "Best: " .. out.rows[1].value .. " by " .. out.rows[1].name
  end
  out.piece = piece(PIECE_OF_MODE[mode])
  return out
end

local function profilePage(save)
  local out = { totals = {}, best = {}, pieces = {} }
  local st = save and save + 7296
  local played = st and mem.s32(st) or 0
  out.playtime = "Playtime: " .. hoursText(math.max(0, played))
  local name = save and trimmed(save + 628) or ""
  local function total(label, v) out.totals[#out.totals + 1] = { label = label, value = tostring(v) } end
  -- the save's own counters: one "completed" per result screen, "lost" when the board topped out
  local games, lost = st and mem.s32(st + 8) or 0, st and mem.s32(st + 12) or 0
  total("Games", games)
  total("Won", math.max(0, games - lost))
  total("Lost", lost)
  out.name = name ~= "" and name or "-"
  for i, m in ipairs(MODES) do
    local row = { name = m.name, value = "-", id = i, ra = 0, rb = 0 }
    if save then
      for t = 0, (m.types and 1 or 0) do
        for g = 0, #(m.goals or { 1 }) - 1 do
          if row.value == "-" then
            local at, kind = board(i, t, g)
            local who, text = entry(save, at, kind, 0)
            if who then
              row.value, row.ra, row.rb = text, t, g
              if m.goals and i ~= 7 then row.name = m.name .. " " .. m.goals[g + 1] end
            end
          end
        end
      end
    end
    out.best[i] = row
  end
  for i = 0, 6 do out.pieces[i + 1] = { img = piece(i) } end
  return out
end

local function optionsPage(set)
  local out = { rows = {} }
  for i, o in ipairs(OPTIONS) do
    local v = set and set[o.key]
    local text = "-"
    if v then
      if o.bool then text = v ~= 0 and "ON" or "OFF"
      elseif o.percent then text = (v * o.percent) .. "%"
      else text = tostring(v + (o.plus or 0)) end
    end
    out.rows[i] = { name = o.name, value = text, key = o.key }
  end
  return out
end

-- ---------------------------------------------------------------- update
local last          -- the last game seen in the game scene
local wasInGame = false
local note, noteLeft = "", 0

function update(ui)
  local set, save = readSettings()
  local light = set ~= nil and set.lightMode == 1 -- the game swaps its two text colours with Light Mode
  local out = { t = theme(set), title = "", waiting = false, ready = true, light = light, dark = not light }
  if not set and ui.openEarly ~= "1" and ui.openEarly ~= 1 then
    out.waiting, out.ready = true, false
    return out
  end

  local scene = mem.u32(A.scenePtr)
  local inScene = inRam(scene) and mem.u32(scene) == A.gameScene
  local d = readGame()
  local inGame = inScene and d ~= nil
  if d then last = d end -- the game keeps the finished game in memory after quitting
  local paused = inGame and mem.u8(A.canDraw) == 0

  if save then watch(inGame and d or nil, save) end
  if alertLeft > 0 then alertLeft = alertLeft - 1 end
  if noteLeft > 0 then noteLeft = noteLeft - 1 end

  local page = ui.page or "stats"
  out.tab = { stats = page == "stats", records = page == "records", profile = page == "profile",
    settings = page == "settings" }
  out.alert = alertLeft > 0 and alertText or ""

  if page == "records" then
    out.r = recordsPage(save, last, ui)
    out.title = out.r.title
  elseif page == "profile" then
    out.p = profilePage(save)
    out.title = "Profile"
  elseif page == "settings" then
    out.o = optionsPage(set)
    out.o.note = noteLeft > 0 and note or "Kept when the game saves (Settings, SAVE)"
    out.title = "Settings"
  else
    out.s = statsPage(inGame and d or last, inGame, paused, set, ui)
    out.title = out.s.title
    if out.alert == "" then out.alert = out.s.status end
  end

  if inGame and not wasInGame then out.ui = { navigate = "stats" } end
  wasInGame = inGame
  return out
end

-- ---------------------------------------------------------------- taps
actions = {}

local function told(text)
  note, noteLeft = text, 32
end

function actions.option(key, dir)
  local o = OPTION_BY_KEY[key]
  local set, save = readSettings()
  if not o or not set then return end
  local v = set[o.key]
  local at = save + 4 + o.off
  local ok, why
  if o.bool then
    ok, why = mem.write8(at, v ~= 0 and 0 or 1)
  else
    local lo, hi = o.lo, o.hi
    v = v + (tonumber(dir) or 1)
    if v > hi then v = lo elseif v < lo then v = hi end
    ok, why = mem.write32(at, v)
    -- the game's own menu turns shake on when the amount goes up
    if ok and o.key == "shakeAmount" and v > 0 then mem.write8(save + 4 + 3, 1) end
  end
  if not ok then
    told("Not changed: " .. tostring(why))
  elseif o.key == "palette" then
    told("The game redraws it on its next screen")
  elseif o.key == "volume" then
    told("Music changes with the next song")
  else
    told(o.name .. " changed")
  end
end

-- ---------------------------------------------------------------- which ROM
function probe()
  if mem.read(0x0825598C, 6) ~= "v3.4.5" then return false, "Made for Apotris v3.4.5." end
  return true
end
