-- Optional GBADuo >=1.0.5 renderer. Byte snapshots make tile/palette changes part
-- of the image cache key, unlike address-only tilemaps. Read-only and bounded.
local M={}
function M.draw(world,scale)
 if not gfx or not gfx.tilemap or not mem.read then return nil end
 local w,h=world.w,world.h
 -- Do not attempt expensive string expansion on large rooms; native layers remain available.
 if #world.layers<1 or w*h*#world.layers>3200 or w*16>4096 or h*16>4096 then return nil end
 local palette=mem.read(world.palette,512)
 if type(palette)~="string" or #palette~=512 then return nil end
 local layers={};local tilesByAddress={};local metasByAddress={}
 for _,l in ipairs(world.layers) do
  if l.gridW~=w or l.gridH~=h or l.stride~=w or (l.cellBytes and l.cellBytes~=2) then return nil end
  local raw=mem.read(l.grid,w*h*2)
  local meta=metasByAddress[l.metatiles] or mem.read(l.metatiles,768*8)
  local tiles=tilesByAddress[l.tiles] or mem.read(l.tiles,1024*32)
  if type(raw)~="string" or #raw~=w*h*2 or type(meta)~="string" or #meta~=768*8 or type(tiles)~="string" or #tiles~=32768 then return nil end
  metasByAddress[l.metatiles]=meta;tilesByAddress[l.tiles]=tiles
  local rows={}
  for y=0,h-1 do
   local top,bot={},{}
   for x=0,w-1 do
    local lo,hi=raw:byte((y*w+x)*2+1,(y*w+x)*2+2)
    local id=(lo+256*hi)%((l.idMask or 1023)+1)
    if id>=768 then return nil end
    local off=id*8+1
    top[x+1]=meta:sub(off,off+3);bot[x+1]=meta:sub(off+4,off+7)
   end
   rows[#rows+1]=table.concat(top);rows[#rows+1]=table.concat(bot)
  end
  layers[#layers+1]={tiles=tiles,map=table.concat(rows),stride=w*2,opaque=false}
 end
 return gfx.tilemap{width=w*16,height=h*16,scale=scale,palette=palette,opaque=false,layers=layers}
end
return M
