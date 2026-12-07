import base64, subprocess, os
def b(n): return 'data:image/png;base64,'+base64.b64encode(open(n+'.png','rb').read()).decode()
I={n:b(n) for n in ['fenix','map']+[f'w{i}' for i in range(1,10)]+[f's{i}' for i in range(1,9)]+[f'i{i}' for i in range(1,7)]}
def im(k,w,cls='px'): return f'<img class="{cls}" src="{I[k]}" style="width:{w}px;height:{w if k!="fenix" and k!="map" else "auto"}px">'
GEAR='<svg viewBox="0 0 24 24"><path d="M12 8.5a3.5 3.5 0 100 7 3.5 3.5 0 000-7zM10.4 2h3.2l.5 2.6 1.6.7 2.2-1.5 2.3 2.3-1.5 2.2.7 1.6 2.6.5v3.2l-2.6.5-.7 1.6 1.5 2.2-2.3 2.3-2.2-1.5-1.6.7-.5 2.6h-3.2l-.5-2.6-1.6-.7-2.2 1.5-2.3-2.3 1.5-2.2-.7-1.6L2 13.6v-3.2l2.6-.5.7-1.6-1.5-2.2 2.3-2.3 2.2 1.5 1.6-.7z" fill="currentColor"/></svg>'
def nav(on):
    t=['STATUS','ARMS','SPIRITS','ITEMS','MAP']
    return '<div class="nav">'+''.join(f'<div class="tab{" on" if x==on else ""}">{x}</div>' for x in t)+f'<div class="gear{" on" if on=="SET" else ""}">{GEAR}</div></div>'
def scr(on,body): return f'<div class="scr"><div class="pg">{body}</div>{nav(on)}</div>'
def strip(l,r=''): return f'<div class="w strip"><span class="ttl">{l}</span><span class="r">{r}</span></div>'
def seg(items,sel): return '<div class="seg">'+''.join(f'<span class="{"on" if x==sel else ""}">{x}</span>' for x in items)+'</div>'
S=[]
S.append(('WAITING','<div class="scr wait"><div class="wn">SWORD OF MANA</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div>'))
# STATUS
wn=[99,0,99,99,99,99,99,99,99]
wg=''.join(f'<div class="ic{" dim" if wn[i]==0 else ""}">{im(f"w{i+1}",30)}<b>{wn[i]}</b></div>' for i in range(9))
sg=''.join(f'<div class="ic">{im(f"s{i+1}",30)}<b>99</b></div>' for i in range(8))
stats=''.join(f'<div class="srow"><span>{k}</span><b>{v}</b></div>' for k,v in [('POW',158),('DEF',131),('INT',118),('MND',89),('AGL',187)])
S.append(('STATUS',scr('STATUS',
 strip('Fenix','&lt; &nbsp;1 / 2&nbsp; &gt;')+
 '<div class="row" style="height:168px">'
 f'<div class="w" style="flex:300;position:relative"><div class="tag">NINJA MASTER</div><img class="px" src="{I["fenix"]}" style="position:absolute;left:12px;top:30px;width:96px">'
 '<div class="lv"><span>Lv</span><b>99</b></div>'
 '<div class="bars"><div class="bl"><span>HP</span><em>543 / 543</em></div><div class="bar g"><i style="width:100%"></i></div><div class="bl"><span>MP</span><em>295 / 295</em></div><div class="bar m"><i style="width:100%"></i></div></div></div>'
 f'<div class="w" style="flex:188"><div class="tag">ATTRIBUTES</div><div class="stats">{stats}</div></div></div>'
 '<div class="row" style="height:120px">'
 f'<div class="w" style="flex:292;position:relative"><div class="tag">WEAPONS</div><div class="grid9">{wg}</div></div>'
 f'<div class="w" style="flex:196;position:relative"><div class="tag">SPIRITS</div><div class="grid4">{sg}</div></div></div>'
 '<div class="w slim"><span class="l">NEXT EXP</span><b>0</b><span class="gap"></span><span class="l">LUCRE</span><b class="acc">99,999</b></div>'
)))
# ARMS
names=['Crystal Sword','Crystal Knucks','Crystal Flail','Crystal Sickle','Crystal Bow','Crystal Lance']
rows=''.join(f'<div class="lr{" sel" if i==0 else ""}">{im(f"w{[1,3,4,5,6,7][i]}",28)}<span>{n}</span></div>' for i,n in enumerate(names))
fk=[('Material','Crystal'),('Element','All'),('Power',100),('Dodge',100),('Hit',100),('Elem. power',80),('Temper limit',0)]
facts=''.join(f'<div class="fr"><span>{a}</span><b>{c}</b></div>' for a,c in fk)
S.append(('ARMS',scr('ARMS',
 strip('Arms','Fenix &nbsp; &lt; &gt;')+seg(['WEAPONS','ARMOUR','ACCESSORY'],'WEAPONS')+
 '<div class="row" style="flex:1;min-height:0">'
 f'<div class="w list" style="flex:200">{rows}</div>'
 '<div class="col" style="flex:288">'
 f'<div class="w herow" style="height:80px"><div class="ring">{im("w1",44)}</div><div><div class="nm">Crystal Sword</div><div class="sub">Lv 99 · Slash</div></div></div>'
 f'<div class="w" style="flex:1;padding:6px 12px">{facts}</div></div></div>'
)))
# SPIRITS
sn=['Wisp','Shade','Luna','Salamander','Undine','Dryad']
rows=''.join(f'<div class="lr{" sel" if i==0 else ""}">{im(f"s{i+1}",28)}<span>{n}</span><b>99</b></div>' for i,n in enumerate(sn))
fk=[('Spirits found',8),('Support','Healing Light'),('Support cost','3 MP'),('Attack cost','6+ MP')]
facts=''.join(f'<div class="fr"><span>{a}</span><b>{c}</b></div>' for a,c in fk)
S.append(('SPIRITS',scr('SPIRITS',
 strip('Spirits','Fenix &nbsp; &lt; &gt;')+
 '<div class="row" style="flex:1;min-height:0">'
 '<div class="col" style="flex:292">'
 f'<div class="w" style="height:196px;position:relative"><div class="tag">WISP</div><div class="ring big">{im("s1",96)}</div><div class="lvbig"><span>LEVEL</span><b>99</b></div></div>'
 f'<div class="w" style="flex:1;padding:6px 12px">{facts}</div></div>'
 f'<div class="w list" style="flex:196">{rows}</div></div>'
)))
# ITEMS
nm=[('Chocolump',61),('Honey Elixir',57),('Magic Walnut',74),('Prestoveggie',54),('Stardust Herb',47),('Angel Grail',26)]
rows=''.join(f'<div class="lr{" sel" if i==0 else ""}">{im(f"i{i+1}",28)}<span>{n}</span><b>×{c}</b></div>' for i,(n,c) in enumerate(nm))
S.append(('ITEMS',scr('ITEMS',
 strip('Items','6 kinds')+
 '<div class="row" style="flex:1;min-height:0">'
 f'<div class="w list" style="flex:230">{rows}</div>'
 '<div class="col" style="flex:258">'
 f'<div class="w herow" style="height:100px"><div class="ring">{im("i1",52)}</div><div><div class="nm">Chocolump</div><div class="sub">Restores 80 HP.</div></div></div>'
 '<div class="w" style="height:100px;padding:6px 12px"><div class="tag">PARTY</div><div class="pr"><span>Fenix</span><div class="bar g"><i style="width:100%"></i></div><em>543</em></div><div class="pr"><span>Fay</span><div class="bar g"><i style="width:62%"></i></div><em>212</em></div></div>'
 '<div class="usebtn">USE ON FENIX</div></div></div>'
)))
# MAP
S.append(('MAP',scr('MAP',
 strip("Popoi's Notebook","Mana Temple · 1F")+
 f'<div class="w mapw"><img class="px" src="{I["map"]}"><i class="pin"></i><div class="cap">Mana Temple · 1F</div><div class="zk"><span>−</span><span>+</span></div></div>'
)))
# SETTINGS
sr=lambda a,b_,v,on=False:f'<div class="srow2"><div><b>{a}</b><i>{b_}</i></div><span class="{"on" if on else ""}">{v}</span></div>'
S.append(('SETTINGS',scr('SET',
 strip('Settings','SWORD OF MANA')+
 '<div class="w" style="height:228px;padding:6px 12px">'+sr('WIDE VIEW','See more of the area around the camera.','ON',True)+sr('COLOR AMBIENT','Warmth and lighting during play.','ON',True)+sr('GAME CHANGES','Lets the pack use recovery items.','OFF')+'</div>'
)))
css='''@font-face{font-family:J;src:url(Jersey10-Regular.ttf)}
*{box-sizing:border-box;margin:0}
body{background:#14122a;font-family:J;display:grid;grid-template-columns:repeat(4,538px);gap:26px 22px;padding:26px;width:max-content;color:#f3e6c8}
.cell h4{color:#e0b252;font:400 20px J;letter-spacing:2px;margin:0 0 8px}
.scr{position:relative;width:538px;height:468px;background:#272440;overflow:hidden}
.pg{position:absolute;left:22px;top:20px;width:494px;height:374px;display:flex;flex-direction:column;gap:6px}
.w{background:#4a2f1c;border:2px solid #c99a45;padding:10px 12px;position:relative;min-width:0}
.strip{height:38px;flex:0 0 38px;display:flex;flex-direction:row;justify-content:space-between;align-items:center;padding:0 12px}
.ttl{font-size:28px;color:#f3e6c8}.r{font-size:21px;color:#e0b252}
.tag{font-size:18px;color:#e0b252;letter-spacing:1px}
.row{display:flex;flex-direction:row;gap:6px}.col{display:flex;flex-direction:column;gap:6px;min-height:0}
.px{image-rendering:pixelated}
.lv{position:absolute;left:122px;top:30px;display:flex;align-items:baseline;gap:6px}.lv span{font-size:22px;color:#c9b88f}.lv b{font-weight:400;font-size:60px;line-height:50px;color:#e0b252}
.bars{position:absolute;left:122px;right:12px;bottom:10px}.bl{display:flex;justify-content:space-between;font-size:20px;color:#c9b88f;line-height:20px}.bl em{font-style:normal;color:#f3e6c8}
.bar{height:10px;background:#2a1a0e;border:2px solid #7a5a2a;margin:2px 0 6px}.bar i{display:block;height:100%}.bar.g i{background:#7fbf6f}.bar.m i{background:#6fa8e0}
.stats{display:flex;flex-direction:column;margin-top:2px}.srow{display:flex;justify-content:space-between;align-items:baseline;border-bottom:1px dashed #7a5a2a;height:26px;font-size:22px;color:#c9b88f}.srow b{font-weight:400;font-size:28px;color:#f3e6c8}
.grid9{position:absolute;left:12px;right:12px;top:26px;display:grid;grid-template-columns:repeat(5,1fr);gap:2px 4px}
.grid4{position:absolute;left:12px;right:12px;top:26px;display:grid;grid-template-columns:repeat(4,1fr);gap:2px 4px}
.ic{display:flex;flex-direction:column;align-items:center;font-size:18px;line-height:15px;color:#f3e6c8}.ic b{font-weight:400}.ic.dim{opacity:.45}

.slim{height:32px;flex:0 0 32px;padding:0 12px;display:flex;flex-direction:row;align-items:center;gap:10px}.slim .l{font-size:19px;color:#c9b88f}.slim b{font-weight:400;font-size:26px}.slim .gap{flex:1}.acc{color:#e0b252}
.seg{display:flex;gap:6px;height:34px;flex:0 0 34px}.seg span{flex:1;display:grid;place-items:center;font-size:21px;border:2px solid #7a5a2a;background:#3a2414;color:#c9b88f}.seg span.on{background:#e0b252;border-color:#e0b252;color:#2a1a0e}
.list{padding:6px 8px;display:flex;flex-direction:column;gap:3px;overflow:hidden}
.lr{display:flex;align-items:center;gap:8px;height:40px;flex:0 0 40px;padding:0 8px;font-size:21px;border-bottom:1px dashed #7a5a2a}.lr span{flex:1}.lr b{font-weight:400;color:#c9b88f}
.lr.sel{background:#e0b252;color:#2a1a0e;border-bottom:none}.lr.sel b{color:#2a1a0e}
.herow{display:flex;flex-direction:row;align-items:center;gap:12px;padding:6px 12px}
.ring{width:72px;height:72px;border:2px solid #7a5a2a;border-radius:50%;display:grid;place-items:center;background:#3a2414}.ring.big{position:absolute;left:50%;margin-left:-74px;top:30px;width:148px;height:148px}
.lvbig{position:absolute;right:14px;bottom:10px;text-align:right}.lvbig span{font-size:18px;color:#c9b88f;display:block}.lvbig b{font-weight:400;font-size:52px;line-height:44px;color:#e0b252}
.nm{font-size:30px;line-height:30px;color:#f3e6c8}.sub{font-size:20px;color:#c9b88f}
.fr{display:flex;justify-content:space-between;align-items:baseline;border-bottom:1px dashed #7a5a2a;height:26px;font-size:20px;color:#c9b88f}.fr b{font-weight:400;font-size:22px;color:#f3e6c8}
.pr{display:flex;align-items:center;gap:8px;font-size:21px;height:28px}.pr span{width:48px}.pr .bar{flex:1;margin:0}.pr em{font-style:normal;width:36px;text-align:right;color:#c9b88f}
.usebtn{flex:1;display:grid;place-items:center;background:#e0b252;color:#2a1a0e;font-size:26px;border:2px solid #e0b252;letter-spacing:1px}
.mapw{flex:1;padding:0;overflow:hidden}.mapw>img{position:absolute;left:-40px;top:0;height:100%;width:auto;min-width:112%;image-rendering:pixelated}
.pin{position:absolute;left:150px;top:44px;width:18px;height:18px;border-radius:50%;background:#e0452c;border:3px solid #ffd27a}
.cap{position:absolute;left:10px;bottom:10px;background:#4a2f1c;border:2px solid #c99a45;padding:2px 10px;font-size:21px}
.zk{position:absolute;right:10px;bottom:10px;display:flex;gap:6px}.zk span{width:44px;height:44px;background:#4a2f1c;border:2px solid #c99a45;display:grid;place-items:center;font-size:30px;color:#e0b252}
.srow2{display:flex;justify-content:space-between;align-items:center;height:72px;border-bottom:1px dashed #7a5a2a}.srow2 b{font-weight:400;font-size:26px;display:block}.srow2 i{font-style:normal;font-size:19px;color:#c9b88f}.srow2 span{font-size:24px;border:2px solid #7a5a2a;padding:2px 16px;background:#3a2414;color:#c9b88f}.srow2 span.on{background:#e0b252;color:#2a1a0e;border-color:#e0b252}
.nav{position:absolute;left:22px;right:22px;bottom:18px;height:54px;display:flex;gap:6px}
.tab{flex:1;background:#4a2f1c;border:2px solid #7a5a2a;display:grid;place-items:center;font-size:21px;color:#c9b88f}
.tab.on{background:#e0b252;border-color:#e0b252;color:#2a1a0e}
.gear{width:54px;background:#4a2f1c;border:2px solid #7a5a2a;display:grid;place-items:center;color:#c9b88f}.gear svg{width:30px;height:30px}.gear.on{background:#e0b252;border-color:#e0b252;color:#2a1a0e}
.wait{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;background:#272440}
.wn{font-size:28px;line-height:31px;color:#f3e6c8;letter-spacing:1px}.ws{font-size:18px;color:#e0b252;margin-top:6px}
.open{position:absolute;bottom:34px;background:#4a2f1c;border:2px solid #c99a45;color:#e0b252;font-size:26px;padding:4px 30px}
'''
html='<html><head><meta charset=utf-8><style>'+css+'</style></head><body>'+''.join(f'<div class="cell"><h4>{n}</h4>{h}</div>' for n,h in S)+'</body></html>'
open('mock.html','w').write(html)
subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser','--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=1','--window-size=2300,1100','--screenshot=../mockup-v2.png','file://'+os.path.abspath('mock.html')],capture_output=True)
