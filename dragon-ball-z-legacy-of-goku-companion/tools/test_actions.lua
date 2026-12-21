-- Offline action checks. Run: PACK_DIR=. lua tools/test_actions.lua  (stubs the game so no ROM is needed)
local ram = { hpMax = 105, hp = 105, lvIdx = 0, exp = 0, ki = 100, kiMax = 100, clockBase = 0, clockFrames = 0,
  attacks = 1, optText = 2, optMusic = 4, optSfx = 8, questFlags = { 0, 0, 0, 0, 0, 0, 0, 0, 0 } }
local bag = {}
for i = 1, 31 do bag[i] = 0 end
ram.items = bag
local writes = {}
local G = {
  probe = function() return true end,
  ram = function(_, n) return ram[n] end,
  at = function(_, n, i) if n == "levelThr" then return 350 end end,
  addr = function(_, n) return n end,
}
game = {}
pack = { require = function() return { forGame = function() return G end, unsupported = function() return "x" end } end }
mem = { write8 = function(a, v) writes[#writes + 1] = a .. "=" .. v end }
local root = (os.getenv("PACK_DIR") or "."); dofile(root .. "/main.lua")

-- gating: nothing in RAM yet -> waiting, OPEN shows defaults
ram.hpMax, ram.hp = 0, 0
local o = update({}); assert(o.waiting == true and o.ready == false, "waiting at the title")
o = update({ openEarly = "1" }); assert(o.ready == true and o.mHp == "105" and o.qEmpty == true, "OPEN early")
ram.hpMax, ram.hp = 105, 105
o = update({}); assert(o.ready == true and o.mLevel == "1" and o.mNext == "350", "ready in game")

-- lists
ram.questFlags[1] = 8 -- quest 0 (byte 0 bit 3)
ram.items[1], ram.items[2] = 1, 2 -- Flowers 3
ram.items[20] = 1 -- Senzu Bean (singular)
o = update({}); assert(o.q0 == "Roshi's Magazines" and o.qEmpty == false, "quest shown")
assert(o.n0 == "3" and o.i0 == "Flowers" and o.n1 == "1" and o.i1 == "Senzu Bean", "inventory rows")
assert(o.a0 == "Ki Blast" and o.a1 == "", "attacks")

-- rows and scroll
local r = actions.mainRow(0); assert(r.navigate == "quests" and r.set.sel == "0", "mainRow quests")
r = actions.mainRow(6); assert(r.navigate == nil and r.set.sel == "6", "mainRow exit stays")
r = actions.qScroll("0", 1); assert(r.set.qtop == "0", "qScroll clamps with a short list")

-- save page is informational only
r = actions.saveRow(0); assert(r.set.saveMsg == "1" and #writes == 0, "save info, no write")
r = actions.saveRow(2); assert(r.navigate == "main", "save exit")

-- options: first tap selects, second cycles and writes the game's byte
r = actions.optRow(0, "3"); assert(r.set.osel == "0" and #writes == 0, "select only")
r = actions.optRow(0, "0"); assert(writes[1] == "optText=0", "text speed wraps 2 -> 0: " .. tostring(writes[1]))
r = actions.optRow(1, "1"); assert(writes[2] == "optMusic=5", "music +1")
r = actions.optRow(2, "2"); assert(writes[3] == "optSfx=0", "sfx wraps 8 -> 0")
r = actions.optRow(3, "3"); assert(r.navigate == "main", "options exit")
ram.hpMax, ram.hp = 0, 0
local n = #writes; actions.optRow(1, "1"); assert(#writes == n, "no write while the game is not running")
print("actions ok")
