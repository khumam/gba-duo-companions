-- Original GBA VRAM graphics. Read only; no Lady Sia-specific object IDs assumed.
-- GBADuo gfx.tilemap byte-string API as used in Wario v16 animated.lua.
local M={}
local function bits(n,shift,count) return math.floor(n/2^shift)%2^count end
local function read16(a) local ok,v=pcall(mem.u16,a);if ok and type(v)=='number' and v>=0 and v<=65535 then return v end end
local function bytes(a,n) if not mem.read then return nil end;local ok,v=pcall(mem.read,a,n);if ok and type(v)=='string' and #v==n then return v end end
local function word(s,i) local a,b=s:byte(i,i+1);return a+256*b end
local function le(n) return string.char(n%256,math.floor(n/256)%256) end
local function draw(spec) if not gfx or not gfx.tilemap then return nil,'Requires GBADuo gfx.tilemap API' end;local ok,im=pcall(gfx.tilemap,spec);if ok and type(im)=='string' and im:sub(1,4)=='gfx:' then return im end;return nil,'Native tilemap renderer unavailable' end
function M.background(i)
 if not mem.read or not gfx or not gfx.tilemap then return nil,'Requires GBADuo gfx.tilemap and mem.read' end
 if i<0 or i>3 then return nil,'Invalid layer' end
 local dc=read16(0x04000000);local cnt=read16(0x04000008+2*i)
 if not dc or not cnt then return nil,'Video registers unavailable' end
 local mode=bits(dc,0,3)
 if bits(dc,8+i,1)==0 or not (mode==0 or mode==1 and i<2) then return nil,'Layer disabled or affine/bitmap mode' end
 if bits(cnt,7,1)==1 then return nil,'8bpp layer not supported yet' end
 local size=bits(cnt,14,2);local w=32*(1+size%2);local h=32*(1+math.floor(size/2))
 local map=0x06000000+bits(cnt,8,5)*0x800;local tile=0x06000000+bits(cnt,2,2)*0x4000
 if map+w*h*2>0x06010000 then return nil,'Tilemap outside BG VRAM' end
 local raw=bytes(map,w*h*2);local pal=bytes(0x05000000,512);local tileSize=math.min(32768,0x06010000-tile)
 local tiles=bytes(tile,tileSize);if not raw or not pal or not tiles then return nil,'Graphics memory unavailable' end
 tiles=tiles..string.rep('\0',32768-#tiles)
 local rows={}
 for y=0,h-1 do local row={};for x=0,w-1 do local block=math.floor(y/32)*(w/32)+math.floor(x/32);local pos=block*2048+((y%32)*32+x%32)*2+1;row[#row+1]=raw:sub(pos,pos+1) end;rows[#rows+1]=table.concat(row) end
 local im,msg=draw{width=w*8,height=h*8,scale=2,palette=pal,opaque=true,layers={{tiles=tiles,map=table.concat(rows),stride=w,opaque=true}}}
 return im,msg or ('BG'..i..' | '..(w*8)..' x '..(h*8)..' px loaded tilemap (not full level)')
end
-- Show a single hardware sprite piece using the original OBJ tile data and palette.
local shapes={{{8,8},{16,16},{32,32},{64,64}},{{16,8},{32,8},{32,16},{64,32}},{{8,16},{8,32},{16,32},{32,64}}}
function M.objectSpec(i)
 if not mem.read or not gfx or not gfx.tilemap then return nil,'Requires GBADuo gfx.tilemap and mem.read' end
 if i<0 or i>127 then return nil,'Invalid object' end
 local dc=read16(0x04000000);local a=read16(0x07000000+8*i);local b=read16(0x07000002+8*i);local c=read16(0x07000004+8*i)
 if not dc or not a or not b or not c or bits(dc,12,1)==0 then return nil,'OBJ registers unavailable or disabled' end
 if bits(dc,0,3)>2 or bits(a,8,1)==1 or bits(a,9,1)==1 or bits(a,13,1)==1 or bits(a,10,2)==2 or bits(a,14,2)==3 then return nil,'Object disabled or unsupported (affine / 8bpp / bitmap)' end
 local dim=shapes[bits(a,14,2)+1][bits(b,14,2)+1];local w,h=dim[1]/8,dim[2]/8
 local tiles=bytes(0x06010000,32768);local pal=bytes(0x05000200,512);if not tiles or not pal then return nil,'OBJ data unavailable' end
 local flipX=bits(b,12,1)==1;local flipY=bits(b,13,1)==1;local stride=bits(dc,6,1)==1 and w or 32;local base=bits(c,0,10);local bank=bits(c,12,4);local map={}
 for y=0,h-1 do for x=0,w-1 do local sx=flipX and w-1-x or x;local sy=flipY and h-1-y or y;local entry=(base+sy*stride+sx)%1024+bank*4096+(flipX and 1024 or 0)+(flipY and 2048 or 0);map[#map+1]=le(entry) end end
 return {width=w*8,height=h*8,scale=1,palette=pal,opaque=false,layers={{tiles=tiles,map=table.concat(map),stride=w,opaque=false}}},'OAM '..i..' | '..dim[1]..' x '..dim[2]..' px original sprite piece'
end
function M.renderSpec(spec) return draw(spec) end
function M.object(i) local spec,note=M.objectSpec(i);if not spec then return nil,note end;local im,msg=draw(spec);return im,msg or note end
-- Render only the tile-aligned 240x160 camera window. The full hardware ring
-- includes offscreen/stale tiles and is not a world map. Scroll registers may
-- be write-only in some emulator APIs; the viewport must be checked on device.
local function viewportSpec(i,trim)
 if not mem.read or not gfx or not gfx.tilemap then return nil,'Native graphics unavailable' end
 local dc=read16(0x04000000);local cnt=read16(0x04000008+2*i)
 if not dc or not cnt or bits(dc,8+i,1)==0 or not (bits(dc,0,3)==0 or bits(dc,0,3)==1 and i<2) or bits(cnt,7,1)==1 then return nil,'No supported local terrain layer' end
 local sx=read16(0x04000010+4*i);local sy=read16(0x04000012+4*i)
 if not sx or not sy or sx>511 or sy>511 then return nil,'Camera scroll registers unavailable' end
 local size=bits(cnt,14,2);local w=32*(1+size%2);local h=32*(1+math.floor(size/2))
 local map=0x06000000+bits(cnt,8,5)*0x800;local tile=0x06000000+bits(cnt,2,2)*0x4000
 if map+w*h*2>0x06010000 then return nil,'Tilemap outside BG VRAM' end
 local raw=bytes(map,w*h*2);local pal=bytes(0x05000000,512);local tileSize=math.min(32768,0x06010000-tile)
 local tiles=bytes(tile,tileSize);if not raw or not pal or not tiles then return nil,'Graphics memory unavailable' end
 tiles=tiles..string.rep('\0',32768-#tiles)
 local tx,ty=math.floor(sx/8),math.floor(sy/8);local out={}
 local top=trim and 12 or 0;local height=trim and 4 or 20
 for y=top,top+height-1 do for x=0,29 do
  local mx,my=(tx+x)%w,(ty+y)%h;local block=math.floor(my/32)*(w/32)+math.floor(mx/32);local pos=block*2048+((my%32)*32+mx%32)*2+1;out[#out+1]=raw:sub(pos,pos+1)
 end end
 -- Header art should not expose unused palette-zero colors either.
 return {width=240,height=height*8,scale=1,palette=pal,opaque=not trim,layers={{tiles=tiles,map=table.concat(out),stride=30,opaque=not trim}}},'Local BG0 terrain | tile-aligned camera crop (experimental)'
end
function M.viewport(i) local spec,note=viewportSpec(i,false);if not spec then return nil,note end;local im,msg=draw(spec);return im,msg or note end
function M.trim(i) local spec,note=viewportSpec(i,true);if not spec then return nil,note end;return draw(spec) end
return M
