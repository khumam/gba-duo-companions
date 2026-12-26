-- Run from this pack directory: lua test.lua
local ram = {}
mem = {}
function mem.u8(a) return ram[a] or 0 end
function mem.u16(a) return mem.u8(a) | (mem.u8(a+1)<<8) end
function mem.u32(a) return mem.u16(a) | (mem.u16(a+2)<<16) end
function mem.read(a,n)
  if a==0x080000AC then return "A3AE" end
  if a==0x0800FB00 then return string.char(0xF0,0xB5,0x57,0x46,0x4E,0x46,0x45,0x46) end
  return string.rep("\0",n)
end
local function put(a,v,n)
  for k=0,(n or 1)-1 do ram[a+k]=(v>>(8*k))&255 end
end
dofile('main.lua')
assert(probe())
assert(update({}).waiting)
put(0x03007240,0x0300220C,4)
put(0x03006ACE,300,2); put(0x03006A9A,3,2); put(0x03006AD6,12,2)
local s=update({});assert(s.ready and s.inLevel and s.stars==30 and s.liveScore=='72')
for k,v in ipairs({100,99,85,42,7,30,29,64,100,55}) do
  put(0x03006B08+k-1,v);put(0x03006B6D+k-1,1)
end
put(0x0300628A,1);put(0x0300628B,4);put(0x0300628C,8)
s=update({world='0',level='4',item='2'})
assert(s.total=='611/1000' and s.levels[1].score=='100' and s.selectedScore=='7')
assert(s.itemName=='Super Blue Watermelon' and s.itemCount=='3 / 9')
put(0x03006A9A,4,2);s=update({});assert(s.showAlert and s.alert=='FLOWER FOUND')
assert(not update({dismiss=s.alertId}).showAlert)
put(0x03007240,0,4);put(0x03006D70,0x0300220C,4)
s=update({});assert(s.onMap and s.liveScore=='100' and s.heroLabel=='BEST' and not s.inLevel)
s=update({world=-10,level=100,item=-5});assert(s.world==0 and s.selectedLevel=='BONUS')
put(0x080000BC,1);assert(not probe());assert(update({}).waiting)
-- ROM art: without gfx the drawn fallbacks show; with gfx every slot and sheet is a gfx key.
assert(update({}).art.drawn)
put(0x080000BC,0)
gfx={decode=function(a) return 'gfx:d'..a.tiles end, sprite=function(a) return 'gfx:s'..a.palette..'.'..a.parts[2].tile end}
put(0x03007240,0x0300220C,4);put(0x03006D70,0,4)
s=update({})
assert(s.art.rom and s.art.status=='gfx:d'..(0x0826DC84) and s.slots[3].icon=='gfx:s'..(0x082D437C)..'.30')
assert(s.counters[1].sheet==s.art.status and s.levels[1].hud==s.art.hud and s.slots[4].icon=='')
print('Yoshi pack self-check: ok')
