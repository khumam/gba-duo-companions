-- A5TJ v0. Live RAM and ROM graphics. Battle taps set the command and queue A.
-- The scalar RAM fields (clock, Macca, MAG, capacity, formation, encounter) come from gamedata.json (checked by
-- `packkit check --dump`); member structs, ROM graphics tables and VRAM reads keep their addresses below (NOTES.md).
local u8, u16, u32 = mem.u8, mem.u16, mem.u32
local data = pack.require("gamedata")
local G = data:forGame(game)
local BASE = 0x030046C0
local function ad(name, fallback) return G and G:addr(name) or fallback end
local ORDER = ad("formation", 0x030050E0)
local CLOCK, MACCA, MAG, CAPACITY = ad("clock", 0x030051A4), ad("macca", 0x03005198), ad("mag", 0x0300519C), ad("capacity", 0x03005183)
local ENEMY_COUNT, ENCOUNTER = ad("enemyCount", 0x0203CB98), ad("encounter", 0x0203CB9E)
function probe()
  if not G then return false, "Requires Shin Megami Tensei II (Japan), A5TJ v0." end
  return G:probe()
end

-- The field's kana tiles use ink 2. Keep the native 8px spacing.
local ink = string.char(0,0,0,0,222,127)..string.rep("\0",26)
-- DDS text banks: 16x16 2bpp glyphs in two strips of 8px-high tiles.
local char,byte,concat=string.char,string.byte,table.concat
local expand, glyphs={},{}
for n=0,255 do
  expand[char(n)]=char((n>>6)|(n&48),((n>>2)&3)|((n&3)<<4))
end
local function glyph(code)
  if glyphs[code] then return glyphs[code] end
  local p=u32(0x0815ED88+(code>>8)*8)
  if code==0 or code>=0x1200 or p<0x081C3978 or p>0x08203978 then return {} end
  local a=p+((code>>4)&15)*1024+(code&15)*32
  local pair={(mem.read(a,32):gsub(".",expand)), (mem.read(a+512,32):gsub(".",expand))}
  glyphs[code]=pair
  return pair
end
local icons
-- The ROM wraps each demon's LZ stream in GBA 4-bit Huffman coding.
local function decompress(addr)
  local size=u32(addr)>>8
  assert(u8(addr)==36 and size<=4096)
  local tree=mem.read(addr+4,(u8(addr+4)+1)*2)
  local p=addr+4+#tree
  local node,nibble,bytes=1,nil,{}
  while #bytes<size do
    local bits=u32(p)
    p=p+4
    for shift=31,0,-1 do
      local v=byte(tree,node+1)
      local bit=(bits>>shift)&1
      node=(node&~1)+2*((v&63)+1)+bit
      if v&(128>>bit)~=0 then
        local value=byte(tree,node+1)
        if nibble then
          bytes[#bytes+1]=char(nibble|(value<<4))
          nibble=nil
          if #bytes==size then break end
        else nibble=value end
        node=1
      end
    end
  end
  local s=concat(bytes)
  local limit=byte(s,2)+byte(s,3)*256
  assert(byte(s,1)==16 and limit<=16384)
  local out,pos={},5
  while #out<limit do
    local flags=byte(s,pos)
    pos=pos+1
    for shift=7,0,-1 do
      local v=byte(s,pos)
      pos=pos+1
      if flags&(1<<shift)==0 then out[#out+1]=char(v)
      else
        local back=(v&15)*256+byte(s,pos)+1
        pos=pos+1
        assert(back<=#out)
        for j=1,(v>>4)+3 do out[#out+1]=out[#out-back+1] end
      end
      if #out>=limit then break end
    end
  end
  return concat(out)
end

local widths={8,16,32,64,16,32,32,64,8,8,16,32}
local heights={8,16,32,64,8,8,16,32,16,32,32,64}
local art={}
local function decodePortrait(id)
  if id>=384 then return end
  local a=0x0872C774+28*id
  if not art[id] then
    local tiles=decompress(u32(a+12))
    local frame=u32(u32(u32(u32(a+8)+4)))
    local parts={}
    local left,right,top,bottom=512,-512,256,-256
    for i=0,math.min(u16(frame),32)-1 do
      local at=frame+2+i*6
      local b,c,d=u16(at),u16(at+2),u16(at+4)
      local shape=(b>>14)*4+(c>>14)+1
      local x,y=((c+256)&511)-256,((b+128)&255)-128
      local w,h=widths[shape],heights[shape]
      left,right=math.min(x,left),math.max(x+w,right)
      top,bottom=math.min(y,top),math.max(y+h,bottom)
      -- The GBA uses two-dimensional OBJ mapping, 32 tiles per row.
      parts[#parts+1]={x=x,y=y,w=w,h=h,tile=d&1023,bank=0,hflip=c&4096~=0,vflip=c&8192~=0}
    end
    local packed={}
    local first=0
    for _,part in ipairs(parts) do
      part.x,part.y=part.x-left,part.y-top
      for row=0,part.h//8-1 do
        local k=1+part.tile*32+row*1024
        packed[#packed+1]=tiles:sub(k,k+part.w*4-1)
      end
      part.tile=first
      first=first+part.w*part.h//64
    end
    -- The game scales red and green by 31/32 with rounding.
    local pal={}
    for j=0,15 do
      local color=u16(u32(a+4)+2*j)
      local function shade(n) return (n&31)-(((n&31)>16) and 1 or 0) end
      local v=shade(color)|(shade(color>>5)<<5)|(color&0x7C00)
      pal[#pal+1]=char(v&255,v>>8)
    end
    art[id]={left=left,top=top,tiles=concat(packed),palette=concat(pal),parts=parts,width=right-left,height=bottom-top}
  end
  return gfx.sprite(art[id])
end
local function portrait(id)
  local ok,result=pcall(decodePortrait,id)
  if ok then return result end
end

local function nameImage(a,trim)
  local parts = {}
  for i=0,7 do
    local c=u8(a+i)
    if c==255 then break end
    parts[#parts+1]=mem.read(0x081AF7B8+c*32,32)
  end
  if #parts==0 then parts[1]=string.rep("\0",32) end
  local n=trim and #parts or 8
  return gfx.decode{tiles=table.concat(parts)..string.rep("\0",32*(n-#parts)),
                    width=n*8,height=8,palette=ink},#parts
end
local function gauge(x,y)
  return string.format("%.1f%%",math.min(100,100*x/math.max(1,y)))
end
local function readMember(id)
  local a=BASE+id*128
  local lv=u8(a+13)
  if u8(a+12)~=id or u8(a+15)<128 or lv<1 or lv>99 or u16(a+26)==0 then return end
  local hp,mhp,mp,mmp=u16(a+24),u16(a+26),u16(a+28),u16(a+30)
  local name,length=nameImage(a)
  return {id=id,name=name,span=string.format("%.2fpx",length*26.016),lv=lv,hp=hp,mhp=mhp,mp=mp,mmp=mmp,
          life=gauge(hp,mhp),mana=gauge(mp,mmp),magic=mmp>0,
          low=hp*4<=mhp,active=u8(a+15)>=192}
end

local function inventory(o,ui)
  o.entries={}
  for i=0,221 do
    local p=0x030051AC+i*4
    local id,qty=u16(p),u16(p+2)
    local gear=id<208
    local rec=0x08198EB4+id*32
    if id<0x15A and qty>0 and (ui.allItems or (not gear and u8(rec)&128~=0 and id<256)) then
      o.entries[#o.entries+1]={address=gear and 0x08198B88+36*id or rec+12,qty=qty,
        description=not gear and u32(rec+28) or nil}
    end
  end
end
local function abilities(o,a,ui)
  o.entries={}
  for i=0,31 do
    local id=u8(a+0x5D+i)
    local p=0x0819B9F4+28*id
    if id<160 and (ui.allMagic or u8(p)&128~=0) then
      o.entries[#o.entries+1]={address=p+6,cost=u8(p+3),description=u32(p+24)}
    end
  end
end

local wasBattle,returnPage=false,"status"
local function encounter(out,ui)
  local count=u16(ENEMY_COUNT)
  local active=u16(ENCOUNTER)==1 and count>=1 and count<=16
  local page=ui.page or "status"
  if active and not wasBattle then
    returnPage="status"
  end
  if active and not wasBattle and page~="battle" then
    returnPage=page
    out.ui={navigate="battle",set={enemy=0}}
  elseif not active and wasBattle and page=="battle" then
    out.ui={navigate=returnPage}
  end
  wasBattle=active
  out.inBattle=active
  out.quiet=not active
  if not active or (page~="battle" and not out.ui) then return end
  local n=out.ui and 0 or (tonumber(ui.enemy) or 0)%count
  local a=0x0203CBA0+n*128
  out.enemyIndex,out.enemyCount=n,count
  out.earlier=(n-1)%count
  out.later=(n+1)%count
  out.position=(n+1).."/"..count
  out.enemyName=nameImage(a)
  out.enemyLv=u8(a+13)
  out.enemyHP=u16(a+24)
  out.enemyMax=u16(a+26)
  out.enemyMP=u16(a+28)
  out.enemyMana=u16(a+30)
  out.enemyLife=gauge(out.enemyHP,out.enemyMax)
  out.defeated=out.enemyHP==0
  out.foe=portrait(u16(a+18))
end

local function formation(out,ui)
  -- Optional preview lives only in UI state and is discarded on party changes.
  local sig=table.concat({u8(ORDER),u8(ORDER+1),u8(ORDER+2),u8(ORDER+3),u8(ORDER+4),u8(ORDER+5)},".")
  out.signature=sig
  local first=ui.sig==sig and tonumber(ui.first) or 0
  local second=tonumber(ui.second) or 0
  out.preview=first>0 and second>0 and first~=second
  out.prompt=out.preview and "PREVIEW / RESET" or first>0 and "SELECT DESTINATION" or "PREVIEW FORMATION"
  for i=1,6 do
    local source=i
    if out.preview then
      if first==i then source=second elseif second==i then source=first end
    end
    out["pos"..i]=out["slot"..source]
    out["mark"..i]=first==i or (out.preview and second==i)
    out["first"..i]=(second>0 or first==0) and i or first
    out["second"..i]=(second>0 or first==0) and 0 or i
  end
end

-- Composite ROM tiles in native GBA coordinates, independently of device scale.
local function palette(inkColor,shadow)
  local function rgb(c) return char(c&255,c>>8) end
  return string.rep("\0",4)..rgb(inkColor)..rgb(shadow or 0)..string.rep("\0",24)
end
local amber=palette(0x21E)
local aqua=palette(0x7F00)
local green=palette(0x3F60)
local white=palette(0x7FDE)
local hud=palette(0x7FDE,0x421)
local function px(n) return string.format("%.3fpx",n*2.168) end
local function draw(o,key,x,y,w,h)
  if key then o.layers[#o.layers+1]={key=key,x=px(x),y=px(y),w=px(w),h=px(h)} end
end
local function strip(o,x,y,s,pal,big)
  s=tostring(s)
  local top,bot={},{}
  for i=1,#s do
    local c=byte(s,i)
    local blank=string.rep("\0",32)
    if c==32 then top[i],bot[i]=blank,blank
    elseif big then
      local a=c>=65 and 0x081AEBD8+(c-65)*32 or 0x081AE5B8+(c-48)*32
      top[i],bot[i]=mem.read(a,32),mem.read(a+1024,32)
    else
      local a=c>=65 and 0x081ADA98+(c-65)*32 or 0x081AD8D8+(c-48)*32
      top[i]=mem.read(a,32)
    end
  end
  local h=big and 16 or 8
  draw(o,gfx.decode{tiles=concat(top)..concat(bot),palette=pal,width=#s*8,height=h},x,big and y-6 or y,#s*8,h)
end

-- A character uses four 8x8 tiles and advances by 12 pixels.
local function phrase(o,x,y,chars,pal)
  local tiles,parts={},{}
  for i,c in ipairs(chars) do
    if c~=0 then
      local g=glyph(c)
      if g[1] then
        parts[#parts+1]={x=(i-1)*12,y=0,w=16,h=16,tile=#tiles*4,bank=0}
        tiles[#tiles+1]=g[1]..g[2]
      end
    end
  end
  if #parts>0 then
    local w=#chars*12+4
    draw(o,gfx.sprite{tiles=concat(tiles),parts=parts,width=w,height=16,palette=pal or white},x,y,w,16)
  end
end
local function word(o,x,y,a,pal)
  local codes={}
  for i=0,7 do
    local c=u16(a+2*i)
    if c==0 then break end
    codes[#codes+1]=c
  end
  phrase(o,x,y,codes,pal)
end
local function description(o,p)
  if p<0x08000000 or p>=0x08800000 then return end
  local line=1
  local codes={}
  for j=0,55 do
    local c=u16(p+2*j)
    if c==0x300 or c==0x301 or c==0 or #codes>=17 then
      phrase(o,16,105+(line-1)*12,codes,hud)
      if c~=0x300 or line==3 then return end
      line=line+1
      codes={}
    else codes[#codes+1]=c end
  end
end
local function panel(o,a,page)
  local m=o.member
  local shade=(o.demon or page=="equip") and 0x421 or 0
  amber=palette(0x21E,shade)
  white=palette(0x7FDE,shade)
  green=palette(0x3F60,shade)
  o.skin="asset:"..(o.demon and "demon" or page)..".png"
  strip(o,100,2,string.format("%-2d",m.lv),amber,true)
  local name={}
  for j=0,7 do
    local c=u8(a+j)
    if c==255 then break end
    name[#name+1]=u16(0x081A5A6C+2*c)
  end
  phrase(o,118,-2,name)
  for i=1,6 do
    local stat=o["stat"..i]
    local x,y=77*((i-1)%3),i>3 and 146 or 133
    strip(o,x+64,y,string.format("%2d",stat.value),stat.boost and aqua or white,true)
    local n=math.min(40,stat.value)
    local base=math.min(n,u8(a+39+i))
    local function bar(k,b,len)
      if len>0 then
        local t=icons or lz77(0x081B5870)
        icons=t
        local data={}
        for j=1,(len+7)//8 do
          local off=2049+32*(math.min(8,len-(j-1)*8)-1)
          data[j]=t:sub(off,off+31)
        end
        local w=#data*8
        draw(o,gfx.decode{width=w,height=8,tiles=concat(data),palette=b},x+22+k,y+1,w,8)
      end
    end
    bar(0,string.rep("\0",8)..char(30,2,62,23,0,0,87,1)..string.rep("\0",16),base)
    bar(base,string.rep("\0",8)..char(13,126,23,127,139,117,40,101)..string.rep("\0",16),n-base)
  end
  for i=1,8 do
    if not o.demon or i~=3 and i~=4 then
      local j=o.demon and i>4 and i-2 or i
      strip(o,214,23+(j-1)*13,string.format("%3d",o["combat"..i]),amber,true)
    end
  end
  if page=="equip" then
    for i=0,6 do
      local id=u8(a+32+i)
      if id<208 then word(o,34,18+15*i,0x08198B88+36*id) end
    end
    return
  end
  local function vitals(x,y,v,max)
    strip(o,x,y,string.format("%3d/%3d",v,max),amber)
  end
  if o.demon then
    local id=u16(a+18)
    local rec=0x0819CB74+id*96
    local race={}
    for j=0,3 do race[j+1]=u16(0x081A5C34+16*u8(rec)+2*j) end
    phrase(o,22,-2,race,green)
    if o.portrait and art[id] then
      local z=art[id]
      draw(o,o.portrait,40+z.left,112+z.top,z.width,z.height)
    end
    strip(o,128,32,o.alignment or "---",amber)
    vitals(96,52,m.hp,m.mhp)
    vitals(96,72,m.mp,m.mmp)
    strip(o,152-8*#o.cond,92,o.cond,amber)
    strip(o,128,112,string.format("%3d",o.cp or 0),amber)
  else
    vitals(80,24,m.hp,m.mhp)
    vitals(80,36,m.mp,m.mmp)
    for i,value in ipairs({o.cond,o.exp,o.need}) do
      strip(o,136-8*#tostring(value),36+i*12,value,amber)
    end
    if o.leader then
      strip(o,10,84,"MEMORY",white)
      strip(o,96,84,string.format("%2d/%2d",o.used,o.capacity),amber)
    end
  end
end
-- Reassemble one live party tile from the game's OBJ memory. The HUD writes
-- the names, poses, HP/MP tracks and number strips in fixed 2D OBJ slots.
local function party(o,page)
  local base=0x06010000
  local colors=mem.read(0x05000200,96)
  for i=0,5 do
    local unit=o[(page=="change" and "pos" or "slot")..(i+1)]
    local x=11+75*(i%3)
    local y=i<3 and 106 or 134
    local clipped=page=="magic" or page=="item"
    if unit.empty then
      if not clipped then
      draw(o,gfx.decode{tiles=0x081B1AB8,palette=colors,width=32,height=8},x+17+i%3*2,y+8,32,8) end
    else
      local slot=0
      for j=0,5 do if u8(ORDER+j)==unit.id then slot=j end end
      local parts,tiles={},{}
      local function object(t,dx,dy,w,h,b)
        parts[#parts+1]={x=dx,y=dy,tile=#tiles,bank=b or 0,w=w,h=h}
        for r=0,h//8-1 do
          for c=0,w//8-1 do tiles[#tiles+1]=mem.read(base+(t+r*32+c)*32,32) end
        end
      end
      object(0x60+slot*8,3,0,32,8)
      object(0x64+slot*8,35,0,32,8)
      object(0x90+slot*4,0,6,16,8,1)
      object(0x92+slot*4,0,14,16,8,1)
      object(0x1E,15,7,16,unit.magic and 16 or 8)
      for r=0,unit.magic and 1 or 0 do
        object(0x148+slot*8+r*4,49,7+7*r,32,8)
        object(0x100+slot*12+r*6,20,10+7*r,32,8,1+r)
        object(0x104+slot*12+r*6,52,10+7*r,16,8,1+r)
      end
      local function crop(dx,dy,w,h)
        for _,p in ipairs(parts) do p.x=p.x-dx p.y=p.y-dy end
        draw(o,gfx.sprite{tiles=concat(tiles),palette=colors,parts=parts,width=w,height=h},x+dx,y+dy,w,h)
        for _,p in ipairs(parts) do p.x=p.x+dx p.y=p.y+dy end
      end
      if clipped then
        if i%3==0 then crop(0,0,5,26) elseif i%3==2 then crop(63,0,6,26) end
        if i>=3 then crop(0,19,69,7) end
      else crop(0,0,69,26) end
    end
  end
end

-- Recreate the current enemy frame from the live OAM. If the user
-- inspects another species use its independent ROM portrait instead.
local function enemyFrame(o)
  local parts,tiles={},{}
  for i=0,127 do
    local ptr=0x07000000+8*i
    local a,b,c=u16(ptr),u16(ptr+2),u16(ptr+4)
    local t=c&1023
    local shape=(a>>14)*4+(b>>14)+1
    local w,h=widths[shape],heights[shape]
    if t>=768 and c>>12==14 and a&768==0 and w and #parts<32 then
      local x,y=((b+256)&511)-256,((a+128)&255)-128
      parts[#parts+1]={x=x,y=y,tile=#tiles,w=w,h=h,bank=0,hflip=b&4096~=0,vflip=b&8192~=0} -- bank 0 = the 32-byte palette string below
      for r=0,h//8-1 do
        for k=0,w//8-1 do
          tiles[#tiles+1]=mem.read(0x06010000+32*(t+r*32+k),32)
        end
      end
    end
  end
  if #parts==0 then return false end
  draw(o,gfx.sprite{tiles=concat(tiles),parts=parts,palette=mem.read(0x050003C0,32),width=240,height=104},0,0,240,104)
  return true
end

-- A5TJ reads the command from this index on A. Check the live selection,
-- four-row menu and FIGHT / ESCAPE glyph tiles again inside every tap.
local CURSOR=0x03006498
local battleSkins={"battle","talk","escape","auto"}
local function commandIndex()
  local count=u16(ENEMY_COUNT)
  if u16(ENCOUNTER)~=1 or count<1 or count>16 or u32(CLOCK)==0 then return end
  if u32(0x03006488)~=0x00040004 or u16(0x03006490)~=4 then return end
  local index=u16(CURSOR)
  if index>3 or u16(0x0300648E)~=index or u16(0x03006492)~=index then return end
  if u16(0x060010F2)~=0x32C2 or u32(0x0600D84C)~=0x22777277
      or u32(0x0600DA8C)~=0x27722777 then return end
  return index
end

actions={}
function actions.battleCommand(value)
  local target=tonumber(value)
  if not target or not battleSkins[target+1] or not (input and input.confirm) then return end
  local old=commandIndex()
  if not old then return end
  if not mem.write8(CURSOR,target) then return end
  if not input.confirm() then mem.write8(CURSOR,old) end
end

local function encounterView(o,ui)
  local cursor=commandIndex()
  o.commands=cursor~=nil
  o.skin=cursor and ("asset:"..battleSkins[cursor+1]..".png") or "asset:field.png"
  if not o.inBattle then o.skin="asset:field.png" return end
  local a=0x0203CBA0+(o.enemyIndex or 0)*128
  local z=art[u16(a+18)]
  if (o.enemyIndex~=0 or not enemyFrame(o)) and z then draw(o,o.foe,120+z.left,86+z.top,z.width,z.height) end
  local base=0x06010000
  local colors=mem.read(0x05000200,32)
  draw(o,gfx.decode{palette=colors,tiles=mem.read(base+32,256),width=32,height=16},10,5,32,16)
  draw(o,gfx.decode{palette=colors,tiles=mem.read(base+288,128),width=16,height=16},38,5,16,16)
  local count=math.min(8,o.enemyCount)
  for j=0,count-1 do
    if u16(0x0203CBA0+j*128+24)>0 then
      draw(o,gfx.decode{palette=mem.read(0x05000220,32),tiles=mem.read(base+32*(0xA8+j*4),128),width=16,height=16},119-7*count+j*14,-4,16,16)
    end
  end
end
local function listing(o,page,ui)
  local rows=o.entries
  local total=#rows
  local idx=total==0 and 0 or (tonumber(ui[page.."Page"]) or 0)%total
  o.before=(idx-1)%math.max(1,total)
  o.after=(idx+1)%math.max(1,total)
  o.counter=total==0 and "EMPTY" or (idx+1).."/"..total
  for i=0,math.min(4,total-1) do
    local item=rows[1+(idx+i)%total]
    word(o,14,5+i*13,item.address,hud)
    if page=="magic" then
      strip(o,111,9+13*i,"MP",hud,true)
      strip(o,127,9+13*i,string.format("%2d",item.cost),hud,true)
    else
      strip(o,127,9+13*i,string.format("%02d",item.qty),hud,true)
      phrase(o,113,6+i*13,{0x3E},hud)
    end
    if i==0 and item.description then description(o,item.description) end
  end
  o.entries=nil
end

function update(ui)
  -- The title initialises a complete level 6 party before the clock starts.
  local out={ready=false,waiting=true}
  -- Clock 0 = title / load list. OPEN (ui.openEarly) shows the pages with the preset party the title builds.
  if u32(CLOCK)==0 and tostring(ui.openEarly)~="1" then wasBattle=false return out end
  local demonCount=0
  local members,roster={},{}
  for id=0,15 do
    local m=readMember(id)
    if m then
      members[id]=m
      if id>=4 then demonCount=demonCount+1 end
      roster[#roster+1]=m
    end
  end
  if not members[0] then return out end
  out.ready,out.waiting=true,false
  local page=ui.page or "status"
  out["on"..page]=true
  out.macca,out.mag=u32(MACCA),u32(MAG)
  out.icon=gfx.decode{tiles=0x081A85B8,width=16,height=16,
    palette=string.rep("\0",16)..string.char(156,119,82,74)..string.rep("\0",10)..string.char(164,24)}
  for i=1,6 do
    local m=members[u8(ORDER+i-1)]
    if m then m.pose=out.icon end
    out["slot"..i]=m or {empty=true}
  end
  out.roster=roster
  local idx=1
  for k,m in ipairs(roster) do if m.id==tonumber(ui.selected) then idx=k end end
  if page=="magic" then
    for k,member in ipairs(roster) do
      if ui.caster and member.id==tonumber(ui.caster) then idx=k break end
      if not ui.caster and member.magic then idx=k break end
    end
  end
  if page=="equip" and roster[idx].id>=4 then idx=1 end
  local m=roster[idx]
  out.prev=roster[(idx-2)%#roster+1].id
  out.next=roster[idx%#roster+1].id
  if page=="equip" then
    local humans=0
    for _,member in ipairs(roster) do if member.id<4 then humans=humans+1 end end
    out.prev=roster[(idx-2)%humans+1].id
    out.next=roster[idx%humans+1].id
  end
  out.member=m
  m.title=nameImage(BASE+m.id*128,true)
  local a=BASE+m.id*128
  out.human=m.id<4
  out.demon=not out.human
  encounter(out,ui)
  if page=="status" and out.demon and not out.ui then
    local id=u16(a+18)
    if id<384 then
      local record=0x0819CB74+96*id
      local race=u8(record)
      local axis=u8(record+12)
      out.cp=u8(record+29)
      out.alignment=(race<16 and "L" or race<27 and "N" or "D").."-"..
          (axis==127 and "N" or axis>127 and "C" or "L")
      out.portrait=portrait(id)
    end
  end
  if page=="change" then formation(out,ui)
  elseif page=="item" then inventory(out,ui)
  elseif page=="magic" then abilities(out,a,ui)
  end
  out.exp=u32(a+8)
  out.need=m.lv<99 and math.max(0,u32(0x081A60B4+4*m.lv)-out.exp) or "MAX"
  out.memory=demonCount.."/"..u8(CAPACITY)
  out.leader=m.id==0
  out.cond=m.hp==0 and "DOWN" or (u16(a+16)==0 and "GOOD" or "AILMENT")
  for i=1,8 do out["combat"..i]=u16(a+70+i*2) end
  for i=1,6 do
    local v=u8(a+63+i)
    out["stat"..i]={value=v,boost=v>u8(a+39+i),fill=gauge(v,40)}
  end
  out.layers={}
  out.used,out.capacity=demonCount,u8(CAPACITY)
  out.skin="asset:"..page..".png"
  if page=="status" or page=="equip" then
    panel(out,a,page)
  elseif page=="magic" or page=="item" then
    party(out,page)
    out.toggleItems,out.toggleMagic=not ui.allItems,not ui.allMagic
    out.filter=((page=="item" and ui.allItems) or (page=="magic" and ui.allMagic)) and "ALL" or "FIELD"
    listing(out,page,ui)
  elseif page=="roster" then
    out.oncomp=true
  else
    party(out,page)
    if page=="battle" then encounterView(out,ui) end
  end
  return out
end
