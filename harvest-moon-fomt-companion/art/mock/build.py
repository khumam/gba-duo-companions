"""Mockup for the Harvest Moon FoMT + MFoMT redesign (sample data from preview-data.json). Run: python3 build.py"""
import base64, json, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); A = HERE + '/../../assets/'
D = json.load(open(HERE + '/../../preview-data.json'))
_c = {}
def b64(p):
    if p not in _c: _c[p] = 'data:image/png;base64,' + base64.b64encode(open(p, 'rb').read()).decode()
    return _c[p]
def src(a): return b64(A + a.replace('asset:', ''))
def img(a, w, cls='px', extra=''):
    path = a if a.startswith('asset:') else 'asset:' + a
    return f'<img class="{cls}" src="{src(path)}" style="width:{w}px;{extra}">'
def hearts(n, total=10, w=12):
    return '<span class="hr">' + ''.join(img('ui/heart.png' if i < n else 'ui/heart-off.png', w) for i in range(total)) + '</span>'
def apples(n, w=14): return '<span class="hr">' + ''.join(img(D['family'][0]['berryRow'][0]['src'], w) for _ in range(n)) + '</span>'
def pos(x, y, w, h, inner, cls=''): return f'<div class="w {cls}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px">{inner}</div>'
def tag(t, extra=''): return f'<div class="tag" style="{extra}">{t}</div>'
def head(t, r='Mineral Town'): return f'<div class="head"><b>{t}</b><span>{r}</span></div>'
def nav(on):
    t = ['Farm', 'Pack', 'Barn', 'Maps', 'Memo']
    return '<div class="nav">' + ''.join(f'<div class="tab{" on" if x == on else ""}">{x}</div>' for x in t) + f'<div class="tab gear{" on" if on == "Set" else ""}">{img("ui/gear.png", 24)}</div></div>'
def scr(on, body): return f'<div class="scr"><div class="pg">{body}</div>{nav(on)}</div>'
def seg(items, on, y=44, h=40):
    n = len(items); w = (494 - 6 * (n - 1)) / n
    return ''.join(f'<div class="seg{" on" if i == on else ""}" style="left:{i * (w + 6)}px;top:{y}px;width:{w}px;height:{h}px">{t}</div>' for i, t in enumerate(items))
def waiting(title):
    return f'<div class="scr wait"><div class="wn">{title}</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div>'

# ---------- shared pages ----------
def farm(farmname, who, gold, clock, date, weather, family, animals, shipped, where, sub=None):
    n = len(family); fw = (494 - 6 * (n - 1)) / n
    cells = ''
    for i, f in enumerate(family):
        cells += pos(i * (fw + 6), 168, fw, 156, f'<div class="pc">{img(f["icon"], 64)}</div><div class="pn">{f["name"]}</div><div class="pr">{f["role"]}</div><div class="ph">{f["row"]}</div>', 'cellw')
    return scr('Farm', head(sub or 'Farm') +
      pos(0, 44, 292, 118, f'{tag(farmname + " · " + who)}<div class="gold">{img(D["coinIcon"], 40)}<b>{gold}</b></div>', 'goldw') +
      pos(298, 44, 196, 118, f'{tag(date)}<div class="clock">{clock}</div><div class="sub" style="position:absolute;left:12px;bottom:8px">{weather}</div>') +
      cells +
      pos(0, 330, 190, 44, f'<div class="mini">{img("ui/barn.png", 26)}<span>Animals</span><b>{animals}</b></div>', 'slim') +
      pos(196, 330, 150, 44, f'<div class="mini">{img("ui/crate.png", 26)}<span>Shipped</span><b>{shipped}</b></div>', 'slim') +
      pos(352, 330, 142, 44, f'<div class="mini"><span>At</span><b style="font-size:24px">{where}</b></div>', 'slim'))

def rucksack(tool_names, tool_icons, item_icons, sel_name, sel_sub):
    tc = ''.join(f'<div class="ic{" sel" if i == 0 else ""}">{img(ic, 48)}</div>' for i, ic in enumerate(tool_icons))
    ic = ''.join(f'<div class="ic{" e" if e else ""}">{img(i, 48)}</div>' for i, e in item_icons)
    return scr('Pack', head('Rucksack') +
      pos(0, 44, 244, 250, f'{tag("TOOLS")}<div class="g3">{tc}</div>') +
      pos(250, 44, 244, 250, f'{tag("ITEMS")}<div class="g3">{ic}</div>') +
      pos(0, 300, 494, 74, f'<div class="detail">{img(tool_icons[0], 56)}<div><b>{sel_name}</b><span>{sel_sub}</span></div></div>', 'slim'))

def livestock(tab, rows, c1, c1n, c2, c2n, c2good=True):
    items = ['Chickens', 'Cattle', 'Sheep', 'Sprites']
    rr = ''.join(f'<div class="ar">{img(r["icon"], 44)}<div class="am"><b>{r["name"]}</b>{r["hearts"]}</div>{r["right"]}</div>' for r in rows)
    return scr('Barn', head('Livestock') + seg(items, tab) +
      pos(0, 90, 340, 284, rr, 'listw') +
      pos(346, 90, 148, 146, f'{tag(c1n)}<div class="focal">{c1}</div>') +
      pos(346, 242, 148, 132, f'{tag(c2n)}<div class="focal{" g" if c2good else ""}">{c2}</div>'))

def maps(on, art, aw, ah, markers, chip, legend):
    lg = ''.join(f'<span class="lg">{img(i, 28)}{n}</span>' for i, n in legend)
    return scr('Maps', head('Maps') + seg(['Town', 'Farm'], on) +
      f'<div class="w mapw" style="left:0;top:90px;width:494px;height:230px"><img class="px" src="{src(art)}" style="width:{aw}px;height:{ah}px;position:absolute;left:{(494 - 4 - aw) / 2}px;top:{(230 - 4 - ah) / 2}px">{markers}<div class="cap">{chip}</div><div class="zk2"><span>−</span><span>+</span></div></div>' +
      pos(0, 326, 494, 48, f'<div class="legend">{lg}</div>', 'slim'))

S = []
# ============ FoMT ============
fam = []
for f in D['family']:
    row = apples(4, 12) if f.get('hasBerries') else hearts({'Popuri': 10, 'Spunky': 5, 'Speedy': 9}.get(f['name'], 5), 10, 9)
    fam.append(dict(icon=f['icon'], name=f['name'], role=f['role'], row=row))
FO = []
FO.append(('WAITING', waiting('HARVEST MOON: FRIENDS OF MINERAL TOWN')))
FO.append(('FARM', farm('Kakari', 'Jack', '617,271G', '6:00 AM', 'Spring 1 · Thu', 'Sunny', fam, '8 + 8', 34, 'Farmhouse')))
tl = [t['icon'] for t in D['tools']]
its = [(g['icon'], g.get('empty', False)) for g in D['itemGrid']] + [('asset:ui/crate.png', True)]
FO.append(('RUCKSACK', rucksack(None, tl, its[:9], 'Mythic Sickle', 'Tool')))
ch = []
for c, hn in zip(D['chickens'][:4], [3, 4, 1, 1]):
    ch.append(dict(icon=c['icon'], name=c['name'], hearts=hearts(hn, 10, 12), right='<span class="pill ok">Healthy</span>'))
FO.append(('BARN', livestock(0, ch, 8, 'CHICKENS', 0, 'SICK')))
mk = lambda a, x, y, w: f'<img class="px" src="{src(a)}" style="position:absolute;left:{x}px;top:{y}px;width:{w}px">'
FO.append(('MAPS', maps(0, 'ui/map-world.png', 480, 208, mk(D['mkPlayer'], 150, 130, 22) + mk(D['mkDog'], 186, 134, 22) + mk(D['mkHorse'], 214, 134, 22), 'Farmhouse', [(D['mkPlayer'], 'You'), (D['mkDog'], 'Spunky'), (D['mkHorse'], 'Speedy')])))
sh = D['shipped'][:5]
rows = ''.join(f'<div class="sr">{img(s["icon"], 40)}<div class="sm"><b>{s["name"]}</b><span>{s["group"]}</span></div><i>{s["count"]}</i></div>' for s in sh)
FO.append(('MEMO', scr('Memo', head('Memo') + seg(['Shipped', 'Fishing', 'Records'], 0) +
  pos(0, 90, 150, 284, f'{tag("KINDS")}<div class="focal">34</div><div class="rule"></div>{tag("TOTAL", "top:132px")}<div class="focal s2" style="top:152px">1,626</div><div class="sub" style="position:absolute;left:12px;bottom:10px">Seen 71 / 103</div>') +
  pos(156, 90, 338, 284, rows, 'listw'))))

# ============ MFoMT ============
M = []
M.append(('WAITING', waiting('HARVEST MOON: MORE FRIENDS OF MINERAL TOWN')))
mfam = [dict(icon=D['family'][0]['icon'], name='AA', role='You', row=apples(3, 12)), dict(icon=D['family'][2]['icon'], name='A', role='Dog', row=hearts(4, 10, 9))]
M.append(('FARM', farm('A Farm', 'AA', '12,480G', '6:00 AM', 'Spring 2 · Mon', 'Sunny', mfam, 6, 12, 'Farmhouse')))
M.append(('RUCKSACK', rucksack(None, tl[:5], [(D['itemGrid'][0]['icon'], False)] + [('asset:ui/crate.png', True)] * 8, 'Silver Sickle', 'Tool · equipped')))
sp = []
for s, hn, jb in zip(D['sprites'][:4], [2, 2, 2, 2], ['Idle', 'Idle', 'Idle', 'Idle']):
    sp.append(dict(icon=s['icon'], name=s['name'], hearts=hearts(hn, 10, 12), right=f'<span class="pill">{jb}</span>'))
M.append(('BARN', livestock(3, sp, 4, 'SPRITES', 0, 'WORKING', False)))
deg = [('Shipment', 16, 'ui/crate.png'), ('Fishing', 23, 'ui/fish.png'), ('Animals', 42, 'ui/chicken.png'), ('People', 0, 'ui/apple.png'), ('Cooking', 0, 'ui/seed.png'),
       ('Building', 50, 'ui/barn.png'), ('Tools', 71, 'ui/tool.png'), ('Letters', 33, 'ui/gift.png'), ('Events', 2, 'ui/gem.png'), ('Heroine', 3, 'ui/crown.png')]
def dc(n, v, ic): return f'<div class="dg{" z" if v == 0 else ""}">{img(ic, 28)}<span>{n}</span><b>{v}</b></div>'
M.append(('DEGREE', scr('Memo', head('Memo') + seg(['Degree', 'Shipped', 'Fishing', 'Records'], 0) +
  pos(0, 90, 150, 284, f'{tag("TOTAL")}<div class="focal">240</div><div class="sub" style="position:absolute;left:12px;top:96px">points</div><div class="rule" style="top:128px"></div><div class="sub" style="position:absolute;left:12px;top:138px;line-height:21px">Top: Tools<br>71 pts</div>') +
  pos(156, 90, 338, 284, '<div class="dgrid">' + ''.join(dc(*d) for d in deg) + '</div>', 'listw'))))
M.append(('FARM MAP', maps(1, 'ui/map-farm.png', 322, 221, mk(D['mkPlayer'], 160, 100, 20), 'Farm', [(D['mkPlayer'], 'You'), (D['mkDog'], 'Dog')])))

css = '''@font-face{font-family:J;src:url(Jersey10-Regular.ttf)}
*{box-sizing:border-box;margin:0}
body{background:#33281d;font-family:J;display:grid;grid-template-columns:repeat(3,538px);gap:26px 22px;padding:26px;width:max-content;color:#394522}
.cell h4{color:#f6d68a;font:400 20px J;letter-spacing:2px;margin:0 0 8px}
.scr{position:relative;width:538px;height:468px;background:#e8dbac;overflow:hidden}
.pg{position:absolute;left:22px;top:20px;width:494px;height:374px}
.px{image-rendering:pixelated}
.head{position:absolute;left:0;top:0;width:494px;height:36px;display:flex;justify-content:space-between;align-items:baseline;border-bottom:2px solid #cabb8a}.head b{font-weight:400;font-size:36px;line-height:34px;color:#394522}.head span{font-size:20px;color:#7e6a3c}
.w{position:absolute;background:#fff1c6;border:2px solid #ad8c54;box-shadow:inset 0 0 0 2px #fff7dc;padding:8px 12px}
.slim{padding:0}
.tag{position:absolute;left:12px;top:8px;font-size:20px;color:#7e6a3c;letter-spacing:1px}
.gold{position:absolute;left:12px;top:44px;display:flex;align-items:center;gap:12px}.gold b{font-weight:400;font-size:62px;line-height:60px;color:#7e411d}
.clock{position:absolute;left:12px;top:30px;font-size:54px;line-height:54px;color:#7e411d}.sub{font-size:22px;color:#7e6a3c}
.cellw{text-align:center;padding:6px 4px}.pc{display:grid;place-items:center;height:70px}.pn{font-size:30px;line-height:30px;color:#394522}.pr{font-size:19px;color:#7e6a3c;margin-bottom:4px}.ph{display:flex;justify-content:center}
.hr{display:inline-flex;gap:1px}
.mini{position:absolute;inset:0;display:flex;align-items:center;gap:8px;padding:0 12px;font-size:21px;color:#7e6a3c}.mini b{white-space:nowrap;font-weight:400;font-size:32px;color:#394522;margin-left:auto}
.g3{position:absolute;left:10px;right:10px;top:34px;bottom:10px;display:grid;grid-template-columns:repeat(3,1fr);grid-template-rows:repeat(3,1fr);gap:6px}
.ic{display:grid;place-items:center;background:#e8f0c2;border:2px solid #b7c27a}.ic.e{background:#f4e6b3;border-color:#d8c58a;opacity:.7}.ic.sel{border-color:#7e411d;box-shadow:inset 0 0 0 2px #fff7dc}
.detail{position:absolute;inset:0;display:flex;align-items:center;gap:14px;padding:0 14px}.detail b{display:block;font-weight:400;font-size:36px;line-height:34px;color:#394522}.detail span{font-size:22px;color:#7e6a3c}
.seg{position:absolute;display:grid;place-items:center;font-size:23px;background:#ebddae;border:2px solid #ad8c54;color:#394522}.seg.on{background:#f6d68a;border-color:#7e411d;color:#7e411d}
.listw{padding:6px 10px;display:flex;flex-direction:column}
.ar{display:flex;align-items:center;gap:12px;height:68px;border-bottom:2px solid #f0dd9c}.ar:last-child{border:0}.am b{display:block;font-weight:400;font-size:30px;line-height:28px;color:#394522}.am{flex:1}
.pill{font-size:20px;padding:0 10px;background:#ebddae;border:2px solid #ad8c54;color:#7e6a3c}.pill.ok{background:#d9e8b8;border-color:#849054;color:#394522}
.focal{position:absolute;left:12px;top:36px;font-size:76px;line-height:76px;color:#7e411d}.focal.g{color:#5b6f2e}.focal.s2{font-size:50px;line-height:50px}
.rule{position:absolute;left:12px;right:12px;top:108px;border-top:2px solid #e3d08e}
.mapw{padding:0;overflow:hidden;background:#cde8a0}.cap{position:absolute;left:10px;bottom:10px;background:#fff1c6;border:2px solid #ad8c54;padding:0 12px;font-size:23px;color:#394522}
.zk2{position:absolute;right:10px;bottom:10px;display:flex;gap:6px}.zk2 span{width:42px;height:42px;display:grid;place-items:center;font-size:30px;color:#7e411d;background:#fff1c6;border:2px solid #ad8c54}
.legend{position:absolute;inset:0;display:flex;align-items:center;justify-content:space-around;font-size:24px;color:#394522}.lg{display:flex;align-items:center;gap:8px}
.sr{display:flex;align-items:center;gap:12px;height:54px;border-bottom:2px solid #f0dd9c}.sr:last-child{border:0}.sm{flex:1}.sm b{display:block;font-weight:400;font-size:28px;line-height:26px}.sm span{font-size:18px;color:#7e6a3c}.sr i{font-style:normal;font-size:36px;color:#7e411d}
.dgrid{display:grid;grid-template-columns:1fr 1fr;gap:6px;height:100%}.dg{display:flex;align-items:center;gap:8px;padding:0 8px;background:#fff7dc;border:2px solid #e3d08e;font-size:24px}.dg span{flex:1}.dg b{font-weight:400;font-size:34px;color:#7e411d}.dg.z{opacity:.6}
.nav{position:absolute;left:22px;right:22px;bottom:18px;height:54px;display:flex;gap:6px}
.tab{flex:1;background:#ebddae;border:2px solid #ad8c54;display:grid;place-items:center;font-size:23px;color:#394522}.tab.on{background:#f6d68a;border-color:#7e411d;color:#7e411d}.tab.gear{flex:0 0 54px}
.wait{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}.wn{font-size:32px;line-height:34px;color:#394522;letter-spacing:1px;max-width:86%}.ws{font-size:20px;color:#7e6a3c;margin-top:8px}
.open{position:absolute;bottom:34px;background:#f6d68a;border:2px solid #7e411d;color:#7e411d;font-size:26px;padding:4px 30px}
'''
def page(name, S, out):
    html = '<html><head><meta charset=utf-8><style>' + css + '</style></head><body>' + ''.join(f'<div class="cell"><h4>{n}</h4>{h}</div>' for n, h in S) + '</body></html>'
    open(HERE + f'/{name}.html', 'w').write(html)
    subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser', '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1760,1100', f'--screenshot={out}', 'file://' + HERE + f'/{name}.html'], capture_output=True)
page('mock-fomt', FO, HERE + '/../mockup-v2.png')
page('mock-mfomt', M, HERE + '/../../../harvest-moon-mfomt-companion/art/mockup-v2.png')
