import base64, subprocess, os, json
def b64(p): return 'data:image/png;base64,'+base64.b64encode(open(p,'rb').read()).decode()
P='/tmp/kh/prev/'
def img(asset,w,h=None,cls='px',extra=''):
    f=P+asset.split('/')[-1]
    return f'<img class="{cls}" src="{b64(f)}" style="width:{w}px;{f"height:{h}px;" if h else ""}{extra}">'
S_=json.load(open('/tmp/kh/pd_status.json')); D=json.load(open('/tmp/kh/pd_decks.json')); M=json.load(open('/tmp/kh/pd_map.json')); W=json.load(open('/tmp/kh/pd_world.json'))
GEAR=''
def nav(on,dis=True):
    t=['STATUS','DECKS','CARDS','MAP','BATTLE']
    return '<div class="nav">'+''.join(f'<div class="tab{" on" if x==on else ""}{" dis" if x=="BATTLE" and on!="BATTLE" else ""}">{x}</div>' for x in t)+'</div>'
def scr(on,body,cls=''): return f'<div class="scr {cls}"><div class="pg">{body}</div>{nav(on)}</div>'
def strip(l,r=''): return f'<div class="strip"><span class="plate">{l}</span><span class="rail"></span><span class="r">{r}</span></div>'
def pos(x,y,w,h,inner,cls=''): return f'<div class="w {cls}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px">{inner}</div>'
S=[]
S.append(('WAITING','<div class="scr wait"><div class="wn">KINGDOM HEARTS: CHAIN OF MEMORIES</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div>'))
st=S_['stats']
exp_pct=int(100*(st['exp']-420000)/(st['nextExp']-420000)) if st['nextExp']>420000 else 80
S.append(('STATUS',scr('STATUS',
 strip('SORA','Lv 74')+
 pos(0,44,296,196,img(S_['sora'],160,192,extra='position:absolute;left:68px;top:2px')+'<div class="tag">LEVEL</div><div class="lvbig">74</div><div class="sub" style="position:absolute;left:12px;top:8px">Traverse Town</div>','hero')+
 pos(302,44,192,98,'<div class="tag">HP</div><div class="focal g">560<small> / 560</small></div><div class="bar"><i style="width:100%"></i></div>')+
 pos(302,148,192,92,'<div class="tag">CP</div><div class="focal">1025</div>')+
 pos(0,246,290,74,f'<div class="tag">EXP</div><div class="row2"><b>413,704</b><span>NEXT 430,360</span></div><div class="bar thin"><i style="width:{exp_pct}%"></i></div>')+
 pos(296,246,198,74,'<div class="tag">MOOGLE PTS</div><div class="focal s">114</div>')+
 pos(0,326,494,48,'<div class="tag">EQUIPPED</div><div class="eq"><b>Deck 2 · Finale</b><span>31 cards</span><span class="acc">980 CP</span></div><div class="chev">&gt;</div>','slim')
)))
# DECKS
cards=D['deckCards']
tr=''.join(f'<div class="ct{" sel" if c.get("selected") else ""}">{img(c["art"],64,64)}<span class="cv">{c["value"]}</span></div>' for c in cards)
dk=''.join(f'<div class="dk{" sel" if d["selected"] else ""}"><b>{d["name"].strip()}</b><span>{d["count"]} cards</span><em>{d["cp"]} CP</em></div>' for d in D['decks'])
c0=cards[0]
S.append(('DECKS',scr('DECKS',
 strip('REVIEW DECKS','1 / 4 &nbsp; &gt;')+
 f'<div class="tray" style="left:0;top:44px;width:316px;height:330px">{tr}</div>'+
 pos(322,44,172,126,dk,'dks')+
 pos(322,176,172,198,f'<div class="art">{img(c0["art"],96,96)}</div><div class="nm">{c0["name"]}</div><div class="sub">{c0["category"]} · Value {c0["value"]}</div>','cd')
)))
# CARDS
mc=M['mapCards']
mt=''.join(f'<div class="mt{" sel" if i==0 else ""}">{img(c["art"],42,84)}<span class="cv">{c["stock"]}</span></div>' for i,c in enumerate(mc[:12]))
cnt=M['mapCard']['counts']
cg=''.join(f'<div class="cn{" e" if c["empty"] else ""}"><i>{c["value"]}</i><b>×{c["qty"]}</b></div>' for c in cnt)
S.append(('CARDS',scr('CARDS',
 strip('MAP CARDS',f'ROOM CARDS {M["mapTotal"]}')+
 f'<div class="mtray" style="left:0;top:44px;width:292px;height:330px">{mt}</div>'+
 pos(298,44,196,142,f'<div class="art">{img(mc[0]["art"],40,80)}</div><div class="nm" style="font-size:24px">Tranquil Darkness</div>','cd')+
 pos(298,192,196,112,f'<div class="tag">STOCK BY VALUE</div><div class="cng">{cg}</div>')+
 pos(298,310,196,64,'<div class="sub" style="font-size:19px;line-height:20px">A room where only a few Heartless appear.</div>')
)))
# WORLD (same layout as the Sword of Mana map: full window, caption chip bottom-left, small keys bottom-right)
S.append(('WORLD MAP',scr('MAP',
 strip('WORLD MAP','Floor 13')+
 f'<div class="w mapw" style="left:0;top:44px;width:494px;height:330px">{img(W["worldArt"],290,322,extra="position:absolute;left:102px;top:4px")}{img(S_["sora"],24,29,extra="position:absolute;left:350px;top:150px")}<div class="cap">Moment\'s Reprieve · Floor 13</div><div class="zk2"><span>−</span><span>+</span></div></div>'
)))
# BATTLE
S.append(('BATTLE',scr('BATTLE',
 strip('BATTLE','')+
 pos(0,44,494,76,f'{img(S_["sora"],40,48,extra="position:absolute;left:12px;top:12px")}<div class="tag" style="left:66px">SORA</div><div class="hpl"><b>80</b> / 80</div><div class="bar" style="position:absolute;left:66px;right:14px;bottom:12px"><i style="width:100%"></i></div>')+
 pos(0,126,320,248,f'<div class="art" style="margin-top:20px">{img(D["deckCards"][3]["art"],128,128)}</div><div class="sub" style="text-align:center;margin-top:6px">Oblivion</div>','btl')+
 pos(326,126,168,120,'<div class="tag">CURRENT</div><div class="focal g">4</div>')+
 pos(326,252,168,122,'<div class="tag">NEXT</div><div class="two"><span>5</span><small>22 left</small></div>')
,'terra')))
css='''@font-face{font-family:J;src:url(Jersey10-Regular.ttf)}
*{box-sizing:border-box;margin:0}
body{background:#080d2b;font-family:J;display:grid;grid-template-columns:repeat(3,538px);gap:26px 22px;padding:26px;width:max-content;color:#f5f6ff}
.cell h4{color:#ffe47c;font:400 20px J;letter-spacing:2px;margin:0 0 8px}
.scr{position:relative;width:538px;height:468px;background:#101847;overflow:hidden}.scr.terra{background:#5a2e22}
.pg{position:absolute;left:22px;top:20px;width:494px;height:374px}
.w{position:absolute;background:#1d3b4a;border:2px solid #498084;padding:8px 12px}
.strip{position:absolute;left:0;top:0;width:494px;height:34px;display:flex;align-items:center}
.plate{background:#3266ea;color:#f5f6ff;font-size:25px;padding:0 26px 0 12px;height:34px;line-height:36px;clip-path:polygon(0 0,calc(100% - 14px) 0,100% 50%,calc(100% - 14px) 100%,0 100%);border-left:3px solid #c2e9e8;letter-spacing:1px}
.rail{flex:1;height:2px;background:#3266ea;margin-top:16px}.r{font-size:21px;color:#c2e9e8;margin-left:10px}
.tag{position:absolute;left:12px;top:6px;font-size:18px;color:#c2e9e8;letter-spacing:1px}
.focal{position:absolute;left:12px;top:24px;font-size:56px;line-height:56px;color:#f5f6ff}.focal.g{color:#b8f779}.focal small{font-size:24px;color:#c2e9e8}.focal.s{font-size:40px;top:28px;color:#ffe47c}
.sub{font-size:20px;color:#b7c6d6}.focal~.sub{position:absolute;left:12px;bottom:6px}
.bar{position:absolute;left:12px;right:12px;bottom:10px;height:10px;background:#0c1a30;border:2px solid #354859}.bar i{display:block;height:100%;background:#b8f779}.bar.thin{height:8px;bottom:6px}.bar.thin i{background:#3266ea}
.hero{background:#285659}.lvbig{position:absolute;right:14px;top:4px;font-size:74px;line-height:70px;color:#ffe47c}
.hero .tag{left:auto;right:14px;top:70px}
.row2{position:absolute;left:12px;right:12px;top:24px;display:flex;justify-content:space-between;align-items:baseline}.row2 b{font-weight:400;font-size:32px}.row2 span{font-size:19px;color:#b7c6d6}
.slim{padding:0}.slim .tag{top:2px;left:12px}.eq{position:absolute;left:12px;right:34px;top:16px;display:flex;gap:18px;align-items:baseline;font-size:20px;color:#b7c6d6}.eq b{font-weight:400;font-size:30px;color:#f5f6ff}.eq .acc{margin-left:auto;color:#ffe47c;font-size:26px}.chev{position:absolute;right:12px;top:10px;color:#ffe47c;font-size:30px}
.tray,.mtray{position:absolute;display:grid;gap:6px;background:#1d3b4a;border:2px solid #498084;padding:8px}.tray{grid-template-columns:repeat(3,1fr);grid-template-rows:repeat(3,1fr)}.mtray{grid-template-columns:repeat(4,1fr);grid-template-rows:repeat(3,1fr)}
.ct,.mt{position:relative;background:#16283d;border:2px solid #354859;display:grid;place-items:center}.ct.sel,.mt.sel{border-color:#ffe47c}
.cv{position:absolute;right:3px;bottom:2px;background:#0c1428;color:#f5f6ff;font-size:19px;padding:0 5px}
.px{image-rendering:pixelated}
.dks{display:flex;flex-direction:column;gap:4px;padding:6px 8px}.dk{display:grid;grid-template-columns:1fr auto;height:36px;align-content:center;padding:0 8px;background:#16283d;border:2px solid #354859;font-size:17px;column-gap:6px;line-height:17px}.dk b{font-weight:400;font-size:20px;grid-column:1/3}.dk em{font-style:normal;color:#c2e9e8;text-align:right}.dk span{color:#b7c6d6}.dk.sel{background:#285659;border-color:#ffe47c}
.cd{text-align:center}.cd .art{display:grid;place-items:center;margin-top:8px}.nm{font-size:28px;line-height:28px;color:#f5f6ff;margin-top:6px}.cd .sub{font-size:19px}
.cng{display:grid;grid-template-columns:repeat(5,1fr);gap:4px 4px;margin-top:22px;font-size:19px}.cn{display:flex;flex-direction:column;align-items:center;line-height:18px}.cn i{font-style:normal;background:#8f2e2e;padding:0 6px;color:#f5f6ff}.cn b{font-weight:400;color:#f5f6ff}.cn.e b{color:#546a80}
.mapw{padding:0;overflow:hidden;background:#0d2a33}.marker{position:absolute;left:86px;top:160px;width:20px;height:20px;background:#ffe47c;border:3px solid #fff;border-radius:50%}
.cap{position:absolute;left:10px;bottom:10px;background:#101847;border:2px solid #3266ea;padding:2px 10px;font-size:21px;color:#f5f6ff}.zk2{position:absolute;right:10px;bottom:10px;display:flex;gap:6px}.zk2 span{width:44px;height:44px;display:grid;place-items:center;font-size:30px;color:#ffe47c;background:#101847;border:2px solid #3266ea}.zk{position:absolute;display:flex;gap:6px}.zk span{flex:1;display:grid;place-items:center;font-size:44px;color:#ffe47c;background:#1d3b4a;border:2px solid #498084}
.hpl{position:absolute;right:14px;top:6px;font-size:26px;color:#c2e9e8}.hpl b{font-weight:400;font-size:40px;color:#b8f779}
.btl{background:#14131f;border-color:#3a2d2a}.btl .art{display:grid;place-items:center}
.two{position:absolute;left:12px;top:26px;display:flex;align-items:baseline;gap:14px}.two span{font-size:56px;line-height:56px}.two small{font-size:22px;color:#b7c6d6}
.nav{position:absolute;left:22px;right:22px;bottom:18px;height:54px;display:flex;gap:6px}
.tab{flex:1;background:#101847;border:2px solid #3266ea;display:grid;place-items:center;font-size:21px;color:#f5f6ff}
.tab.on{background:#3266ea;border-color:#ffe47c;color:#ffe47c}.tab.dis{color:#546a80;border-color:#26397c}
.wait{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}.wn{font-size:28px;line-height:31px;color:#f5f6ff;letter-spacing:1px;max-width:90%}.ws{font-size:18px;color:#c2e9e8;margin-top:6px}
.open{position:absolute;bottom:34px;background:#3266ea;border:2px solid #ffe47c;color:#ffe47c;font-size:26px;padding:4px 30px}
'''
html='<html><head><meta charset=utf-8><style>'+css+'</style></head><body>'+''.join(f'<div class="cell"><h4>{n}</h4>{h}</div>' for n,h in S)+'</body></html>'
open('mock.html','w').write(html)
subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser','--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=1','--window-size=1760,1100','--screenshot=../mockup-v2.png','file://'+os.path.abspath('mock.html')],capture_output=True)
