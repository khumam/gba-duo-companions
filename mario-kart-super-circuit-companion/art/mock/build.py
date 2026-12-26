import base64,glob,os
def b(n):
    return 'data:image/png;base64,'+base64.b64encode(open(n,'rb').read()).decode()
F={n:b('f_%s.png'%n) for n in ['mario','luigi','peach','toad','random','yoshi','dk','wario','bowser']}
C={n:b('c_%s.png'%n) for n in ['mushroom','flower','lightning','star']}
P={n:b('p_%s.png'%n) for n in ['mushroom','flower','lightning','star']}
cups=[('mushroom','MUSHROOM CUP',['PEACH CIRCUIT','SHY GUY BEACH','RIVERSIDE PARK','BOWSER CASTLE 1'],'#cfeec0','#9fdc8a'),
('flower','FLOWER CUP',['MARIO CIRCUIT','BOO LAKE','CHEESE LAND','BOWSER CASTLE 2'],'#ffd3e6','#ffb3d1'),
('lightning','LIGHTNING CUP',['LUIGI CIRCUIT','SKY GARDEN','CHEEP-CHEEP ISLAND','SUNSET WILDS'],'#ffe9b0','#ffd27a'),
('star','STAR CUP',['SNOW LAND','RIBBON ROAD','YOSHI DESERT','BOWSER CASTLE 3'],'#b8f0ff','#8fdcf2')]
def face(n,sel=False,sz=92):
    return f'<div class="face{" sel" if sel else ""}" style="width:{sz}px;height:{sz}px"><img src="{F[n]}"></div>'
def nav(active):
    items=[('START','M3 11l9-8 9 8v10H3z'),('RACERS','M12 12a4 4 0 100-8 4 4 0 000 8zm-8 9c0-4 4-6 8-6s8 2 8 6'),('CUPS','M6 3h12v5a6 6 0 01-12 0zM9 20h6M12 14v6'),('RECORDS','M12 4a8 8 0 100 16 8 8 0 000-16zM12 8v5l3 2'),('RACE','M5 21V4M5 4h13l-3 4 3 4H5')]
    h='<div class="nav">'
    for k,(n,d) in enumerate(items):
        h+=f'<div class="tab{" on" if n==active else ""}"><svg viewBox="0 0 24 24"><path d="{d}"/></svg></div>'
    h+=f'<div class="gear{" on" if active=="SET" else ""}"><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/></svg></div></div>'
    return h
def screen(title,active,body,bg='#bfefff'):
    return f'<div class="scr" style="--bg:{bg}"><div class="ring"></div><div class="ttl">{title}</div>{body}{nav(active) if active!="" else ""}</div>'
def pill(t,cls=''): return f'<div class="pill {cls}">{t}</div>'
S=[]
# 0 waiting
S.append(('WAITING SCREEN',f'<div class="scr" style="--bg:#bfefff"><div class="wait2"><div class="wn">MARIO KART:<br>SUPER CIRCUIT</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div></div>'))
# 1 start
S.append(('START (Choose a Game + cc + now playing)',screen('CHOOSE A GAME','START',f'''
<div class="bento">
<div class="w" style="left:20px;top:64px;width:220px;height:190px"><div class="bub huge">MARIO<br>GP</div><div class="lab">NOW</div></div>
<div class="w" style="left:250px;top:64px;width:130px;height:90px"><div class="bub">TIME<br>TRIAL</div></div>
<div class="w" style="left:390px;top:64px;width:130px;height:90px"><div class="bub">QUICK<br>RUN</div></div>
<div class="w" style="left:250px;top:164px;width:270px;height:90px"><div class="cc"><span>50</span><span class="on">100</span><span>150</span></div><div class="sub">ENGINE CLASS</div></div>
<div class="w" style="left:20px;top:264px;width:500px;height:80px;display:flex;align-items:center;gap:14px">{face('toad',True,56)}<div><div class="big2">TOAD</div><div class="sub">MUSHROOM CUP · PEACH CIRCUIT · RANK 3</div></div></div>
</div>''')))
# 2 racers
g=''.join(face(n,n=='toad',88) for n in ['mario','luigi','peach','toad','random','yoshi','dk','wario','bowser'])
S.append(('RACERS (Choose a Character)',screen('CHOOSE A CHARACTER','RACERS',f'''
<div class="grid3">{g}</div>
<div class="w" style="left:20px;top:70px;width:190px;height:250px;text-align:center"><div class="face sel" style="width:150px;height:150px;margin:14px auto 8px"><img src="{F['toad']}"></div><div class="big2">TOAD</div><div class="sub">TAP A FACE TO PICK</div><div class="sub">RANDOM = ?</div></div>''')))
# 3 cups
rows=''
for i,(k,n,tr,c1,c2) in enumerate(cups):
    sel=i==0
    rows+=f'<div class="cuprow{" sel" if sel else ""}"><img class="ci" src="{C[k]}"><div class="cn">{n}</div><div class="tro">GOLD</div><div class="rk">1ST</div></div>'
rows+='<div class="cuprow lock"><div class="ci s">S</div><div class="cn">SPECIAL CUP</div><div class="tro">LOCKED</div></div>'
tr=''.join(f'<div class="pill">{t}</div>' for t in cups[0][2])
S.append(('CUPS (Choose a Cup + trophies)',screen('CHOOSE A CUP','CUPS',f'''
<div class="cups">{rows}</div>
<div class="w" style="left:300px;top:64px;width:220px;height:280px"><img class="prev" src="{P['mushroom']}">{tr}</div>''','#cfeec0')))
# 4 records
rr=''
for t,bt,bl in [('PEACH CIRCUIT','0\'58"00','0\'19"00'),('SHY GUY BEACH','1\'02"10','0\'20"31'),('RIVERSIDE PARK','—','—'),('BOWSER CASTLE 1','—','—')]:
    rr+=f'<div class="rec"><div class="pill">{t}</div><div class="rv"><small>BEST RECORD</small>{bt}</div><div class="rv"><small>BEST LAP</small>{bl}</div><div class="ghost">GHOST</div></div>'
S.append(('RECORDS (Time Trial: Choose a Track)',screen('CHOOSE A TRACK','RECORDS',f'''
<div class="cupstrip"><img src="{C['mushroom']}"><img src="{C['flower']}"><img src="{C['lightning']}"><img src="{C['star']}"><span class="smk">EXTRA</span></div>
<div class="recs">{rr}</div>''','#cfeec0')))
# 5 race
S.append(('RACE (live HUD)',screen('MUSHROOM CUP','RACE',f'''
<div class="bento">
<div class="w" style="left:20px;top:64px;width:200px;height:200px;text-align:center"><div class="huge2">3<small>RD</small></div><div class="sub">POSITION OF 8</div></div>
<div class="w" style="left:230px;top:64px;width:290px;height:90px"><div class="big2">LAP 2/3</div><div class="time">0'41"27</div></div>
<div class="w" style="left:230px;top:164px;width:140px;height:100px"><div class="big2">12</div><div class="sub">COINS</div></div>
<div class="w" style="left:380px;top:164px;width:140px;height:100px"><div class="itm">?</div><div class="sub">ITEM</div></div>
<div class="w" style="left:20px;top:274px;width:500px;height:70px;display:flex;align-items:center;gap:14px">{face('toad',True,48)}<div class="big2">PEACH CIRCUIT</div><div class="sub">GP · 100CC</div></div>
</div>''','#bfe8ff')))
# 6 settings
S.append(('SETTINGS (gear): Quick Run + game changes',screen('SETTINGS','SET',f'''
<div class="w" style="left:20px;top:64px;width:500px;height:130px"><div class="sub l">QUICK RUN</div>
<div class="row"><b>LAPS</b><span class="seg"><i class="on">3</i><i>5</i></span><b>ITEMS</b><span class="seg"><i class="on">ON</i><i>OFF</i></span><b>COINS</b><span class="seg"><i class="on">ON</i><i>OFF</i></span></div></div>
<div class="w" style="left:20px;top:204px;width:500px;height:140px"><div class="sub l">GAME CHANGES</div>
<div class="btns"><div class="btn">UNLOCK SPECIAL CUP</div><div class="btn">ALL GOLD TROPHIES</div><div class="btn">SET RECORDS</div><div class="btn red">CLEAR RECORDS</div></div></div>''','#d8d4ff')))
css='''
.wait2{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}.wn{font-size:28px;line-height:31px;font-style:italic;color:#ffc61a;-webkit-text-stroke:5px #7a2d00;paint-order:stroke fill}.ws{font:700 18px Arial,sans-serif;color:#5a66b8;margin-top:10px}

*{box-sizing:border-box}body{margin:0;background:#1b1b24;font-family:"Arial Black",Impact,sans-serif;color:#222;padding:16px}
.sheet{display:grid;grid-template-columns:repeat(3,538px);gap:26px 20px}
.cap{color:#ddd;font:12px monospace;margin:0 0 6px}
.scr{position:relative;width:538px;height:468px;background:var(--bg);overflow:hidden;border-radius:6px;image-rendering:pixelated}
.ring{position:absolute;right:-120px;top:-10px;width:420px;height:420px;border-radius:50%;border:10px solid rgba(255,255,255,.55);background:rgba(255,255,255,.28)}
.ttl{position:absolute;left:20px;top:12px;font-size:30px;font-style:italic;letter-spacing:1px;color:#ffc61a;-webkit-text-stroke:5px #7a2d00;paint-order:stroke fill;text-shadow:0 3px 0 #7a2d00}
.nav{position:absolute;left:0;right:0;bottom:0;height:96px;background:#2a2f6b;display:flex;justify-content:center;align-items:center;gap:12px;border-top:4px solid #e8202e}
.tab,.gear{width:72px;height:68px;border-radius:14px;background:#4a52a8;border:3px solid #1c2050;display:flex;align-items:center;justify-content:center}
.gear{background:#3a3f86;margin-left:16px;width:60px}
.tab.on,.gear.on{background:#ffc61a;border-color:#7a2d00}.tab.on svg,.gear.on svg{stroke:#7a2d00}
svg{width:34px;height:34px;fill:none;stroke:#fff;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.w{position:absolute;background:rgba(255,255,255,.7);border:3px solid #fff;border-radius:16px;padding:10px;box-shadow:0 0 0 3px rgba(28,32,80,.25)}
.bub{width:92px;height:92px;border-radius:50%;background:radial-gradient(#8fb1ff,#4560d8);border:5px solid #2b3aa0;color:#fff;font-size:15px;display:flex;align-items:center;justify-content:center;text-align:center;margin:0 auto;-webkit-text-stroke:2px #1c2060;paint-order:stroke fill}
.bub.huge{width:150px;height:150px;font-size:26px;margin-top:6px}.bub.big{width:150px;height:150px;font-size:44px}
.lab,.sub{font:700 11px "Arial",sans-serif;color:#2b3aa0;letter-spacing:1px;margin-top:6px;text-align:center}.sub.l{text-align:left;margin:0 0 6px}
.cc{display:flex;gap:10px;justify-content:center}.cc span{width:70px;height:46px;border-radius:12px;background:#c9d2ff;border:3px solid #2b3aa0;display:flex;align-items:center;justify-content:center;font-size:20px;color:#2b3aa0}.cc .on{background:#ffc61a;color:#7a2d00;border-color:#7a2d00}
.big2{font-size:24px;font-style:italic;color:#ffc61a;-webkit-text-stroke:4px #7a2d00;paint-order:stroke fill}
.huge2{font-size:96px;font-style:italic;color:#ffc61a;-webkit-text-stroke:8px #7a2d00;paint-order:stroke fill;line-height:1.05}.huge2 small{font-size:30px}
.time{font-size:30px;color:#e8202e;-webkit-text-stroke:3px #fff;paint-order:stroke fill}
.itm{width:60px;height:60px;margin:0 auto;border-radius:10px;background:#ffc61a;border:3px solid #7a2d00;font-size:36px;text-align:center;line-height:54px;color:#fff}
.face{border:4px solid #7a2d00;border-radius:6px;overflow:hidden;background:#fff}.face img{width:100%;height:100%;display:block}.face.sel{border-color:#e8202e;box-shadow:0 0 0 4px #fff}
.grid3{position:absolute;right:20px;top:70px;display:grid;grid-template-columns:repeat(3,88px);gap:10px}
.cups{position:absolute;left:20px;top:64px;width:270px;display:flex;flex-direction:column;gap:8px}
.cuprow{display:flex;align-items:center;gap:10px;height:56px;border-radius:30px;background:rgba(255,255,255,.65);border:3px solid #fff;padding:0 12px 0 6px}.cuprow.sel{background:#fff;border-color:#e8202e}.cuprow.lock{opacity:.7}
.ci{width:42px;height:42px;image-rendering:pixelated}.ci.s{border-radius:50%;background:#2b3aa0;color:#fff;text-align:center;line-height:42px;font-size:20px}
.cn{font-size:13px;color:#7a2d00;flex:1}.tro{font-size:10px;color:#b07a00}.rk{font-size:12px;color:#e8202e}
.prev{width:100%;height:126px;object-fit:cover;border-radius:8px;border:3px solid #fff;display:block;margin-bottom:8px}
.pill{background:linear-gradient(#8fb1ff,#5b78e8);border:3px solid #2b3aa0;border-radius:20px;color:#ffe07a;font-size:12px;text-align:center;padding:4px 6px;margin-bottom:5px;-webkit-text-stroke:1px #1c2060;paint-order:stroke fill}
.cupstrip{position:absolute;left:20px;top:64px;display:flex;gap:10px;align-items:center}.cupstrip img{width:44px;height:44px}.smk{font-size:12px;color:#2b3aa0;margin-left:16px;border:3px solid #2b3aa0;border-radius:14px;padding:6px 12px;background:#fff}
.recs{position:absolute;left:20px;right:20px;top:122px;display:flex;flex-direction:column;gap:8px}
.rec{display:grid;grid-template-columns:200px 1fr 1fr 70px;align-items:center;gap:10px;background:rgba(255,255,255,.7);border:3px solid #fff;border-radius:14px;padding:6px 10px;height:50px}.rec .pill{margin:0}
.rv{font-size:15px;color:#2b3aa0}.rv small{display:block;font:700 8px Arial;color:#6870c0}.ghost{font-size:10px;text-align:center;background:#2b3aa0;color:#fff;border-radius:8px;padding:6px 0}
.row{display:flex;align-items:center;gap:8px;flex-wrap:wrap;font-size:13px;color:#2b3aa0}.seg{display:inline-flex;border:3px solid #2b3aa0;border-radius:12px;overflow:hidden}.seg i{font-style:normal;padding:8px 14px;background:#c9d2ff}.seg i.on{background:#ffc61a;color:#7a2d00}
.btns{display:grid;grid-template-columns:1fr 1fr;gap:8px}.btn{background:linear-gradient(#8fb1ff,#5b78e8);border:3px solid #2b3aa0;border-radius:14px;color:#ffe07a;font-size:12px;padding:12px;text-align:center}.btn.red{background:linear-gradient(#ff7b7b,#e8202e);border-color:#7a0010;color:#fff}
.wait{position:absolute;left:0;right:0;top:80px;text-align:center}.wtxt{font-size:30px;font-style:italic;color:#ffc61a;-webkit-text-stroke:5px #7a2d00;paint-order:stroke fill;margin-top:18px}.open{display:inline-block;margin-top:14px;background:#e8202e;border:4px solid #fff;color:#fff;border-radius:14px;padding:10px 30px;font-size:20px}
'''
html='<!doctype html><meta charset=utf-8><style>'+css+'</style><div class="sheet">'+''.join(f'<div><div class="cap">{n}</div>{s}</div>' for n,s in S)+'</div>'
open('mockup.html','w').write(html)
print(len(html))
