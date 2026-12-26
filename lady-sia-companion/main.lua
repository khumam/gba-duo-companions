-- Koyote Lab | Royal Chronicle v0.9.1 | read-only
local regions={
 {name='Athorre',stages={'Castle','Village Algambiade','City Merrion',"T'soa Airport"},boss='Pelican',bonus='Castle'},
 {name='Peripheral Realms',stages={'Water Kingdom','Fire Realm','Air Kingdom','Snowy Mountain'},boss='Walrus',bonus='Snowy Mountain'},
 {name='Myriade',stages={'Elven Forest','Gremlins Machine','Library',"Sia's Palace"},boss='Fox Lady',bonus='Library'},
 {name='Callyge',stages={'Turtle Village','Seaport',"T'soa Camp",'Fortifications'},boss='Onimen',bonus='Seaport'}
}
local themeNames={'Athorre Castle','Elven Garden','Fire Realm','Air Kingdom','Water Kingdom','Royal Plum'}
local themeKeys={'castle','garden','fire','air','water','plum'}
-- v0.8: 'Auto' (the default) follows the stage being played: per region, stages 1-4, bonus, boss
local STAGE_THEME={{'castle','garden','castle','air','castle','air'},{'water','fire','air','air','air','water'},
 {'garden','fire','plum','plum','plum','plum'},{'garden','water','fire','castle','water','fire'}}
local themePick,autoTheme=0,1          -- 0 = Auto, 1-6 = a fixed theme; autoTheme = the last stage's theme
local spells={
 {name='Water',combo='LEFT  UP  RIGHT  A+B',desc='Protection from enemy attacks.'},
 {name='Fire',combo='UP  LEFT  DOWN  A+B',desc='Damages enemies on screen.'},
 {name='Air',combo='LEFT  DOWN  RIGHT  A+B',desc='Defeats one visible enemy.'}
}
local bossTips={'Pelican: observe the attack pattern and wait for an opening.','Walrus: weaken the bridge with ground pounds and lure the boss onto it.','Fox Lady: avoid projectiles and wolves; strike when an opening appears.','Onimen: in the scripted beast form, move the block onto the central switch to lower the barrier.'}
local hints={['1:1']='Check rooftops and ladders for the first prisoner.',['1:2']='Explore the well and the wall near the platform-control lever.',['2:4']='Check the bottom of the snowy chasm before racing down the slope.',['3:1']='Look for a concealed bridge between elevated platforms.',['3:4']='Investigate invisible platforms above the grassy area.',['4:1']='Check interiors reached from balconies and rooftops.'}
-- Separate live RAM, journal browsing and reference selection. No memory writes.
local page,questRegion,questStage,theme='play',1,nil,1
local guide,lab,hintsOn='normal',false,false
local frame,styleArt=true,false
local records,bosses,iconSpecs,iconImages={},{},{},{}
local roles={'Sia','Health','Magic','Diamond','Prisoner','Lives','Sword','Ring','Water','Fire','Air','Sasquatch','Griffin','Boss'}
local role=1; local objIndex=0; local artMode='obj';local mapLayer=0
local zoom=2;local worldView=nil;local world=nil;local tick=0;local trimImage=nil;local mapImage,mapNote,artImage,artNote=nil,'Waiting for terrain',nil,'Select a visible original sprite piece.'
local graphics=nil
if pack and pack.require then local ok,v=pcall(pack.require,'graphics');if ok and type(v)=='table' then graphics=v end end
if pack and pack.require then local ok,v=pcall(pack.require,'world');if ok and type(v)=='table' then world=v end end
-- v0.7: the game's own font and gold frame, drawn from the ROM (siaui.lua)
local siaui=nil
if pack and pack.require then local ok,v=pcall(pack.require,'siaui');if ok and type(v)=='table' then siaui=v end end
local WORK_PER_UPDATE=120000     -- instructions' worth of decoding per update (the app allows 1,000,000 and 25 ms)
local TABS={{'play','PLAY'},{'quest','QUEST'},{'map','MAP'},{'guide','GUIDE'},{'settings','SETTINGS'}}
local TITLE_SCALE,TAB_SCALE=1.375,1.1875   -- dp per GBA pixel for the game-font title and tab labels
local function wrap(n,max) return (n-1)%max+1 end
local function asset(n) return 'asset:'..n..'.png' end
local function range(v,m) return type(v)=='number' and v>=0 and v<=m and v%1==0 end
local function read(fn,a) if not fn then return nil end;local ok,v=pcall(fn,a);if ok and range(v,4294967295) then return v end end
local function sample() return {hp=read(mem.u16,0x03001E08),magic=read(mem.u16,0x03001D58),gems=read(mem.u16,0x03001E0C),rescues=read(mem.u16,0x03001D80),timer=read(mem.u16,0x03001DEC),stage=read(mem.u16,0x03000B50),stageHigh=read(mem.u16,0x03000B52),campaignRegion=read(mem.u16,0x0300007A),campaignSlot=read(mem.u16,0x030000B8)} end
local function valid(r) return r and range(r.hp,5) and range(r.magic,25) and range(r.gems,25) and range(r.rescues,5) end
local function score(r) return 5*r.hp+r.magic+r.gems+5*r.rescues end
local function key(r,s) return r..':'..s end
local function name(r,s) return s==5 and regions[r].bonus..' (bonus)' or s==6 and regions[r].boss..' (boss)' or regions[r].stages[s] end
local function delta(n) n=tonumber(n);return n and n%1==0 and math.max(-128,math.min(128,n)) or 0 end
-- ROM 08007D98, 08007DFC, 08007E08: campaign region and slot, not scene ID.
local function current(r)
 if not range(r.campaignRegion,3) or not range(r.campaignSlot,6) or r.campaignSlot<1 or r.stageHigh~=0 or not range(r.stage,64) then return nil end
 -- Menus and cutscenes may retain the campaign selection. Do not label them as active stages.
 if not ((r.stage>=16 and r.stage<=51) or r.stage==57 or r.stage==58 or r.stage==59) then return nil end
 local slot=r.campaignSlot;return {r=r.campaignRegion+1,s=slot==5 and 6 or slot==6 and 5 or slot}
end
local function raw(v) return v and string.format('0x%04X / %d',v,v) or 'unavailable' end
local function label(v,max) return (range(v,max) and tostring(v) or '--')..' / '..max end
local function protected(f,...)
 if type(f)~='function' then return nil,'Graphics API unavailable' end
 local ok,a,b=pcall(f,...);if ok then return a,b end;return nil,'Graphics read failed safely'
end
function probe() if game.code~='ALDE' or (game.version~=nil and game.version~=0) then return false,'Lady Sia USA revision 0 required' end;return true end
actions={}
function actions.page(n) if ({play=true,quest=true,map=true,guide=true,settings=true})[n] then if n=='quest' and page~='quest' and not questStage then local c=current(sample());if c then questRegion=c.r end end;page=n;tick=0 end end
function actions.region(n) questRegion=wrap(questRegion+delta(n),4);questStage=nil end
function actions.openQuest(s) s=tonumber(s);if range(s,6) and s>=1 then questStage=s;page='quest' end end
function actions.questBack() questStage=nil;page='quest' end
-- User-confirmed completion records, never inferred from live projected score.
function actions.recordFinal(n)
 if not questStage or questStage==6 then return end
 n=tonumber(n);if range(n,100) then local k=key(questRegion,questStage);records[k]=math.max(records[k] or 0,n) end
end
function actions.markBoss() if questStage==6 then bosses[questRegion]=not bosses[questRegion] end end
function actions.theme(n) themePick=(themePick+delta(n))%(#themeKeys+1) end
function actions.toggleFrame() frame=not frame end
function actions.toggleFallback() styleArt=not styleArt end
function actions.toggleHint() hintsOn=not hintsOn end
function actions.toggleLab() lab=not lab;tick=0 end
function actions.guide(n) if ({normal=true,beast=true,flight=true,boss=true})[n] then guide=n end end
-- 0.9.1: map modes 1 follow 2x, 2 follow 1x, 3 explore (the whole level: pinch to zoom, drag to move)
function actions.mode(n) n=tonumber(n);if n and n>=1 and n<=3 then zoom=n;tick=0 end end
function actions.zoom(n) zoom=math.max(1,math.min(3,zoom+delta(n)));tick=0 end
function actions.layer(n) mapLayer=(mapLayer+delta(n))%4;tick=0 end
function actions.object(n) objIndex=(objIndex+delta(n))%128;tick=0 end
function actions.artMode(n) if n=='bg' or n=='obj' then artMode=n;tick=0 end end
function actions.role(n) role=wrap(role+delta(n),#roles) end
local function updateArt()
 tick=tick+1
 if world then
  -- 0.8.2: a work allowance per update (world.lua): decoding waits for a later update instead of overrunning the app's
  -- per-update limit, which blanks the whole companion screen
  if world.tick then world.tick(WORK_PER_UPDATE) end
  -- 0.9.1: every update, so each picture is asked for again before the app can have dropped it (cheap when it hasn't)
  do local ok,v=pcall(world.icons);if ok then for k,img in pairs(v) do iconImages[k]=img end end end
  do local v=protected(world.portrait);if v then iconImages.Sia=v end end
  if page=='map' and tick%2==0 then   -- v0.8: not on the icons' update (tick 1)
   if zoom==3 then worldView,mapNote=protected(world.explore,ui and ui.mapz)
   else worldView,mapNote=protected(world.map,zoom) end
   mapImage=worldView and (worldView.image or (worldView.ready and worldView.ready>0 and 'pieces')) or nil
  end
 else mapImage=nil;mapNote='World module unavailable' end
 if graphics and tick%15==1 then trimImage=protected(graphics.trim,0) end
 if graphics and page=='settings' and lab and tick%5==1 then artImage,artNote=protected(artMode=='obj' and graphics.object or graphics.background,artMode=='obj' and objIndex or mapLayer) end
end
function update(ui)
 local r=sample();local c=current(r);local active=valid(r);local isBoss=c and c.s==6 or false
 local scored=active and not isBoss;local points=scored and score(r) or 0
 if c and STAGE_THEME[c.r] then local k=STAGE_THEME[c.r][c.s];for i,v in ipairs(themeKeys) do if v==k then autoTheme=i end end end
 theme=themePick==0 and autoTheme or themePick
 updateArt()
 local d={version='0.9.1',stageName=c and name(c.r,c.s) or 'Waiting for current stage',regionName=c and regions[c.r].name or 'Live tracking',trackingStatus=active and 'LIVE' or 'Reading game...',healthLabel=label(r.hp,5),magicLabel=label(r.magic,25),gemsLabel=label(r.gems,25),rescuesLabel=label(r.rescues,5),scoreLabel=scored and points..' / 100' or '-- / 100',scoreValue=points,lostLabel=scored and (100-points)..' points missing' or 'Awaiting valid stage readings',showScore=not isBoss,showBoss=isBoss,bossTip=bossTips[c and c.r or questRegion],themeLabel=(themePick==0 and 'Auto: ' or '')..themeNames[theme],themeFrame=asset('frame-'..themeKeys[theme]),themeSwatch=asset('swatch-'..themeKeys[theme]),showFrame=frame and styleArt,frameLabel=frame and 'Decorative rim ON' or 'Decorative rim OFF',fallbackLabel=styleArt and 'Illustrated fallback ON' or 'Illustrated fallback OFF',styleArt=styleArt,rawHealth=raw(r.hp),rawMagic=raw(r.magic),rawGems=raw(r.gems),rawRescues=raw(r.rescues),rawTimer=raw(r.timer),rawStage=raw(r.stage).." | Region "..raw(r.campaignRegion).." | Slot "..raw(r.campaignSlot),showHint=hintsOn,hintLabel=hintsOn and 'Hide hint' or 'Reveal hint',hintText=c and (hints[key(c.r,c.s)] or 'No verified secret hint for this stage.') or 'Waiting for an active campaign stage.',lab=lab,labLabel=lab and 'Hide developer lab' or 'Open developer lab',mapReady=mapImage~=nil,mapMissing=mapImage==nil,mapImage=(zoom~=3 and mapImage) or asset('blank'),mapNote=mapNote or 'Local terrain only',artReady=artImage~=nil,artImage=artImage or asset('blank'),artNote=artNote or 'Original graphics lab',layerLabel='BG '..mapLayer,objLabel='OAM '..objIndex,artBg=artMode=='bg',artObj=artMode=='obj',roleLabel=roles[role],captureStatus=iconSpecs[roles[role]] and 'Original piece captured (session)' or 'Not captured',questRegionName=regions[questRegion].name,questList=questStage==nil,questDetail=questStage~=nil}
 for _,k in ipairs({'play','quest','map','guide','settings'}) do d['page_'..k]=page==k;d['nav_'..k]=page==k end
 for _,k in ipairs(themeKeys) do d['theme_'..k]=themeKeys[theme]==k end
 for _,k in ipairs({'normal','beast','flight','boss'}) do d['guide_'..k]=guide==k end
 for i=1,20 do d['scoreSeg'..i]=scored and points>=i*5 or false end
 d.originalTrim=trimImage or asset('blank');d.hasTrim=trimImage~=nil
 for _,k in ipairs(roles) do d['icon'..k]=iconImages[k] or asset('blank');d['has'..k]=iconImages[k]~=nil end
 d.mapBackground=worldView and worldView.background or asset('blank');d.mapBackgroundReady=mapImage~=nil and worldView~=nil and worldView.background~=nil
 local mz=tonumber(ui and ui.mapz) or 1
 d.mapZoom=zoom==3 and string.format('x%.1f',mz) or ({'2x','1x'})[zoom]
 d.followMode=zoom~=3;d.exploreMode=zoom==3;d.mode1=zoom==1;d.mode2=zoom==2;d.mode3=zoom==3
 d.mapHelp=zoom==3 and 'Pinch to zoom · drag to move' or 'Follows Sia'
 local function px_(v) return string.format('%.1fpx',v or 0) end
 local wv=worldView
 d.mapImgL=px_(wv and wv.imgLeft or 0);d.mapImgT=px_(wv and wv.imgTop or 0);d.mapImgW=px_(wv and wv.imgW or 480);d.mapImgH=px_(wv and wv.imgH or 264)
 d.camVisible=(wv and wv.cam and wv.cam.show and mapImage~=nil) and true or false
 d.camB=px_(wv and wv.cam and wv.cam.b or 2);d.camL=px_(wv and wv.cam and wv.cam.x);d.camT=px_(wv and wv.cam and wv.cam.y);d.camW=px_(wv and wv.cam and wv.cam.w);d.camH=px_(wv and wv.cam and wv.cam.h)
d.actorCount=worldView and #worldView.actors or 0
 d.worldPosition=worldView and string.format('Sia %d,%d | Level %d×%d px | %d loaded | %s',math.floor(worldView.player.x),math.floor(worldView.player.y),worldView.levelW,worldView.levelH,#worldView.actors,zoom==3 and 'explore' or 'follow') or (mapNote or 'Waiting for level data')
 -- 0.9: every object on the map is its own sprite from the ROM, over a ring in its kind's colour
 local blank,shown=asset('blank'),mapImage~=nil
 local ROLES={'Sia','Enemy','Hazard','Gem','Prisoner','Pickup'}
 for i=1,65 do local a=shown and worldView and worldView.slots[i];local k='actor'..i
  if a then
   d[k..'Visible']=true;d[k..'Ring']=a.role~='Pickup';d[k..'Image']=a.image or blank
   d[k..'X']=px_(a.x);d[k..'Y']=px_(a.y);d[k..'W']=px_(a.w);d[k..'H']=px_(a.h)
   d[k..'RX']=px_(a.ringX);d[k..'RY']=px_(a.ringY);d[k..'RW']=px_(a.ringW);d[k..'RH']=px_(a.ringH);d[k..'RB']=px_(a.ringB or 2)
   for _,r in ipairs(ROLES) do d[k..r]=a.role==r end
  else
   d[k..'Visible']=false;d[k..'Ring']=false;d[k..'Image']=blank
   d[k..'X']='0px';d[k..'Y']='0px';d[k..'W']='0px';d[k..'H']='0px';d[k..'RX']='0px';d[k..'RY']='0px';d[k..'RW']='0px';d[k..'RH']='0px';d[k..'RB']='2px'
   for _,r in ipairs(ROLES) do d[k..r]=false end
  end
 end
 local n=wv and wv.counts or {}
 d.legendEnemy='Enemies '..(n.Enemy or 0);d.legendGem='Gems '..(n.Gem or 0);d.legendPrisoner='Prisoners '..(n.Prisoner or 0);d.legendHazard='Hazards '..(n.Hazard or 0)
 -- explore: the level's pieces inside the zoomable box
 for i=1,24 do local pc=zoom==3 and wv and wv.pieces and wv.pieces[i];local k='piece'..i
  if pc and pc.image then d[k..'Visible']=true;d[k..'Image']=pc.image;d[k..'X']=px_(pc.x);d[k..'Y']=px_(pc.y);d[k..'W']=px_(pc.w);d[k..'H']=px_(pc.h)
  else d[k..'Visible']=false;d[k..'Image']=blank;d[k..'X']='0px';d[k..'Y']='0px';d[k..'W']='0px';d[k..'H']='0px' end
 end
 d.runAdvice=scored and (points==100 and 'All four projected targets met.' or ('Missing: '..(5-r.hp)..' HP / '..(25-r.magic)..' magic / '..(25-r.gems)..' diamonds / '..(5-r.rescues)..' rescues')) or 'Live reads continue automatically.'
 d.hpPoints=scored and (r.hp*5)..' / 25' or '-- / 25';d.magicPoints=scored and r.magic..' / 25' or '-- / 25';d.gemPoints=scored and r.gems..' / 25' or '-- / 25';d.rescuePoints=scored and (r.rescues*5)..' / 25' or '-- / 25'
 local total,rp,bonus,bcount=0,0,0,0
 for ri=1,4 do for si=1,4 do if records[key(ri,si)]==100 then total=total+1;if ri==questRegion then rp=rp+1 end end end;if records[key(ri,5)]==100 then bonus=bonus+1 end;if bosses[ri] then bcount=bcount+1 end end
 for si=1,6 do local best=records[key(questRegion,si)];d['questName'..si]=name(questRegion,si);d['questResult'..si]=si==6 and (bosses[questRegion] and 'Marked cleared' or 'Not recorded') or (best and best..' / 100 (manual)' or 'Not recorded');d['questCurrent'..si]=c and c.r==questRegion and c.s==si or false end
 d.overallProgress=total..'/16 regular perfect | '..bonus..'/4 bonus perfect | '..bcount..'/4 bosses';d.regionProgress=rp..'/4 perfect';d.bonusStatus=rp==4 and 'Bonus requirement met (manual records)' or 'Four regular perfect scores needed'
 local q=questStage or 1;d.detailName=name(questRegion,q);d.detailBoss=q==6;d.detailRegular=q~=6;d.detailResult=d['questResult'..q];d.detailHint=hints[key(questRegion,q)] or 'Explore alternate routes; no verified location-specific hint yet.';d.detailBossTip=bossTips[questRegion];d.linkLabel=c and c.r==questRegion and c.s==q and 'Current stage · automatic' or 'Journal entry · live stage tracked separately';d.detailBossLabel=bosses[questRegion] and 'Undo manual boss record' or 'Mark boss cleared'
 -- v0.7: game-font title and tab labels, ROM frame (nil on apps before 1.0.5: the plain stylesheet look takes over)
 if siaui then
  d.siaFrame=frame and siaui.backdrop(world) or nil;d.hasSiaFrame=d.siaFrame~=nil;d.art=d.hasSiaFrame
  local img,w=siaui.text(d.stageName,'gold');d.titleImg=img;d.titleW=string.format('%.1fpx',w*TITLE_SCALE);d.hasTitleImg=img~=nil;d.noTitleImg=img==nil
  local allTabs=true
  for _,t in ipairs(TABS) do local k=t[1];local im,tw=siaui.text(t[2],page==k and 'bright' or 'dim');d['tabImg_'..k]=im;d['tabW_'..k]=string.format('%.1fpx',tw*TAB_SCALE);if not im then allTabs=false end end
  d.tabImages=allTabs;d.tabTexts=not allTabs
 else d.hasTitleImg=false;d.noTitleImg=true;d.tabImages=false;d.tabTexts=true end
 return d
end
