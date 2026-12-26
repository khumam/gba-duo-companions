-- Read-only visual effects. Wide is experimental; native edge matching rejects misaligned margins.
local world=pack.require("world")
function ambient()
 if mem.u16(0x03000C3A)~=2 or mem.u16(0x03000C3C)~=2 then return nil end
 return {saturation=1.06,contrast=1.04,brightness=1.01,vignette=0.16,sunX=-0.65,shadow=0.24,shadowLength=4,shadowColor={0.75,0.70,0.80},rim=0.12,rimColor={1.0,0.91,0.72}}
end
function wide(view)
 local a=world.read();if not a then return nil end
 -- BG1 camera coordinates are candidate fixed-point positions; native edge verification is mandatory.
 local x=math.floor(mem.u16(0x0300187A)/4);local y=math.floor(mem.u16(0x0300187C)/4)
 if x<0 or y<0 or x+240>a.w*16+16 or y+160>a.h*16+16 then return nil end
 return {x=x,y=y,palette=a.palette,layers=a.layers,bounds={x=0,y=0,w=a.w*16,h=a.h*16}}
end
