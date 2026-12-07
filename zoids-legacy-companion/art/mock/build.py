import base64,subprocess,os
def b(n): return 'data:image/png;base64,'+base64.b64encode(open(n,'rb').read()).decode()
I={n:b(n+'.png') for n in ['berserk','leena','van','liger','ped']}
def nav(on):
    t=['STATUS','TEAM','ITEMS','PILOT','MORE']
    h='<div class="nav">'+''.join(f'<div class="tab{" on" if x==on else ""}">{x}</div>' for x in t)
    h+=f'<div class="gear{" on" if on=="SET" else ""}"><svg viewBox="0 0 24 24"><path d="M12 8.5a3.5 3.5 0 100 7 3.5 3.5 0 000-7zM10.4 2h3.2l.5 2.6 1.6.7 2.2-1.5 2.3 2.3-1.5 2.2.7 1.6 2.6.5v3.2l-2.6.5-.7 1.6 1.5 2.2-2.3 2.3-2.2-1.5-1.6.7-.5 2.6h-3.2l-.5-2.6-1.6-.7-2.2 1.5-2.3-2.3 1.5-2.2-.7-1.6L2 13.6v-3.2l2.6-.5.7-1.6-1.5-2.2 2.3-2.3 2.2 1.5 1.6-.7z" fill="currentColor"/></svg></div></div>'
    return h
def scr(title,on,body,bg=''):
    return f'<div class="scr"><div class="pg">{body}</div>{nav(on) if on else ""}</div>'
def strip(l,r='',lt=''):
    return f'<div class="w strip"><span class="ttl">{l}</span><span class="r">{r}</span></div>'
def pos(x,y,w,h,inner,cls=''): return f'<div class="w {cls}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px">{inner}</div>'
S=[]
S.append(('WAITING','<div class="scr wait"><div class="wn">ZOIDS LEGACY</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div>'))
# STATUS: identity strip, sprite hero 3/5, HP focal, stat column narrow, bottom band
S.append(('STATUS',scr('', 'STATUS',
 strip('BerserkFury Z','&lt;  1 / 6  &gt;')+
 pos(0,46,318,192,f'<div class="tag">ZOIDS</div><img class="px hero" src="{I["berserk"]}" style="width:198px;left:60px;top:26px"><div class="sub" style="position:absolute;left:12px;bottom:8px">Pilot <b>Leena</b></div><div class="badge">L</div>')+
 pos(324,46,170,106,'<div class="tag">HP</div><div class="focal">2098</div><div class="sub">of 2098</div><div class="bar"><i style="width:100%"></i></div>')+
 pos(324,158,170,80,'<div class="tag">EP / CP</div><div class="two"><span>56</span><span>45<small>/56</small></span></div><div class="sub">GEP 24 &nbsp; TP 26</div>')+
 pos(0,244,230,84,'<div class="tag">BATTLE</div><div class="g3"><span>SP<b>678</b></span><span>MM<b>253</b></span><span>IV<b>2333</b></span></div>')+
 pos(236,244,258,84,'<div class="tag">DEFENCE</div><div class="g4"><span>DF<b>230</b></span><span>AM<b>99</b></span><span>DCP<b>1870</b></span><span>SR<b>1655</b></span></div>')+
 pos(0,334,494,34,'<div class="chips"><span>CLV 28</span><span>SIZE L</span><span class="acc">Assist · Armor Plus</span><span class="more">WEAPONS &gt;</span></div>','slim')
)))
# TEAM: 3x2 pedestal formation + narrow pilot window
ped=lambda n,hp,sel=False:f'<div class="ped{" sel" if sel else ""}"><img class="px" src="{I["berserk"]}"><span class="hpb">HP {hp}</span><span class="num">{n}</span></div>'
S.append(('TEAM',scr('', 'TEAM',
 strip('Party List','6 / 6')+
 '<div class="pedgrid" style="top:46px">'+ped(1,'2098',True)+ped(2,'2110')+ped(3,'2063')+ped(4,'2530')+ped(5,'2561')+ped(6,'2188')+'</div>'+
 pos(0,266,296,108,f'<img class="px face" src="{I["leena"]}" style="width:84px;left:14px;top:10px"><div class="tag" style="left:122px">PILOT</div><div class="name" style="position:absolute;left:122px;top:30px">Leena</div><div class="sub" style="position:absolute;left:122px;top:58px">Lv 99 · Random</div><div class="sub" style="position:absolute;left:122px;top:76px">BerserkFury Z · L</div>')+
 pos(302,266,192,108,'<div class="tag">FORMATION</div><div class="btnrow"><span class="btn on">SWAP</span><span class="btn">SET</span></div><div class="sub" style="margin-top:6px">Tap two Zoids to swap</div>')
)))
# ITEMS
it=lambda n,c,s=False:f'<div class="row{" sel" if s else ""}"><span>{n}</span><b>×{c}</b></div>'
S.append(('ITEMS',scr('', 'ITEMS',
 strip('Item-List','3 / 3')+
 pos(0,46,296,172,it('CA Ion S',99,True)+it('CA Ion M',99)+it('CA Ion L',7),'list')+
 pos(302,46,192,232,f'<div class="tag">INFORMATION</div><div class="focal s">50</div><div class="sub">Recovers up to 50 HP.</div><img class="px" src="{I["berserk"]}" style="width:96px;position:absolute;left:48px;bottom:34px"><div class="sub" style="position:absolute;left:12px;bottom:8px">HP 2098 / 2098</div>')+
 pos(0,284,494,90,'<div class="tag">USE ON</div><div class="chiprow"><span class="c on">1</span><span class="c">2</span><span class="c">3</span><span class="c">4</span><span class="c">5</span><span class="c">6</span></div>','slim')
)))
# PILOT
S.append(('PILOT',scr('', 'PILOT',
 strip('Leena','Pilot 47 &nbsp;&nbsp; &lt; &gt;')+
 pos(0,46,208,236,f'<img class="px" src="{I["leena"]}" style="width:144px;left:32px;top:16px;position:absolute"><div class="sub" style="position:absolute;left:12px;bottom:8px">Type · Random</div>')+
 pos(214,46,280,148,'<div class="tag">GROWTH</div><div class="g2"><span>HP<b>+251%</b></span><span>MM<b>+182%</b></span><span>DCP<b>+231%</b></span><span>SR<b>+231%</b></span><span>HR<b>+235%</b></span></div>')+
 pos(214,200,280,82,'<div class="tag">LEVEL</div><div class="lvl"><b>99</b><span>EXP 99999999<br>NEXT 0</span></div>')+
 pos(0,288,494,70,'<div class="tag">SKILLS</div><div class="sub">Shtg expt +40% &nbsp; Empathy makes strong Zoids.</div>','slim')
)))
# MORE
tile=lambda n,s:f'<div class="tile"><div class="ic">{s}</div><span>{n}</span></div>'
S.append(('MORE',scr('', 'MORE',
 strip('More','')+
 '<div class="tiles">'+tile('ZI DATA','<svg viewBox="0 0 24 24"><path d="M3 15l4-6h6l2 3h6v6H3z"/></svg>')+tile('WEAPONS','<svg viewBox="0 0 24 24"><path d="M3 21l9-9M12 12l3-9 6 6-9 3z"/></svg>')+tile('COMMANDS','<svg viewBox="0 0 24 24"><path d="M4 5h16M4 12h16M4 19h10"/></svg>')+tile('DATABASE','<svg viewBox="0 0 24 24"><ellipse cx="12" cy="6" rx="8" ry="3"/><path d="M4 6v12c0 2 4 3 8 3s8-1 8-3V6"/></svg>')+tile('PARTS','<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/></svg>')+tile('PILOTS','<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 4-6 8-6s8 2 8 6"/></svg>')+'</div>'+
 pos(0,300,494,64,'<div class="tag">TAB BAR</div><div class="sub">Pick the five pages on the bar.</div><div class="btn on" style="position:absolute;right:12px;top:20px">EDIT</div>','slim')
)))
# DATABASE (hero)
S.append(('DATABASE · ZOIDS DATA',scr('', 'MORE',
 strip('Shield Liger','106 / 151 &nbsp; &lt; &gt;')+
 pos(0,46,494,200,f'<img class="px" src="{I["liger"]}" style="width:476px;position:absolute;left:9px;top:8px;height:184px;object-fit:cover"><div class="badge" style="left:12px;right:auto;bottom:12px;top:auto">Republic Army</div>','heroimg')+
 pos(0,252,300,122,'<div class="tag">SPEC</div><div class="g3 v"><span>LENGTH<b>21.6m</b></span><span>WEIGHT<b>92.0t</b></span><span>SPEED<b>250</b></span></div>')+
 pos(306,252,188,122,'<div class="tag">NOTE</div><div class="sub">Lion for high-speed combats</div>')
)))
# SETTINGS
sr=lambda a,b_,v,on=False:f'<div class="srow"><div><b>{a}</b><i>{b_}</i></div><span class="{"on" if on else ""}">{v}</span></div>'
S.append(('SETTINGS',scr('', 'SET',
 strip('Settings','ZOIDS LEGACY &nbsp; 76%')+
 pos(0,46,494,206,sr('WIDE VIEW','Extends the map on the upper screen.','OFF')+sr('GAME CHANGES','Lets the pack use items in the game.','OFF')+sr('TEAM STRIP','Formation shortcuts on Status.','ON',True),'list')
)))
css='''@font-face{font-family:J;src:url(Jersey10-Regular.ttf)}
*{box-sizing:border-box;margin:0}
body{background:#0b1f1d;font-family:J;display:grid;grid-template-columns:repeat(4,538px);gap:26px 22px;padding:26px;width:max-content;color:#394239;image-rendering:pixelated}
.cell h4{color:#9fd9c9;font:400 20px J;letter-spacing:2px;margin:0 0 8px}
.scr{position:relative;width:538px;height:468px;background:linear-gradient(#0f4a45,#13675d);overflow:hidden}
.pg{position:absolute;left:22px;top:20px;width:494px;height:374px}
.w{position:absolute;background:#e7f7d6;border:2px solid #424242;padding:10px 12px}
.strip{left:0;top:0;width:494px;height:38px;display:flex;justify-content:space-between;align-items:center;padding:0 12px}
.ttl{font-size:28px;color:#592ab5}.r{font-size:22px;color:#505b4d}
.tag{font-size:18px;color:#592ab5;letter-spacing:1px}
.w .tag{position:absolute;left:12px;top:6px}
.focal{font-size:62px;line-height:1;color:#394239;position:absolute;left:12px;top:26px}.focal.s{top:32px;font-size:58px;color:#592ab5}
.w>.sub,.sub{font-size:20px;color:#505b4d}.sub b{color:#394239;font-weight:400}
.w>.focal+.sub{position:absolute;left:12px;top:80px}.bar{display:none}
.bar{position:absolute;left:12px;right:12px;bottom:10px;height:8px;background:#c4d8b0;border:2px solid #424242}.bar i{display:block;height:100%;background:#592ab5}
.two{position:absolute;left:12px;top:22px;font-size:34px;display:flex;gap:26px;line-height:1}.two small{font-size:20px;color:#505b4d}
.w .two~.sub{position:absolute;left:12px;bottom:6px;font-size:18px}
.g3,.g4,.g2{position:absolute;left:12px;right:12px;top:28px;display:flex;gap:10px;font-size:20px;color:#505b4d}
.g3 span,.g4 span{flex:1;display:flex;flex-direction:column}.g3 b,.g4 b{font-weight:400;font-size:32px;color:#394239;line-height:1}
.g4 b{font-size:28px}.g3.v b{font-size:30px}
.g2{flex-wrap:wrap;gap:4px 14px}.g2 span{width:calc(50% - 8px);display:flex;justify-content:space-between;font-size:22px;border-bottom:1px dashed #697a64;padding-bottom:2px}.g2 b{font-weight:400;color:#394239}
.chips{display:flex;gap:16px;align-items:center;height:100%;font-size:22px;margin-top:-2px}.chips .acc{color:#592ab5}.chips .more{margin-left:auto;color:#592ab5}
.slim{padding:0 12px}
.slim .chips{margin-top:0}
.hero{position:absolute}.w .tag+.sub,.w .tag+.btnrow{margin-top:22px}.px{image-rendering:pixelated}
.badge{position:absolute;right:12px;top:10px;background:#592ab5;color:#e7f7d6;font-size:20px;padding:0 8px}
.pedgrid{position:absolute;left:0;width:494px;height:214px;display:grid;grid-template-columns:repeat(3,1fr);grid-template-rows:1fr 1fr;gap:6px}
.ped{position:relative;background:#e7f7d6;border:2px solid #424242;overflow:hidden}.ped.sel{border-color:#592ab5;box-shadow:inset 0 0 0 2px #592ab5}
.ped>img:first-child{position:absolute;left:50%;margin-left:-48px;top:10px;width:96px}.plat{position:absolute;left:20px;top:40px}.plat img{width:128px;position:absolute;left:0;top:0}
.hpb{position:absolute;left:8px;bottom:4px;font-size:20px;color:#394239}.num{position:absolute;right:6px;top:2px;font-size:20px;color:#592ab5}
.name{font-size:32px;color:#394239}
.btnrow{display:flex;gap:8px;margin-top:30px}.btn{border:2px solid #424242;padding:2px 14px;font-size:22px;background:#d3e6c0}.btn.on{background:#592ab5;color:#e7f7d6;border-color:#592ab5}
.list{padding:8px 10px}.row{display:flex;justify-content:space-between;align-items:center;height:48px;padding:0 10px;font-size:28px;border-bottom:1px dashed #697a64}.row b{font-weight:400;color:#505b4d}
.row.sel{background:#d3e6c0;outline:2px solid #592ab5;outline-offset:-2px;color:#592ab5;border-bottom:none}.row.sel b{color:#592ab5}
.chiprow{position:absolute;left:12px;right:12px;top:30px;display:flex;gap:8px}.c{flex:1;height:44px;border:2px solid #424242;background:#d3e6c0;display:grid;place-items:center;font-size:28px}.c.on{background:#592ab5;color:#e7f7d6;border-color:#592ab5}
.lvl{position:absolute;left:12px;top:26px;display:flex;gap:18px;align-items:center}.lvl b{font-weight:400;font-size:50px;color:#592ab5;line-height:1}.lvl span{font-size:20px;color:#505b4d;line-height:1.1}
.tiles{position:absolute;left:0;top:46px;width:494px;height:244px;display:grid;grid-template-columns:repeat(3,1fr);grid-template-rows:1fr 1fr;gap:6px}
.tile{background:#e7f7d6;border:2px solid #424242;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;font-size:24px;color:#394239}.tile:first-child{border-color:#592ab5;color:#592ab5}
.ic svg{width:48px;height:48px;fill:none;stroke:#592ab5;stroke-width:2;stroke-linecap:square}.tile .ic svg{stroke:currentColor}
.heroimg{padding:0;overflow:hidden}
.srow{display:flex;justify-content:space-between;align-items:center;height:64px;border-bottom:1px dashed #697a64;padding:0 6px}.srow b{font-weight:400;font-size:26px;display:block}.srow i{font-style:normal;font-size:19px;color:#505b4d}.srow span{font-size:26px;color:#505b4d;border:2px solid #424242;padding:2px 14px;background:#d3e6c0}.srow span.on{color:#e7f7d6;background:#592ab5;border-color:#592ab5}
.nav{position:absolute;left:22px;right:22px;bottom:18px;height:54px;display:flex;gap:6px}
.tab{flex:1;background:#e7f7d6;border:2px solid #424242;display:grid;place-items:center;font-size:23px;color:#505b4d;opacity:.8}
.tab.on{opacity:1;color:#592ab5;box-shadow:inset 0 -5px 0 #592ab5}
.gear{width:54px;background:#e7f7d6;border:2px solid #424242;display:grid;place-items:center;color:#505b4d;opacity:.8}.gear svg{width:30px;height:30px}.gear.on{color:#592ab5;opacity:1;box-shadow:inset 0 -5px 0 #592ab5}
.wait{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}
.wn{font-size:28px;line-height:31px;color:#b9a2ff;letter-spacing:1px}.ws{font-size:18px;color:#9fd9c9;margin-top:6px}
.open{position:absolute;bottom:34px;background:#e7f7d6;border:2px solid #424242;color:#592ab5;font-size:26px;padding:4px 30px}
'''
html='<html><head><meta charset=utf-8><style>'+css+'</style></head><body>'+''.join(f'<div class="cell"><h4>{n}</h4>{h}</div>' for n,h in S)+'</body></html>'
open('mock.html','w').write(html)
subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser','--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=1','--window-size=2300,1100','--screenshot=/tmp/zl_mock.png','file://'+os.path.abspath('mock.html')],capture_output=True)
