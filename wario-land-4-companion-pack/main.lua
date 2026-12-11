-- Koyote Lab 002 / 0.9.4. Read only; AWAE rev 0.
-- Static ROM maps with a separately positioned live marker and pause snapshot.
-- 0.9.3: a drawing that fails is skipped, but running out of time or memory is passed on to update()'s net
function SAFE093(f, ...)
  local ok, v = pcall(f, ...)
  if not ok and type(v) == "string" and (v:find("exceeded", 1, true) or v:find("memory", 1, true)) then error(v, 0) end
  return ok, v
end
local fields = {
  {"passage", 0x03000002, 1},
  {"stage", 0x03000003, 1},
  {"stageId", 0x03000004, 1},
  {"difficulty", 0x03000017, 1},
  {"room", 0x03000024, 1},
  {"escapeSwitch", 0x03000032, 1},
  {"timerState", 0x03000047, 1},
  {"bossRoom", 0x0300001B, 1},
  {"totalScore", 0x03000BF4, 4},
  {"stageScore", 0x03000BF8, 4},
  {"ne", 0x03000C07, 1},
  {"se", 0x03000C08, 1},
  {"sw", 0x03000C09, 1},
  {"nw", 0x03000C0A, 1},
  {"cd", 0x03000C0B, 1},
  {"keyzer", 0x03000C0C, 1},
  {"switchPressed", 0x03000C0D, 1},
  {"mode", 0x03000C3A, 2},
  {"submode", 0x03000C3C, 2},
  {"pauseFlag", 0x03000C35, 1},
  {"hitLeft", 0x030018CA, 2},
  {"hitTop", 0x030018CC, 2},
  {"hitRight", 0x030018CE, 2},
  {"hitBottom", 0x030018D0, 2},
  {"reaction", 0x03001898, 1},
  {"pose", 0x03001899, 1},
  {"x", 0x030018AA, 2},
  {"y", 0x030018AC, 2},
  {"vx", 0x030018AE, 2},
  {"vy", 0x030018B0, 2},
  {"hp", 0x03001910, 1},
  {"gauge", 0x03001914, 1},
  {"t0", 0x03000BF0, 1},
  {"t1", 0x03000BF1, 1},
  {"t2", 0x03000BF2, 1},
  {"t3", 0x03000BF3, 1},
}
local passages = {[0]="Entry", "Emerald", "Ruby", "Topaz", "Sapphire", "Golden Pyramid", "Sound Room"}
local levels = {[0]={[0]="Hall of Hieroglyphs"}, [1]={[0]="Palm Tree Paradise","Wildflower Fields","Mystic Lake","Monsoon Jungle"}, [2]={[0]="The Curious Factory","The Toxic Landfill","40 Below Fridge","Pinball Zone"}, [3]={[0]="Toy Block Tower","The Big Board","Doodle Woods","Domino Row"}, [4]={[0]="Crescent Moon Village","Arabian Night","Fiery Cavern","Hotel Horror"}, [5]={[0]="Golden Passage"}}
local forms = {[0]="Normal", "Water", "Flaming", "Fat", "Frozen", "Zombie", "Snowman", "Bouncy", "Puffy", "Bat", "Flat", "Mask"}
local difficulties = {[0]="Normal", "Hard", "S-Hard"}
local modes = {[0]="Cutscene", "Stage select", "Game screen", "Soft reset", "Pause", "Quit", "Minigame", "Shop", "Demo", "File select", "Save reset", "Other", "Credits"}
local formTips = {
  [0] = {"Normal movement", "Use your standard attacks and explore."},
  [1] = {"Water movement", "Swim through the underwater route."},
  [2] = {"Fire power", "Jump while running; use flames on fire blocks."},
  [3] = {"Heavy body", "Use your weight to break special blocks."},
  [4] = {"Ice slide", "Slide through spikes; a collision can break the ice."},
  [5] = {"Drop through floors", "Jump on thin floors; light or water restores you."},
  [6] = {"Snowball", "Find a slope to roll through snow blocks."},
  [7] = {"High bounce", "Press A to bounce higher and reach ledges."},
  [8] = {"Float upward", "Rise to high passages; hitting a ceiling ends it."},
  [9] = {"Flight", "Use the bat form to reach higher areas."},
  [10] = {"Thin body", "Glide and slip through narrow gaps."},
  [11] = {"Special reaction", "Follow the game cues for this reaction."},
}
local bossNames = {[0]="Spoiled Rotten", "Cractus", "Cuckoo Condor", "Aerodent", "Catbat", "Golden Diva"}
local function s16(x) return x >= 32768 and x - 65536 or x end
local function s32(x) return x >= 2147483648 and x - 4294967296 or x end
local function read(a,n)
  if n == 1 then return mem.u8(a) end
  if n == 2 then return mem.u16(a) end
  return mem.u16(a) + 65536 * mem.u16(a+2)
end
local function flag(v)
  if v == 0 then return "No [0]" end
  if v == 1 or v == 2 then return "Yes ["..v.."]" end
  return "Unknown ["..v.."]"
end
local function validflag(v) return v == 0 or v == 1 or v == 2 end
function probe()
  if game.code ~= "AWAE" or game.version ~= 0 then return false, "AWAE revision 0 required" end
  return true
end
local romMaps = {
 ["0:0"]={
  [0]={w=41,h=23,key="m0-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R11  |  22: R00 / portal-linked"},
  [1]={w=34,h=14,key="m0-0-01", bx=0,by=0,bw=500,bh=300,links="02: R11  |  03: R02"},
  [2]={w=32,h=18,key="m0-0-02", bx=0,by=0,bw=500,bh=300,links="04: R01  |  05: R03"},
  [3]={w=34,h=14,key="m0-0-03", bx=0,by=0,bw=500,bh=300,links="06: R02  |  07: R04"},
  [4]={w=33,h=18,key="m0-0-04", bx=0,by=0,bw=500,bh=300,links="08: R03  |  09: R05"},
  [5]={w=34,h=14,key="m0-0-05", bx=0,by=0,bw=500,bh=300,links="10: R04  |  11: R06"},
  [6]={w=48,h=32,key="m0-0-06", bx=0,by=0,bw=500,bh=300,links="12: R05  |  13: R07"},
  [7]={w=34,h=14,key="m0-0-07", bx=0,by=0,bw=500,bh=300,links="14: R06  |  15: R08"},
  [8]={w=32,h=18,key="m0-0-08", bx=0,by=0,bw=500,bh=300,links="16: R07  |  17: R09"},
  [9]={w=34,h=14,key="m0-0-09", bx=0,by=0,bw=500,bh=300,links="18: R08  |  19: R10"},
  [10]={w=46,h=23,key="m0-0-10", bx=0,by=0,bw=500,bh=300,links="20: R09  |  21: R00"},
  [11]={w=19,h=14,key="m0-0-11", bx=0,by=0,bw=500,bh=300,links="23: R01  |  24: R00  |  25: R12  |  26: R12"},
  [12]={w=19,h=14,key="m0-0-12", bx=0,by=0,bw=500,bh=300,links="27: R11  |  28: R11"},
 },
 ["1:0"]={
  [0]={w=25,h=14,key="m1-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R09"},
  [1]={w=42,h=14,key="m1-0-01", bx=0,by=0,bw=500,bh=300,links="02: R06"},
  [2]={w=59,h=19,key="m1-0-02", bx=0,by=0,bw=500,bh=300,links="05: R09  |  06: R03"},
  [3]={w=72,h=19,key="m1-0-03", bx=0,by=0,bw=500,bh=300,links="07: R02  |  08: R04  |  10: R04  |  12: Portal"},
  [4]={w=33,h=23,key="m1-0-04", bx=0,by=0,bw=500,bh=300,links="09: R03  |  11: R03  |  14: R05"},
  [5]={w=33,h=19,key="m1-0-05", bx=0,by=0,bw=500,bh=300,links="15: R04  |  16: R06  |  18: R08  |  21: R00 / portal-linked  |  25: R11"},
  [6]={w=39,h=14,key="m1-0-06", bx=0,by=0,bw=500,bh=300,links="17: R05  |  22: R01"},
  [7]={w=21,h=31,key="m1-0-07", bx=0,by=0,bw=500,bh=300,links="13: Portal  |  23: R10"},
  [8]={w=19,h=24,key="m1-0-08", bx=0,by=0,bw=500,bh=300,links="19: R00 / portal-linked  |  20: R05"},
  [9]={w=52,h=14,key="m1-0-09", bx=0,by=0,bw=500,bh=300,links="03: R00  |  04: R02"},
  [10]={w=19,h=23,key="m1-0-10", bx=0,by=0,bw=500,bh=300,links="24: R07"},
  [11]={w=19,h=25,key="m1-0-11", bx=0,by=0,bw=500,bh=300,links="26: R05"},
 },
 ["1:1"]={
  [0]={w=50,h=25,key="m1-1-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R02  |  02: R02  |  03: R01"},
  [1]={w=30,h=28,key="m1-1-01", bx=0,by=0,bw=500,bh=300,links="04: R00"},
  [2]={w=90,h=31,key="m1-1-02", bx=0,by=0,bw=500,bh=300,links="05: R00  |  06: R00  |  07: R03  |  08: R03  |  09: R04  |  10: R05  |  11: R05"},
  [3]={w=23,h=39,key="m1-1-03", bx=0,by=0,bw=500,bh=300,links="12: R02  |  13: R02"},
  [4]={w=47,h=36,key="m1-1-04", bx=0,by=0,bw=500,bh=300,links="14: R02"},
  [5]={w=28,h=34,key="m1-1-05", bx=0,by=0,bw=500,bh=300,links="15: R02  |  16: R02  |  17: R08  |  18: R09  |  19: R06  |  20: R06"},
  [6]={w=30,h=39,key="m1-1-06", bx=0,by=0,bw=500,bh=300,links="21: R05  |  22: R05  |  23: Portal  |  35: R12"},
  [7]={w=44,h=54,key="m1-1-07", bx=0,by=0,bw=500,bh=300,links="24: Portal  |  25: Portal"},
  [8]={w=60,h=29,key="m1-1-08", bx=0,by=0,bw=500,bh=300,links="26: Portal  |  27: R05  |  28: R09"},
  [9]={w=70,h=25,key="m1-1-09", bx=0,by=0,bw=500,bh=300,links="29: R05  |  30: R08  |  31: R10"},
  [10]={w=23,h=31,key="m1-1-10", bx=0,by=0,bw=500,bh=300,links="32: R09  |  37: R13"},
  [11]={w=19,h=50,key="m1-1-11", bx=0,by=0,bw=500,bh=300,links="33: Portal  |  34: Portal"},
  [12]={w=24,h=27,key="m1-1-12", bx=0,by=0,bw=500,bh=300,links="36: R06"},
  [13]={w=20,h=30,key="m1-1-13", bx=0,by=0,bw=500,bh=300,links="38: R10"},
 },
 ["1:2"]={
  [0]={w=25,h=14,key="m1-2-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: Portal"},
  [1]={w=40,h=39,key="m1-2-01", bx=0,by=0,bw=500,bh=300,links="02: Portal  |  03: R02  |  04: R07  |  19: R08  |  20: R09"},
  [2]={w=64,h=35,key="m1-2-02", bx=0,by=0,bw=500,bh=300,links="05: R01  |  06: R03  |  23: R10"},
  [3]={w=40,h=75,key="m1-2-03", bx=0,by=0,bw=500,bh=300,links="07: R02  |  08: R04"},
  [4]={w=35,h=35,key="m1-2-04", bx=0,by=0,bw=500,bh=300,links="09: R03  |  10: R05"},
  [5]={w=87,h=58,key="m1-2-05", bx=0,by=0,bw=500,bh=300,links="11: R04  |  12: R06  |  13: R06  |  14: R07"},
  [6]={w=42,h=27,key="m1-2-06", bx=0,by=0,bw=500,bh=300,links="15: R05  |  16: R05  |  25: R11"},
  [7]={w=145,h=14,key="m1-2-07", bx=0,by=0,bw=500,bh=300,links="17: R05  |  18: R01"},
  [8]={w=25,h=14,key="m1-2-08", bx=0,by=0,bw=500,bh=300,links="21: R01"},
  [9]={w=25,h=14,key="m1-2-09", bx=0,by=0,bw=500,bh=300,links="22: R01"},
  [10]={w=25,h=18,key="m1-2-10", bx=0,by=0,bw=500,bh=300,links="24: R02"},
  [11]={w=27,h=41,key="m1-2-11", bx=0,by=0,bw=500,bh=300,links="26: R06"},
 },
 ["1:3"]={
  [0]={w=61,h=14,key="m1-3-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R01  |  34: R00 / portal-linked  |  37: R15"},
  [1]={w=144,h=23,key="m1-3-01", bx=0,by=0,bw=500,bh=300,links="02: R00  |  03: R02  |  04: R03"},
  [2]={w=40,h=41,key="m1-3-02", bx=0,by=0,bw=500,bh=300,links="06: R01  |  07: R06  |  08: R04  |  09: R00 / portal-linked  |  10: R05  |  11: R00 / portal-linked  |  35: R14"},
  [3]={w=19,h=14,key="m1-3-03", bx=0,by=0,bw=500,bh=300,links="05: R01"},
  [4]={w=32,h=120,key="m1-3-04", bx=0,by=0,bw=500,bh=300,links="13: R02  |  14: R02  |  15: R02"},
  [5]={w=70,h=14,key="m1-3-05", bx=0,by=0,bw=500,bh=300,links="12: R02"},
  [6]={w=40,h=50,key="m1-3-06", bx=0,by=0,bw=500,bh=300,links="16: R02  |  17: R07  |  18: R10  |  29: R12"},
  [7]={w=93,h=23,key="m1-3-07", bx=0,by=0,bw=500,bh=300,links="19: R06  |  20: R08"},
  [8]={w=33,h=50,key="m1-3-08", bx=0,by=0,bw=500,bh=300,links="21: R07  |  22: R10  |  23: R09"},
  [9]={w=66,h=19,key="m1-3-09", bx=0,by=0,bw=500,bh=300,links="24: R08"},
  [10]={w=67,h=23,key="m1-3-10", bx=0,by=0,bw=500,bh=300,links="25: R08  |  26: R06  |  27: Portal"},
  [11]={w=27,h=23,key="m1-3-11", bx=0,by=0,bw=500,bh=300,links="28: Portal"},
  [12]={w=130,h=14,key="m1-3-12", bx=0,by=0,bw=500,bh=300,links="30: R06  |  31: R13"},
  [13]={w=19,h=14,key="m1-3-13", bx=0,by=0,bw=500,bh=300,links="32: R12  |  33: R00"},
  [14]={w=42,h=18,key="m1-3-14", bx=0,by=0,bw=500,bh=300,links="36: R02"},
  [15]={w=47,h=18,key="m1-3-15", bx=0,by=0,bw=500,bh=300,links="38: R00"},
 },
 ["2:0"]={
  [0]={w=51,h=14,key="m2-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  17: R01"},
  [1]={w=69,h=23,key="m2-0-01", bx=0,by=0,bw=500,bh=300,links="01: R02  |  18: R00"},
  [2]={w=73,h=23,key="m2-0-02", bx=0,by=0,bw=500,bh=300,links="02: R01  |  03: R03  |  16: R00 / portal-linked  |  25: R09"},
  [3]={w=28,h=66,key="m2-0-03", bx=0,by=0,bw=500,bh=300,links="04: R02  |  05: R07  |  06: R04  |  07: R06"},
  [4]={w=36,h=33,key="m2-0-04", bx=0,by=0,bw=500,bh=300,links="08: R03  |  09: R05  |  23: R10"},
  [5]={w=52,h=32,key="m2-0-05", bx=0,by=0,bw=500,bh=300,links="10: R04  |  11: R06  |  19: R08  |  20: R00 / portal-linked"},
  [6]={w=36,h=37,key="m2-0-06", bx=0,by=0,bw=500,bh=300,links="12: R05  |  13: R03"},
  [7]={w=110,h=31,key="m2-0-07", bx=0,by=0,bw=500,bh=300,links="14: R00 / portal-linked  |  15: R02"},
  [8]={w=30,h=45,key="m2-0-08", bx=0,by=0,bw=500,bh=300,links="21: R00 / portal-linked  |  22: R05"},
  [9]={w=30,h=21,key="m2-0-09", bx=0,by=0,bw=500,bh=300,links="24: R02"},
  [10]={w=37,h=22,key="m2-0-10", bx=0,by=0,bw=500,bh=300,links="26: R04"},
 },
 ["2:1"]={
  [0]={w=40,h=53,key="m2-1-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R01  |  02: R10"},
  [1]={w=34,h=66,key="m2-1-01", bx=0,by=0,bw=500,bh=300,links="03: R00  |  04: R02  |  05: Portal"},
  [2]={w=23,h=29,key="m2-1-02", bx=0,by=0,bw=500,bh=300,links="06: R01  |  23: R11"},
  [3]={w=61,h=32,key="m2-1-03", bx=0,by=0,bw=500,bh=300,links="07: Portal  |  08: Portal"},
  [4]={w=32,h=59,key="m2-1-04", bx=0,by=0,bw=500,bh=300,links="09: Portal  |  10: Portal  |  11: R06"},
  [5]={w=34,h=40,key="m2-1-05", bx=0,by=0,bw=500,bh=300,links="12: Portal"},
  [6]={w=72,h=40,key="m2-1-06", bx=0,by=0,bw=500,bh=300,links="13: R04  |  14: Portal  |  15: Portal  |  25: R12"},
  [7]={w=35,h=30,key="m2-1-07", bx=0,by=0,bw=500,bh=300,links="16: Portal"},
  [8]={w=39,h=86,key="m2-1-08", bx=0,by=0,bw=500,bh=300,links="17: Portal  |  18: R09  |  19: R10"},
  [9]={w=19,h=14,key="m2-1-09", bx=0,by=0,bw=500,bh=300,links="20: R08"},
  [10]={w=60,h=27,key="m2-1-10", bx=0,by=0,bw=500,bh=300,links="21: R08  |  22: R00"},
  [11]={w=30,h=27,key="m2-1-11", bx=0,by=0,bw=500,bh=300,links="24: R02"},
  [12]={w=28,h=16,key="m2-1-12", bx=0,by=0,bw=500,bh=300,links="26: R06"},
 },
 ["2:2"]={
  [0]={w=21,h=14,key="m2-2-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R02  |  03: R08"},
  [1]={w=42,h=26,key="m2-2-01", bx=0,by=0,bw=500,bh=300,links="04: R02  |  05: R02"},
  [2]={w=56,h=21,key="m2-2-02", bx=0,by=0,bw=500,bh=300,links="02: R01  |  06: R01  |  07: R00  |  08: R08  |  09: R03  |  10: R03"},
  [3]={w=36,h=17,key="m2-2-03", bx=0,by=0,bw=500,bh=300,links="11: R02  |  12: R02  |  13: R07  |  14: Portal"},
  [4]={w=56,h=40,key="m2-2-04", bx=0,by=0,bw=500,bh=300,links="15: Portal  |  16: Portal  |  35: R09"},
  [5]={w=45,h=52,key="m2-2-05", bx=0,by=0,bw=500,bh=300,links="17: Portal  |  18: R05  |  19: R05  |  20: R05  |  21: R05  |  22: R05  |  23: R05  |  24: R05  |  25: R05  |  26: Portal"},
  [6]={w=47,h=32,key="m2-2-06", bx=0,by=0,bw=500,bh=300,links="33: R08  |  34: R08"},
  [7]={w=57,h=31,key="m2-2-07", bx=0,by=0,bw=500,bh=300,links="27: Portal  |  28: R03  |  37: R10"},
  [8]={w=20,h=22,key="m2-2-08", bx=0,by=0,bw=500,bh=300,links="29: R00  |  30: R02  |  31: R06  |  32: R06"},
  [9]={w=28,h=16,key="m2-2-09", bx=0,by=0,bw=500,bh=300,links="36: R04"},
  [10]={w=39,h=24,key="m2-2-10", bx=0,by=0,bw=500,bh=300,links="38: R07"},
 },
 ["2:3"]={
  [0]={w=45,h=101,key="m2-3-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: Portal  |  02: Portal  |  03: Portal  |  04: Portal  |  05: Portal  |  06: Portal  |  07: Portal  |  08: Portal  |  09: Portal  |  10: Portal  |  11: Portal  |  12: Portal"},
  [1]={w=32,h=22,key="m2-3-01", bx=0,by=0,bw=500,bh=300,links="13: Portal  |  14: Portal"},
  [2]={w=54,h=30,key="m2-3-02", bx=0,by=0,bw=500,bh=300,links="15: Portal  |  16: Portal  |  25: R07"},
  [3]={w=45,h=34,key="m2-3-03", bx=0,by=0,bw=500,bh=300,links="17: Portal  |  18: Portal  |  27: R09"},
  [4]={w=47,h=40,key="m2-3-04", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  20: Portal  |  29: R08"},
  [5]={w=65,h=38,key="m2-3-05", bx=0,by=0,bw=500,bh=300,links="21: Portal  |  22: Portal"},
  [6]={w=52,h=29,key="m2-3-06", bx=0,by=0,bw=500,bh=300,links="23: Portal  |  24: Portal"},
  [7]={w=38,h=21,key="m2-3-07", bx=0,by=0,bw=500,bh=300,links="26: R02"},
  [8]={w=30,h=27,key="m2-3-08", bx=0,by=0,bw=500,bh=300,links="28: R04"},
  [9]={w=19,h=32,key="m2-3-09", bx=0,by=0,bw=500,bh=300,links="30: R03"},
 },
 ["3:0"]={
  [0]={w=36,h=14,key="m3-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: Portal"},
  [1]={w=52,h=17,key="m3-0-01", bx=0,by=0,bw=500,bh=300,links="02: Portal  |  03: Portal  |  04: Portal  |  05: Portal"},
  [2]={w=42,h=18,key="m3-0-02", bx=0,by=0,bw=500,bh=300,links="06: Portal  |  07: Portal"},
  [3]={w=31,h=54,key="m3-0-03", bx=0,by=0,bw=500,bh=300,links="08: Portal  |  09: Portal  |  10: Portal  |  11: Portal  |  39: R14"},
  [4]={w=20,h=16,key="m3-0-04", bx=0,by=0,bw=500,bh=300,links="12: Portal  |  13: Portal  |  14: R04"},
  [5]={w=32,h=20,key="m3-0-05", bx=0,by=0,bw=500,bh=300,links="15: Portal  |  16: R06"},
  [6]={w=61,h=32,key="m3-0-06", bx=0,by=0,bw=500,bh=300,links="17: R06  |  18: Portal"},
  [7]={w=66,h=30,key="m3-0-07", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  20: Portal  |  21: Portal  |  22: Portal  |  23: R07  |  24: R10  |  41: R15"},
  [8]={w=34,h=20,key="m3-0-08", bx=0,by=0,bw=500,bh=300,links="25: Portal  |  26: Portal  |  27: R07"},
  [9]={w=20,h=14,key="m3-0-09", bx=0,by=0,bw=500,bh=300,links="28: Portal"},
  [10]={w=32,h=22,key="m3-0-10", bx=0,by=0,bw=500,bh=300,links="29: R10  |  30: R12  |  31: R11"},
  [11]={w=28,h=20,key="m3-0-11", bx=0,by=0,bw=500,bh=300,links="32: R10  |  33: R12"},
  [12]={w=54,h=26,key="m3-0-12", bx=0,by=0,bw=500,bh=300,links="34: R10  |  35: R11  |  36: Portal  |  37: R04"},
  [13]={w=20,h=14,key="m3-0-13", bx=0,by=0,bw=500,bh=300,links="38: Portal"},
  [14]={w=26,h=21,key="m3-0-14", bx=0,by=0,bw=500,bh=300,links="40: R03"},
  [15]={w=26,h=20,key="m3-0-15", bx=0,by=0,bw=500,bh=300,links="42: R07"},
 },
 ["3:1"]={
  [0]={w=39,h=14,key="m3-1-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R07"},
  [1]={w=52,h=28,key="m3-1-01", bx=0,by=0,bw=500,bh=300,links="02: R09  |  03: R02  |  04: R02"},
  [2]={w=57,h=27,key="m3-1-02", bx=0,by=0,bw=500,bh=300,links="05: R01  |  06: R01  |  07: R10  |  25: R11"},
  [3]={w=49,h=25,key="m3-1-03", bx=0,by=0,bw=500,bh=300,links="08: R10  |  09: R04"},
  [4]={w=63,h=31,key="m3-1-04", bx=0,by=0,bw=500,bh=300,links="10: R03  |  11: Portal  |  27: R12"},
  [5]={w=40,h=42,key="m3-1-05", bx=0,by=0,bw=500,bh=300,links="12: Portal  |  13: Portal  |  18: R05"},
  [6]={w=46,h=21,key="m3-1-06", bx=0,by=0,bw=500,bh=300,links="14: Portal  |  17: Portal"},
  [7]={w=48,h=17,key="m3-1-07", bx=0,by=0,bw=500,bh=300,links="15: R00  |  16: R09"},
  [8]={w=32,h=21,key="m3-1-08", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  20: R05"},
  [9]={w=47,h=23,key="m3-1-09", bx=0,by=0,bw=500,bh=300,links="21: R07  |  22: R01"},
  [10]={w=51,h=23,key="m3-1-10", bx=0,by=0,bw=500,bh=300,links="23: R02  |  24: R03"},
  [11]={w=26,h=20,key="m3-1-11", bx=0,by=0,bw=500,bh=300,links="26: R02"},
  [12]={w=24,h=18,key="m3-1-12", bx=0,by=0,bw=500,bh=300,links="28: R04"},
 },
 ["3:2"]={
  [0]={w=32,h=16,key="m3-2-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R01"},
  [1]={w=112,h=24,key="m3-2-01", bx=0,by=0,bw=500,bh=300,links="02: R00  |  03: R02  |  04: R05  |  05: Portal"},
  [2]={w=126,h=32,key="m3-2-02", bx=0,by=0,bw=500,bh=300,links="06: R01  |  07: R05  |  08: R04  |  09: R05  |  10: R03  |  15: Portal  |  24: Portal  |  28: R11"},
  [3]={w=108,h=32,key="m3-2-03", bx=0,by=0,bw=500,bh=300,links="11: R02  |  12: R04  |  23: Portal  |  26: R10"},
  [4]={w=31,h=73,key="m3-2-04", bx=0,by=0,bw=500,bh=300,links="13: R03  |  14: R02"},
  [5]={w=26,h=68,key="m3-2-05", bx=0,by=0,bw=500,bh=300,links="16: R02  |  17: R02  |  18: R01"},
  [6]={w=19,h=14,key="m3-2-06", bx=0,by=0,bw=500,bh=300,links="19: Portal"},
  [7]={w=19,h=14,key="m3-2-07", bx=0,by=0,bw=500,bh=300,links="20: Portal"},
  [8]={w=19,h=14,key="m3-2-08", bx=0,by=0,bw=500,bh=300,links="21: Portal"},
  [9]={w=19,h=14,key="m3-2-09", bx=0,by=0,bw=500,bh=300,links="22: Portal"},
  [10]={w=97,h=14,key="m3-2-10", bx=0,by=0,bw=500,bh=300,links="25: R03"},
  [11]={w=50,h=32,key="m3-2-11", bx=0,by=0,bw=500,bh=300,links="27: R02  |  29: R11  |  30: R11  |  31: R11  |  32: R11  |  33: R11  |  34: R11"},
 },
 ["3:3"]={
  [0]={w=37,h=14,key="m3-3-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R00 / portal-linked  |  02: R06  |  03: Portal"},
  [1]={w=64,h=14,key="m3-3-01", bx=0,by=0,bw=500,bh=300,links="04: Portal  |  05: Portal"},
  [2]={w=85,h=38,key="m3-3-02", bx=0,by=0,bw=500,bh=300,links="06: Portal  |  07: Portal  |  18: R10"},
  [3]={w=121,h=25,key="m3-3-03", bx=0,by=0,bw=500,bh=300,links="08: Portal  |  09: Portal  |  26: Portal"},
  [4]={w=48,h=58,key="m3-3-04", bx=0,by=0,bw=500,bh=300,links="10: Portal  |  11: Portal  |  12: R00 / portal-linked"},
  [5]={w=43,h=47,key="m3-3-05", bx=0,by=0,bw=500,bh=300,links="13: Portal  |  14: R04  |  20: Portal  |  21: Portal"},
  [6]={w=77,h=20,key="m3-3-06", bx=0,by=0,bw=500,bh=300,links="15: R00 / portal-linked  |  16: R00"},
  [7]={w=35,h=28,key="m3-3-07", bx=0,by=0,bw=500,bh=300,links="19: R11  |  22: Portal  |  23: Portal"},
  [8]={w=34,h=14,key="m3-3-08", bx=0,by=0,bw=500,bh=300,links="24: Portal  |  25: Portal"},
  [9]={w=23,h=32,key="m3-3-09", bx=0,by=0,bw=500,bh=300,links="27: Portal  |  28: Portal  |  29: Portal"},
  [10]={w=19,h=20,key="m3-3-10", bx=0,by=0,bw=500,bh=300,links="17: R02"},
  [11]={w=33,h=27,key="m3-3-11", bx=0,by=0,bw=500,bh=300,links="30: R07"},
 },
 ["4:0"]={
  [0]={w=29,h=30,key="m4-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  19: Portal  |  20: R10  |  24: R00 / portal-linked"},
  [1]={w=90,h=21,key="m4-0-01", bx=0,by=0,bw=500,bh=300,links="02: Portal  |  03: Portal"},
  [2]={w=51,h=32,key="m4-0-02", bx=0,by=0,bw=500,bh=300,links="04: Portal  |  05: Portal  |  06: Portal"},
  [3]={w=29,h=14,key="m4-0-03", bx=0,by=0,bw=500,bh=300,links="07: Portal"},
  [4]={w=145,h=34,key="m4-0-04", bx=0,by=0,bw=500,bh=300,links="08: Portal  |  09: Portal  |  25: R11"},
  [5]={w=52,h=23,key="m4-0-05", bx=0,by=0,bw=500,bh=300,links="10: Portal  |  11: Portal"},
  [6]={w=136,h=14,key="m4-0-06", bx=0,by=0,bw=500,bh=300,links="12: Portal  |  13: Portal  |  14: R08  |  18: R00 / portal-linked  |  27: R12"},
  [7]={w=24,h=29,key="m4-0-07", bx=0,by=0,bw=500,bh=300,links="15: Portal"},
  [8]={w=56,h=21,key="m4-0-08", bx=0,by=0,bw=500,bh=300,links="16: R00 / portal-linked  |  17: R06"},
  [9]={w=30,h=23,key="m4-0-09", bx=0,by=0,bw=500,bh=300,links="01: Portal  |  21: Portal"},
  [10]={w=19,h=50,key="m4-0-10", bx=0,by=0,bw=500,bh=300,links="22: R00 / portal-linked  |  23: R00"},
  [11]={w=31,h=19,key="m4-0-11", bx=0,by=0,bw=500,bh=300,links="26: R04"},
  [12]={w=19,h=22,key="m4-0-12", bx=0,by=0,bw=500,bh=300,links="28: R06"},
 },
 ["4:1"]={
  [0]={w=22,h=14,key="m4-1-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: Portal"},
  [1]={w=20,h=20,key="m4-1-01", bx=0,by=0,bw=500,bh=300,links="02: Portal  |  03: R09  |  04: Portal"},
  [2]={w=91,h=33,key="m4-1-02", bx=0,by=0,bw=500,bh=300,links="05: Portal  |  06: Portal  |  07: Portal  |  08: Portal  |  09: Portal  |  10: Portal  |  11: Portal  |  12: R07  |  31: R10"},
  [3]={w=26,h=41,key="m4-1-03", bx=0,by=0,bw=500,bh=300,links="13: Portal  |  14: Portal"},
  [4]={w=30,h=64,key="m4-1-04", bx=0,by=0,bw=500,bh=300,links="15: Portal  |  16: Portal  |  17: Portal"},
  [5]={w=26,h=24,key="m4-1-05", bx=0,by=0,bw=500,bh=300,links="18: Portal  |  33: R11"},
  [6]={w=39,h=37,key="m4-1-06", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  27: R06  |  28: R06  |  29: R06  |  30: R06"},
  [7]={w=40,h=48,key="m4-1-07", bx=0,by=0,bw=500,bh=300,links="20: Portal  |  21: R02  |  22: R08"},
  [8]={w=67,h=31,key="m4-1-08", bx=0,by=0,bw=500,bh=300,links="23: R07  |  24: R09"},
  [9]={w=68,h=31,key="m4-1-09", bx=0,by=0,bw=500,bh=300,links="25: R08  |  26: R01"},
  [10]={w=25,h=20,key="m4-1-10", bx=0,by=0,bw=500,bh=300,links="32: R02"},
  [11]={w=30,h=17,key="m4-1-11", bx=0,by=0,bw=500,bh=300,links="34: R05"},
 },
 ["4:2"]={
  [0]={w=28,h=14,key="m4-2-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R11  |  02: R10"},
  [1]={w=61,h=44,key="m4-2-01", bx=0,by=0,bw=500,bh=300,links="03: R10  |  04: Portal  |  29: R14"},
  [2]={w=61,h=44,key="m4-2-02", bx=0,by=0,bw=500,bh=300,links="05: R11  |  06: Portal"},
  [3]={w=97,h=21,key="m4-2-03", bx=0,by=0,bw=500,bh=300,links="07: Portal  |  08: Portal  |  30: R13"},
  [4]={w=97,h=21,key="m4-2-04", bx=0,by=0,bw=500,bh=300,links="09: Portal  |  10: Portal"},
  [5]={w=109,h=28,key="m4-2-05", bx=0,by=0,bw=500,bh=300,links="11: Portal  |  12: R07  |  13: Portal"},
  [6]={w=109,h=28,key="m4-2-06", bx=0,by=0,bw=500,bh=300,links="14: Portal  |  15: Portal"},
  [7]={w=50,h=19,key="m4-2-07", bx=0,by=0,bw=500,bh=300,links="16: R05"},
  [8]={w=26,h=20,key="m4-2-08", bx=0,by=0,bw=500,bh=300,links="17: Portal  |  18: Portal"},
  [9]={w=29,h=30,key="m4-2-09", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  20: Portal  |  21: Portal  |  28: Portal"},
  [10]={w=53,h=33,key="m4-2-10", bx=0,by=0,bw=500,bh=300,links="22: R00  |  23: R01"},
  [11]={w=53,h=33,key="m4-2-11", bx=0,by=0,bw=500,bh=300,links="24: R00  |  25: R02"},
  [12]={w=58,h=23,key="m4-2-12", bx=0,by=0,bw=500,bh=300,links="26: Portal  |  27: Portal"},
  [13]={w=27,h=22,key="m4-2-13", bx=0,by=0,bw=500,bh=300,links="31: R03"},
  [14]={w=20,h=48,key="m4-2-14", bx=0,by=0,bw=500,bh=300,links="32: R01  |  33: R14  |  34: R14"},
 },
 ["4:3"]={
  [0]={w=98,h=14,key="m4-3-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: Portal  |  02: Portal  |  03: Portal  |  31: R11"},
  [1]={w=98,h=14,key="m4-3-01", bx=0,by=0,bw=500,bh=300,links="04: Portal  |  05: Portal  |  06: Portal  |  07: Portal"},
  [2]={w=98,h=14,key="m4-3-02", bx=0,by=0,bw=500,bh=300,links="08: Portal  |  09: Portal  |  10: Portal  |  11: Portal  |  33: R11"},
  [3]={w=98,h=14,key="m4-3-03", bx=0,by=0,bw=500,bh=300,links="12: Portal  |  13: Portal  |  14: Portal  |  15: Portal  |  35: R11"},
  [4]={w=26,h=18,key="m4-3-04", bx=0,by=0,bw=500,bh=300,links="16: Portal"},
  [5]={w=26,h=32,key="m4-3-05", bx=0,by=0,bw=500,bh=300,links="17: Portal  |  18: Portal"},
  [6]={w=26,h=46,key="m4-3-06", bx=0,by=0,bw=500,bh=300,links="19: Portal  |  20: Portal  |  21: Portal"},
  [7]={w=26,h=32,key="m4-3-07", bx=0,by=0,bw=500,bh=300,links="22: Portal  |  23: Portal"},
  [8]={w=48,h=46,key="m4-3-08", bx=0,by=0,bw=500,bh=300,links="24: Portal  |  25: Portal  |  26: Portal  |  27: Portal  |  28: Portal  |  37: R12"},
  [9]={w=26,h=18,key="m4-3-09", bx=0,by=0,bw=500,bh=300,links="29: Portal"},
  [10]={w=26,h=18,key="m4-3-10", bx=0,by=0,bw=500,bh=300,links="30: Portal"},
  [11]={w=19,h=62,key="m4-3-11", bx=0,by=0,bw=500,bh=300,links="32: R00  |  34: R02  |  36: R03  |  39: R13"},
  [12]={w=42,h=17,key="m4-3-12", bx=0,by=0,bw=500,bh=300,links="38: R08"},
  [13]={w=36,h=27,key="m4-3-13", bx=0,by=0,bw=500,bh=300,links="40: R11  |  41: R13  |  42: R13  |  43: R00 / portal-linked"},
 },
 ["5:0"]={
  [0]={w=151,h=14,key="m5-0-00", bx=0,by=0,bw=500,bh=300,links="00: Portal  |  01: R01  |  02: R01  |  03: R01  |  04: R01  |  05: R01  |  06: R01  |  09: R00 / portal-linked  |  10: R02"},
  [1]={w=105,h=17,key="m5-0-01", bx=0,by=0,bw=500,bh=300,links="07: R00 / portal-linked  |  08: R00  |  16: R03  |  21: R03  |  27: R00 / portal-linked  |  28: R00 / portal-linked  |  29: R05  |  30: R03"},
  [2]={w=84,h=47,key="m5-0-02", bx=0,by=0,bw=500,bh=300,links="11: R00  |  12: R03"},
  [3]={w=37,h=32,key="m5-0-03", bx=0,by=0,bw=500,bh=300,links="13: R02  |  14: R04  |  15: R01  |  22: R00 / portal-linked"},
  [4]={w=56,h=34,key="m5-0-04", bx=0,by=0,bw=500,bh=300,links="17: R03  |  18: R05"},
  [5]={w=97,h=34,key="m5-0-05", bx=0,by=0,bw=500,bh=300,links="19: R04  |  20: R06  |  23: R00 / portal-linked  |  24: R01"},
  [6]={w=82,h=31,key="m5-0-06", bx=0,by=0,bw=500,bh=300,links="25: R05  |  26: R01"},
 },
}
local lastGameplay = nil
local lastStageKey = nil
local visitedStages, visitedRooms = {}, {}
local function copy(t)
  local out = {}
  for k,v in pairs(t) do out[k]=v end
  return out
end
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
function update(ui)
  local r, d = {}, {}
  for _,f in ipairs(fields) do
    local k,a,n = f[1],f[2],f[3]
    local v = read(a,n)
    r[k]=v
    d[k.."Raw"] = string.format("%0"..(n*2).."X", v).." / "..tostring(v)
  end
  local stageKey = r.passage..":"..r.stage
  local validStage = r.passage <= 5 and r.stage <= 4
  local paused = r.mode == 4 or (r.mode == 2 and (r.submode == 4 or r.pauseFlag ~= 0))
  local transitioning = r.mode == 2 and (r.submode == 0 or r.submode == 1 or r.submode == 5)
  local active = r.mode == 2 and r.submode == 2 and validStage and not paused
  -- Pause RAM may be repurposed by the game's pause screen. Preserve the last confirmed state.
  -- Door fades/freeze are held only while the same stage is reported; actual menus/exits clear it.
  if lastGameplay and (paused or (transitioning and stageKey == lastStageKey)) then
    local held=copy(lastGameplay);held.snapshotHeld=true;return held
  end
  d.snapshotHeld=false
  if not active then lastGameplay = nil; lastStageKey = nil end
  d.sessionStatus = active and "LIVE / GAMEPLAY" or "STANDBY / ENTER A STAGE"
  local ordinary = active and r.stage < 4 and r.bossRoom == 0
  local function live(v) return active and tostring(v) or "--" end
  local function loot(v) return ordinary and flag(v) or "--" end
  d.notice = active and "LIVE / compare against game HUD" or "NOT LIVE / raw bytes may be stale"
  d.hp = active and r.hp<=8 and r.hp or 0
  d.hpLabel = active and r.hp<=8 and (r.hp.." / 8") or "--"
  d.gaugeLabel = active and r.gauge<=8 and (r.gauge.." / 8") or "--"
  d.stagePoints = live(s32(r.stageScore)*10)
  d.totalPoints = tostring(s32(r.totalScore)*10)
  d.passageLabel = live(passages[r.passage] or "Unknown")
  d.levelLabel = live(r.stage == 4 and "Boss" or ((levels[r.passage] or {})[r.stage] or ("Stage "..(r.stage+1))))
  d.roomLabel = live(r.room)
  d.formLabel = live(forms[r.reaction] or ("Unknown "..r.reaction))
  d.difficultyLabel = live(difficulties[r.difficulty] or "Unknown")
  d.modeLabel = (modes[r.mode] or "Unknown").." / "..s16(r.submode)
  local count, valid = 0, true
  for _,k in ipairs({"ne","se","sw","nw"}) do
    d[k.."Label"] = ordinary and r[k]==3 and "Banked [3]" or loot(r[k])
    if r[k] == 1 or r[k] == 2 or r[k] == 3 then count=count+1 end
    if not validflag(r[k]) and r[k]~=3 then valid=false end
  end
  d.jewelCount = ordinary and valid and (count.." / 4") or "--"
  d.cdLabel = ordinary and r.cd==3 and "Banked [3]" or loot(r.cd)
  d.keyzerLabel = loot(r.keyzer)
  d.switchLabel = ordinary and flag(r.switchPressed) or "--"
  d.escapeLabel = ordinary and (({[0]="Off", "On", "Switching on", "Switching off"})[r.escapeSwitch] or "Unknown") or "--"
  d.timerBytes = string.format("%02X %02X %02X %02X",r.t0,r.t1,r.t2,r.t3)
  d.timerDecimals = string.format("%d / %d / %d / %d",r.t0,r.t1,r.t2,r.t3)
  d.coords = live(r.x).." / "..live(r.y)
  d.velocity = live(s16(r.vx)).." / "..live(s16(r.vy))
  d.rom = game.code.." / revision "..game.version
  local escaping = ordinary and (r.escapeSwitch == 1 or r.escapeSwitch == 2)
  local boss = active and (r.stage == 4 or r.bossRoom ~= 0)
  local digitsOK = r.t0 <= 9 and r.t1 <= 5 and r.t2 <= 9
  local remaining = digitsOK and (r.t2*60+r.t1*10+r.t0) or nil
  d.showEscape = escaping
  d.showBoss = boss
  d.showExplore = ordinary and not escaping
  d.showInactive = not active
  d.showLoot = ordinary
  d.hideLoot = not ordinary
  d.showStandby = not active
  d.showPlayActive = active
  d.showPlayForm = active and not (escaping and digitsOK)
  d.showPlayTimer = escaping and digitsOK
  d.timerLabel = escaping and remaining ~= nil and string.format("%d:%02d",r.t2,r.t1*10+r.t0) or "--:--"
  d.timerStatus = escaping and (remaining == nil and "" or (remaining == 0 and "TIME UP / return now" or (remaining <= 30 and "LOW TIME / return now" or "Return to the vortex"))) or ""
  d.timerConfidence = escaping and digitsOK and "Live ROM digits" or ""
  d.contextLabel = not active and "STANDBY" or (escaping and "ESCAPE / HURRY UP" or (boss and "BOSS ENCOUNTER" or (ordinary and "EXPLORE / TREASURE HUNT" or "IN GAME")))
  d.levelLabel = boss and (bossNames[r.passage] or "Boss encounter") or d.levelLabel
  d.locationLabel = active and ((passages[r.passage] or "Unknown").." / Room "..r.room.." / "..(difficulties[r.difficulty] or "Unknown")) or "Enter a stage to activate live tracking"
  local form = formTips[r.reaction]
  d.formTitle = active and (form and form[1] or "Unknown reaction") or "Waiting for level"
  d.formTip = active and (form and form[2] or "") or "Start or resume a stage."
  d.formLabel = active and (forms[r.reaction] or ("Reaction "..r.reaction)) or "Normal"
  if active and r.reaction == 1 then d.formLabel = "Water" end
  local formAssetNames = {
    [0]="normal", [1]="water", [2]="flaming", [3]="fat", [4]="frozen", [5]="zombie",
    [6]="snowman", [7]="bouncy", [8]="puffy", [9]="bat", [10]="flat", [11]="mask"
  }
  local formAsset = active and formAssetNames[r.reaction] or "unknown"
  d.formImage = "asset:form-"..(formAsset or "unknown")..".png"
  d.formArtNote = active and formAsset and "Original ROM animation frame" or "No active form"
  local function present(v) return v==1 or v==2 end
  local function item(v)
    if not ordinary or not validflag(v) then return "--" end
    return present(v) and "FOUND" or "MISSING"
  end
  for _,k in ipairs({"nw","ne","sw","se","keyzer","cd"}) do
    local banked=ordinary and k~="keyzer" and r[k]==3
    d[k.."Status"] = banked and "BANKED" or item(r[k])
    d[k.."Fill"] = ordinary and (present(r[k]) or banked) and 1 or 0
  end
  d.jewelProgress = ordinary and valid and count or 0
  local cdApplies = ordinary and r.passage>=1 and r.passage<=4
  if ordinary and not cdApplies then d.cdStatus = "N/A"; d.cdFill = 0 end
  d.cdNote = cdApplies and "Optional collectible" or (ordinary and "No CD in this stage" or "Not available")
  d.exitStatus = not ordinary and "--" or (present(r.keyzer) and "Keyzer found" or (validflag(r.keyzer) and "Find Keyzer" or "Check Keyzer flag"))
  d.objective = "Enter a stage to start tracking."
  if boss then d.objective = "Focus on the boss. Stage loot is hidden."
  elseif escaping then d.objective = "Return to the starting vortex before time runs out."
  elseif ordinary then
    if not valid or not validflag(r.keyzer) then d.objective = "Check collectible values in RAM."
    elseif count < 4 then d.objective = "Find the remaining "..(4-count).." jewel piece(s)."
    elseif not present(r.keyzer) then d.objective = "Find Keyzer to unlock the next stage."
    elseif cdApplies and validflag(r.cd) and not present(r.cd) then d.objective = "Optional: find the CD, then hit the frog switch."
    else d.objective = "Hit the frog switch and return to the vortex." end
  end
  for i=1,8 do
    d["heart"..i.."Icon"] = d.hp >= i and "asset:heart-full.png" or "asset:heart-empty.png"
  end
  local jewelColors = {nw="nw", ne="ne", sw="sw", se="se"}
  for k,color in pairs(jewelColors) do
    d[k.."Icon"] = "asset:jewel-"..color..(d[k.."Fill"] == 1 and "-found.png" or "-missing.png")
  end
  d.healthStatus = not active and "--" or (r.hp>8 and "Check HP" or (r.hp<=2 and "LOW HEALTH" or "HEALTH"))
  d.totalPoints = active and d.totalPoints or "--"
  -- Room coordinates are quarter-pixels (64 units per 16-pixel tile).
  -- Use the actual pixel rectangle of the extracted terrain, excluding the canvas letterbox.
  local stageMap = romMaps[stageKey]
  local roomMap = ordinary and stageMap and stageMap[r.room] or nil
  local supported = roomMap ~= nil
  if supported then
    visitedStages[stageKey]=true
    visitedRooms[stageKey]=visitedRooms[stageKey] or {}
    visitedRooms[stageKey][r.room]=true
  end
  local vcount=0
  for _ in pairs(visitedStages) do vcount=vcount+1 end
  d.stageVisitSummary=string.format("Visited this session: %d / 18 stages",vcount)
  local nrooms, nvisited=0,0
  local visitedText={}
  if stageMap then for _ in pairs(stageMap) do nrooms=nrooms+1 end end
  if supported then
    for id in pairs(visitedRooms[stageKey]) do nvisited=nvisited+1 end
    for i=0,nrooms-1 do
      visitedText[#visitedText+1]=string.format("%02d%s",i,i==r.room and "*" or (visitedRooms[stageKey][i] and "+" or ""))
    end
  end
  d.roomVisitSummary=supported and string.format("Rooms visited: %d / %d",nvisited,nrooms) or "No active mapped room"
  d.roomIndex=supported and table.concat(visitedText,"  ") or "--"
  d.overviewImage=supported and string.format("asset:overview-%d-%d.png",r.passage,r.stage) or "asset:no-art.png"
  d.overviewHeight=supported and tostring(math.ceil(nrooms/4)*83).."px" or "1px"
  d.showKeyzerArt=ordinary and true
  d.hudTimer=escaping and d.timerLabel or ""
  d.showMapPrototype = supported
  d.showMapFallback = not supported
  d.mapTitle = active and d.levelLabel or "Map inactive"
  d.mapSubhead = active and ((passages[r.passage] or "Unknown").." / Room "..r.room) or "Enter a stage"
  d.mapCurrentRoom = active and string.format("%02d",r.room) or "--"
  d.mapCurrentCoords = active and ("Raw X "..r.x.." / Y "..r.y) or "Coordinates unavailable"
  d.mapCompactCoords = active and (r.x..", "..r.y) or "--"
  d.mapCompactInfo = active and ((passages[r.passage] or "Unknown").." Passage / Room "..r.room.." / "..(difficulties[r.difficulty] or "Unknown")) or "Enter a stage"
  d.mapDimensions = supported and (roomMap.w.." x "..roomMap.h) or "--"
  d.mapImage = "asset:map-unavailable.png"
  d.mapLinks = "--"
  d.mapState = active and "LIVE" or "STANDBY"
  d.mapMarkerX = "0%"; d.mapMarkerY = "0%"; d.showMapMarker = false; d.mapFeetX=nil; d.mapFeetY=nil
  d.mapPosition = "--"
  d.entityCount = "00"
  d.mapLegendCompact = "Original sprites · door and vortex markers · purple block: unidentified art"
  if supported then
    d.mapImage = "asset:"..roomMap.key.."-base.png"
    local left,top,right,bottom = s16(r.hitLeft),s16(r.hitTop),s16(r.hitRight),s16(r.hitBottom)
    -- Use body center when signed hitbox offsets are plausible; otherwise shift up
    -- 12 game pixels from the feet as a conservative fallback pending device calibration.
    local ox,oy = 0,-48
    if left<=0 and right>=0 and right-left>=4 and right-left<=256 then ox=(left+right)/2 end
    if top<=0 and bottom>=-64 and bottom>=top and bottom-top>=4 and bottom-top<=384 and bottom<=64 then oy=(top+bottom)/2 end
    local rawX,rawY = s16(r.x)+ox,s16(r.y)+oy
    local fx,fy = rawX/(roomMap.w*64),rawY/(roomMap.h*64)
    if fx>=-0.05 and fx<=1.05 and fy>=-0.05 and fy<=1.05 then
      local px=roomMap.bx+clamp(fx,0,1)*roomMap.bw
      local py=roomMap.by+clamp(fy,0,1)*roomMap.bh
      d.mapMarkerX=string.format("calc(%.3f%% - 9px)",px/500*100)
      d.mapMarkerY=string.format("calc(%.3f%% - 9px)",py/300*100)
      d.showMapMarker=true
      d.mapFeetX=clamp(s16(r.x)/(roomMap.w*64),0,1); d.mapFeetY=clamp(s16(r.y)/(roomMap.h*64),0,1)
    end
    d.mapPosition=string.format("Body %.1f / %.1f px",rawX/4,rawY/4)
    d.mapLinks = roomMap.links ~= "" and roomMap.links or "No recorded doors"
  end

  -- 24 live primary sprites at 0x03000104, stride 0x2C. See sprite.h and linker.ld.
  -- Only existent, non-hidden, non-dead entries are plotted; unknown IDs remain generic.
  local enemies = {[17]=true,[18]=true,[19]=true,[22]=true,[23]=true,[24]=true,[25]=true,[27]=true,[28]=true,[29]=true,[31]=true,[33]=true,[34]=true,[39]=true,[42]=true,[43]=true,[44]=true,[60]=true,[61]=true,[62]=true,[63]=true,[64]=true,[66]=true,[72]=true,[73]=true,[74]=true,[75]=true,[76]=true,[77]=true,[78]=true,[81]=true,[94]=true,[96]=true,[97]=true,[105]=true,[106]=true,[107]=true,[108]=true,[109]=true,[114]=true,[115]=true,[116]=true,[118]=true,[120]=true,[121]=true,[123]=true,[124]=true,[125]=true}
  local extractedActors={[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[17]=true,[18]=true,[19]=true,[20]=true,[21]=true,[22]=true,[23]=true,[24]=true,[25]=true,[26]=true,[27]=true,[28]=true,[29]=true,[30]=true,[31]=true,[32]=true,[33]=true,[34]=true,[35]=true,[36]=true,[37]=true,[38]=true,[39]=true,[40]=true,[41]=true,[42]=true,[43]=true,[44]=true,[46]=true,[47]=true,[48]=true,[49]=true,[50]=true,[51]=true,[52]=true,[53]=true,[54]=true,[55]=true,[56]=true,[57]=true,[58]=true,[59]=true,[60]=true,[61]=true,[62]=true,[63]=true,[64]=true,[65]=true,[66]=true,[67]=true,[69]=true,[70]=true,[71]=true,[72]=true,[73]=true,[74]=true,[75]=true,[76]=true,[77]=true,[78]=true,[79]=true,[80]=true,[82]=true,[83]=true,[84]=true,[85]=true,[86]=true,[87]=true,[88]=true,[89]=true,[90]=true,[91]=true,[92]=true,[93]=true,[94]=true,[95]=true,[96]=true,[97]=true,[105]=true,[106]=true,[107]=true,[108]=true,[109]=true,[110]=true,[111]=true,[112]=true,[113]=true,[114]=true,[115]=true,[116]=true,[117]=true,[118]=true,[119]=true,[120]=true,[121]=true,[122]=true,[123]=true,[124]=true,[125]=true,[126]=true,[127]=true,[128]=true}
  local function iconFor(id)
    local category="object"
    if id<=5 or id==0x0E then category="chest"
    elseif id>=0x81 and id<=0x85 then category="coin"
    elseif id==6 or id==0xB7 or id==8 or id==0x0D or id==0x8B or (id>=0x86 and id<=0x8A) then category="pickup"
    elseif enemies[id] then category="enemy" end
    if extractedActors[id] then return string.format("actor-%02X.png",id),category end
    if id==0x85 then return "actor-06.png",category end
    if id>=0x81 and id<=0x84 then return "coin.png",category end
    if id==0xB7 and extractedActors[6] then return "actor-06.png",category end
    if id==0x0D or id==0x8B then return "heart-full.png",category end
    if id>=0x86 and id<=0x89 then return ({"jewel-ne-found.png","jewel-se-found.png","jewel-sw-found.png","jewel-nw-found.png"})[id-0x85],category end
    if id==0x8A then return "cd.png",category end
    return "purple-block.png",category
  end
  local counts = {enemy=0,coin=0,chest=0,pickup=0,object=0}
  local info = {}
  for i=0,23 do
    local k=string.format("entity%02d",i)
    d[k.."Visible"]=false; d[k.."Icon"]="asset:no-art.png"; d[k.."X"]="0%"; d[k.."Y"]="0%"; d[k.."LabelVisible"]=false; d[k.."Label"]=""; d[k.."Id"]=-1; d[k.."Category"]=""; d[k.."Token"]=""; d[k.."Position"]=""
    if supported then
      local a=0x03000104+i*0x2C
      local status=mem.u16(a)
      local exists=status%2==1
      local hidden=math.floor(status/4)%2==1
      local dead=math.floor(status/512)%2==1
      if exists and not hidden and not dead then
        local id=mem.u8(a+0x17)
        local x=s16(mem.u16(a+0x0A)); local y=s16(mem.u16(a+0x08))
        -- Sprite origin and extents use the same fixed-point units as Wario.
        local up,down=mem.u8(a+0x23),mem.u8(a+0x24)
        local left,right=mem.u8(a+0x25),mem.u8(a+0x26)
        local fx=(x+(right-left)/2)/(roomMap.w*64)
        local fy=(y+(down-up)/2)/(roomMap.h*64)
        local collectedCoin=id>=0x81 and id<=0x85 and (mem.u8(a+0x1C)==0x31 or mem.u8(a+0x1C)==0x32)
        if id<0xFC and not collectedCoin and fx>=0 and fx<=1 and fy>=0 and fy<=1 then
          local icon,category=iconFor(id)
          local px=roomMap.bx+fx*roomMap.bw;local py=roomMap.by+fy*roomMap.bh
          d[k.."Visible"]=true; d[k.."Icon"]="asset:"..icon
          d[k.."LabelVisible"]=false; d[k.."Label"]=""
          d[k.."X"]=string.format("calc(%.3f%% - 8px)",px/500*100)
          d[k.."Y"]=string.format("calc(%.3f%% - 8px)",py/300*100)
          d[k.."Id"]=id; d[k.."Category"]=category; d[k.."Token"]=stageKey..":"..r.room..":"..i..":"..id; d[k.."Position"]=string.format("%.1f, %.1f",x/4,y/4)
          counts[category]=counts[category]+1
          info[#info+1]=string.format("%02X",id)
        end
      end
    end
  end
  d.entitySummary=string.format("LIVE: %d enemies / %d coins / %d chests / %d pickups / %d other",counts.enemy,counts.coin,counts.chest,counts.pickup,counts.object)
  d.entityDebug=#info>0 and ("Active IDs: "..table.concat(info," ")) or "No visible active sprite slots"

  d.mapHint = supported and "Original actor sprites and live blue/red crystal tiles. Doors and portals use original representative game art; Purple blocks mark unverified artwork. Unloaded actors and hidden drops are not tracked." or "ROM map coverage: all 18 ordinary stages. Boss and menu maps are not included."
  d.mapFallback = not active and "Start or resume a stage." or ("No extracted map for "..d.levelLabel.." / room "..r.room..".")
  local entityVisibleCount = 0
  for i=0,23 do
    if d[string.format("entity%02dVisible", i)] or d[string.format("entity%02dLabelVisible", i)] then entityVisibleCount = entityVisibleCount + 1 end
  end
  d.entityCount = string.format("%02d", entityVisibleCount)
  d.liveStageKey=stageKey; d.liveRoom=r.room; d.livePassage=r.passage; d.liveStage=r.stage; d.liveTimerDigitsOK=digitsOK
  -- v0.4.9 presentation only; do not reinterpret unverified collectible flags.
  d.showPortrait = active and formAsset ~= nil and formAsset ~= "unknown"
  d.portraitImage = d.showPortrait and ("asset:portrait-"..formAsset..".png") or "asset:no-art.png"
  d.contextHuman = boss and "Boss battle" or "Treasure hunt"
  d.locationHuman = active and ((passages[r.passage] or "Unknown").." / Room "..r.room.." / "..(difficulties[r.difficulty] or "Unknown")) or ""
  local function humanItem(v)
    if v == "FOUND" then return "Found" end
    if v == "BANKED" then return "Banked" end
    if v == "MISSING" then return "To find" end
    if v == "N/A" then return "Not here" end
    return "Unknown"
  end
  for _,k in ipairs({"nw","ne","sw","se","keyzer","cd"}) do d[k.."Human"] = humanItem(d[k.."Status"]) end
  d.jewelHumanCount = ordinary and valid and (count.." / 4") or "Unconfirmed"
  d.exitHuman = d.keyzerStatus == "FOUND" and "Keyzer found" or (d.keyzerStatus == "MISSING" and "Find Keyzer" or "Keyzer status unconfirmed")
  d.objectiveHuman = d.objective
  if d.objective == "Check collectible values in RAM." then d.objectiveHuman = "Explore the room. Treasure status is not yet confirmed." end
  if not active then d.formLabel = "--" end
  d.liveSavedFlags=ordinary and mem.u8(0x03000A68+24*r.passage+4*r.stage) or 0
  d.liveSlot=mem.u8(0x03000019)
  d.liveTimerState=r.timerState
  d.liveBossClock=digitsOK and string.format("%d:%02d",r.t2,r.t1*10+r.t0) or ""
  if active then lastGameplay = copy(d); lastStageKey = stageKey end
  return d
end

-- v0.5.1 QoL layer, with all game state reads kept read-only.
local baseUpdate=update
local doorData=pack.require("doors")
local mapBounds=pack.require("map_bounds")
local function markerFraction(v)
 local p,h=tostring(v or ""):match("calc%(([%d.]+)%% %- ([%d.]+)px%)")
 return tonumber(p) and tonumber(p)/100 or nil,tonumber(h)
end
local function artBounds(rm,original)
 local b=original and mapBounds[rm.key] or nil
 return b or {0,0,rm.w*16,rm.h*16}
end
-- One adaptive camera. Zoom zero is the whole room; 1..4 progressively crop around Wario.
local function mapWindow(rm,original,zoom,px,py,ratio)
 local b=artBounds(rm,original);local x0,y0,x1,y1=b[1],b[2],b[3],b[4];local w,h=x1-x0,y1-y0
 zoom=math.max(0,math.min(4,tonumber(zoom) or 2))
 if zoom==0 or not px or not py then return {x=x0,y=y0,w=w,h=h,follow=false} end
 local vh=math.min(h,384,512/ratio,w/ratio);local vw=vh*ratio
 if zoom==1 then vw=(w+vw)/2;vh=(h+vh)/2
 elseif zoom>2 then local f=1.5^(zoom-2);vw=vw/f;vh=vh/f end
 vw=math.max(1,math.min(w,math.floor(vw)));vh=math.max(1,math.min(h,math.floor(vh)))
 local x=clamp(math.floor((px*rm.w*16-vw/2)/8)*8,x0,x1-vw)
 local y=clamp(math.floor((py*rm.h*16-vh/2)/8)*8,y0,y1-vh)
 return {x=x,y=y,w=vw,h=vh,follow=true}
end
local world=pack.require("world")
local animated=pack.require("animated")
local coinData=pack.require("coin_data")
local dexCatalog=pack.require("dex_data")
local dexById={}
for _,entry in ipairs(dexCatalog) do for _,id in ipairs(entry.ids) do dexById[id]=entry end end
local breakData=pack.require("break_data")
local crystalCache=nil
local CRYSTAL_SLOTS=130
local function coinU32(a) return mem.u16(a)+65536*mem.u16(a+2) end
local function validGrid(a,n) return (a>=0x02000000 and a+n<=0x02040000) or (a>=0x03000000 and a+n<=0x03008000) end
local function readCrystals(st,rid,rm)
 local rec=coinData[st] and coinData[st][rid]
 if not rec or not rm or game.code~="AWAE" or game.version~=0 then return {},false end
 if mem.u8(0x03000074)~=rec.ts or coinU32(0x030031FC)~=rec.event then return {},false end
 local result,seen={},{}
 for _,layer in ipairs({1,2}) do
  local candidates=rec.layers[layer]
  if candidates then
   local a=0x03000054+layer*8; local ptr=coinU32(a);local w,h=mem.u16(a+4),mem.u16(a+6)
   if w~=rm.w or h~=rm.h or not validGrid(ptr,w*h*2) or mem.u8(0x03000075+layer)~=0x10 then return {},false end
   for _,idx in ipairs(candidates) do
    if idx<w*h and not seen[idx] then
     local tile=mem.u16(ptr+idx*2)
     if tile<768 then
      local event=mem.u16(rec.event+tile*2)
      if event==0x70 or event==0x72 then
       local x,y=idx%w,math.floor(idx/w);seen[idx]=true
       local px=rm.bx+(x+0.5)/rm.w*rm.bw;local py=rm.by+(y+0.5)/rm.h*rm.bh
       result[#result+1]={event=event,x=string.format("calc(%.3f%% - 6px)",px/500*100),y=string.format("calc(%.3f%% - 6px)",py/300*100),token=st..":"..rid..":"..idx,position=string.format("%d, %d",x*16+8,y*16+8),icon=string.format("asset:tile-coin-%02X.png",event)}
      end
     end
    end
   end
  end
 end
 return result,true
end
local priorContext=""
local mapBrowseRoom=-1
local mapBrowseStage=""
local mapOverview=false
local lastMapContext=nil
local startupFinished=false
local loadedProgress=nil
local priorSlot=nil
local artCache=nil
local artTick=0
local progressTick=0
local stageOrder={"0:0","1:0","1:1","1:2","1:3","2:0","2:1","2:2","2:3","3:0","3:1","3:2","3:3","4:0","4:1","4:2","4:3","5:0"}
local bossTips={[0]="When the teeth appear, attack from behind.",[1]="Stomp the plant's head; avoid its drool.",[2]="Knock the claw into the clock; return eggs in phase two.",[3]="Throw a needle carrier at the bear's patch; attack the exposed mouse.",[4]="Use the waves to reach the head and ground-pound it.",[5]="Return the boss's objects and attack the exposed head."}
local function bit(v,b) return math.floor(v/2^b)%2==1 end
local function saved(p,s) return mem.u8(0x03000A68+24*p+4*s) end
local function score(p,s) return read(0x03000B10+16*p+4*s,4) end
local function collectProgress()
 local rows={};local jewels,cds,keys,bosses=0,0,0,0
 for _,key in ipairs(stageOrder) do
  local p,s=key:match("(%d):(%d)");p=tonumber(p);s=tonumber(s)
  local v=saved(p,s);local a={name=levels[p][s],score="",status=""};local n=0
  for i,k in ipairs({"ne","se","sw","nw"}) do local has=bit(v,i-1);if has then n=n+1 end;a[k]="asset:jewel-"..k..(has and "-found.png" or "-found-faded.png") end
  jewels=jewels+n;if p>=1 and p<=4 and bit(v,4) then cds=cds+1 end;if bit(v,5) then keys=keys+1 end
  a.status=n.."/4 jewels · "..(bit(v,5) and "Keyzer found" or "Keyzer missing")..((p>=1 and p<=4) and (bit(v,4) and " · CD found" or " · CD missing") or "")
  local sc=score(p,s);a.score=(sc<=99999) and ("Best "..sc*10) or "Best score unconfirmed";rows[#rows+1]=a
 end
 for p=0,5 do local v=saved(p,4);local beaten=bit(v,5) or (p==5 and bit(v,4));if beaten then bosses=bosses+1 end
  rows[#rows+1]={name=bossNames[p],score="Boss",status=beaten and "Defeated" or "Not recorded",ne="asset:no-art.png",se="asset:no-art.png",sw="asset:no-art.png",nw="asset:no-art.png"} end
 return {rows=rows,summary=string.format("%d / 72 jewels · %d / 16 CDs · %d / 18 Keyzers · %d / 6 bosses",jewels,cds,keys,bosses)}
end
local function route(stage,room)
 local dd=doorData[stage];if not dd then return "No mapped connections" end
 if room==0 then return "You are in the entrance room. Find the vortex." end
 local q={{room}};local seen={[room]=true};local h=1
 while q[h] do local path=q[h];h=h+1;local a=path[#path]
  if a==0 then local t={};for _,v in ipairs(path) do t[#t+1]=string.format("R%02d",v) end;return table.concat(t," > ").." (doors only; may require switches or abilities)" end
  for _,door in ipairs(dd[a] or {}) do if not door.portal and not seen[door.dest] then seen[door.dest]=true;local z={table.unpack(path)};z[#z+1]=door.dest;q[#q+1]=z end end
 end
 return "No confirmed door-only route to the entrance. Follow the game exit route."
end
local function boolOption(d,ui,k,default)
 local v=ui[k];if v==nil then v=default end;v=v==true or v=="true" or v==1 or v=="1"
 d[k]=v;d[k.."Label"]=v and "ON" or "OFF";d[k.."Next"]=not v;return v
end
function update(ui)
 ui=ui or {};local d=baseUpdate(ui)
 -- Show the launch montage only before the first gameplay/stage-select screen.
 -- Once dismissed by game state, it stays dismissed for this companion session.
 local actualMode=mem.u16(0x03000C3A)
 local introMode=actualMode==0 or actualMode==8 or actualMode==9 or actualMode==3
 if d.showPlayActive or not introMode then startupFinished=true end
 d.showIntro=not startupFinished and introMode and not d.showPlayActive
 d.showNavigation=not d.showIntro
 d.showLobby=not d.showIntro and not d.showPlayActive
 d.showStandby=false
 d.lobbyTitle=actualMode==1 and "Choose a level" or (actualMode==9 and "Select a save file" or (actualMode==2 and "Entering level" or (actualMode==7 and "Item shop" or (actualMode==6 and "Mini-game" or "Between levels"))))
 d.lobbySubtitle=actualMode==1 and "Select a stage in the game. Your companion is ready." or (actualMode==2 and "Live tracking resumes when the level is ready." or "Return to a stage to resume live tracking.")

 local theme=boolOption(d,ui,"cleanTheme",false)
 local runtime=boolOption(d,ui,"runtimeArt",false)
 local animate=boolOption(d,ui,"animatedArt",false)
 local show={enemy=boolOption(d,ui,"enemyFilter",true),coin=boolOption(d,ui,"coinFilter",true),chest=boolOption(d,ui,"lootFilter",true),object=boolOption(d,ui,"objectFilter",true)};show.pickup=show.chest
 local doorsOn=boolOption(d,ui,"doorFilter",true);local playerOn=boolOption(d,ui,"playerFilter",true)
 local page=ui.page or "play";for _,k in ipairs({"PLAY","MAP","ADV"}) do d["nav"..k]=page==string.lower(k) end;d.navDEX=page=="monsterpedia"
 d.showHudTimer=d.showEscape and page~="play"
 local context=d.showBoss and "boss" or (d.showEscape and "escape" or (d.showPlayActive and "play" or "standby"))
 priorContext=context
 d.bossTip=bossTips[d.livePassage] or "Watch the boss and attack its opening.";d.showBossClock=d.showBoss and d.liveTimerDigitsOK and d.liveTimerState==1
 d.bossClock=d.showBossClock and ("Time "..d.liveBossClock) or ""
 d.runtimeCoin="asset:coin.png"
 if runtime and gfx and gfx.decode then local ok,key=SAFE093(gfx.decode,{tiles=0x08401448,palette=0x08400AA8,width=8,height=8});if ok and type(key)=="string" and key:sub(1,4)=="gfx:" then d.runtimeCoin=key end end
 local slot=d.liveSlot
 if not d.showPlayActive and mem.u16(0x03000C3A)==9 then loadedProgress=nil;priorSlot=nil end
 if d.showPlayActive and not d.snapshotHeld and slot<=1 then
  if priorSlot~=slot then loadedProgress=nil;priorSlot=slot end
  progressTick=progressTick+1
  if not loadedProgress or progressTick%15==1 then loadedProgress=collectProgress() end
 end
 d.showProgress=loadedProgress~=nil;d.progressRows=loadedProgress and loadedProgress.rows or {};d.progressSummary=loadedProgress and loadedProgress.summary or "Enter a stage to load the save collection."
 -- Saved flags may establish previously found treasure; unknown session-only values remain unknown.
 d.collectionNote="La lógica de la ROM inicializa las joyas y CD guardados con el indicador 3 (En el banco). Otros valores en bruto desconocidos no se adivinan."
 if d.showLoot and d.livePassage and d.liveStage then
  local v=d.liveSavedFlags;local n=0;local unknown=0
  for i,k in ipairs({"ne","se","sw","nw","cd","keyzer"}) do
   if bit(v,i-1) and not (k=="cd" and (d.livePassage==0 or d.livePassage==5)) then d[k.."Human"]="Banked"; if i<=4 then d[k.."Icon"]="asset:jewel-"..k.."-found.png" end end
   if i<=4 then if d[k.."Human"]=="Found" or d[k.."Human"]=="Banked" then n=n+1 elseif d[k.."Human"]=="Unknown" then unknown=unknown+1 end end
  end
  d.jewelHumanCount=unknown>0 and (n.." confirmed / 4") or (n.." / 4")
  if n==4 and not d.showEscape then d.objectiveHuman=(d.keyzerHuman=="Found" or d.keyzerHuman=="Banked") and "Activate the frog switch when ready." or "Find Keyzer, then return to the vortex." end
 end
 local st=d.liveStageKey;local rooms=romMaps[st];local liveRoom=d.liveRoom or -1
 -- The live room wins when gameplay moves to a different room or stage.
 if d.showMapPrototype then
  local contextKey=st..":"..liveRoom
  if lastMapContext and lastMapContext~=contextKey and not d.snapshotHeld then
   mapBrowseRoom=-1;mapBrowseStage="";mapOverview=false
  end
  lastMapContext=contextKey
 else
  mapBrowseRoom=-1;mapBrowseStage="";mapOverview=false;lastMapContext=nil
 end
 local selected=mapBrowseRoom
 if mapBrowseStage~=st or not rooms or not rooms[selected] then selected=-1 end
 local browse=selected>=0 and selected~=liveRoom
 local rid=browse and selected or liveRoom;local rm=rooms and rooms[rid] or nil
 local overview=mapOverview and not ui.mapControls and d.showMapPrototype
 d.overviewNext=not overview;d.overviewButton=overview and "Room" or "Stage";d.showOverview=overview
 d.roomChoices={}
 if d.showMapPrototype and rooms then for i=0,#rooms do if rooms[i] then local seen=visitedRooms[st] and visitedRooms[st][i];d.roomChoices[#d.roomChoices+1]={id=i,stage=st,image="asset:"..rooms[i].key..((ui.debugAtlas==true) and "-tight-atlas.png" or "-clean-original.png"),label=string.format("%02d%s",i,i==liveRoom and " HERE" or (seen and " Seen" or "")),current=i==liveRoom,unvisited=not seen} end end end
 local mapMode=ui.debugAtlas and "atlas" or "live"
 if mapMode~="original" and mapMode~="atlas" and mapMode~="live" then mapMode="live" end
 local wantsArt=mapMode=="live" and not browse and not overview and d.showMapPrototype
 local original=mapMode~="atlas"
 d.mapArtNext=mapMode=="live" and "original" or (mapMode=="original" and "atlas" or "live")
 d.mapArtMode=mapMode
 d.liveArtNext=not wantsArt;d.mapStyleButton=mapMode=="live" and "Static" or (mapMode=="original" and "Atlas" or "Dynamic")
 d.showArtView=false;d.showRoomView=d.showMapPrototype and not overview
 d.mapWidth="500px";d.mapHeight="300px"
 if rm then local f=math.min(500/rm.w,300/rm.h);d.mapWidth=string.format("%.2fpx",rm.w*f);d.mapHeight=string.format("%.2fpx",rm.h*f) end
 d.displayMapImage=rm and ("asset:"..rm.key..(original and "-clean-original.png" or "-tight-atlas.png")) or d.mapImage
 d.mapViewTitle=overview and "Stage overview" or (browse and string.format("Room %02d · preview",rid) or (wantsArt and "Live original terrain (experimental)" or (original and "Original art · live markers" or "Collision atlas · live markers")))
 d.mapViewNote=browse and "Room preview · live markers hidden" or "Tap a sprite or door for details. Pinch or use + / −."
 d.plotPlayer=d.showMapMarker and not browse and not overview and playerOn
 d.liveArtImage=d.displayMapImage;d.liveArtNote="Alternativa estática de arte original";d.dynamicMapReady=false
 local cacheKey=st..":"..liveRoom
 local focus=ui.mapFocus==true;local mapHud=ui.hudEnabled~=false and ui.mapHud==true
 local ratio=528/((focus and (mapHud and 424 or 458) or (mapHud and 386 or 420))-30)
 local fx=markerFraction(d.mapMarkerX);local fy=markerFraction(d.mapMarkerY)
 local window=rm and mapWindow(rm,original,(not browse and not overview and d.showMapMarker) and ui.cameraZoom or 0,fx,fy,ratio) or nil
 d.viewRoomWidth=rm and rm.w*16 or 1;d.viewRoomHeight=rm and rm.h*16 or 1
 d.viewWindow=window;d.viewNative=false
 local sig=window and table.concat({cacheKey,window.x,window.y,window.w,window.h,tostring(animate)},":") or cacheKey
 if artCache and (artCache.key~=cacheKey or artCache.sig~=sig) and not d.snapshotHeld then artCache=nil end
 if not d.showPlayActive then artCache=nil end
 if wantsArt and page=="map" and window then
  artTick=artTick+1
  if not d.snapshotHeld and (not artCache or artTick%(animate and 6 or 3)==1) then
   local w=world.read()
   local expected=breakData[st] and breakData[st][liveRoom] or coinData[st] and coinData[st][liveRoom]
   if w and rm and w.w==rm.w and w.h==rm.h and (not expected or mem.u8(0x03000074)==expected.ts) and gfx and gfx.layers then
    local scale=1;while scale<8 and (math.max(window.w,window.h)/scale>320 or window.w*window.h/(scale*scale)>65000) do scale=scale*2 end
    local ww,hh=math.floor(window.w/scale),math.floor(window.h/scale)
    if ww>0 and hh>0 and ww<=512 and hh<=512 and ww*hh<=90000 then
     local ok,im=false,nil;local animatedReady=false
     -- Raw-byte renderer currently handles the complete original room only. Follow uses the proven native layers viewport.
     if animate and window.x==0 and window.y==0 and window.w==w.w*16 and window.h==w.h*16 then
      ok,im=SAFE093(animated.draw,w,scale);animatedReady=ok and type(im)=="string" and im:sub(1,4)=="gfx:"
     end
     if not animatedReady then ok,im=SAFE093(gfx.layers,{x=window.x,y=window.y,width=ww,height=hh,scale=scale,palette=w.palette,layers=w.layers}) end
     if ok and type(im)=="string" and im:sub(1,4)=="gfx:" then artCache={key=cacheKey,sig=sig,image=im,animatedReady=animatedReady,window={x=window.x,y=window.y,w=ww*scale,h=hh*scale,follow=window.follow}} else artCache=nil end
    else artCache=nil end
   else artCache=nil end
  end
  if artCache and artCache.key==cacheKey and artCache.sig==sig then
   d.displayMapImage=artCache.image;d.liveArtImage=artCache.image;d.dynamicMapReady=true;d.viewNative=true;d.viewWindow=artCache.window
   d.mapViewTitle=d.snapshotHeld and "Dynamic art · paused" or (artCache.animatedReady and "Dynamic art · animated tiles" or "Dynamic original art")
   d.liveArtNote="Cuadrículas de salas en vivo y gráficos originales"
  else d.mapViewTitle="Arte original · alternativa dinámica" end
 end
 d.showRoute=d.showEscape and d.showMapPrototype;d.routeHint=d.showRoute and route(st,liveRoom) or ""
 local inspect=tonumber(ui.selectedActor) or -9;d.showInspection=false;d.inspectTitle="";d.inspectDescription="";d.inspectDetail="";d.inspectImage="asset:no-art.png";d.inspectHasImage=false
 for i=0,23 do local k=string.format("entity%02d",i);local category=d[k.."Category"] or "";local entry=dexById[d[k.."Id"]];if entry and entry.category=="enemy" then category="enemy" elseif entry and (entry.category=="item" or entry.category=="secret") and category=="enemy" then category="object" end;local visible=not browse and not overview and show[category]==true
  d[k.."Plot"]=d[k.."Visible"] and visible;d[k.."PlotLabel"]=d[k.."LabelVisible"] and visible
  if inspect==i and visible and (d[k.."Plot"] or d[k.."PlotLabel"]) and ui.selectedToken==d[k.."Token"] then d.showInspection=true;d.inspectTitle=entry and entry.name or (({enemy="Enemy",coin="Coin",chest="Treasure chest",pickup="Pickup",object="Object"})[category] or "Actor");d.inspectDescription=entry and entry.description or "";d.inspectDetail="";d.inspectImage=d[k.."Icon"];d.inspectHasImage=d[k.."Visible"] end
 end
 local dd=doorData[st] and doorData[st][rid] or {}
 for i=0,31 do local k=string.format("door%02d",i);local a=dd[i+1];d[k.."Plot"]=false;d[k.."X"]="0%";d[k.."Y"]="0%";d[k.."Label"]="";d[k.."Token"]="";d[k.."Icon"]="asset:map-door-original.png"
  if a and rm then d[k.."Plot"]=d.showRoomView and doorsOn;d[k.."X"]=string.format("calc(%.3f%% - 11.5px)",(rm.bx+a.x/rm.w*rm.bw)/500*100);d[k.."Y"]=string.format("calc(%.3f%% - 11.5px)",(rm.by+a.y/rm.h*rm.bh)/300*100);d[k.."Label"]=a.portal and "P" or "D";d[k.."Icon"]=a.portal and "asset:actor-29.png" or "asset:map-door-original.png";d[k.."Token"]=st..":"..rid..":"..a.id
   if inspect==-2 and tonumber(ui.selectedDoor)==i and ui.selectedToken==d[k.."Token"] and d[k.."Plot"] then d.showInspection=true;d.inspectTitle=a.portal and "Portal" or string.format("Door %02d",a.id);d.inspectImage=d[k.."Icon"];d.inspectHasImage=true;d.inspectDescription=a.portal and "Return through the vortex." or string.format("Leads to room %02d",a.dest);d.inspectDetail="" end
  end
 end
 local crystals,confirmed={},false
 local ck=st..":"..liveRoom
 if not d.showMapPrototype then crystalCache=nil
 elseif d.snapshotHeld then
  if crystalCache and crystalCache.key==ck then crystals=crystalCache.items;confirmed=crystalCache.confirmed end
 elseif page=="map" and not browse and not overview then
  crystals,confirmed=readCrystals(st,liveRoom,rm);crystalCache={key=ck,items=crystals,confirmed=confirmed}
 elseif crystalCache and crystalCache.key~=ck then crystalCache=nil end
 d.crystalStatus=confirmed and (tostring(#crystals).." visible crystals") or "Crystal grid not confirmed"
 d.mapViewNote=browse and "Room preview · live markers hidden" or (confirmed and (tostring(#crystals).." crystals · tap markers for details") or (d.showRoomView and "Crystal grid unavailable · purple block = unknown art" or "Tap a sprite or door for details. Pinch or use + / −."))
 for i=0,CRYSTAL_SLOTS-1 do
  local k=string.format("crystal%03d",i);local c=crystals[i+1]
  d[k.."Plot"]=c~=nil and confirmed and d.showRoomView and not browse and show.coin
  d[k.."Icon"]=c and c.icon or "asset:no-art.png";d[k.."X"]=c and c.x or "0%";d[k.."Y"]=c and c.y or "0%";d[k.."Token"]=c and c.token or ""
  if inspect==-3 and tonumber(ui.selectedCrystal)==i and c and d[k.."Plot"] and ui.selectedToken==c.token then
   d.showInspection=true;d.inspectTitle=c.event==0x70 and "Blue crystal" or "Red crystal";d.inspectDescription=c.event==0x70 and "10 points" or "100 points";d.inspectDetail="";d.inspectImage=c.icon;d.inspectHasImage=true
  end
 end
 if inspect==-1 and d.plotPlayer then d.showInspection=true;d.inspectTitle="Wario";d.inspectDescription=d.formLabel;d.inspectDetail=d.formTip;d.inspectImage=d.portraitImage;d.inspectHasImage=d.showPortrait end
 return d
end

-- v0.5.8: map objectives, session Monsterpedia and initial destructible terrain atlas.
local previousUpdate=update
local blockCache=nil
local blockTick=0
local CLEAR_SLOTS=160
local function breakAttr(e) return (e>=11 and e<=53) or (e>=89 and e<=93) end
local function getBlockGrid(rec,rm)
 if not rec or not rm or game.code~="AWAE" or game.version~=0 then return nil end
 if mem.u8(0x03000074)~=rec.ts or coinU32(0x030031FC)~=rec.event then return nil end
 local grids={}
 for layer=1,2 do
  local a=0x03000054+layer*8;local ptr=coinU32(a);local w,h=mem.u16(a+4),mem.u16(a+6)
  if w==rm.w and h==rm.h and mem.u8(0x03000075+layer)==0x10 and validGrid(ptr,w*h*2) then grids[layer]=ptr end
 end
 for _,c in ipairs(rec.cells) do if not grids[c[1]] then return nil end end
 return grids
end
local function readBreaks(st,rid,rm)
 local rec=breakData[st] and breakData[st][rid]
 local grids=getBlockGrid(rec,rm);if not grids then return nil end
 local cells={}
 for _,c in ipairs(rec.cells) do
  local layer,idx=c[1],c[2];local cell=cells[idx] or {intact=false};cells[idx]=cell
  local t=mem.u16(grids[layer]+2*idx)
  if t>=768 then cell.intact=true;cell.invalid=true
  elseif breakAttr(mem.u16(rec.event+2*t)) then cell.intact=true end
 end
 local remaining,total=0,0;local cleared={}
 -- Only overwrite initial mapped breakable cells, not the surrounding terrain.
 -- If a non-breakable replacement remains, indicate it as schematic solid rather than air.
 for idx,cell in pairs(cells) do
  total=total+1
  if cell.intact then remaining=remaining+1 else
   local solid=false
   for layer=1,2 do if grids[layer] then
    local t=mem.u16(grids[layer]+idx*2)
    if t<768 and t~=0 then
     local e=mem.u16(rec.event+t*2)
     -- Collision/door/collectible tiles should not become solid by default. Use terrain table as corroboration.
     local terr=coinU32(0x083F2298+rec.ts*36+24)
     if terr>=0x08000000 and terr+768<=0x08800000 and mem.u8(terr+t)>0 and e~=0x70 and e~=0x72 then solid=true end
    end
   end end
   cleared[idx]=solid and 2 or 1
  end
 end
 local runs={};local w,h=rm.w,rm.h
 for y=0,h-1 do local x=0;while x<w do
  local c=cleared[y*w+x]
  if not c then x=x+1 else
   local a=x;x=x+1;while x<w and cleared[y*w+x]==c do x=x+1 end
   local x0=rm.bx+a/w*rm.bw;local x1=rm.bx+x/w*rm.bw;local y0=rm.by+y/h*rm.bh;local y1=rm.by+(y+1)/h*rm.bh
   runs[#runs+1]={x=string.format("%.3f%%",x0/500*100),y=string.format("%.3f%%",y0/300*100),w=string.format("%.3f%%",(x1-x0)/500*100),h=string.format("%.3f%%",(y1-y0)/300*100),solid=c==2}
  end
 end end
 return {runs=runs,remaining=remaining,total=total}
end
local function found(s) return s=="Found" or s=="Banked" end
-- UI selection and filters are independent of game room and transient memory states.
local selectedPage="play"
local options={hudEnabled=true,mapHud=false,mapFocus=true,debugAtlas=false,mapControls=false,objectivesOpen=false,enemyFilter=true,coinFilter=true,lootFilter=true,objectFilter=true,doorFilter=true,playerFilter=true,cleanTheme=false,runtimeArt=false,animatedArt=false}
local cameraZoom=2
local validPages={play=true,monsterpedia=true,map=true,adv=true}
actions=actions or {}
function actions.choosePage(name)
 if validPages[name] then selectedPage=name; options.mapControls=false end
 return {set={page=selectedPage}}
end
function actions.mapZoomStep(delta)
 cameraZoom=math.max(0,math.min(4,cameraZoom+(tonumber(delta) or 0)))
 return {set={cameraZoom=cameraZoom}}
end
function actions.mapFitRoom()
 cameraZoom=0
 return {set={cameraZoom=cameraZoom}}
end
function actions.mapRecenter()
 mapBrowseRoom=-1;mapBrowseStage="";mapOverview=false
 if cameraZoom==0 then cameraZoom=2 end
 return {set={cameraZoom=cameraZoom,browseRoom=-1,browseStage="",overview=false,selectedActor=-9}}
end
function actions.toggleOption(name)
 if options[name]~=nil then options[name]=not options[name] end
 if name=="mapControls" and options.mapControls then mapOverview=false end
 return {set={[name]=options[name]}}
end
function actions.mapToggleOverview()
 mapOverview=not mapOverview;options.mapControls=false
 if not mapOverview then mapBrowseRoom=-1;mapBrowseStage="" end
 return {set={overview=mapOverview,browseRoom=mapBrowseRoom,browseStage=mapBrowseStage,selectedActor=-9,mapControls=false}}
end
function actions.mapBrowse(id,stage)
 local rooms=romMaps[tostring(stage)];id=tonumber(id)
 if rooms and id and rooms[id] then mapBrowseRoom=id;mapBrowseStage=tostring(stage);mapOverview=false;options.mapControls=false end
 return {set={overview=mapOverview,browseRoom=mapBrowseRoom,browseStage=mapBrowseStage,selectedActor=-9,mapControls=false}}
end
function update(ui)
 ui=copy(ui or {});ui.page=selectedPage
 for k,v in pairs(options) do ui[k]=v end
 ui.cameraZoom=cameraZoom
 local d=previousUpdate(ui)
 local page=selectedPage
 d.ui=nil -- never force a navigation action from a room, boss or escape transition
 d.showPlayPage=page=="play";d.showDexPage=page=="monsterpedia";d.showMapPage=page=="map";d.showAdvPage=page=="adv"
 local focus=page=="map" and options.mapFocus and d.showRoomView
 d.mapFocusActive=focus;d.mapFocusLabel=focus and "Tabs" or "Full"
 d.showBuildStrip=not d.showIntro and page~="map"
 d.showNavBar=d.showNavigation and not focus
 d.showHudBar=d.showPlayActive and options.hudEnabled and (page~="map" or options.mapHud)
 d.showMapControls=page=="map" and options.mapControls and d.showPlayActive
 d.mapControlsLabel=options.mapControls and "Close" or "Settings"
 d.hudEnabledLabel=options.hudEnabled and "ON" or "OFF"
 d.mapHudLabel=options.mapHud and "ON" or "OFF"
 d.debugAtlasLabel=options.debugAtlas and "ON" or "OFF";d.cameraZoomLabel=cameraZoom==0 and "Fit" or ("Zoom "..cameraZoom.."/4")
 local maxw=528;local canvasH=focus and (d.showHudBar and 424 or 458) or (d.showHudBar and 386 or 420)
 local maxh=canvasH-30
 d.mapCanvasHeight=string.format("%dpx",canvasH);d.mapViewportHeight=string.format("%dpx",maxh)
 local win=d.viewWindow
 local mw,mh=maxw,maxh
 if win then local f=math.min(maxw/win.w,maxh/win.h);mw=win.w*f;mh=win.h*f end
 d.mapWidth=string.format("%.2fpx",mw);d.mapHeight=string.format("%.2fpx",mh)
 d.mapImageLeft="0px";d.mapImageTop="0px";d.mapImageWidth=d.mapWidth;d.mapImageHeight=d.mapHeight
 if win and not d.viewNative then
  local f=mw/win.w
  d.mapImageLeft=string.format("%.2fpx",-win.x*f);d.mapImageTop=string.format("%.2fpx",-win.y*f)
  d.mapImageWidth=string.format("%.2fpx",d.viewRoomWidth*f);d.mapImageHeight=string.format("%.2fpx",d.viewRoomHeight*f)
 end
 d.mapCameraCaption=win and (win.follow and "Following Wario" or "Whole room") or "Room unavailable"

 local st=d.liveStageKey;local liveRoom=d.liveRoom or -1;local rooms=romMaps[st];local rm=rooms and rooms[liveRoom]
 local browse=d.mapViewTitle and d.mapViewTitle:find("preview",1,true)~=nil
 -- Cloud objectives replace the repeated plain next-objective panel.
 d.objectivesNext=ui.objectivesOpen~=true;d.showObjectives=ui.objectivesOpen==true and d.showPlayActive
 d.cloudJewels=d.showLoot and ("Jewels: "..d.jewelHumanCount) or (d.showBoss and "Defeat "..d.levelLabel or "No stage treasure here")
 d.cloudKeyCD=d.showLoot and ("Keyzer: "..d.keyzerHuman.."   |   CD: "..d.cdHuman) or ""
 d.cloudExit=d.showEscape and ("Return to vortex · "..d.timerLabel) or (d.showLoot and ("Frog switch: "..(d.showEscape and "Activated" or "Not activated")) or "")
 d.cloudExtra=d.showBoss and d.bossTip or (d.showEscape and d.routeHint or d.objectiveHuman)
 for _,k in ipairs({"nw","ne","sw","se"}) do d[k.."Icon"]="asset:jewel-"..k..(found(d[k.."Human"]) and "-found.png" or "-found-faded.png") end
 d.keyzerDisplayIcon=found(d.keyzerHuman) and "asset:actor-08.png" or "asset:actor-08-faded.png"
 d.cdDisplayIcon=found(d.cdHuman) and "asset:cd.png" or "asset:cd-faded.png"
 local category=ui.dexFilter or "enemy";local valid={enemy=true,boss=true,item=true,secret=true};if not valid[category] then category="enemy" end
 for _,k in ipairs({"Enemy","Boss","Item","Secret"}) do d["dexFilter"..k]=category==string.lower(k) end
 d.dexRows={};local all=#dexCatalog
 for _,e in ipairs(dexCatalog) do
  if e.category==category then d.dexRows[#d.dexRows+1]={name=e.name,description=e.description,image=e.art~="" and ("asset:"..e.art) or "asset:purple-block.png",hasArt=true,artMissing=e.art==""} end
 end
 d.dexSummary=string.format("%d %s",#d.dexRows,({enemy="monsters",boss="bosses",item="items",secret="secrets"})[category])
 -- Initial atlas graphics are already present for every mapped cell, even on room previews.
 -- Live removal overlays are only applied to the verified active room.
 local cacheKey=st..":"..liveRoom
 if d.showPlayActive and not d.snapshotHeld then blockTick=blockTick+1 end
 if not d.showMapPrototype then blockCache=nil
 elseif page=="map" and d.showRoomView and not browse and not d.dynamicMapReady then
  if not d.snapshotHeld and (not blockCache or blockCache.key~=cacheKey or blockTick%5==1) then
   blockCache={key=cacheKey,data=readBreaks(st,liveRoom,rm)}
  end
 elseif blockCache and blockCache.key~=cacheKey then blockCache=nil end
 local live=blockCache and blockCache.key==cacheKey and blockCache.data or nil
 local showClear=live and d.showRoomView and not browse and not d.dynamicMapReady
 for i=0,CLEAR_SLOTS-1 do local k=string.format("clear%03d",i);local a=showClear and live.runs[i+1] or nil
  d[k.."Visible"]=a~=nil;d[k.."X"]=a and a.x or "0%";d[k.."Y"]=a and a.y or "0%";d[k.."W"]=a and a.w or "0%";d[k.."H"]=a and a.h or "0%";d[k.."Solid"]=a and a.solid or false
 end
 -- Convert normalized room positions into the same camera window used by native and static artwork.
 if d.showRoomView and win then
  local function pin(v,span,origin,extent,roomExtent)
   local frac,half=markerFraction(v)
   if not frac then return v,false end
   local q=(frac*roomExtent-origin)/extent
   local inside=q>=-0.0001 and q<=1.0001
   return string.format("%.2fpx",clamp(q*span-half,0,math.max(0,span-half*2))),inside
  end
  local x,y
  d.mapMarkerX,x=pin(d.mapMarkerX,mw,win.x,win.w,d.viewRoomWidth);d.mapMarkerY,y=pin(d.mapMarkerY,mh,win.y,win.h,d.viewRoomHeight)
  if d.plotPlayer and d.mapFeetX and d.mapFeetY then
   local qx=(d.mapFeetX*d.viewRoomWidth-win.x)/win.w
   local qy=(d.mapFeetY*d.viewRoomHeight-win.y)/win.h
   -- Keep the player when the sprite intersects the viewport, including the bottom edge.
   d.plotPlayer=(x and y) or (qx>=-0.0001 and qx<=1.0001 and qy>=-0.0001 and qy<=1.0001)
  else d.plotPlayer=d.plotPlayer and x and y end
  if d.plotPlayer and d.mapFeetX and d.mapFeetY then
   local px=(d.mapFeetX*d.viewRoomWidth-win.x)/win.w*mw
   local py=(d.mapFeetY*d.viewRoomHeight-win.y)/win.h*mh
   d.mapMarkerX=string.format("%.2fpx",clamp(px-12,0,math.max(0,mw-24)))
   d.mapMarkerY=string.format("%.2fpx",clamp(py-34,0,math.max(0,mh-34)))
  end
  for _,group in ipairs({{"entity",24,"%02d"},{"door",32,"%02d"},{"crystal",CRYSTAL_SLOTS,"%03d"}}) do
   for i=0,group[2]-1 do local k=group[1]..string.format(group[3],i)
    d[k.."X"],x=pin(d[k.."X"],mw,win.x,win.w,d.viewRoomWidth);d[k.."Y"],y=pin(d[k.."Y"],mh,win.y,win.h,d.viewRoomHeight)
    d[k.."Plot"]=d[k.."Plot"] and x and y
    if group[1]=="entity" then d[k.."PlotLabel"]=d[k.."PlotLabel"] and x and y end
   end
  end
  local function pct(v) return (tonumber(tostring(v):match("[%d.]+")) or 0)/100 end
  -- Clear masks only in static fallbacks, clipped to the camera window.
  for i=0,CLEAR_SLOTS-1 do local k=string.format("clear%03d",i)
   if d[k.."Visible"] then
    local x0=(pct(d[k.."X"])*d.viewRoomWidth-win.x)/win.w;local y0=(pct(d[k.."Y"])*d.viewRoomHeight-win.y)/win.h
    local x1=x0+pct(d[k.."W"])*d.viewRoomWidth/win.w;local y1=y0+pct(d[k.."H"])*d.viewRoomHeight/win.h
    x0=clamp(x0,0,1);y0=clamp(y0,0,1);x1=clamp(x1,0,1);y1=clamp(y1,0,1)
    d[k.."Visible"]=x1>x0 and y1>y0
    d[k.."X"]=string.format("%.2fpx",x0*mw);d[k.."Y"]=string.format("%.2fpx",y0*mh)
    d[k.."W"]=string.format("%.2fpx",(x1-x0)*mw);d[k.."H"]=string.format("%.2fpx",(y1-y0)*mh)
   end
  end
 end

 if d.showInspection then
  local id=tonumber(ui.selectedActor) or -9
  local visible=false
  if id==-1 then visible=d.plotPlayer
  elseif id==-2 then local i=tonumber(ui.selectedDoor);visible=i and d[string.format("door%02d",i).."Plot"]
  elseif id==-3 then local i=tonumber(ui.selectedCrystal);visible=i and d[string.format("crystal%03d",i).."Plot"]
  elseif id>=0 and id<24 then visible=d[string.format("entity%02d",id).."Plot"] end
  d.showInspection=page=="map" and d.showRoomView and visible==true
 end
 d.blockStatus=d.dynamicMapReady and "Dynamic room graphics · live tile replacements" or browse and "Gold-edged tiles: initial breakable blocks" or (showClear and (string.format("Breakable tiles: %d / %d remain",live.remaining,live.total)..(#live.runs>CLEAR_SLOTS and " · live overlay limit reached" or "")) or "Gold-edged tiles: initial breakable blocks · live state unconfirmed")
 return d
end


-- v0.6.3: read-only animation and Monsterpedia detail state.
local spriteAnimations=pack.require("sprite_animations")
local dexSelected=nil
local dexCategorySelected="enemy"
local spriteAnimationsOn=true
local animClock=0
local profileClock=0
local formClock=0
local lastForm=nil
local dexLookup={}
for i,e in ipairs(dexCatalog) do dexLookup[e.key]={entry=e,index=i} end
local categoryNames={enemy="Monster",boss="Boss",item="Item",secret="Secret"}
local bossPlaces={boss0="Entry Passage",boss1="Emerald Passage",boss2="Ruby Passage",boss3="Topaz Passage",boss4="Sapphire Passage",boss5="Golden Pyramid"}
local function sequenceFrame(key,clock,fallback,faded)
 local seq=spriteAnimations[key]
 if not spriteAnimationsOn or not seq or #seq==0 then return fallback end
 -- One tick represents two original 60-Hz frames: half-speed preview at 15 Hz.
 -- Short frames cannot all be shown at real game speed on the companion.
 local total=0
 for _,v in ipairs(seq) do total=total+math.max(2,v[2]) end
 local t=(clock*(key=="form-normal-idle" and 4 or 2))%total
 for _,v in ipairs(seq) do
  t=t-math.max(2,v[2]);if t<0 then return "asset:"..(faded and v[1]:gsub("%.png$","-faded.png") or v[1]) end
 end
 return fallback
end
function actions.dexOpen(key)
 local v=dexLookup[tostring(key)]
 if v then dexSelected=v.entry.key;dexCategorySelected=v.entry.category;profileClock=0 end
 return {set={dexFilter=dexCategorySelected}}
end
function actions.dexClose() dexSelected=nil;return {set={dexFilter=dexCategorySelected}} end
function actions.dexCategory(cat)
 if categoryNames[cat] then dexCategorySelected=cat;dexSelected=nil end
 return {set={dexFilter=dexCategorySelected}}
end
function actions.dexStep(dir)
 local rows={};local current=1
 for _,e in ipairs(dexCatalog) do if e.category==dexCategorySelected then rows[#rows+1]=e;if e.key==dexSelected then current=#rows end end end
 if #rows>0 then local n=((current-1+(tonumber(dir) or 1))%#rows)+1;dexSelected=rows[n].key;profileClock=0 end
 return {set={dexFilter=dexCategorySelected}}
end
function actions.toggleSpriteAnimations()
 spriteAnimationsOn=not spriteAnimationsOn
 return {set={spriteAnimationsOn=spriteAnimationsOn}}
end
local oldUpdate063=update
function update(ui)
 ui=copy(ui or {})
 -- Accept existing preview/filter state; explicit actions also set the native UI filter.
 if categoryNames[ui.dexFilter] and not dexSelected then dexCategorySelected=ui.dexFilter end
 ui.dexFilter=dexCategorySelected
 local d=oldUpdate063(ui)
 if spriteAnimationsOn then animClock=(animClock+1)%1000000;if d.showDexPage then profileClock=profileClock+1 end end
 d.spriteAnimationsLabel=spriteAnimationsOn and "ON" or "OFF"
 d.dexAnimButton=spriteAnimationsOn and "Anim ON" or "Anim OFF"
 d.goalsSpriteImage="asset:portrait-puffy.png"
 if d.showPlayPage and d.showPlayActive and not d.snapshotHeld then
  local name=d.portraitImage and d.portraitImage:match("portrait%-([a-z]+)%.png")
  if name~=lastForm then formClock=0;lastForm=name else if spriteAnimationsOn then formClock=formClock+1 end end
  if name then
   if name=="normal" then d.portraitImage=sequenceFrame("form-normal-idle",formClock,d.portraitImage,false);d.formImage=d.portraitImage end
  end
  -- Puffy goals frame supplied by the idle-only renderer below.
  if d.showLoot then d.keyzerDisplayIcon=sequenceFrame("keyzer",animClock,d.keyzerDisplayIcon,not found(d.keyzerHuman)) end
 end
 if d.showHudBar and not options.runtimeArt and not d.snapshotHeld then d.runtimeCoin=sequenceFrame("coin500",animClock,d.runtimeCoin,false) end
 if d.showMapPage and d.showRoomView and not d.snapshotHeld and spriteAnimationsOn then
  local coins={[129]="blue",[130]="coin50",[131]="red",[132]="coin500"}
  for i=0,23 do local k=string.format("entity%02d",i)
   if d[k.."Plot"] then
    local id=d[k.."Id"];local e=dexById[id];local key=coins[id] or (e and d[k.."Icon"]=="asset:"..e.art and e.key)
    if key then d[k.."Icon"]=sequenceFrame(key,animClock,d[k.."Icon"],false) end
   end
  end
 end
 local rec=dexSelected and dexLookup[dexSelected];local e=rec and rec.entry
 d.dexDetailOpen=e~=nil;d.dexIndexOpen=not d.dexDetailOpen;d.dexLocationKnown=false
 d.dexDetailName="";d.dexDetailCategory="";d.dexDetailNumber="";d.dexDetailDescription="";d.dexDetailLocation="";d.dexDetailIds="";d.dexDetailPosition="";d.dexDetailImage="asset:no-art.png";d.dexDetailHasArt=false;d.dexDetailMissing=true;d.dexDetailAnimLabel=""
 if e then
  local has=e.art~="";local seq=spriteAnimations[e.key]
  -- Map tile crystals are not dropped coin sprites. Keep crystal art for these two entries.
  if e.key=="blue" or e.key=="red" then seq=nil end
  local fallback=has and "asset:"..e.art or "asset:purple-block.png"
  d.dexDetailImage=seq and sequenceFrame(e.key,profileClock,fallback,false) or fallback
  d.dexDetailHasArt=true;d.dexDetailMissing=false
  d.dexDetailName=e.name;d.dexDetailCategory=categoryNames[e.category];d.dexDetailNumber=string.format("No. %03d",rec.index)
  d.dexDetailDescription=e.description
  d.dexDetailLocation=bossPlaces[e.key] and ("Location: "..bossPlaces[e.key]) or ""
  d.dexLocationKnown=bossPlaces[e.key]~=nil
  local ids={};for _,id in ipairs(e.ids) do ids[#ids+1]=string.format("%02X",id) end
  d.dexDetailIds=#ids>0 and ("Actor IDs: "..table.concat(ids,", ")) or "Boss encounter"
  d.dexDetailAnimLabel=seq and (spriteAnimationsOn and "Original animation sequence" or "Animation paused") or (has and "Original still frame" or "Purple block · original sprite unavailable")
  local i,n=0,0;for _,v in ipairs(dexCatalog) do if v.category==e.category then n=n+1;if v.key==e.key then i=n end end end
  d.dexDetailPosition=i.." / "..n
 end
 return d
end

-- v0.7.2: preserve context accents; the manual theme is applied in update067.
local oldUpdate065=update
function update(ui)
 local d=oldUpdate065(ui)
 d.themeEscape=d.showPlayPage and d.showEscape or false
 d.themeBoss=d.showPlayPage and d.showBoss or false
 d.cleanThemeLabel=options.cleanTheme and "ON" or "OFF"
 return d
end

-- v0.6.6: settings-only ADV; map shortcut and optional saved progress.
local settingsProgress=false
local progressPage073=1
local progressPageSize073=4
function actions.toggleSettingsProgress()
 settingsProgress=not settingsProgress;progressPage073=1
 return {set={settingsProgress=settingsProgress}}
end
function actions.progressStep073(delta)
 local count=loadedProgress and #loadedProgress.rows or 0
 local pages=math.max(1,math.ceil(count/progressPageSize073))
 progressPage073=clamp(progressPage073+(tonumber(delta) or 0),1,pages)
 return {set={progressPage073=progressPage073}}
end
function actions.openMapSettings()
 selectedPage="map";options.mapControls=true;mapOverview=false;mapBrowseRoom=-1;mapBrowseStage=""
 return {set={page="map",mapControls=true,overview=false,browseRoom=-1,browseStage="",selectedActor=-9}}
end
local oldUpdate066=update
function update(ui)
 local d=oldUpdate066(ui)
 d.showSettingsProgress=settingsProgress
 d.showSettingsHome073=not settingsProgress
 d.settingsProgressLabel=settingsProgress and "Back" or "View"
 local rows=d.progressRows or {};local pages=math.max(1,math.ceil(#rows/progressPageSize073))
 progressPage073=clamp(progressPage073,1,pages)
 d.progressPageLabel073=string.format("%d / %d",progressPage073,pages)
 d.progressPageRows073={}
 for i=(progressPage073-1)*progressPageSize073+1,math.min(#rows,progressPage073*progressPageSize073) do
  local row=copy(rows[i]);row.showJewels=row.score~="Boss";d.progressPageRows073[#d.progressPageRows073+1]=row
 end
 d.showProgressPager073=pages>1
 if d.showMapControls then d.showInspection=false end
 return d
end

-- v0.6.7: original GIF frames, manually selectable themes and four-sided decorative frames.
local theme67=1
local themeKeys67={"classic","golden","entry","emerald","ruby","topaz","sapphire","wildflower","neutral"}
local themeNames67={"Classic Purple","Golden Pyramid","Entry Passage","Emerald","Ruby","Topaz","Sapphire","Wildflower","Neutral"}
local themeDetails67={"Classic purple bricks","Ancient gold and bronze","Purple and ancient stone","Forest green and gold","Red and copper","Amber and sandstone","Ocean blue and turquoise","Floral green and colorful flowers","Minimal dark panels"}
local introTicks67=0
function actions.cycleTheme67(delta)
 theme67=((theme67-1+(tonumber(delta) or 1))%#themeKeys67)+1
 options.cleanTheme=themeKeys67[theme67]=="neutral"
 return {set={themeChoice67=theme67,cleanTheme=options.cleanTheme}}
end
local oldUpdate067=update
function update(ui)
 local d=oldUpdate067(ui)
 local choice=themeKeys67[theme67]
 local name=choice
 -- Manual theme stays the same across all pages, including Settings.
 -- The intro artwork remains unchanged; its surrounding UI follows the selected theme.
 for _,k in ipairs({"entry","emerald","ruby","topaz","sapphire","golden","dex","neutral","wildflower","classic"}) do d["theme_"..k]=name==k end
 d.cleanTheme=name=="neutral"
 local border=(name=="golden" or name=="dex") and "gold" or (name=="emerald" or name=="wildflower") and "flower" or name=="classic" and "purple" or "stone"
 d.outerFrame67="asset:frame-"..border.."-outer.png"
 d.headerTrim67="asset:frame-"..border.."-header.png"
 d.themeLabel67=themeNames67[theme67]
 d.themeSwatch67="asset:theme-swatch-"..choice..".png"
 d.themeDetail67=themeDetails67[theme67]
 d.introFrame67=string.format("asset:intro-pyramid-%02d.png",math.floor(introTicks67*25/15)%50)
 if d.showIntro and spriteAnimationsOn then introTicks67=(introTicks67+1)%30 end
 d.playerMapSprite=sequenceFrame("form-normal-idle",animClock,"asset:anim-normal-idle-00.png",false)
 if d.snapshotHeld then d.playerMapSprite="asset:anim-normal-idle-00.png" end
 return d
end

-- v0.6.8: separate resting portrait and live map pose. All image pixels from original ROM.
local poses068=pack.require("wario_poses")
local idleClock068=0
local reaction068=nil
local mapFrame068=nil
local poseClock068=0
local poseKey068=nil
local side068=0 -- decoded bank 0 faces RIGHT; bank 1 faces LEFT
local lastX068=nil
local lastRoom068=nil
local lastDirection068=nil
local splashKey070=nil
local splashTick070=0
local wasPlayActive069=false
local lobbyCelebrationTicks069=0
local function rightPortrait070(asset) return (asset:gsub("idle068%-", "idle070-right-")) end
local function idleImage068(rx,clock)
 local seq=poses068.idle[rx] or poses068.idle[0]
 if not spriteAnimationsOn then return rightPortrait070(seq[1][1]) end
 local total=0;for _,v in ipairs(seq) do total=total+math.max(1,v[2]) end
 local t=(clock*4)%total
 for _,v in ipairs(seq) do t=t-math.max(1,v[2]);if t<0 then return rightPortrait070(v[1]) end end
 return rightPortrait070(seq[1][1])
end
local function frameForPose068(rx,pose,side,clock)
 local p=poses068.poses[rx] and poses068.poses[rx][pose];local seq=p and p[side];if not seq or #seq==0 then return nil end
 if not spriteAnimationsOn then return seq[1][1] end
 local total=0;for _,v in ipairs(seq) do total=total+math.max(1,v[2]) end
 local t=(clock*4)%total
 for _,v in ipairs(seq) do t=t-math.max(1,v[2]);if t<0 then return v[1] end end
 return seq[1][1]
end
local function exactFrame068(rx,oam,tiles)
 local lut=poses068.exact[rx];if not lut then return nil end
 if oam<0x08000000 or oam>=0x08800000 or tiles<0x08000000 or tiles>=0x08800000 then return nil end
 local o,t=oam-0x08000000,tiles-0x08000000
 -- The runtime may point at the OAM count or first entry, and the graphics header or first tile.
 for _,oo in ipairs({o,o-2}) do for _,tt in ipairs({t,t-2}) do local v=lut[oo..":"..tt];if v then return v end end end
 return nil
end
-- Resolve exact OAM matches against the requested direction bank. Some turning/front-facing
-- poses intentionally share frame IDs across banks; these remain unchanged.
local frameSides070={}
local partners070={}
for rx,poses in pairs(poses068.poses) do
 frameSides070[rx]={};partners070[rx]={}
 for _,banks in pairs(poses) do
  for side=0,1 do
   for i,v in ipairs(banks[side] or {}) do
    local id=v[1];local sides=frameSides070[rx][id] or {};sides[side]=true;frameSides070[rx][id]=sides
    local other=banks[1-side] and banks[1-side][i]
    if other then local ps=partners070[rx][id] or {};ps[1-side]=other[1];partners070[rx][id]=ps end
   end
  end
 end
end
local function directedExact070(rx,pose,id,side)
 if not id then return nil end
 local banks=poses068.poses[rx] and poses068.poses[rx][pose]
 if banks then
  for _,v in ipairs(banks[side] or {}) do if v[1]==id then return id end end
  for i,v in ipairs(banks[1-side] or {}) do
   if v[1]==id and banks[side] and banks[side][i] then return banks[side][i][1] end
  end
 end
 local sides=frameSides070[rx] and frameSides070[rx][id]
 if sides and sides[side] then return id end
 local ps=partners070[rx] and partners070[rx][id]
 if ps then return ps[side] end
 return nil
end
local fallbackPose070={[0]=2,[1]=4,[2]=7,[3]=3,[4]=1,[5]=1,[6]=2,[7]=2,[8]=1,[9]=3,[10]=2,[11]=0}
local splashFrames070={
 ["level-perfect"]={{"asset:splash071-level-perfect-00.png",50},{"asset:splash071-level-perfect-01.png",50},{"asset:splash071-level-perfect-02.png",50},{"asset:splash071-level-perfect-03.png",50},{"asset:splash071-level-perfect-04.png",50},{"asset:splash071-level-perfect-05.png",50},{"asset:splash071-level-perfect-06.png",50},{"asset:splash071-level-perfect-07.png",50},{"asset:splash071-level-perfect-08.png",50},{"asset:splash071-level-perfect-09.png",50},{"asset:splash071-level-perfect-10.png",50}},
}
local function splashFrame070(key)
 if key~=splashKey070 then splashKey070=key;splashTick070=0 end
 if not key then return "asset:no-art.png" end
 local seq=splashFrames070[key];local total=0
 for _,v in ipairs(seq) do total=total+v[2] end
 local elapsed=(splashTick070*1000/15)%total
 if spriteAnimationsOn then splashTick070=splashTick070+1 end
 for _,v in ipairs(seq) do elapsed=elapsed-v[2];if elapsed<0 then return v[1] end end
 return seq[1][1]
end
local oldUpdate068=update
function update(ui)
 local d=oldUpdate068(ui)
 local name="golden"
 for _,k in ipairs({"entry","emerald","ruby","topaz","sapphire","golden","dex","neutral","wildflower","classic"}) do if d["theme_"..k] then name=k end end
 for _,k in ipairs({"outer","header","character","map","profile","section","sheet","slot","treasure","wide","entryrow","hud","small"}) do d["frame068_"..k]="asset:theme068-"..name.."-"..k..".png" end
 d.outerFrame67=d.frame068_outer;d.headerTrim67=d.frame068_header
 d.showMapViewport068=not d.showMapControls
 d.playerMapWidth068="24px";d.playerMapHeight068="34px"
 d.goalsSpriteImage=idleImage068(8,animClock)
 local actualMode069=mem.u16(0x03000C3A)
 -- Only the completion artwork takes over the companion; stage selection and loading use normal UI.
 -- Preserve the startup pyramid and live pause/door-transition snapshots.
 if wasPlayActive069 and not d.showPlayActive and (actualMode069==0 or actualMode069==1 or actualMode069==12) then lobbyCelebrationTicks069=75 end
 if d.showPlayActive or actualMode069==2 or actualMode069==9 or actualMode069==5 then lobbyCelebrationTicks069=0
 elseif lobbyCelebrationTicks069>0 then lobbyCelebrationTicks069=lobbyCelebrationTicks069-1 end
 wasPlayActive069=d.showPlayActive
 d.introSubtitle069="Waiting for level to load"
 local splash=nil
 if not d.showPlayActive and not d.showIntro then
  if actualMode069==12 or ((actualMode069==0 or actualMode069==1) and lobbyCelebrationTicks069>0) then splash="level-perfect" end
 end
 d.showFullSplash070=splash~=nil
 d.fullSplashImage070=splashFrame070(splash)
 d.showStageSelectArt069=false;d.showLoadingArt069=false;d.showPerfectArt069=splash=="level-perfect"
 d.showLobbyArt069=d.showFullSplash070
 if d.showFullSplash070 then
  d.showNavigation=false;d.showNavBar=false;d.showBuildStrip=false;d.showHudBar=false;d.showLobby=false;d.mapFocusActive=false
 end
 if not d.showPlayActive then reaction068=nil;mapFrame068=nil;lastX068=nil;lastRoom068=nil;lastDirection068=nil;side068=0;poseKey068=nil;idleClock068=0;poseClock068=0 end
 if d.showPlayActive then
  if not d.snapshotHeld then
   local rx=read(0x03001898,1);local pose=read(0x03001899,1)
   if rx>11 then rx=0 end
   if reaction068~=rx then reaction068=rx;idleClock068=0 else if spriteAnimationsOn then idleClock068=idleClock068+1 end end
   local room=tostring(d.liveStageKey)..":"..tostring(d.liveRoom)
   local xpos=read(0x030018AA,2);local direction=read(0x030018A6,2)
   -- Hardware horizontalDirection uses D-pad bits: 0x10 right, 0x20 left.
   -- Sprite banks are reversed relative to the old v12 assignments.
   local bits=math.floor(direction/16)%4
   local requested=bits==1 and 0 or (bits==2 and 1 or nil)
   local sameRoom=lastRoom068==room
   local moved=sameRoom and lastX068 and xpos~=lastX068
   local locomotion=(rx==0 and (pose==0 or pose==22 or pose==23))
   if requested~=nil and (requested~=lastDirection068 or not sameRoom) then side068=requested
   elseif moved and (requested==nil or locomotion) then side068=xpos>lastX068 and 0 or 1
   end -- retain the last facing through stationary actions when the direction word has not changed
   lastDirection068=requested
   lastX068=xpos;lastRoom068=room
   local pk=rx..":"..pose..":"..side068
   if poseKey068~=pk then poseKey068=pk;poseClock068=0 else if spriteAnimationsOn then poseClock068=poseClock068+1 end end
   local oam=read(0x030018B8,4);local tiles=read(0x030018BC,4)
   local match=exactFrame068(rx,oam,tiles)
   if not spriteAnimationsOn then match=nil end
   local exact=directedExact070(rx,pose,match,side068)
   local id=exact or frameForPose068(rx,pose,side068,poseClock068) or frameForPose068(rx,fallbackPose070[rx],side068,0)
   mapFrame068=id and poses068.frames[id] or nil
   d.playerPoseSource068=exact and "Live sprite pointers / facing checked" or "Directional live pose fallback"
  end
  local rx=reaction068 or 0
  if d.showPortrait then d.portraitImage=idleImage068(rx,idleClock068);d.formImage=d.portraitImage end
  local frame=mapFrame068
  d.playerMapSprite=frame and frame[1] or (side068==0 and idleImage068(rx,0) or poses068.idle[rx][1][1])
  d.playerFacing070=side068==0 and "right" or "left"
  if d.showInspection and d.inspectTitle=="Wario" then d.inspectImage=d.playerMapSprite end
  if d.plotPlayer and d.viewWindow and d.mapFeetX and d.mapFeetY then
   local mw=tonumber((d.mapWidth or ""):match("[%d%.]+")) or 24;local mh=tonumber((d.mapHeight or ""):match("[%d%.]+")) or 34
   local win=d.viewWindow
   local px=(d.mapFeetX*d.viewRoomWidth-win.x)/win.w*mw;local py=(d.mapFeetY*d.viewRoomHeight-win.y)/win.h*mh
   if frame then
    local scale=math.max(.65,math.min(1.35,mw/win.w))
    d.playerMapWidth068=string.format("%.2fpx",frame[4]*scale);d.playerMapHeight068=string.format("%.2fpx",frame[5]*scale)
    d.mapMarkerX=string.format("%.2fpx",px+frame[2]*scale);d.mapMarkerY=string.format("%.2fpx",py+frame[3]*scale)
   end
  end
 end
 d.showInspectDescription=d.inspectDescription~=nil and d.inspectDescription~=""
 d.showInspectDetail=d.inspectDetail~=nil and d.inspectDetail~=""
 return d
end


-- v0.8.0: every picture is drawn from the player's ROM (art.lua); the pack ships none.
-- The static room pictures and the web artwork are gone: the live map is the map, and the intro and
-- level-clear screens use Wario's own animations.
local ART080 = pack.require("art")
local ROOM080 = pack.require("roomart")
local UI080 = pack.require("ui080")
local UIL080 = pack.require("ui_layout080")
local LIT080 = pack.require("lit")
local ANIM080 = pack.require("sprite_animations")
local tick080 = 0
local function animFrame080(seq, rate)
  local total = 0
  for _, f in ipairs(seq) do total = total + f[2] end
  local t = (tick080 * rate) % total
  for _, f in ipairs(seq) do
    if t < f[2] then return "asset:" .. f[1] end
    t = t - f[2]
  end
  return "asset:" .. seq[1][1]
end
-- Tap Wario's portrait (normal form): he plays one of his own idle routines from the game, picked at random.
local POSES080 = pack.require("wario_poses")
local TAPS080 = { 54, 56, 59, 67, 68, 69, 17 }   -- dumbbells, barbell, jump rope, flexing, workout, yawn and nap, spin
local tap080 = nil
local REACTION080 = 0x03001898
function actions.tapWario()
  if mem.u8(REACTION080) ~= 0 then return end
  local pid = TAPS080[math.random(#TAPS080)]
  if tap080 and tap080.pid == pid and #TAPS080 > 1 then pid = TAPS080[(math.random(#TAPS080 - 1) + 1)] end
  local p = POSES080.poses[0][pid]
  local seq = p and (p[0] or p[1])
  if not seq then return end
  local x0, x1, y0, y1, total = -12, 12, -34, 0, 0
  for _, f in ipairs(seq) do
    local fr = POSES080.frames[f[1]]
    x0 = math.min(x0, fr[2]); x1 = math.max(x1, fr[2] + fr[4])
    y0 = math.min(y0, fr[3]); y1 = math.max(y1, fr[3] + fr[5])
    total = total + math.max(8, -(-f[2] // 4) * 4)
  end
  local half = math.max(-x0, x1)
  local loops = pid == 69 and 1 or math.max(1, math.ceil(180 / total))   -- about three seconds
  tap080 = { pid = pid, seq = seq, cycle = total, stop = total * loops, t = 0, W = 2 * half, H = y1 - y0, ox = half, oy = -y0 }
end
local function tapFrame080()
  local t = (tap080.t * 4) % tap080.cycle
  for _, f in ipairs(tap080.seq) do
    t = t - math.max(8, -(-f[2] // 4) * 4)          -- each frame at least two whole updates
    if t < 0 then
      local fr = POSES080.frames[f[1]]
      return string.format("%s@%d,%d,%d,%d", fr[1], tap080.W, tap080.H, fr[2] + tap080.ox, fr[3] + tap080.oy)
    end
  end
end

-- 0.9.1: a Rainbow theme in Settings
themeKeys67[#themeKeys67 + 1] = "rainbow"
themeNames67[#themeNames67 + 1] = "Rainbow"
themeDetails67[#themeDetails67 + 1] = "Every colour of the treasure room"
theme67 = #themeKeys67                            -- 0.9.2: Rainbow is the starting theme

local oldUpdate080 = update
local extras080
function update(ui)
  local d = oldUpdate080(ui)
  -- a safety net: if anything added since 0.8 fails, still show the page (pictures may be missing) instead of a
  -- blank screen, and say what failed in Settings
  local ok, out = pcall(extras080, d, ui)
  if ok then return out end
  if ART080.fatal(out) then error(out, 0) end      -- out of time or memory: the outer net shows the last screen
  d.extrasError092 = tostring(out)
  local ok2, out2 = pcall(ART080.resolve, d)
  return ok2 and out2 or d
end
function extras080(d, ui)
  tick080 = tick080 + 1
  if tap080 then
    if mem.u8(REACTION080) ~= 0 or not d.showPortrait or tap080.t * 4 >= tap080.stop then
      tap080 = nil
    else
      local f = tapFrame080()
      if f then d.portraitImage = f; d.formImage = f end
      tap080.t = tap080.t + 1
    end
  end
  if d.showIntro then d.introFrame67 = animFrame080(ANIM080["form-normal-idle"], 4) end
  if d.showFullSplash070 then d.fullSplashImage070 = animFrame080(ANIM080["form-normal-idle"], 4) end
  -- rooms drawn from the ROM: the Stage overview, room previews, and the map when the live view isn't drawn
  ROOM080.tick()
  local function roomKey(v) return type(v) == "string" and v:match("^asset:(m%d+%-%d+%-%d+)%-") end
  if d.showOverview and type(d.roomChoices) == "table" then
    for _, c in ipairs(d.roomChoices) do
      local key = roomKey(c.image)
      if key then c.image = ROOM080.image(key, 200, 110) or ART080.blank() end
    end
  end
  local map = d.displayMapImage
  d.mapArtMissing080 = false
  d.mapDrawing080 = false
  local key = roomKey(map)
  if key and d.showRoomView then
    local k = ROOM080.image(key, 512, 320)
    if k then d.displayMapImage = k
    elseif k == nil then d.displayMapImage = ART080.blank(); d.mapDrawing080 = true
    else d.displayMapImage = ART080.blank(); d.mapArtMissing080 = d.showMapViewport068 and true or false end
  end
  if d.showDexPage and d.dexIndexOpen then
    for cat, list in pairs(LIT080) do
      local on = d["dexFilter" .. cat:sub(1, 1):upper() .. cat:sub(2)]
      if on then for k, v in pairs(list) do d[k] = v end end
    end
  end
  d.theme_rainbow = themeKeys67[theme67] == "rainbow"
  -- 0.9.0: the game's interface pieces
  if d.showBuildStrip then
    d.hdrFrame080 = UI080.frame(4, 4) or ART080.blank()
    d.hdrWario080 = animFrame080(ANIM080["form-normal-idle"], 4)
    local p, st = tonumber(d.livePassage), tonumber(d.liveStage)
    local title, sub = "Wario Land 4", "Companion Pack"
    if d.showPlayActive and p and levels[p] and levels[p][st] then
      title = levels[p][st]
      sub = (passages[p] or "") .. (p == 0 and "" or " Passage")
    elseif p and passages[p] and not d.showIntro then
      sub = (passages[p] or "") .. (p == 0 and " Passage" or " Passage") .. " hallway"
    end
    d.hdrTitle080 = UI080.text(title, "gold") or ART080.blank()
    d.hdrTitleW080 = string.format("%dpx", #title:sub(1, 32) * 8)
    d.hdrSub080 = sub
  end
  for _, t in ipairs(UIL080.tabs) do
    d[t[1]] = UI080.text(t[2]) or ART080.blank()
    d[t[1] .. "W"] = string.format("%dpx", #t[2] * 8)
  end
  for _, t in ipairs(UIL080.titles) do
    local str = t[2]:gsub("{([%w_]+)}", function(k) return tostring(d[k] or "") end)
    str = str:sub(1, 32)
    d[t[1]] = UI080.text(str, "gold") or ART080.blank()
    d[t[1] .. "W"] = string.format("%dpx", #str * 16)
  end
  if d.showIntro then
    d.wallTitle080 = UI080.text("WARIO LAND 4", "gold") or ART080.blank()
    for _, f in ipairs(UIL080.wall) do
      local v
      if f == "keyzer" then v = animFrame080(ANIM080["keyzer"], 2)
      elseif f == "normal" then v = animFrame080(ANIM080["form-normal-idle"], 4)
      elseif ANIM080["form-" .. f] then v = animFrame080(ANIM080["form-" .. f], 2)
      else v = "asset:idle068-" .. f .. "-00.png" end
      d["wall_" .. f .. "080"] = v
    end
  end
  d.version = "0.9.4"
  -- pictures of more than 32 pieces: the profile and the boss list icons get up to 4 stacked layers
  local function layer(key)
    local v = d[key]
    if type(v) == "string" and v:sub(1, 6) == "asset:" then
      local ls = ART080.layers(v)
      d[key] = ls[1]
      for k = 2, 4 do d[key .. "_L" .. k] = ls[k] or ART080.blank() end
    else
      for k = 2, 4 do d[key .. "_L" .. k] = ART080.blank() end
    end
  end
  layer("dexDetailImage")
  for k in pairs(LIT080.boss or {}) do layer(k) end
  d = ART080.resolve(d)
  return d
end

-- 0.9.3: the outer net. An update that runs out of its 25 ms or 1M instructions (a slow moment on the phone, a big
-- page change) used to leave the app with no data for one tick: a blank purple flash. Now the last finished screen
-- is sent again instead, and the next update carries on. Settings shows how often it happened.
local inner093 = update
local lastGood093
local hiccups093, lastHiccup093 = 0, nil
local good094 = 0
function update(ui)
  local ok, out = pcall(inner093, ui)
  if ok and type(out) == "table" then
    if hiccups093 > 0 then
      out.showHiccup093 = true
      out.hiccup093 = string.format("Skipped %d slow update%s (last: %s)", hiccups093, hiccups093 == 1 and "" or "s",
        lastHiccup093)
    end
    good094 = good094 + 1
    out.ready094 = good094 >= 4
    lastGood093 = out
    return out
  end
  hiccups093 = hiccups093 + 1
  lastHiccup093 = tostring(out):gsub("^.-:%d+: ", ""):sub(1, 60)
  if lastGood093 then return lastGood093 end
  error(out, 0)
end
