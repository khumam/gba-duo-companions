-- USA A3AE rev 0. See NOTES.md for harness verification and limits.
local function supported()
  return mem.read(0x080000AC, 4) == "A3AE" and mem.u8(0x080000BC) == 0
    and mem.read(0x0800FB00, 8) == string.char(0xF0,0xB5,0x57,0x46,0x4E,0x46,0x45,0x46)
end
function probe() return supported(), "This pack supports the USA v1.0 cartridge (A3AE)." end
local ITEMS = {
  {"10-Point Star", "Adds ten star points."},
  {"20-Point Star", "Adds twenty star points."},
  {"Anywhere POW", "Affects enemies on screen."},
  {"Anytime Egg", "Refills egg supply."},
  {"Magnifying Glass", "Reveals hidden red coins."},
  {"Winged Cloud Maker", "Creates winged clouds."},
  {"Super Green Watermelon", "Shoots watermelon seeds."},
  {"Super Blue Watermelon", "Gives icy breath."},
  {"Super Red Watermelon", "Gives fiery breath."},
}
-- Art drawn from the player's ROM (USA v1.0 only; see NOTES.md "ROM graphics"). Nothing is shipped.
-- STATUS: the Select status screen's 128x64 BG sheet (LZ77): STARS / COINS / FLOWERS icons, on black.
-- HUD: the 256x256 OBJ sheet (LZ77) in the HUD star's palette: the smiling star, transparent.
-- Items: the item bar's raw 16x16 OBJ icons; ITEM_ART[id] = {column, palette}.
local STATUS_ARGS = {tiles=0x0826DC84, palette=0x082D57FC, width=128, height=64, lz77=true}
local HUD_ARGS = {tiles=0x082AF690, palette=0x082D289C, width=256, height=256, lz77=true}
local ITEM_PAL = {[0]=0x082D437C, [1]=0x082D419C, [2]=0x082D41BC}
local ITEM_ART = {{0,2},{1,2},{2,0},{3,0},{4,0},{5,0},{6,0},{7,0},{6,1}}
local function draw(fn, args)
  local ok, key = pcall(function() return gfx[fn](args) end)
  return ok and key or nil
end
local function itemArt(id)
  local a = ITEM_ART[id]
  if not a then return nil end
  local top = id == 2 and 0 or a[1]*2   -- the game reuses the +10 star's top half for +20
  return draw("sprite", {tiles=0x0827D87C, palette=ITEM_PAL[a[2]], width=16, height=16, parts={
    {x=0, y=0, w=16, h=8, tile=top, bank = 0}, {x=0, y=8, w=16, h=8, tile=16+a[1]*2, bank = 0}}})
end
local function bounded(v, max) return math.max(0, math.min(max, v)) end
local function levelName(w, l)
  if l < 8 then return string.format("%d-%d", w + 1, l + 1) end
  return l == 8 and "EXTRA" or "BONUS"
end
local previous, alert, alertId, ttl = nil, "", 0, 0
function update(ui)
  ui = ui or {}
  local field = mem.u32(0x03007240) == 0x0300220C
  local map = mem.u32(0x03006D70) == 0x0300220C
  local w, l = mem.u16(0x0300633C) // 2, mem.u16(0x0300633E) // 2
  local ready = supported() and (field or map) and w < 6 and l < 12
  local status, hud = draw("decode", STATUS_ARGS), draw("decode", HUD_ARGS)
  local art = {status=status or "", hud=hud or "", egg=itemArt(4) or "asset:ui/egg.png",
    rom=status ~= nil and hud ~= nil}
  art.drawn = not art.rom
  if not ready then previous, ttl = nil, 0; return {ready=false, waiting=true, art=art} end
  if not field then w, l = bounded(w,5), bounded(l,9) end
  local stars = bounded(mem.u16(0x03006ACE) // 10, 30)
  local flowers = bounded(mem.u8(0x03006A9A), 5)
  local reds = bounded(mem.u8(0x03006AD6), 20)
  local world = bounded(math.floor(tonumber(ui.world) or w), 5)
  local selected = bounded(math.floor(tonumber(ui.level) or 0), 9)
  local idx = world * 12 + selected
  local rows, worlds, total, perfect, cleared = {}, {}, 0, 0, 0
  for n = 0, 5 do
    local unlocked = n == 0 or n == w
    if n > 0 then
      for k = 0, 7 do
        if (mem.u8(0x03006B6D + (n-1)*12+k) & 15) ~= 0 then unlocked = true end
      end
    end
    worlds[#worlds+1] = {id=n, label=tostring(n+1), selected=n==world, locked=not unlocked}
  end
  for k = 0, 9 do
    local i = world*12+k
    local flags, score = mem.u8(0x03006B6D+i), mem.u8(0x03006B08+i)
    local done = (flags & 15) ~= 0
    score = bounded(score,100)
    total = total + (done and score or 0)
    perfect = perfect + (done and score == 100 and 1 or 0)
    cleared = cleared + (done and 1 or 0)
    rows[#rows+1] = {id=k, label=levelName(world,k), score=done and tostring(score) or "--",
      selected=k==selected, perfect=done and score==100, cleared=done, locked=not done,
      status=done and (score==100 and "PERFECT" or "BEST") or "NOT CLEARED"}
  end
  local picked=rows[selected+1]
  local slots, count = {}, 0
  local itemSlot=bounded(math.floor(tonumber(ui.item) or 0),8)
  local pickedItem = mem.u8(0x0300628A+itemSlot)
  for k=0,8 do
    local id=mem.u8(0x0300628A+k)
    local known=id>=1 and id<=9
    if known then count=count+1 end
    slots[#slots+1]={slot=k, number=tostring(k+1), icon=known and (itemArt(id) or "asset:ui/item-"..id..".png") or "", known=known,
      selected=k==itemSlot, empty=not known}
  end
  local name,desc="Empty slot","Special items appear here when collected."
  if ITEMS[pickedItem] then name,desc=ITEMS[pickedItem][1],ITEMS[pickedItem][2] end
  local current=string.format("%d:%d",w,l)
  if field and previous and previous.key==current then
    local ds,df,dr=stars-previous.stars,flowers-previous.flowers,reds-previous.reds
    if ds>=0 and df>=0 and dr>=0 and ds<=20 and df<=1 and dr<=2 and ds+df+dr>0 then
      alert=df>0 and "FLOWER FOUND" or (dr>0 and "RED COIN FOUND" or "STARS COLLECTED")
      alertId=alertId+1; ttl=16
    end
  end
  previous=field and {key=current,stars=stars,flowers=flowers,reds=reds} or nil
  ttl=math.max(0,ttl-1)
  local counters={}
  for _,c in ipairs({{"stars",stars,30,"1 point per star."},
    {"coins",reds,20,"1 point per red coin."},
    {"flowers",flowers,5,"10 points per flower."}}) do
    counters[#counters+1]={id=c[1],icon="asset:ui/"..c[1]..".png",sheet=art.status,rom=art.rom,drawn=art.drawn,
      isStar=c[1]=="stars",isCoin=c[1]=="coins",isFlower=c[1]=="flowers",value=field and tostring(c[2]) or "--",
      max=tostring(c[3]),full=field and c[2]==c[3],selected=c[1]==ui.counter,hint=c[4],label=c[1]=="coins" and "RED COINS" or c[1]:upper()}
  end
  -- On the map the live counters are empty; show the saved best of the level the cursor is on instead.
  local heroNum, heroLabel = tostring(stars+reds+flowers*10), "LIVE"
  if not field then
    local i = w*12 + l
    local done = (mem.u8(0x03006B6D+i) & 15) ~= 0
    heroNum, heroLabel = done and tostring(bounded(mem.u8(0x03006B08+i),100)) or "--", "BEST"
  end
  local hint="Tap a counter for its points."
  for _,c in ipairs(counters) do if c.id==ui.counter then hint=c.hint end end
  for _,r in ipairs(rows) do r.hud=art.hud; r.rom=art.rom end
  return {ready=true,waiting=false,art=art,inLevel=field,onMap=not field,
    current=levelName(w,math.min(l,9)),location=field and "IN LEVEL" or "WORLD MAP",
    stars=stars,reds=reds,flowers=flowers,counters=counters,
    liveScore=heroNum,heroLabel=heroLabel,lives=tostring(mem.u8(0x0300627E)),
    hint=hint,world=world,worldTitle="WORLD "..(world+1),worlds=worlds,levels=rows,
    selectedLevel=picked.label,selectedScore=picked.score,selectedStatus=picked.status,
    total=tostring(total).."/1000",perfect=tostring(perfect).."/10",cleared=tostring(cleared).." / 10",
    slots=slots,itemName=name,itemDesc=desc,itemCount=tostring(count).." / 9",
    alert=alert,alertId=alertId,showAlert=ttl>0 and tonumber(ui.dismiss)~=alertId}
end
