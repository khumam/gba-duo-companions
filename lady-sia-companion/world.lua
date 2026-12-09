-- ALDE rev 0: read-only world and original sprite decoder, reverse engineered from supplied ROM.
local M={}
local function bits(n,s,c)return math.floor(n/2^s)%2^c end
local function read(fn,a) if not fn then return nil end;local ok,v=pcall(fn,a);if ok and type(v)=='number' and v>=0 then return v end end
local function u8(a)return read(mem.u8,a)end
local function u16(a) if a%2==0 then return read(mem.u16,a) end;local l,h=u8(a),u8(a+1);if l and h then return l+256*h end end
local function u32(a)local l,h=u16(a),u16(a+2);if l and h then return l+h*65536 end end
local function signed(n,b) return n>=2^(b-1) and n-2^b or n end
local function rom(a)return a and a>=0x08000000 and a<0x08400000 end
local function ram(a)return a and ((a>=0x02000000 and a<0x02040000) or (a>=0x03000000 and a<0x03008000)) end
local function bytes(a,n)if not mem.read or n<1 or n>131072 then return nil end;local ok,v=pcall(mem.read,a,n);if ok and type(v)=='string' and #v==n then return v end end
local function le(v)return string.char(v%256,math.floor(v/256)%256)end
local function word(s,i)local a,b=s:byte(i,i+1);if b then return a+b*256 end end
local function draw(s)if not gfx or not gfx.tilemap then return nil end;local ok,v=pcall(gfx.tilemap,s);if ok and type(v)=='string' and v:sub(1,4)=='gfx:' then return v end end
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function round(v)return math.floor(v+0.5)end
-- 0.8.2: per-update work allowance. The app stops update() past 1,000,000 instructions or 25 ms and then shows
-- nothing for that update, so every decoder here asks for its estimated cost first and waits for a later update
-- when the allowance is spent. main.lua sets the allowance at the start of each update (M.tick).
local work=0
function M.tick(units) work=units end
function M.left() return work end
local function spend(n) if n>work then return false end;work=work-n;return true end
M.spend=spend
-- Sprite-specific RLE: decoded length, escape byte, literals and repeat commands.
local function decompress(a,maxn)
 if not rom(a) then return nil end
 local n,mark=u32(a),u8(a+4);if not n or n<1 or n>(maxn or 32768) or not mark then return nil end
 local mod=2^(8-mark%8);local base=math.floor(mark/mod);local s=bytes(a+5,math.min(n*2+16,65536,0x08400000-a-5));if not s then return nil end
 local out,i,len={},1,0
 while len<n do local b=s:byte(i);if not b then return nil end;i=i+1
  if math.floor(b/mod)==base then local v=s:byte(i);if not v then return nil end;i=i+1;local count=b%mod+1;if len+count>n then return nil end;out[#out+1]=string.rep(string.char(v),count);len=len+count
  else out[#out+1]=string.char(b);len=len+1 end
 end
 return table.concat(out)
end
M.decompress=decompress
-- Frames bigger than any of Sia's (the ROM's largest sprite frame is 10,304 px) are refused for good; others wait
-- for an update with enough allowance. A refused or broken frame is remembered (false) and never retried.
local FRAME_MAX_PX,FRAME_MAX_BYTES=12288,8192
local COST_PX,COST_BYTE=15,10          -- measured instructions per frame pixel / per decoded byte (see STYLE-NOTES)
local CH={};for i=0,255 do CH[i]=string.char(i) end
local frameCache,cacheN={},0
local function decodeFrame(f)
 if not rom(f) then return nil end
 local hit=frameCache[f];if hit~=nil then return hit or nil end
 local data,geom,n=u32(f),u32(f+4),u16(f+18)
 if not data or not geom then return nil end
 if not rom(data) or not rom(geom) or not n or n<1 or n>32 then frameCache[f]=false;return nil end
 local gs=bytes(geom,12*n);local dn=u32(data);if not gs or not dn then return nil end
 local pieces,offset,px={},0,0;local x0,y0,x1,y1=999,999,-999,-999
 for i=0,n-1 do local g=12*i+1;local x,y,w,h,sz=word(gs,g),word(gs,g+2),gs:byte(g+4),gs:byte(g+5),word(gs,g+6)
  if not x or not y or not w or not h or not sz or w<8 or h<8 or w>64 or h>64 or w%8~=0 or h%8~=0 or sz~=w*h//2 then frameCache[f]=false;return nil end
  x,y=signed(x,16),signed(y,16);if math.abs(x)>256 or math.abs(y)>256 then frameCache[f]=false;return nil end
  pieces[#pieces+1]={x=x,y=y,w=w,h=h,offset=offset};offset=offset+sz;px=px+w*h;x0=math.min(x0,x);y0=math.min(y0,y);x1=math.max(x1,x+w);y1=math.max(y1,y+h)
 end
 local w,h=math.ceil((x1-x0)/8)*8,math.ceil((y1-y0)/8)*8
 if px>FRAME_MAX_PX or dn<offset or dn>FRAME_MAX_BYTES or w>256 or h>256 then frameCache[f]=false;return nil end
 if not spend(px*COST_PX+dn*COST_BYTE+w*h*COST_PX//2) then return nil end   -- not this update
 local raw=decompress(data,FRAME_MAX_BYTES);if not raw or offset>#raw then frameCache[f]=false;return nil end
 local pix={}
 for i=#pieces,1,-1 do local p=pieces[i];local tw=p.w//8
  for y=0,p.h-1 do
   local at=(p.y-y0+y)*w+p.x-x0;local src=p.offset+(y//8)*tw*32+(y%8)*4+1
   for x=0,p.w-1,2 do local b=raw:byte(src+(x//8)*32+(x%8)//2)
    local lo,hi=b&15,b>>4;if lo~=0 then pix[at+x]=lo end;if hi~=0 then pix[at+x+1]=hi end
   end
  end
 end
 local tiles={};for ty=0,h//8-1 do for tx=0,w//8-1 do for y=0,7 do local at=(ty*8+y)*w+tx*8;for x=0,6,2 do tiles[#tiles+1]=CH[(pix[at+x] or 0)+16*(pix[at+x+1] or 0)] end end end end
 local v={tiles=table.concat(tiles),w=w,h=h,x=x0,y=y0};if cacheN>384 then frameCache={};cacheN=0 end;frameCache[f]=v;cacheN=cacheN+1;return v
end
M.decodeFrame=decodeFrame
local function paletteBank(desc)
 local i=u16(desc+10);local t=u32(0x03006C60);if not i or i>1024 or not (rom(t) or ram(t)) then return nil end
 local b=u8(t+math.floor(i/2));if b then return bits(b,4*(i%2),4) end
end
-- Flip the actual 4bpp pixels. Do not rely on the native UI image renderer
-- applying tile-map flip attributes consistently for an actor's sprite.
local function mirroredTiles(s,fx,fy)
 if not fx and not fy then return s.tiles end
 local out={};local w,h=s.w/8,s.h/8
 for y=0,h-1 do for x=0,w-1 do
  local sx=fx and w-1-x or x;local sy=fy and h-1-y or y
  local at=(sy*w+sx)*32
  for row=0,7 do for col=0,3 do
   local b=s.tiles:byte(at+(fy and 7-row or row)*4+(fx and 3-col or col)+1)
   out[#out+1]=string.char(fx and (b%16)*16+math.floor(b/16) or b)
  end end
 end end
 return table.concat(out)
end
M.mirroredTiles=mirroredTiles
local rendered,renderN={},0
local function renderFrame(f,desc,pal,fx,fy)
 local s=decodeFrame(f);local bank=paletteBank(desc);if not s or bank==nil or not pal then return nil end
 local key=table.concat({f,bank,fx and 1 or 0,fy and 1 or 0},':')..pal:sub(bank*32+1,bank*32+32)
 -- 0.9.1: keep the drawing and ask the app again each time (it drops its oldest pictures, on screen or not)
 local cached=rendered[key]
 if cached then cached.image=draw(cached.spec);return cached.image and cached or nil end
 local w,h=s.w/8,s.h/8;local map={}
 for y=0,h-1 do for x=0,w-1 do map[#map+1]=le(y*w+x+4096*bank) end end
 local spec={width=s.w,height=s.h,scale=1,palette=pal,opaque=false,layers={{tiles=mirroredTiles(s,fx,fy),map=table.concat(map),stride=w,opaque=false}}}
 local im=draw(spec);if not im then return nil end
 local v={image=im,spec=spec,w=s.w,h=s.h,x=fx and -s.x-s.w or s.x,y=fy and -s.y-s.h or s.y};if renderN>96 then rendered={};renderN=0 end;rendered[key]=v;renderN=renderN+1;return v
end
M.renderFrame=renderFrame
local function frameAt(anim,i)
 if not rom(anim) then return nil end;local list,n=u32(anim),u8(anim+4);if not rom(list) or not n or n<1 or i>=n then return nil end
 local entry=list+i*20;local f=u32(entry);if rom(f) then return f,u8(entry+16) or 0 end
end
local descriptors={Health=0x0805DF88,Magic=0x0805D798,Diamond=0x0805DD20,Prisoner=0x0805DCC4,Lives=0x0805D454,Sasquatch=0x0805BD68,Griffin=0x0805D3F8}
function M.icons()
 local pal=bytes(0x05000200,512);if not pal then return {} end;local out={}
 for k,d in pairs(descriptors) do if k~='Sasquatch' and k~='Griffin' then local f=frameAt(u32(d),0);local s=renderFrame(f,d,pal,false,false);if s then out[k]=s.image end end end
 return out
end
local layer=0x03006B10
-- 0.9: the 64 actor slots (0x03002FC0, 0x78 bytes each) can be read in one go (blk) instead of field by field
local ACT0,ACTN,ACTW=0x03002FC0,64,0x78
local function actor(a,player,blk)
 if not ram(a) then return nil end
 local d,anim,lay,x,y,fl,i,st,cbs
 local o=blk and a-ACT0
 if o and o>=0 and o+ACTW<=#blk then
  d,anim=string.unpack('<I4I4',blk,o+1);lay=string.unpack('<I4',blk,o+0x1d)
  x,y=string.unpack('<i4i4',blk,o+0x49);fl=string.unpack('<I2',blk,o+0x59);i=blk:byte(o+0x6b)
  st=string.unpack('<I4',blk,o+0x29);cbs={string.unpack('<I4I4I4I4I4I4',blk,o+0x21)}
  if not rom(d) or not rom(anim) then return nil end
  if not player and lay~=layer then return nil end
  x,y=x/256,y/256
 else
  d=u32(a);if not rom(d) then return nil end
  anim=u32(a+4);if not rom(anim) then return nil end
  if not player and u32(a+0x1c)~=layer then return nil end
  x,y,fl,i=u32(a+0x48),u32(a+0x4c),u16(a+0x58),u8(a+0x6a)
  if not x or not y or not fl or not i then return nil end
  x,y=signed(x,32)/256,signed(y,32)/256;st=u32(a+0x28)
  if not player then cbs={};for off=0x20,0x34,4 do cbs[#cbs+1]=u32(a+off) end end
 end
 if math.abs(x)>32768 or math.abs(y)>32768 then return nil end
 if bits(fl,4,1)==1 and not player then return nil end
 local f,af=frameAt(anim,i);af=af or 0
 local role=player and 'Sia' or 'Actor'
 if not player and cbs then for _,cb in ipairs(cbs) do if cb==0x08009B5D then role='Diamond' elseif cb==0x08009BA5 then role='Prisoner' end end end
 return {addr=a,desc=d,x=x,y=y,frame=f,fx=bits(fl,2,1)~=bits(af,0,1),fy=bits(fl,3,1)~=bits(af,1,1),role=role,player=player,
  type=u16(d+10),state=st}
end
function M.player()return actor(u32(0x030009A0),true)end
M.actor=actor
function M.portrait()local a=M.player();if not a then return nil end;local s=renderFrame(a.frame,a.desc,bytes(0x05000200,512),a.fx,a.fy);return s and s.image end
-- ROM routines 08027650..080276CA and 0802944E..08029476:
-- each run begins with a 16-bit count; bit 15 means literal tile words follow.
-- clear bit 15 means an empty run with NO payload. A null row pointer is empty.
local function decodeRow(ptr,w,blank,limit)
 local r={};if ptr==0 then for i=1,w do r[i]=blank end;return r end
 if not ram(ptr) or ptr%2~=0 then return nil end
 local endram=ptr>=0x03000000 and 0x03008000 or 0x02040000
 local stop=math.min(endram,limit or endram,ptr+4*w)
 local pos=ptr
 while #r<w do
  if pos+2>stop then return nil end
  local head=u16(pos);if head==nil then return nil end;pos=pos+2
  local n=head%32768
  if n==0 or n>w-#r then return nil end
  if head>=32768 then
   if pos+2*n>stop then return nil end
   local raw=bytes(pos,n*2);if not raw then return nil end
   for j=0,n-1 do r[#r+1]=word(raw,j*2+1) end
   pos=pos+2*n
  else for j=1,n do r[#r+1]=blank end end
 end
 return r
end
M.decodeRow=decodeRow
-- Separate, bounded scenery pass. Never pass multiple layers to gfx.tilemap.
-- The world descriptor's +18/+1c are actual current scroll (0802963C).
-- Read row pointers in one bulk operation rather than rescanning them for
-- each visible row. Cap all optional work; never replace the primary map.
local sceneryCache={}
local function inRam(a,n)
 return ram(a) and n>=0 and ((a<0x02040000 and a+n<=0x02040000) or (a>=0x03000000 and a+n<=0x03008000))
end
local function long(s,i)local l,h=word(s,i),word(s,i+2);if l and h then return l+65536*h end end
local function scenery(primaryBG,primaryCnt,ox,oy,nx,ny,pal,scene)
 local dc,n=u16(0x04000000),u16(0x03006C94)
 if not dc or bits(dc,0,3)~=0 or not n or n<2 or n>4 then return nil end
 local mainX,mainY=u32(layer+0x18),u32(layer+0x1c)
 if not mainX or not mainY then return nil end
 local choice
 for i=1,n-1 do
  local a=layer+i*0x54;local hw=0x030069B0+i*0x38
  local hdr,rows,addr,bgreg=u32(a),u32(a+8),u32(hw+4),u32(hw+8)
  if rom(hdr) and ram(rows) and bgreg and bgreg>=0x04000008 and bgreg<=0x0400000E and bgreg%2==0 and addr and addr>=0x06000000 and addr<=0x0600C000 and addr%0x4000==0 then
   local bg=(bgreg-0x04000008)/2;local cnt=u16(bgreg)
   if cnt and bg~=primaryBG and bits(dc,8+bg,1)==1 and bits(cnt,7,1)==0 then
    local pri=bits(cnt,0,2)*4+bg;local primaryPri=bits(primaryCnt,0,2)*4+primaryBG
    if pri>primaryPri and (not choice or pri<choice.pri) then choice={a=a,hdr=hdr,rows=rows,addr=addr,bg=bg,pri=pri,cnt=cnt} end
   end
  end
 end
 if not choice then return nil end
 local a,hdr,rows,addr=choice.a,choice.hdr,choice.rows,choice.addr
 local w,h,count=u16(hdr+0x10),u16(hdr+0x12),u16(hdr+0x14);local base,flags=u16(a+0x3a),u16(a+0x38)
 -- Deliberate limit on optional scenery work; primary map supports larger levels.
 if not w or not h or not count or not base or not flags or w<1 or h<1 or w>512 or h>512 or count<1 or base+count>1024 or not inRam(rows,(h+1)*4) then return nil end
 local sx,sy=u32(a+0x18),u32(a+0x1c);if not sx or not sy then return nil end
 local x0=ox+math.floor(signed(sx,32)/2048)-math.floor(signed(mainX,32)/2048)
 local y0=oy+math.floor(signed(sy,32)/2048)-math.floor(signed(mainY,32)/2048)
 local wrapX,wrapY=bits(flags,0,1)==1,bits(flags,1,1)==1
 local key=table.concat({scene,hdr,rows,addr,base,choice.cnt,x0,y0,nx,ny,flags},':')
 local ptrs=bytes(rows,(h+1)*4);if not ptrs then return nil end
 local limits={};local nextptr
 for y=h,0,-1 do local ptr=long(ptrs,y*4+1);limits[y]=nextptr;if ptr and ptr~=0 then nextptr=ptr end end
 local cache,entries={},{};local blank=count-1;local budget=32768
 for y=y0,y0+ny-1 do
  local yy=wrapY and y%h or y;local row
  if yy>=0 and yy<h then
   row=cache[yy]
   if not row then
    local ptr=long(ptrs,yy*4+1);if ptr==nil then return nil end
    if ptr==0 then row={} else
     local stop=limits[yy];if not stop or stop<=ptr or stop-ptr>4*w or not inRam(ptr,stop-ptr) then return nil end
     budget=budget-(stop-ptr);if budget<0 then return nil end
     local raw=bytes(ptr,stop-ptr);if not raw then return nil end
     row={};local pos=1
     while #row<w do
      local head=word(raw,pos);if not head then return nil end;pos=pos+2;local run=head%32768
      if run<1 or run>w-#row then return nil end
      if head>=32768 then
       if pos+2*run-1>#raw then return nil end
       for j=1,run do row[#row+1]=word(raw,pos);pos=pos+2 end
      else for j=1,run do row[#row+1]=blank end end
     end
    end
    cache[yy]=row
   end
  end
  for x=x0,x0+nx-1 do
   local xx=wrapX and x%w or x;local v=row and row[xx+1] or blank
   if v%1024>=count or v%1024+base>=1024 then return nil end
   entries[#entries+1]=le((v+base)%65536)
  end
 end
 local entryBytes=table.concat(entries)
 local tileSize=math.min(32768,0x06010000-addr);local tiles=bytes(addr,tileSize);if not tiles then return nil end
 tiles=tiles..string.rep('\0',32768-#tiles)
 if sceneryCache.key==key and sceneryCache.tiles==tiles and sceneryCache.entries==entryBytes and sceneryCache.pal==pal then return sceneryCache.image end
 local image=draw{width=nx*8,height=ny*8,scale=1,palette=pal,opaque=false,layers={{tiles=tiles,map=entryBytes,stride=nx,opaque=false}}}
 if image then sceneryCache={key=key,tiles=tiles,entries=entryBytes,pal=pal,image=image} end
 return image
end
-- Optional work is isolated from the primary map. A failure is throttled
-- until the next scene or several map updates, so it cannot repeatedly stall.
local sceneryRetry=0;local sceneryScene
local function safeScenery(...)
 local scene=select(8,...)
 if scene~=sceneryScene then sceneryScene=scene;sceneryRetry=0;sceneryCache={} end
 if sceneryRetry>0 then sceneryRetry=sceneryRetry-1;return nil end
 local ok,image=pcall(scenery,...)
 if not ok or not image then sceneryRetry=7;return nil end
 return image
end

-- v0.8 map: the level's own art. The game keeps every row of the current level in RAM (layer records at
-- 0x03006B10, 0x54 bytes each: +0 header (ROM; +0x10 width, +0x12 height, +0x14 tile count), +8 row pointers,
-- +0x18/+0x1c scroll in 1/256 px, +0x3a tile base) and the level's tiles in VRAM (hardware records at
-- 0x030069B0 + 0x38 n: +4 tile address, +8 BG register).
-- 0.8.1: only the main layer is drawn, as ONE layer in one gfx.tilemap call (several layers misbehave on devices).
-- 0.8.2: levels go up to 960 x 40 and 750 x 120 tiles (the Castle is 150 x 40), so the level is read a few rows per
-- update, within the work allowance, and re-read the same way afterwards (broken blocks); the whole-level view
-- takes every k-th tile when the level is wider than the app's 256-cell map stride or very large.
-- Follow (2x, 1x around Sia) and Explore (the whole level, pinch and drag): see M.map and M.explore below.
local VIEW_W,VIEW_H=480,264       -- the viewport (dp)
local COST_CELL=34                -- measured instructions per decoded cell (see STYLE-NOTES)
local FIRST_CELLS,REFRESH_CELLS=5000,1200   -- cells read per map update: while reading a new level / afterwards
local grid=nil                    -- {key,w,h,base,blank,row={},col={},next,complete,version,read}
local effCache,atlasReset={},nil
-- 0.9: what Sia collides with. The game's own test (0802964C): a tile's collision id is byte [layer +0x0C][tile];
-- ids 4 and up have an 8 x 8 mask at [0x03001E24] + 8 id (a row a byte, bit 0x80 = left pixel); ids 0-3 are passable.
-- Each cell keeps two bytes: the id (0 for the empty tile) and flags (1 a tile is there, 2 flipped across, 4 flipped up)
local function colCell(g,raw)
 local idx=raw%1024
 if idx==g.blank then return '\0\0' end
 local cid=g.colIds and g.colIds:byte(idx+1) or 0
 return string.char(cid,1+((raw>>10)&1)*2+((raw>>11)&1)*4)
end
-- effective mask of a cell after its flips: 8 row bytes (bit 0x80 = left pixel), or nil when nothing there is solid
local REV={};for i=0,255 do local r=0;for b=0,7 do if i&(1<<b)~=0 then r=r|(0x80>>b) end end;REV[i]=r end
local function effMask(g,c)
 local hit=effCache[c];if hit~=nil then return hit or nil end
 local cid,fl=c:byte(1),c:byte(2)
 local v=false
 if cid and cid>=4 and g.masks then
  local m=g.masks:sub(cid*8+1,cid*8+8)
  if #m==8 and m~=string.rep('\0',8) then
   v={};local lc,rc=0,0
   for py=0,7 do local b=m:byte((fl&4~=0) and 8-py or py+1);if fl&2~=0 then b=REV[b] end;v[py]=b
    lc=lc|(((b>>7)&1)<<(7-py));rc=rc|((b&1)<<(7-py)) end
   v.lcol,v.rcol=lc,rc
  end
 end
 effCache[c]=v;return v or nil
end
local function gridStep(maxCells)
 local hdr,rows=u32(layer),u32(layer+8)
 if not rom(hdr) or not ram(rows) then return nil,'Waiting for level data' end
 local w,h,count=u16(hdr+0x10),u16(hdr+0x12),u16(hdr+0x14);local base=u16(layer+0x3a)
 if not w or not h or not count or not base or w<1 or h<1 or w>1024 or h>512 or count<1 or count>1024 then return nil,'Level header not valid' end
 local key=table.concat({hdr,rows,base},':')
 if not grid or grid.key~=key then
  effCache={};atlasReset()
  grid={key=key,w=w,h=h,base=base,blank=count-1,row={},st={},rowVer={},next=0,complete=false,version=0,read=0,
   blankRow=string.rep(le((count-1+base)%65536),w),col={},emptyRow=string.rep('\0\0',w),emptySt=string.rep('\0',w),
   colIds=bytes(u32(layer+0x0c) or 0,count),masks=bytes(u32(0x03001E24) or 0,2048)}
 end
 local g=grid
 local nrows=math.min(h,maxCells//w,work//(w*COST_CELL))
 if nrows<1 then return g end
 local ptrs=bytes(rows,h*4);if not ptrs then return g end
 local blank,LE,CL,ST=g.blank,{},{},{}
 for _=1,nrows do
  local y=g.next;local ptr=long(ptrs,y*4+1);local s,so,sst=g.blankRow,g.emptyRow,g.emptySt
  if ptr and ptr~=0 then
   local stop
   for j=y+1,h-1 do local q=long(ptrs,j*4+1);if q and q~=0 then stop=q;break end end
   if not stop or stop<=ptr or stop-ptr>4*w+4 then stop=math.min(ptr+4*w+4,ptr>=0x03000000 and 0x03008000 or 0x02040000) end
   local r=decodeRow(ptr,w,blank,stop)
   if r then
    local cells,cols,sts={},{},{}
    for x=1,w do local raw=r[x];local v=(raw+base)%65536;local c=LE[v];if not c then c=le(v);LE[v]=c end;cells[x]=c
     local k=CL[raw];if not k then k=colCell(g,raw);CL[raw]=k;ST[raw]=k=='\0\0' and '\0' or (effMask(g,k) and '\2' or '\1') end
     cols[x]=k;sts[x]=ST[raw] end
    s,so,sst=table.concat(cells),table.concat(cols),table.concat(sts)
   end
  end
  if g.row[y]~=s or g.col[y]~=so then g.row[y]=s;g.col[y]=so;g.st[y]=sst;g.version=g.version+1;g.rowVer[y]=g.version end
  g.next=(y+1)%h;g.read=g.read+1;if g.next==0 then g.complete=true end
 end
 work=work-nrows*w*COST_CELL
 return g
end
-- 0.9 pixel map, in the manner of the Metroid and Castlevania packs, drawn from what Sia collides with: every solid
-- pixel of the level in royal blue, a pale gold line on every surface she can stand on and a light blue outline on
-- walls and undersides; the level's passable scenery dim behind it, night navy where there is nothing.
local function rgb(r,g,b) local v=math.floor(r*31/255+0.5)+32*math.floor(g*31/255+0.5)+1024*math.floor(b*31/255+0.5);return string.char(v%256,v//256) end
-- 0 unused, 1 night (nothing there), 2 scenery, 3 scenery dot, 4 solid, 5 solid dot, 6 side outline, 7 floor line
local PIX_PAL=table.concat({rgb(0,0,0),rgb(12,16,40),rgb(30,38,84),rgb(40,50,104),rgb(42,72,192),rgb(56,92,214),rgb(150,180,255),rgb(248,226,140)})..string.rep('\0',32-16)
-- the tile atlas of the pixel map: 0 empty, 1 scenery (a tile Sia passes through), 2-17 a whole solid cell with its
-- open sides (overview), then a tile for each solid cell drawn pixel by pixel with its outline, built as they come
local atlas
function atlasReset()
 local t={}
 local function tilePix(fn) for y=0,7 do for x=0,7,2 do t[#t+1]=string.char(fn(x,y)+16*fn(x+1,y)) end end end
 tilePix(function(x,y) return (x==0 and y==0) and 2 or 1 end)
 tilePix(function(x,y) return ((x+y)%4==0) and 3 or 2 end)
 for m=0,15 do
  local top,right,bottom,left=m&1~=0,m&2~=0,m&4~=0,m&8~=0
  tilePix(function(x,y)
   if top and y==0 then return 7 end
   if (bottom and y==7) or (left and x==0) or (right and x==7) then return 6 end
   return 4 end)
 end
 atlas={tiles={table.concat(t)},n=18,index={},gen=(atlas and atlas.gen or 0)+1}
end
atlasReset()
-- one solid cell, outlined: whole rows at a time with bit masks (bit 0x80 = left pixel)
local NIB={}
local function pixTile(key,R,A,B,Lc,Rc)
 local i=atlas.index[key];if i then return i end
 if atlas.n>=1024 then return nil,'full' end
 if not spend(700) then return nil,'work' end
 local t={}
 for py=0,7 do
  local row=R[py]
  local above=py==0 and A or R[py-1]
  local below=py==7 and B or R[py+1]
  local lft=(row>>1)|(((Lc>>(7-py))&1)<<7)            -- each pixel's left neighbour, in the pixel's own bit
  local rgt=((row<<1)&0xFF)|((Rc>>(7-py))&1)
  local surf=row&~above&0xFF
  local edge=row&~(lft&rgt&below)&~surf&0xFF
  for px=0,7,2 do
   local function c(x) local bit=0x80>>x
    if row&bit==0 then return 2 elseif surf&bit~=0 then return 7 elseif edge&bit~=0 then return 6 end
    return ((x+py)%6==0) and 5 or 4 end
   t[#t+1]=string.char(c(px)+16*c(px+1))
  end
 end
 i=atlas.n;atlas.n=i+1;atlas.tiles[#atlas.tiles+1]=table.concat(t);atlas.index[key]=i;atlas.str=nil
 return i
end
local function atlasString()
 if not atlas.str then local s=table.concat(atlas.tiles);atlas.str=s..string.rep('\0',32768-#s) end
 return atlas.str
end
local CELL={};for i=0,1023 do CELL[i]=string.char(i%256,i//256) end
local NONE='\0\0'
local pixCache={}
local function cellAt(g,x,y)
 if x<0 or y<0 or x>=g.w or y>=g.h then return NONE end
 return g.col[y]:sub(2*x+1,2*x+2)
end
-- one row of the pixel map (cells x0..x0+n-1 of row y). strict: give up (nil) when a tile can't be built within this
-- update's allowance, instead of putting a plain block in its place
local function pixRow(g,x0,y,n,strict)
 local st,col=g.st[y],g.col[y];local out={}
 for x=x0,x0+n-1 do local v=st:byte(x+1)
  if v~=2 then out[#out+1]=CELL[v]
  else
   local c=col:sub(2*x+1,2*x+2);local R=effMask(g,c)
   local up,dn,lf,rt=effMask(g,cellAt(g,x,y-1)),effMask(g,cellAt(g,x,y+1)),effMask(g,cellAt(g,x-1,y)),effMask(g,cellAt(g,x+1,y))
   local A,B=up and up[7] or 0,dn and dn[0] or 0
   local Lc,Rc=lf and lf.rcol or 0,rt and rt.lcol or 0
   local ti,why=pixTile(c..string.char(A,B,Lc,Rc),R,A,B,Lc,Rc)
   if not ti and strict and why=='work' then return nil end
   out[#out+1]=CELL[ti or (2+(up and 0 or 1)+(rt and 0 or 2)+(dn and 0 or 4)+(lf and 0 or 8))]
  end
 end
 return table.concat(out)
end
-- the window around Sia: about 12 instructions an empty or scenery cell, more for a solid one
local function pixWindow(g,cx0,cy0,ncx,ncy)
 local key=table.concat({g.key,g.version,cx0,cy0,ncx,ncy,atlas.gen,atlas.n},':')
 if pixCache.key==key then return pixCache.map end
 if not spend(ncx*ncy*12) then return pixCache.shape==ncx..'x'..ncy and pixCache.map or nil end
 local out={}
 for j=0,ncy-1 do out[#out+1]=pixRow(g,cx0,cy0+j,ncx,false) end
 pixCache={key=key,map=table.concat(out),shape=ncx..'x'..ncy}
 return pixCache.map
end

-- 0.9: what each object is, from the ROM (see STYLE-NOTES "Who is an enemy"). Descriptor addresses (actor +0):
-- creatures that fight Sia; things that hurt her but aren't creatures (falling rocks, spikes, rolling wheels...)
local ENEMY_DESC={
 0x0806058C,0x080610B0,0x080619D8,0x08062E28,0x0806394C,0x08069C14,0x0806C0E4,0x0806CF20,
 0x0806FE50,0x080706EC,0x080708B8,0x08070A74,0x08074058,0x08076B20,0x080782E8,0x08078E58,
 0x080805AC,0x08084494,0x080851E4,0x08089854,0x0808B244}
local HAZARD_DESC={
 0x0805F35C,0x0805F3D0,0x0805F42C,0x0805F488,0x080684E0,0x0806853C,0x08068C00,0x08071268,
 0x080735CC,0x08076234,0x080777B0,0x08077CF4,0x08078638,0x080789EC,0x08078A60,0x0807A5A8,
 0x0808181C,0x08085A4C,0x0808A3B4,0x0808E870,0x080981A0}
-- state functions (actor +0x28) that can take a heart from Sia: an object first seen in one of these and not in
-- the tables above (spawned by another object, e.g. a boss's minions) counts as an enemy from then on
local HURT_STATE={
 0x0800A6B5,0x0800A739,0x0800AAFD,0x0800AB55,0x0800ABD5,0x0800AEAD,0x0800B4D5,0x0800B539,
 0x0800B5B1,0x0800B69D,0x0800BC55,0x0800BE59,0x0800BEE9,0x0800C0E9,0x0800C19D,0x0800C2CD,
 0x0800C7CD,0x0800CA99,0x0800CC6D,0x0800CD05,0x0800D485,0x0800D6E1,0x0800D73D,0x0800D7CD,
 0x0800D835,0x0800E32D,0x0800E6E9,0x0800ECAD,0x0800EF3D,0x0800EFC1,0x0800F091,0x0800F351,
 0x0800F525,0x080107E5,0x08010A21,0x08010D0D,0x08010E81,0x08010F01,0x08011045,0x080110B1,
 0x08011101,0x080115DD,0x080117A5,0x080119F9,0x08011B65,0x08011D6D,0x08012495,0x080124F1,
 0x0801265D,0x080126E5,0x08013319,0x080134F9,0x080136A9,0x080137B1,0x08013C79,0x08014045,
 0x080140AD,0x08014A21,0x08014CC1,0x08014EF1,0x08014FB1,0x0801516D,0x08015261,0x08015BB9,
 0x080169DD,0x08016AB9,0x08017CFD,0x08017E59,0x08017F51,0x08017FF5,0x08018099,0x08018141,
 0x08018215,0x0801826D,0x0801828D,0x08018889,0x08018F39,0x08019265,0x08019685,0x080198E1,
 0x08019A1D,0x08019F71,0x0801A091,0x0801A171,0x0801A201,0x0801A33D,0x0801A3D1,0x0801A479,
 0x0801A559,0x0801AB29,0x0801AC15,0x0801AC5D,0x0801C629,0x0801C6ED,0x0801CC89,0x0801D9D9,
 0x0801DA6D,0x0801E08D,0x0801E1F5,0x0801E9FD,0x0801EA55,0x0801EB19,0x0801EB65,0x0801EE9D,
 0x0801F885,0x0801FBF5,0x0802024D,0x08020785,0x08020B11,0x08020BA5,0x08021659,0x080217A9,
 0x080220D5,0x0802214D}
local function set(list) local t={};for _,v in ipairs(list) do t[v]=true end;return t end
ENEMY_DESC,HAZARD_DESC,HURT_STATE=set(ENEMY_DESC),set(HAZARD_DESC),set(HURT_STATE)
local PICKUP_TYPE={[11]='Pickup',[12]='Pickup',[13]='Pickup'}   -- hearts, magic, extra lives
local PRISONER_TYPE={[362]=true,[363]=true,[364]=true,[365]=true}
local learned={}
-- Sia, Enemy, Hazard, Gem, Prisoner, Pickup; nil for everything else (platforms, levers, doors, people to talk to,
-- invisible trigger zones), which the map leaves out
local function kindOf(a)
 if a.player then return 'Sia' end
 local d,st=a.desc,a.state
 if ENEMY_DESC[d] then return 'Enemy' end
 if HAZARD_DESC[d] then return 'Hazard' end
 if a.role=='Diamond' or a.type==14 or st==0x08009B5D then return 'Gem' end
 if a.role=='Prisoner' or PRISONER_TYPE[a.type] or st==0x08009BA5 then return 'Prisoner' end
 if PICKUP_TYPE[a.type] then return 'Pickup' end
 if learned[d] then return learned[d] end
 if st and HURT_STATE[st] then learned[d]='Enemy';return 'Enemy' end
 return nil
end
M.kindOf=kindOf

-- the objects on the map: real sprites over rings. place(wx,wy) gives the box position of a level point, ss is box
-- px per sprite px, ui the box px of one screen px (the explore box is shown zoomed, so its rings get thinner in it)
local function objects(p,place,ss,ui,x0,y0,spanW,spanH)
 local opal=bytes(0x05000200,512)
 local actors,slots,counts={},{},{Enemy=0,Gem=0,Prisoner=0,Hazard=0,Pickup=0}
 local function add(a,slot)
  if not a then return end
  local kind=kindOf(a);if not kind then return end
  local s=opal and a.frame and renderFrame(a.frame,a.desc,opal,a.fx,a.fy)
  local sx,sy,sw,sh
  if s then sx,sy,sw,sh=a.x+s.x,a.y+s.y,s.w,s.h else sx,sy,sw,sh=a.x-8,a.y-16,16,16 end
  if sx+sw<x0 or sy+sh<y0 or sx>=x0+spanW or sy>=y0+spanH then return end
  local ax,ay=place(a.x,a.y)
  local L,T=ax+(sx-a.x)*ss,ay+(sy-a.y)*ss;local W,H=sw*ss,sh*ss
  local pad=2*ui;local rw,rh=math.max(W+2*pad,10*ui),math.max(H+2*pad,10*ui)
  local v={role=kind,image=s and s.image or nil,x=L,y=T,w=W,h=H,ringX=L+W/2-rw/2,ringY=T+H/2-rh/2,ringW=rw,ringH=rh,ringB=2*ui}
  actors[#actors+1]=v;slots[slot]=v;if counts[kind] then counts[kind]=counts[kind]+1 end
 end
 local blk=bytes(ACT0,ACTN*ACTW)
 for i=0,63 do local a=ACT0+i*ACTW;if a~=p.addr then add(actor(a,false,blk),i+1) end end
 add(p,65)
 return actors,slots,counts
end
local function note(counts) return string.format('%d enemies · %d gems · %d prisoners in view',counts.Enemy,counts.Gem,counts.Prisoner) end
local function begin()
 local p=M.player();if not p then return nil,'Waiting for Sia' end
 local dc=u16(0x04000000)
 if not dc or bits(dc,0,3)~=0 then return nil,'The map shows while a level is on screen' end
 local reading=not (grid and grid.complete)
 local g,why=gridStep(reading and FIRST_CELLS or REFRESH_CELLS)
 if not g then return nil,why end
 -- the first picture waits for the next map update: never read and draw in one
 if reading or not g.complete then return nil,string.format('Reading the level... %d%%',math.min(99,math.floor(100*g.read/g.h))) end
 return p,g
end
local function camera(place,f)
 local mx,my=u32(layer+0x18),u32(layer+0x1c);if not mx or not my then return {show=false} end
 local cx,cy=place(signed(mx,32)/256,signed(my,32)/256)
 return {x=cx,y=cy,w=240*f,h=160*f,show=true}
end

-- Follow: zoom 1 is 2x around Sia, zoom 2 is 1x around Sia (the pixel map, pixel by pixel)
function M.map(zoom)
 local p,g=begin();if not p then return nil,g end
 local LW,LH=g.w*8,g.h*8
 local ww,wh,f
 if zoom==1 then ww,wh,f=VIEW_W//2,VIEW_H//2,2 else ww,wh,f=VIEW_W,VIEW_H,1 end
 ww=math.min(ww,LW)//8*8;wh=math.min(wh,LH)//8*8       -- whole tiles: the app wants multiples of 8
 local x0=clamp(math.floor((p.x-ww/2)/8)*8,0,math.max(0,(LW-ww)//8*8))
 local y0=clamp(math.floor((p.y-16-wh/2)/8)*8,0,math.max(0,(LH-wh)//8*8))
 local cx0,cy0,ncx,ncy=x0//8,y0//8,ww//8,wh//8
 if atlas.n>=1000 then atlasReset();pixCache={} end
 local map=pixWindow(g,cx0,cy0,ncx,ncy);if not map then return nil,'Drawing the level...' end
 -- ONE layer per gfx.tilemap call (several layers in one call misbehave on devices)
 local image=draw{width=ww,height=wh,scale=1,palette=PIX_PAL,opaque=true,layers={{tiles=atlasString(),map=map,stride=ncx,opaque=true}}}
 if not image then return nil,'Native map renderer unavailable' end
 local dw,dh=ww*f,wh*f;local left,top=(VIEW_W-dw)/2,(VIEW_H-dh)/2
 local function place(wx,wy) return left+(wx-x0)*f,top+(wy-y0)*f end
 local actors,slots,counts=objects(p,place,f,1,x0,y0,ww,wh)
 local cam=camera(place,f);cam.show=cam.show and zoom==2;cam.b=2
 return {image=image,actors=actors,slots=slots,player=p,levelW=LW,levelH=LH,zoom=zoom,
  imgLeft=left,imgTop=top,imgW=dw,imgH=dh,cam=cam,counts=counts},note(counts)
end

-- 0.9.1 Explore: the whole level in the app's zoomable box (pinch to zoom, drag to move). The level is cut into
-- pieces of at most 256 x 256 picture px, one gfx.tilemap call (one layer) each: pixel by pixel when the whole level
-- fits in ~1.2 Mpx, otherwise s level px a picture px (s = 2, 3...). A piece is built a few rows an update, drawn on
-- its own update, and asked for again in turn so the app keeps it. Objects are drawn at a readable size for the zoom
-- the box is at (UI key mapz, which the script sees once the fingers lift).
local EXP_PX,EXP_MAX=1200000,24
local ex={}
local function exploreLayout(g)
 local LW,LH=g.w*8,g.h*8
 local sc=1
 while sc<8 do
  local cells=32*sc;local n=math.ceil(g.w/cells)*math.ceil(g.h/cells)
  if (LW/sc)*(LH/sc)<=EXP_PX and n<=EXP_MAX then break end
  sc=sc+1
 end
 local cells=32*sc;local pieces={}
 for cy=0,g.h-1,cells do for cx=0,g.w-1,cells do
  pieces[#pieces+1]={cx=cx,cy=cy,nx=math.min(cells,g.w-cx),ny=math.min(cells,g.h-cy),built=-1,j=0,rows={}}
 end end
 return {key=g.key,sc=sc,pieces=pieces,turn=0,gen=atlas.gen}
end
local function pieceStale(g,pc)
 for y=pc.cy,pc.cy+pc.ny-1 do if (g.rowVer[y] or 0)>pc.built then return true end end
 return false
end
-- one row of a piece: pixel tiles when s is 1, whole-cell tiles otherwise (the picture is smaller than the level)
local function pieceRow(g,pc,sc,j)
 local y=pc.cy+j
 if sc==1 then return pixRow(g,pc.cx,y,pc.nx,true) end
 local up,st,dn=g.st[y-1],g.st[y],g.st[y+1];local out={}
 for i=0,pc.nx-1 do local x=pc.cx+i;local v=st:byte(x+1)
  if v==2 then
   out[#out+1]=CELL[2+((up and up:byte(x+1)==2) and 0 or 1)+((st:byte(x+2)==2) and 0 or 2)+((dn and dn:byte(x+1)==2) and 0 or 4)+((x>0 and st:byte(x)==2) and 0 or 8)]
  else out[#out+1]=CELL[v] end
 end
 return table.concat(out)
end
local function pieceSpec(pc,sc)
 return {width=pc.nx*8,height=pc.ny*8,scale=sc,palette=PIX_PAL,opaque=true,layers={{tiles=pc.tiles,map=pc.map,stride=pc.nx,opaque=true}}}
end
function M.explore(z)
 local p,g=begin();if not p then return nil,g end
 if ex.key~=g.key then ex=exploreLayout(g) end
 if ex.gen~=atlas.gen then   -- the tile atlas was started over: every piece is built again
  for _,pc in ipairs(ex.pieces) do pc.built=-1;pc.j=0;pc.rows={};pc.map=nil;pc.image=nil end;ex.gen=atlas.gen
 end
 local sc=ex.sc
 -- build: the first piece that is missing or out of date, a few rows at a time
 local drew=false
 for _,pc in ipairs(ex.pieces) do
  if pc.map==nil or pc.j>0 or pieceStale(g,pc) then
   if pc.j==0 then pc.started=g.version end
   while pc.j<pc.ny do
    if not spend(pc.nx*(sc==1 and 14 or 10)) then break end
    local row=pieceRow(g,pc,sc,pc.j);if not row then break end
    pc.rows[pc.j+1]=row;pc.j=pc.j+1
   end
   if pc.j>=pc.ny then
    pc.map=table.concat(pc.rows);pc.rows={};pc.j=0;pc.built=pc.started
    pc.tiles=atlasString()        -- the atlas as it is now: later tiles are only added after these
    pc.image=draw(pieceSpec(pc,sc));drew=true
   end
   break
  end
 end
 -- ask the app for four more pieces each update, in turn, so it never drops one (it keeps its last 96 pictures)
 for _=1,math.min(drew and 3 or 4,#ex.pieces) do
  ex.turn=ex.turn%#ex.pieces+1;local pc=ex.pieces[ex.turn]
  if pc.map then pc.image=draw(pieceSpec(pc,sc)) end
 end
 local LW,LH=g.w*8,g.h*8
 local f=math.min(VIEW_W/LW,VIEW_H/LH)            -- box px per level px, at the box's own size
 local left,top=(VIEW_W-LW*f)/2,(VIEW_H-LH*f)/2
 local function place(wx,wy) return left+wx*f,top+wy*f end
 z=math.max(1,tonumber(z) or 1)
 local pieces,ready={},0
 for i,pc in ipairs(ex.pieces) do
  if pc.image then ready=ready+1 end
  -- a hair of overlap so no seam shows between pieces when zoomed in
  pieces[i]={image=pc.image,x=left+pc.cx*8*f,y=top+pc.cy*8*f,w=pc.nx*8*f+0.6/z,h=pc.ny*8*f+0.6/z}
 end
 -- sprites: true size once zoomed in that far, never under half size on screen, never over 1.5x
 local screen=clamp(f*z,0.5,1.5)
 local actors,slots,counts=objects(p,place,screen/z,1/z,0,0,LW,LH)
 local cam=camera(place,f);cam.b=2/z
 local n=note(counts)
 if ready<#ex.pieces then n=string.format('Drawing the level... %d / %d',ready,#ex.pieces) end
 return {pieces=pieces,actors=actors,slots=slots,player=p,levelW=LW,levelH=LH,zoom=3,cam=cam,counts=counts,
  ready=ready,imgLeft=left,imgTop=top,imgW=LW*f,imgH=LH*f},n
end
return M

