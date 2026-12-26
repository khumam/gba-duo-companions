-- AWAE 0, documented gBackgroundInfo, RoomHeader and WL4Editor tileset records.
local M={}
local function u32(a) return mem.u16(a)+65536*mem.u16(a+2) end
local function valid(a,n) return (a>=0x02000000 and a+n<=0x02040000) or (a>=0x03000000 and a+n<=0x03008000) end
function M.read()
 if game.code~="AWAE" or game.version~=0 or mem.u16(0x03000C3A)~=2 or mem.u16(0x03000C3C)~=2 or mem.u8(0x03000C35)~=0 or mem.u8(0x03000003)>=4 then return nil end
 local ts=mem.u8(0x03000074); if ts>=92 then return nil end
 local met=u32(0x083F2298+ts*36+20); if met<0x08000000 or met+0x1800>0x08800000 then return nil end
 local dispcnt=mem.u16(0x04000000); if dispcnt%8~=0 then return nil end
 local layers={}
 for i=0,2 do
  local param=mem.u8(0x03000075+i)
  if math.floor(param/16)%4==1 and math.floor(dispcnt/2^(8+i))%2==1 then
   local a=0x03000054+i*8; local ptr=u32(a);local w,h=mem.u16(a+4),mem.u16(a+6);local cnt=mem.u16(0x04000008+i*2)
   if w>0 and w<=256 and h>0 and h<=256 and valid(ptr,w*h*2) and math.floor(cnt/128)%2==0 then
    layers[#layers+1]={grid=ptr,stride=w,gridW=w,gridH=h,idMask=0x3FF,metatiles=met,tiles=0x06000000+math.floor(cnt/4)%4*0x4000,priority=cnt%4,index=i}
   end
  end
 end
 local fg=nil;for _,l in ipairs(layers) do if l.index==1 then fg=l end end
 if not fg then return nil end
 local w,h=fg.gridW,fg.gridH
 -- Only layers sharing foreground dimensions are safe for this view. Other scrolling layers are omitted.
 local same={};for _,l in ipairs(layers) do if l.gridW==w and l.gridH==h then same[#same+1]=l end end
 table.sort(same,function(a,b) if a.priority==b.priority then return a.index>b.index else return a.priority>b.priority end end)
 for _,l in ipairs(same) do l.priority=nil;l.index=nil end
 return {palette=0x05000000,layers=same,x=0,y=0,w=w,h=h}
end
return M
