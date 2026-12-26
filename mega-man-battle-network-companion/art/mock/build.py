"""Mockups for the MMBN 1/2/3 redesign (sample data from each pack's preview-data.json). Run: python3 build.py"""
import base64, json, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = HERE + '/../../../'
_c = {}
def b64(p):
    if p not in _c: _c[p] = 'data:image/png;base64,' + base64.b64encode(open(p, 'rb').read()).decode()
    return _c[p]
PACKS = {1: 'mega-man-battle-network-companion', 2: 'mega-man-battle-network-2-companion', 3: 'mega-man-battle-network-3-companion'}
def load(n): return json.load(open(ROOT + PACKS[n] + '/preview-data.json'))
def im(n, a, w, h=None, extra=''):
    p = ROOT + PACKS[n] + '/assets/' + a.replace('asset:', '')
    return f'<img class="px" src="{b64(p)}" style="width:{w}px;{f"height:{h}px;" if h else ""}{extra}">'
def raw(path, w, h, extra=''): return f'<img src="{b64(path)}" style="width:{w}px;height:{h}px;object-fit:cover;{extra}">'
def pos(x, y, w, h, inner, cls=''): return f'<div class="w {cls}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px">{inner}</div>'
def tag(t, extra=''): return f'<div class="tag" style="{extra}">{t}</div>'

def nav(n, tabs, on):
    t = ''.join(f'<div class="nt{" on" if x == on else ""}"><i></i>{x}</div>' for x in tabs)
    return f'<div class="nav">{t}<div class="gear">{im(1, "ui/gear.png", 24)}</div></div>'
def head(title, pill, right):
    return f'<div class="head"><b>{title}</b><span class="pill">{pill}</span><em>{right}</em></div>'
def scr(n, tabs, on, body): return f'<div class="scr g{n}"><div class="pg">{body}</div>{nav(n, tabs, on)}</div>'
def wait(title):
    return f'<div class="scr wait"><div class="wn">{title}</div><div class="ws">GBA Duo companion pack</div><div class="open">OPEN</div></div>'

def codes(cs, sel):
    return '<div class="codes">' + ''.join(f'<span class="{"on" if c == sel else ""}">{c}</span>' for c in cs) + '</div>'

def chip_panel(n, c, x, y, w, h, extra_codes=None, no=None):
    art = c.get('art') or c.get('picture')
    el = f'<span class="el" style="background:{c["elemColor"]}"></span>{c["elem"]}' if c.get('hasElem') else ''
    body = f'<div class="art">{im(n, art, 128, 112)}</div><div class="cn">{c["name"]}</div>'
    body += f'<div class="cs"><span class="cl">{c["code"]}</span><b>{c["atkText"]}</b></div><div class="cd">{c["desc"]}</div>'
    if extra_codes: body += codes(extra_codes, c['code'])
    return pos(x, y, w, h, body, 'chipw')

def rows(n, items, y, h, rh, fmt, sel=0):
    out = ''
    for i, it in enumerate(items):
        out += f'<div class="row{" sel" if i == sel else ""}" style="height:{rh}px">{fmt(it)}</div>'
    return f'<div class="w listw" style="left:{y[0]}px;top:{y[1]}px;width:{y[2]}px;height:{h}px">{out}</div>'

def folder_screen(n, D, tabs, on, tabrow, title, pill, right):
    f = D['folder'][:7 if not tabrow else 6]
    chip = D.get('selChip') or D.get('chip') or f[0]
    ex = ['B', 'K', 'L', 'P', 'S'] if n == 1 else None
    fmt = lambda c: f'{im(n, c["icon"], 32)}<span class="nm">{c["name"]}</span><span class="cc">{c["code"]}</span><b class="av">{c["atkText"] if c.get("atk") else "·"}</b>'
    ty = 44; body = head(title, pill, right)
    if tabrow:
        tabs_ = ''.join(f'<div class="ft{" on" if i == 0 else ""}" style="left:{196 + i * (298 / len(tabrow)):.0f}px;width:{298 / len(tabrow) - 4:.0f}px">{t}</div>' for i, t in enumerate(tabrow))
        body += tabs_ ; ly, lh = 90, 284
    else: ly, lh = 44, 330
    body += chip_panel(n, chip, 0, 44, 190, 330, ex)
    body += rows(n, f, (196, ly, 298), lh, 44 if tabrow else 46, fmt)
    return scr(n, tabs, on, body)

def library_screen(n, D, tabs, on, title, pill, right, lib):
    chip = D.get('libChip') or D.get('chip') or D['folder'][0]
    icons = [c['icon'] for c in D['folder']]
    fmt = lambda r: f'<span class="no">{r[0]}</span>{im(n, icons[r[0] % len(icons)], 32)}<span class="nm">{r[1]}</span><span class="stars">{r[2]}</span><b class="av">{r[3]}</b>'
    body = head(title, pill, right) + chip_panel(n, chip, 0, 44, 190, 330, ['F', 'G', 'H', 'I', 'J'] if n == 1 else None)
    body += rows(n, lib, (196, 44, 298), 330, 46, fmt)
    return scr(n, tabs, on, body)

def mega_screen(n, tabs, on, title, pill, right, hp, hpmax, left_win, right_top, right_bot):
    face = im(1, 'ui/mm-face.png', 80, 96)
    body = head(title, pill, right)
    body += pos(0, 44, 190, 150, f'<div class="face">{face}</div><div class="hpt">{tag("HP", "position:static")}<div class="hpv">{hp}</div>{f"<div class=hpm>/ {hpmax}</div>" if hpmax else ""}</div>', 'dark hpw')
    body += pos(0, 200, 190, 174, left_win, 'dark')
    body += pos(196, 44, 298, 160, right_top, 'dark')
    body += pos(196, 210, 298, 164, right_bot, 'dark')
    return scr(n, tabs, on, body)
def pips(v, tot=5): return '<span class="pp">' + ''.join(f'<i class="{"on" if i < v else ""}"></i>' for i in range(tot)) + '</span>'
def stat_rows(items):
    return ''.join(f'<div class="st"><span>{a}</span>{b}</div>' for a, b in items)
def kv(items): return ''.join(f'<div class="kv"><span>{a}</span><b>{b}</b></div>' for a, b in items)

def mail_screen(n, tabs, on, title, pill, right, mails, body_text, who, subj):
    fmt = lambda m: f'<div class="ml"><small>{m[0]}</small><span>{m[1]}</span></div>'
    body = head(title, pill, right) + rows(n, mails[:6], (0, 44, 300), 330, 46, fmt)
    body += pos(306, 44, 188, 330, f'{tag("FROM")}<div class="mf">{who}</div>{tag("SUBJECT", "margin-top:6px")}<div class="ms">{subj}</div><div class="mb">{body_text}</div><div class="mface">{im(1, "ui/mm-face.png", 40, 48)}</div>', 'chipw')
    return scr(n, tabs, on, body)

def items_screen(n, tabs, on, title, pill, right, items, name, kind, desc, counters=None):
    y0 = 44; body = head(title, pill, right)
    if counters:
        cw = (494 - 12) / 3
        body += ''.join(pos(i * (cw + 6), 44, cw, 44, f'<div class="ctr"><span>{a}</span><b>{b}</b></div>', 'dark') for i, (a, b) in enumerate(counters))
        y0 = 94
    fmt = lambda it: f'<span class="nm">{it[0]}</span><b class="av">{it[1]}</b>'
    h = 374 - y0
    body += rows(n, items, (0, y0, 300), h, 44, fmt)
    body += pos(306, y0, 188, h, f'{tag(kind)}<div class="in">{name}</div><div class="id">{desc}</div>', 'chipw')
    return scr(n, tabs, on, body)

def map_screen(n, tabs, on, title, pill, right, mapimg, cap):
    body = head(title, pill, right)
    body += f'<div class="w mapw" style="left:0;top:44px;width:494px;height:330px">{raw(mapimg, 494, 330, 'object-fit:contain;image-rendering:pixelated;')}<div class="ptr"></div><div class="cap">{cap}</div><div class="zk"><span>−</span><span>+</span></div></div>'
    return scr(n, tabs, on, body)

css = '''@font-face{font-family:J;src:url(Jersey10-Regular.ttf)}
*{box-sizing:border-box;margin:0}
body{background:#1b2020;font-family:J;display:grid;grid-template-columns:repeat(3,538px);gap:26px 22px;padding:26px;width:max-content;color:#292929}
.cell h4{color:#ffe000;font:400 20px J;letter-spacing:2px;margin:0 0 8px}
.scr{position:relative;width:538px;height:468px;background:#313939;overflow:hidden}
.g2{background-color:#2c3a3c;background-image:linear-gradient(#34484a 1px,transparent 1px),linear-gradient(90deg,#34484a 1px,transparent 1px);background-size:16px 16px}
.g3{background-color:#2f3d38;background-image:linear-gradient(#3b5248 1px,transparent 1px),linear-gradient(90deg,#3b5248 1px,transparent 1px);background-size:16px 16px}
.pg{position:absolute;left:22px;top:14px;width:494px;height:380px}
.px{image-rendering:pixelated}
.head{position:absolute;left:0;top:0;width:494px;height:36px;display:flex;align-items:center;gap:10px;color:#fff7ce}.head b{font-weight:400;font-size:38px;line-height:36px;flex:1;letter-spacing:1px}
.head .pill{background:#f78c00;color:#fff;font-size:22px;padding:0 12px;height:26px;line-height:28px;border:2px solid #ef8452}.head em{font-style:normal;font-size:30px;color:#fff7ce;letter-spacing:1px}
.w{position:absolute;background:#fff7ce;border:3px solid #ef8452;padding:8px 10px;color:#292929}
.w.dark{background:#4a5a63;border-color:#7b8c84;color:#fff7ce}
.tag{font-size:19px;color:#7b8c84;letter-spacing:1px;line-height:20px}.dark .tag{color:#c8d4cc}
.chipw{text-align:center}.art{display:grid;place-items:center;background:#e7e7ad;border:2px solid #ef8452;padding:6px 0;margin-bottom:6px}
.cn{font-size:32px;line-height:32px}.cs{display:flex;justify-content:center;align-items:center;gap:12px;margin:2px 0 4px}.cl{background:#292929;color:#ffe000;font-size:26px;width:32px;line-height:30px}.cs b{font-weight:400;font-size:54px;line-height:54px;color:#c85d1f}
.cd{font-size:21px;line-height:22px;color:#4a5a63}.codes{display:flex;gap:4px;justify-content:center;margin-top:8px}.codes span{width:30px;height:34px;display:grid;place-items:center;background:#4a5a63;color:#fff7ce;font-size:22px;border:2px solid #7b8c84}.codes .on{background:#21ad10;border-color:#fff;color:#fff}
.listw{padding:5px 6px;display:flex;flex-direction:column}
.row{display:flex;align-items:center;gap:10px;padding:0 8px;font-size:28px;border-bottom:2px solid #efe7c6}.row.sel{background:#c9e69a;border:2px solid #21ad10;margin:1px 0}
.nm{flex:1;line-height:28px}.cc{font-size:26px;width:22px;text-align:center}.av{font-weight:400;font-size:28px;color:#c85d1f;min-width:44px;text-align:right}.no{width:30px;font-size:22px;color:#7b8c84;text-align:right}.stars{font-size:20px;color:#c85d1f;width:44px}
.ft{position:absolute;top:44px;height:40px;display:grid;place-items:center;font-size:24px;background:#4a5a63;color:#fff7ce;border:2px solid #7b8c84}.ft.on{background:#c9e69a;color:#292929;border:3px solid #21ad10}
.face{position:absolute;left:10px;top:12px}.hpt{position:absolute;left:100px;top:14px}.hpv{font-size:62px;line-height:60px;color:#fff7ce}.hpm{font-size:26px;color:#c8d4cc}
.st{display:flex;align-items:center;justify-content:space-between;font-size:28px;height:42px;color:#fff7ce;letter-spacing:1px}.st span:first-child{width:92px}.pp{display:flex;gap:4px}.pp i{width:16px;height:28px;border-radius:12px;background:#313939;border:2px solid #7b8c84}.pp i.on{background:#21ad10;border-color:#a6f08a}
.kv{display:flex;justify-content:space-between;align-items:baseline;font-size:25px;height:36px;color:#c8d4cc;border-bottom:2px solid #5d6f78}.kv b{font-weight:400;font-size:34px;color:#ffe000}
.armor{display:grid;grid-template-columns:1fr 1fr;gap:6px;margin-top:6px}.armor div{height:48px;display:grid;place-items:center;font-size:24px;background:#313939;border:2px solid #7b8c84;color:#fff7ce}.armor .on{background:#21ad10;border-color:#fff;color:#fff}
.ml{display:flex;flex-direction:column;line-height:22px}.ml small{font-size:18px;color:#107bce}.ml span{font-size:26px;line-height:24px}
.mf{font-size:30px;line-height:30px}.ms{font-size:28px;line-height:26px;color:#c85d1f}.mb{font-size:21px;line-height:23px;margin-top:10px;text-align:left;color:#4a5a63}.mface{position:absolute;right:10px;bottom:8px}
.in{font-size:38px;line-height:36px;margin-top:6px}.id{font-size:22px;line-height:24px;margin-top:10px;color:#4a5a63;text-align:left}
.ctr{display:flex;justify-content:space-between;align-items:center;font-size:23px;height:100%;color:#fff7ce}.ctr b{font-weight:400;font-size:26px;color:#ffe000}.w.dark:has(.ctr){padding:4px 10px}
.mapw{padding:0;overflow:hidden;background:#0a0e0e}.ptr{position:absolute;left:236px;top:150px;width:26px;height:26px;border-radius:50%;background:#ffe000;border:4px solid #ef8452}.cap{position:absolute;left:10px;bottom:10px;background:#fff7ce;border:3px solid #ef8452;padding:0 12px;font-size:23px}
.zk{position:absolute;right:10px;bottom:10px;display:flex;gap:6px}.zk span{width:40px;height:40px;display:grid;place-items:center;font-size:28px;color:#ffe000;background:#4a5a63;border:2px solid #7b8c84}
.nav{position:absolute;left:0;right:0;bottom:0;height:60px;background:#4a5a63;border-top:4px solid #ef8452;display:flex;align-items:center;justify-content:space-between;padding:0 14px 4px}
.nt{display:flex;align-items:center;gap:4px;font-size:24px;color:#fff7ce;letter-spacing:.5px}.nt i{width:10px;height:14px}.nt.on{color:#ffe000}.nt.on i{background:#21ad10;clip-path:polygon(0 0,100% 50%,0 100%)}
.wait{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}.wn{font-size:34px;line-height:36px;color:#ffe000;letter-spacing:1px;max-width:86%}.ws{font-size:20px;color:#c8d4cc;margin-top:8px;letter-spacing:1px}
.open{position:absolute;bottom:34px;border:3px solid #fff7ce;color:#ffe000;font-size:34px;padding:2px 30px;letter-spacing:2px}
'''
def page(name, S, out):
    html = '<html><head><meta charset=utf-8><style>' + css + '</style></head><body>' + ''.join(f'<div class="cell"><h4>{t}</h4>{h}</div>' for t, h in S) + '</body></html>'
    open(HERE + f'/{name}.html', 'w').write(html)
    subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser', '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1760,1700', f'--screenshot={out}', 'file://' + HERE + f'/{name}.html'], capture_output=True)

# ---------------- BN1 ----------------
D = load(1); T = ['Folder', 'MegaMan', 'Email', 'Items', 'Network', 'Map']; Z = D['zenny']
lib1 = [(1, 'Cannon', '*', 'x1'), (2, 'HiCannon', '**', 'x4'), (3, 'MCannon', '***', 'x5'), (4, 'Shotgun', '*', 'x1'), (5, 'CrossGun', '*', 'x1'), (6, 'Spreader', '**', 'x1'), (7, 'Bubbler', '*', 'x1')]
S1 = [('WAITING', wait('MEGA MAN BATTLE NETWORK')),
 ('FOLDER', folder_screen(1, D, T, 'Folder', None, 'Folder 30', 'sack', Z)),
 ('LIBRARY', library_screen(1, D, T, 'Folder', 'Library 136', 'seen', Z, lib1)),
 ('MEGAMAN', mega_screen(1, T, 'MegaMan', 'MegaMan.exe', 'LV. 100', '', 1000, None,
    kv([('ZENNY', Z), ('CHIPS', D['chips'])]) + f'<div style="font-size:20px;line-height:21px;margin-top:8px;color:#c8d4cc">Tap a pip to boost a feature, tap an armor to wear it.</div>',
    tag('ARMOR') + '<div class="armor"><div>Armor</div><div class="on">HeatArmr</div><div>AquaArmr</div><div>WoodArmr</div></div>',
    stat_rows([('ATTACK', pips(5)), ('RAPID', pips(5)), ('CHARGE', pips(5))]))),
 ('EMAIL', mail_screen(1, T, 'Email', 'Email 32', '', Z, [('BattleML', 'The LifeVirus'), ('BattleML', 'Rare chips!'), ('BattleML', 'Re:Aura, cont.'), ('BattleML', 'Aura, cont.'), ('Dad', 'Lab location'), ('Higsby', 'Old friend'), ('BattleML', 'Aura, cont.')], 'Did you all see the WWW broadcast? Things are getting sticky!', 'BattleML', 'The LifeVirus')),
 ('ITEMS', items_screen(1, T, 'Items', 'Items 23', 'key', Z, [('PET', ''), ('IceBlock', 'x4'), ('WaterGun', ''), ('SchoolID', ''), ('SciLabID', ''), ('Message', ''), ('WWW PIN', '')], 'PET', 'KEY ITEM', "Lan's terminal program MegaMan.EXE is installed.")),
 ('NETWORK', scr(1, T, 'Network', head('Network', '', Z) +
   pos(0, 44, 300, 210, ''.join(f'<div class="row{" sel" if i == 0 else ""}" style="height:64px"><span class="nm" style="font-size:34px">{r}</span></div>' for i, r in enumerate(['Trade', 'Battle(test)', 'Battle(real!)'])), 'listw') +
   pos(306, 44, 188, 210, f'{tag("CHIPS")}<div class="cs" style="justify-content:flex-start;margin-top:6px"><b style="font-size:60px">7820</b></div>{tag("BATTLES", "margin-top:14px")}<div class="cs" style="justify-content:flex-start"><b style="font-size:48px">0 W / 0</b></div>', 'chipw') +
   pos(0, 260, 494, 114, f'<div style="display:flex;align-items:center;gap:16px;height:100%;text-align:left">{im(1, "ui/mm-face.png", 64, 77)}<div class="id" style="margin:0;font-size:26px;line-height:28px">Trade chips with a friend. Needs a link cable.</div></div>', 'chipw'))),
 ('MAP', map_screen(1, T, 'Map', 'Map', '', Z, '/Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/mega-man-battle-network-companion/assets/_preview/153b379ffa4f.png', 'Den Area'))]
page('mock1', S1, HERE + '/../mockup-v2.png')

# ---------------- BN2 ----------------
D = load(2); T = ['Folder', 'Library', 'MegaMan', 'Mail', 'Items', 'Map']; Z = D['zenny']
lib2 = [(1, 'Cannon', '*', 'x10'), (2, 'HiCannon', '**', 'x10'), (3, 'MCannon', '***', 'x3'), (4, 'Shotgun', '*', 'x1'), (5, 'V-Gun', '*', 'x7'), (6, 'CrossGun', '*', 'x6'), (7, 'Spreader', '**', 'x9')]
S2 = [('WAITING', wait('MEGA MAN BATTLE NETWORK 2')),
 ('FOLDER', folder_screen(2, D, T, 'Folder', ['Fldr1', 'Fldr2'], 'Folder1', '1088MB', Z)),
 ('LIBRARY', library_screen(2, D, T, 'Library', 'Library', '260/260', Z, lib2)),
 ('MEGAMAN', mega_screen(2, T, 'MegaMan', 'MegaMan.exe', 'HP 920', Z, 920, 920,
    tag('STYLE') + '<div class="in" style="color:#fff7ce;font-size:34px;margin:2px 0 6px">AquaGuts <small style="font-size:20px">V2</small></div>' + tag('LEARNED') + '<div style="font-size:26px;line-height:30px;margin-top:2px">NormStyl<br>AquaGuts V2</div>',
    stat_rows([('ATTACK', pips(5, 8)), ('RAPID', pips(2, 8)), ('CHARGE', pips(4, 8))]),
    tag('NETWORK') + kv([('CHIPS', '299'), ('ZENNY', Z)]))),
 ('MAIL', mail_screen(2, T, 'Mail', 'Mail', '31', Z, [('Center', 'City NetBatt.'), ('Dad', "It's OK now"), ('MailNews', 'Major quake'), ('Chaud', 'Report'), ('MailNews', 'More damage'), ('Dad', 'ShldStyl info'), ('Famous', 'Folder usage!')], 'The city is in danger. Please be careful out there.', 'Center', 'City NetBatt.')),
 ('KEY ITEMS', items_screen(2, T, 'Items', 'Key Items', '52', Z, [('PET', ''), ('Fan', ''), ('Binocs', ''), ('BadDataB', ''), ('Passport', ''), ('Chopstck', '')], 'PET', 'KEY ITEM', "Lan's portable terminal with MegaMan.EXE", [('MiniEnrg', '5/5'), ('FullEnrg', '3/5'), ('Unlocker', '3/5')])),
 ('MAP', map_screen(2, T, 'Map', 'Map', '', Z, '/Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/mega-man-battle-network-2-companion/assets/_preview/ff3e8221d195.png', 'Lan HP'))]
page('mock2', S2, HERE + '/../../../mega-man-battle-network-2-companion/art/mockup-v2.png')

# ---------------- BN3 ----------------
D = load(3); T = ['Folder', 'Library', 'MegaMan', 'E-mail', 'Items', 'Map']; Z = D['zenny']
lib3 = [(1, 'Cannon', '*', '1'), (2, 'HiCannon', '**', '1'), (3, 'MCannon', '***', '1'), (4, 'AirShot1', '*', '2'), (5, 'AirShot2', '**', '1'), (6, 'AirShot3', '***', '1'), (7, 'LavaCan1', '*', '1')]
S3 = [('WAITING', wait('MEGA MAN BATTLE NETWORK 3')),
 ('FOLDER', folder_screen(3, D, T, 'Folder', ['Fldr1', 'Fldr2', 'AprFldr'], 'Chip Folder', '1104MB', Z)),
 ('LIBRARY', library_screen(3, D, T, 'Library', 'Library', '338/344', Z, lib3)),
 ('MEGAMAN', mega_screen(3, T, 'MegaMan', 'MegaMan', '', Z, 1000, 1000,
    tag('STYLE') + '<div class="in" style="color:#fff7ce;font-size:36px;margin:2px 0 6px">AquaCust</div><div class="kv" style="border:0"><span>ELEMENT</span><b style="color:#7fb8ff">Aqua</b></div>',
    tag('POWER-UPS') + kv([('HPMemory', '45'), ('RegUP', '25'), ('SubMem', '8')]),
    tag('WALLET') + kv([('ZENNY', Z), ('BugFrag', '16')]))),
 ('E-MAIL', mail_screen(3, T, 'E-mail', 'E-mail', '39', Z, [('Dad', 'Custom Style'), ('Dad', 'Team Style'), ('Dad', 'Use this'), ('SciLab', 'Emergency'), ('Chaud', 'Head to Square'), ('Frmr R10', 'The Rank9 Navi'), ('Mayl', 'Come quickly!')], 'Come to the lab when you can. I want to show you something.', 'Dad', 'Custom Style')),
 ('KEY ITEM', items_screen(3, T, 'Items', 'Key Item', '43', Z, [('PET', ''), ('Parasol', ''), ('Needle', ''), ('PET Case', ''), ('Tally', ''), ('Rank 9', '')], 'PET', 'KEY ITEM', "Lan's portable terminal. I'm installed in here!", [('MiniEnrg', '8/8'), ('FullEnrg', '8/8'), ('SneakRun', '8/8')])),
 ('MAP', map_screen(3, T, 'Map', 'Map', '', Z, '/Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/mega-man-battle-network-3-companion/assets/_preview/58ee30e013d5.png', 'ACDC Area'))]
page('mock3', S3, HERE + '/../../../mega-man-battle-network-3-companion/art/mockup-v2.png')
