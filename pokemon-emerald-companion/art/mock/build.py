"""Emerald companion mockup v2 (all current features). Sample data = ../../preview-data.json. Run: python3 build.py"""
import base64, json, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); PK = os.path.join(HERE, '..', '..')
D = json.load(open(PK + '/preview-data.json'))
_c = {}
def b64(p):
    if p not in _c: _c[p] = 'data:image/png;base64,' + base64.b64encode(open(p, 'rb').read()).decode()
    return _c[p]
def A(a): return PK + '/assets/' + a.replace('asset:', '')
def im(a, w, h=None, cls='', extra=''):
    return f'<img class="px {cls}" src="{b64(A(a))}" style="width:{w}px;{f"height:{h}px;" if h else ""}{extra}">'
def typ(a, w=48): return im(a, w, round(w * 12 / 32))
def chip(t, cls=''): return f'<span class="chip {cls}">{t}</span>'
def tab(t): return f'<span class="wtab">{t}</span>'
def bar(p, cls='', h=12): return f'<div class="bar {cls}" style="height:{h}px"><i style="width:{max(0, min(1, p)) * 100:.1f}%"></i></div>'
def hpbar(m, h=12): return bar(m['hpPct'], 'hp ' + ('low' if m.get('hpLow') else 'mid' if m.get('hpMid') else ''), h)
def win(cls, inner, style=''): return f'<div class="win {cls}" style="{style}">{inner}</div>'
def top(t, right=''): return f'<div class="wtop">{tab(t)}<span class="sp"></span>{right}</div>'

gems = ''.join(f'<img class="px gem{"" if b["earned"] else " off"}" src="{b64(A(b["src"]))}">' for b in D['badges'])
def hdr(title, back=False, battle=False, tail=None):
    t = f'<div class="hdr-title{" bt" if battle else ""}">{"<b class=bk>‹</b>" if back else ""}<span>{title}</span></div>'
    tl = tail or f'<div class="hdr-tail"><span class="hs">{im("ui/clock.png", 15)}{D["time"]}</span><span class="hs">{im("ui/coin.png", 15)}{D["money"]}</span><span class="gems">{gems}</span></div>'
    return f'<div class="hdr">{t}{tl}</div>'

NAV = [('BAG', 'bag'), ('MAP', 'map'), ('POKÉMON', 'party'), ('POKÉDEX', 'dex'), ('TRAINER', 'opt')]
def nav(on):
    return ('<div class="nav">' + ''.join(f'<div class="nt{" on" if k == on else ""}"><span>{t}</span></div>' for t, k in NAV)
            + f'<div class="gearb{" on" if on == "set" else ""}">{im("ui/gear.png", 30, 30)}</div></div>')
def screen(cls, head, body, foot): return f'<div class="scr {cls}">{head}<div class="body">{body}</div>{foot}</div>'

# ---------- bag ----------
B = D['bag']
POCK = [('ITEMS', 'ui/pk-items.png', 24), ('BALLS', 'ui/pk-balls.png', 3), ('TM/HM', 'ui/pk-tm.png', 2), ('BERRIES', 'ui/pk-berries.png', 8), ('KEY', 'ui/pk-key.png', 1)]
def bag_screen():
    pk = ''.join(f'<div class="pk{" on" if i == 0 else ""}"><span>{t}</span></div>' for i, (t, ic, n) in enumerate(POCK))
    rows = ''.join(f'<div class="row{" sel" if i == 0 else ""}">{im(it["icon"], 36, 36)}<span class="nm">{it["name"]}</span><b class="ct">{it["count"]}</b></div>' for i, it in enumerate(B['items'][:5]))
    left = win('w-list', f'<div class="pks">{pk}</div><div class="rows">{rows}</div>', 'width:320px')
    it = B['items'][0]
    insp = win('w-insp', top('ITEM') + f'<div class="pad"><div class="itile">{im(it["icon"], 64, 64)}</div><div class="in">{it["name"]}</div><div class="chips">{chip("x5", "teal")}{chip("¥" + it["price"], "peach")}</div><div class="idesc">{it["desc"]}</div></div>', 'width:190px;flex:1')
    slots = win('w-slots', f'<div class="kv"><span>BAG SLOTS</span><b>{B["used"]}/{B["capacity"]}</b></div>' + bar(int(B['used']) / int(B['capacity']), 'ex', 10), 'width:190px;height:62px;flex:none')
    return screen('s-bag', hdr('BAG'), left + f'<div class="col" style="width:190px;gap:8px">{insp}{slots}</div>', nav('bag'))

# ---------- map ----------
M = D['map']
def pin(x, y): return f'<div class="pin" style="left:{x};top:{y}"><span></span><i></i></div>'
def map_screen(world=False):
    pic = im('ui/hoenn.png', 300, 160) if world else im('ui/map.png', 300, 160)
    tg = f'<span class="tg{"" if world else " on"}">TOWN</span><span class="tg{" on" if world else ""}">WORLD</span>'
    mp = pin(M['wx'], M['wy']) if world else pin(M['mx'], M['my'])
    mapw = win('w-map', top('MAP', tg) + f'<div class="pad"><div class="mapbox">{pic}{mp}<div class="zoom"><b>–</b><b>+</b></div></div><div class="loc">{im("ui/pin.png", 24, 24)}<span class="ln">{M["route"]}</span>{chip(M["kind"], "teal")}</div></div>', 'width:292px')
    w = ''.join(f'<div class="wrow">{im(x["sprite"], 52, 52)}<div class="wi"><div class="wnm">{x["name"]}</div><div class="wl">{x["level"]}</div></div><b class="wc">{x["chance"]}</b></div>' for x in M['wild'])
    wild = win('w-wild', top('WILD HERE') + f'<div class="pad">{chip("METHOD · " + M["wildMethod"], "peach")}<div class="wrows">{w}</div></div>', 'flex:1;min-width:0')
    return screen('s-map', hdr('MAP'), mapw + wild, nav('map'))

# ---------- party ----------
P = D['party']
def mcard(m, cls, spr, big=False):
    st = chip(m['status'], 'teal') if m['hasStatus'] else ''
    ty = ''.join(typ(t['src'], 44 if not big else 52) for t in m['types'])
    g = im('ui/male.png', 11, 12) if m['male'] else im('ui/female.png', 11, 12)
    return (f'<div class="mc {cls}{" faint" if m["fainted"] else ""}"><div class="mspr">{im(m["sprite"], spr, spr)}</div><div class="mi">'
            f'<div class="mt"><span class="mn">{m["name"]}</span>{g}{"<span class=ml>LV" + str(m["level"]) + "</span>" if "wide" in cls else ""}</div>'
            f'<div class="mty">{ty}{st}</div><div class="mh"><span class="hpt">HP</span>{hpbar(m, 10)}</div><div class="mv"><span class="lvs">{"" if "wide" in cls else "LV" + str(m["level"])}</span>{m["hp"]}/{m["maxHp"]}</div></div></div>')
def party_screen():
    T = D['team']
    lead = P[0]
    leadc = win('w-lead', (f'<div class="lbadge">{chip("LEAD", "red")}<span class="dno">NO.{lead["dex"]}</span></div><div class="lspr">{im(lead["sprite"], 124, 124)}</div>'
        f'<div class="ln2"><span>{lead["name"]}</span>{im("ui/male.png", 14, 16)}</div><div class="lv2">LV{lead["level"]}</div><div class="ty">{typ(lead["types"][0]["src"], 60)}</div>'
        f'<div class="mh"><span class="hpt">HP</span>{hpbar(lead, 14)}</div><div class="mv">{lead["hp"]}/{lead["maxHp"]}</div>'
        f'<div class="mh"><span class="hpt xp">EXP</span>{bar(lead["expPct"], "xpb", 10)}</div><div class="mv sm">{lead["toNext"]} TO NEXT LV</div>'), 'width:178px')
    strip = win('w-team', f'<div class="tstrip">{im("ui/ball.png", 24, 22)}<div><div class="tl">TEAM HP</div><div class="tv">{T["hp"]}/{T["maxHp"]}</div></div>{bar(T["hpPct"], "hp", 14)}{chip("6/6", "teal")}</div>', 'height:54px;flex:none')
    cards = [mcard(m, 'm', 48) for m in P[1:5]]
    last = mcard(P[5], 'm wide', 48)
    right = f'<div class="col" style="flex:1;gap:8px">{strip}<div class="g2">{cards[0]}{cards[1]}</div><div class="g2">{cards[2]}{cards[3]}</div><div class="g1">{last}</div></div>'
    return screen('s-party', hdr('POKÉMON'), leadc + right, nav('party'))

# ---------- detail ----------
Y = P[0]
def left_col():
    return win('w-sum', (f'<div class="dno">NO.{Y["dex"]}</div><div class="sframe">{im(Y["sprite"], 112, 112)}</div><div class="ln2"><span>{Y["name"]}</span>{im("ui/male.png", 14, 16)}</div>'
        f'<div class="lvr">{im("ui/ball.png", 20, 18)}<b>LV{Y["level"]}</b>{typ(Y["types"][0]["src"], 54)}</div><div class="mh"><span class="hpt">HP</span>{hpbar(Y, 12)}</div><div class="mv">{Y["hp"]}/{Y["maxHp"]}</div>'), 'width:176px;background:#a0c098')
def tabs(on):
    return '<div class="dtabs">' + ''.join(f'<span class="dt{" on" if t == on else ""}">{t}</span>' for t in ['INFO', 'SKILLS', 'MOVES', 'CONTEST']) + '</div>'
def detail_body(on, inner): return left_col() + f'<div class="col" style="flex:1;gap:8px">{tabs(on)}{inner}</div>'
def info():
    held = f'<div class="held">{im(Y["heldIcon"], 30, 30)}<div><div class="lab">HELD ITEM</div><div class="hv">{Y["item"]}</div></div></div>'
    return win('w-dark', f'<div class="pill">PROFILE</div><div class="line"><span>OT/{Y["ot"]}</span><small>ID NO.{Y["id"]}</small></div><div class="pill">ABILITY</div><div class="line"><span>{Y["ability"]}</span></div><div class="txt">{Y["abilityText"]}</div>{held}<div class="pill">TRAINER MEMO</div><div class="txt">{Y["nature"]} nature, met at Lv{Y["metLevel"]}, {Y["metPlace"]}.</div>', 'flex:1')
def skills():
    r = ''
    for s in Y['statRows']:
        ar = '<b class="up">▲</b>' if s['up'] else '<b class="dn">▼</b>' if s['down'] else ''
        r += f'<div class="srow"><span class="sl">{s["label"]}</span>{ar}{bar(s["pct"], "sb", 10)}<b class="sv">{s["value"]}</b><small>{s["ev"]}</small></div>'
    r += f'<div class="exr"><span class="sl">EXP</span>{bar(Y["expPct"], "xpb", 10)}<small>{Y["exp"]} · NEXT {Y["toNext"]}</small></div><div class="exr"><span class="sl">FRIEND</span>{bar(Y["friendPct"], "fr", 10)}<small>{Y["friendship"]}</small></div>'
    return win('w-dark', r, 'flex:1')
def moves():
    r = ''
    for i, m in enumerate(Y['moves']):
        r += f'<div class="mrow{" sel" if i == 3 else ""}">{typ(m["type"], 48)}<div class="mm"><div class="mnm">{m["name"]}</div>{bar(m["ppPct"], "pp", 6)}</div><div class="mst"><span>PWR {m["power"]}</span><span>ACC {m["acc"]}</span></div><b class="pps">{m["pp"]}</b></div>'
    r += f'<div class="txt tall">{Y["moves"][3]["desc"]}</div>'
    return win('w-dark', r, 'flex:1')
def contest():
    r = ''.join(f'<div class="crow"><span class="cl">{c["label"]}</span><div class="bar cb" style="height:14px"><i style="width:{c["pct"] * 100 * 3.5:.0f}%;background:{c["color"]}"></i></div><b>{c["value"]}</b></div>' for c in Y['condition'])
    m = Y['moves'][3]
    r += f'<div class="sheen"><span class="sl">SHEEN</span>{bar(0, "sb", 10)}<small>0</small></div><div class="cmv"><span class="dotc" style="background:{m["contestColor"]}"></span><b>{m["name"]}</b>{chip(m["contest"], "peach")}</div><div class="txt">{m["cdesc"]}</div>'
    return win('w-dark', r, 'flex:1')
def detail_screen(on, inner): return screen('s-detail', hdr('POKÉMON INFO', back=True), detail_body(on, inner), nav('party'))

# ---------- dex ----------
X = D['dex']
def dex_screen():
    rows = ''
    for i, e in enumerate(X['entries'][:5]):
        own = ' own' if e['own'] else ''
        rows += f'<div class="drow{" sel" if i == 0 else ""}">{im(e["sprite"], 42, 42)}<div><div class="dn">NO.{e["no"]}</div><div class="dnm">{e["name"]}</div></div>{im("ui/ball.png", 16, 15) if e["own"] else ""}</div>'
    pager = f'<div class="pgr"><b>‹</b><div><div class="pr">{X["range"]}</div><small>PAGE {X["page"]}</small></div><b>›</b></div>'
    left = win('w-dlist', top('POKÉDEX', chip('3 OWN', 'teal')) + f'<div class="pad tight">{pager}<div class="rows tight">{rows}</div></div>', 'width:200px')
    s = X['sel']
    stats = ''.join(f'<div class="ds"><span>{t["label"]}</span>{bar(t["pct"], "sb", 8)}<b>{t["value"]}</b></div>' for t in s['stats'])
    ent = win('w-entry', top('ENTRY', chip('OWNED', 'sage')) + (f'<div class="pad tight"><div class="ehead"><div class="sframe sm">{im(s["sprite"], 84, 84)}</div><div class="ei"><div class="dno">NO.{s["no"]}</div><div class="en">{s["name"]}</div><div class="ec">{s["category"]}</div>{typ(s["types"][0]["src"], 54)}</div></div>'
        f'<div class="chips3">{chip("HT " + s["height"], "sage")}{chip("WT " + s["weight"], "sage")}{chip(s["abilities"], "sage")}</div><div class="dtext">{s["desc"]}</div><div class="dstats">{stats}</div></div>'), 'flex:1')
    return screen('s-dex', hdr('POKÉDEX'), left + ent, nav('dex'))

# ---------- trainer ----------
def opt_screen():
    card = win('w-card', top('TRAINER CARD') + (f'<div class="pad"><div class="nband"><b>{D["trainer"]["name"]}</b><small>ID NO.{D["trainer"]["id"]}</small></div>'
        f'<div class="trow">{im("ui/coin.png", 34, 34)}<span>MONEY</span><b>{D["money"]}</b></div><div class="trow">{im("ui/clock.png", 34, 34)}<span>TIME</span><b>{D["time"]}</b></div>'
        f'<div class="trow">{im("ui/dex.png", 34, 34)}<span>POKÉDEX</span><b>{D["dexCaught"]} OWN</b></div><div class="trow">{im("ui/badge1.png", 34, 34)}<span>BADGES</span><b>{D["badgeCount"]}/8</b></div></div>'), 'width:262px')
    bd = ''.join(f'<div class="bd{"" if b["earned"] else " off"}">{im(b["src"], 42, 42)}<small>{b["name"]}</small></div>' for b in D['badges'])
    badges = win('w-badges', top('BADGES', chip(f'{D["badgeCount"]}/8', 'teal')) + f'<div class="pad"><div class="bgrid">{bd}</div></div>', 'flex:1')
    dexw = win('w-dexp', top('POKÉDEX') + f'<div class="pad tight"><div class="dp"><span>SEEN</span>{bar(D["dexSeenPct"], "sb", 12)}<b>{D["dexSeen"]}</b></div><div class="dp"><span>OWN</span>{bar(D["dexCaughtPct"], "hp", 12)}<b>{D["dexCaught"]}</b></div></div>', 'height:118px;flex:none')
    return screen('s-opt', hdr('TRAINER'), card + f'<div class="col" style="flex:1;gap:8px">{badges}{dexw}</div>', nav('opt'))

# ---------- settings ----------
def set_screen():
    def row(t, cap, v, on):
        return f'<div class="srw"><div class="srt"><b>{t}</b><small>{cap}</small></div><b class="sw {"on" if on else "off"}">{v}</b></div>'
    rows = (row('WIDE VIEW', "Paints the world beyond the game's frame. Tap again for extra wide.", D['_wideLabel'], False)
            + row('AMBIENT', "Tints the screen with the colours of the game's picture.", 'ON', True)
            + row('GAME CHANGES', 'Lets this pack use items and change values in your game.', 'OFF', False))
    w = win('w-setall', top('SETTINGS') + f'<div class="pad">{rows}</div>', 'flex:1')
    return screen('s-opt', hdr('SETTINGS'), w, nav('set'))

# ---------- battle ----------
Bt = D['battle']
def bcard(m, back, foe=False):
    ty = ''.join(typ(t['src'], 50) for t in m['types'])
    g = im('ui/male.png', 11, 12) if m['male'] else im('ui/female.png', 11, 12)
    sp = im(m['sprite'], 96, 96)
    return win('bc ' + ('foe' if foe else 'you'), f'<div class="bt1">{sp}<div class="bi"><div class="mt"><span class="mn">{m["name"]}</span>{g}</div><div class="ml">LV{m["level"]}</div>{ty}</div></div><div class="mh"><span class="hpt">HP</span>{hpbar(m, 12)}</div><div class="bt2">{chip("STATS", "teal")}<span class="mv">{m["hp"]}/{m["maxHp"]}</span></div>')
BFOOT = '<div class="nav one"><span>BATTLE</span></div>'
def bside(m, foe=False):
    ty = ''.join(typ(t['src'], 50) for t in m['types'])
    g = im('ui/male.png', 11, 12) if m['male'] else im('ui/female.png', 11, 12)
    st = ''
    for r in m['statRows']:
        ar = '<b class="up">▲</b>' if r['up'] else '<b class="dn">▼</b>' if r['down'] else ''
        st += f'<div class="bs"><span>{r["label"]}</span>{ar}<b>{r["value"]}</b></div>'
    tag_ = chip('FOE', 'red') if foe else chip('YOU', 'teal')
    return win('bc ' + ('foe' if foe else 'you'), f'<div class="bt1">{im(m["sprite"], 84, 84)}<div class="bi"><div class="mt"><span class="mn big">{m["name"]}</span>{g}</div><div class="bl">{tag_}<span class="ml0">LV{m["level"]}</span></div>{ty}</div></div>'
        f'<div class="mh"><span class="hpt">HP</span>{hpbar(m, 14)}</div><div class="mv">{m["hp"]}/{m["maxHp"]}</div><div class="bsg">{st}</div>')
def battle_screen():
    top_ = f'<div class="row2">{bside(Bt["you"])}{bside(Bt["foe"], True)}</div>'
    acts = (f'<div class="acts"><div class="ab fightb"><b>FIGHT</b><small>{Bt["best"]}</small></div><div class="ab peach"><b>BAG</b><small>{Bt["bagText"]}</small></div>'
            f'<div class="ab sage"><b>POKÉMON</b><small>6 IN TEAM</small></div><div class="ab aqua"><b>RUN</b><small>{Bt["runText"]}</small></div></div>')
    return screen('s-battle', hdr('BATTLE', battle=True, tail=f'<div class="hdr-tail"><span class="hw">{M["route"]}</span><span class="sp"></span><span class="hs">{im("ui/coin.png", 15)}{D["money"]}</span></div>'), top_, acts)
def battle_detail():
    mv = ''
    for i, m in enumerate(Bt['moves']):
        eff = m['eff']; ec = 'se' if m['se'] else 'nve' if m['nve'] else 'imm' if m['imm'] else ''
        mv += f'<div class="bm{" best" if m["best"] else ""}">{typ(m["type"], 54)}<div class="bmn">{m["name"]}</div><div class="bmi"><span>PWR {m["power"]}</span><span>PP {m["pp"]}</span></div>{chip(eff, "eff " + ec)}</div>'
    def mini(m, foe):
        tg = chip('FOE', 'red') if foe else chip('YOU', 'teal')
        st = ''.join(f'<div class="bs"><span>{lb}</span><b>{r["value"]}</b></div>' for lb, r in zip(['HP', 'ATK', 'DEF', 'SPA', 'SPD', 'SPE'], m['statRows']))
        return win('w-mini ' + ('foe' if foe else 'you'), f'<div class="bt1">{im(m["sprite"], 52, 52)}<div class="bi"><div class="mn">{m["name"]}</div><div class="bl">{tg}<span class="ml0">LV{m["level"]}</span></div></div></div><div class="mh"><span class="hpt">HP</span>{hpbar(m, 10)}</div><div class="mv">{m["hp"]}/{m["maxHp"]}</div><div class="bsg3">{st}</div>', 'flex:1')
    row1 = f'<div class="row2 r1">{mini(Bt["you"], False)}{mini(Bt["foe"], True)}</div>'
    row2 = f'<div class="mrow4">{mv}</div>'
    return screen('s-battle col', hdr('BATTLE', battle=True, tail=f'<div class="hdr-tail"><span class="hw">YOUR MOVES</span></div>'), row1 + row2, BFOOT)

# ---------- waiting ----------
def waiting(): return '<div class="scr wait"><div class="wtitle">POKÉMON EMERALD</div><div class="wsub">GBA Duo companion pack</div><div class="open">OPEN</div></div>'

css = open(HERE + '/mock.css').read().replace('%FONT%', 'Jersey10-Regular.ttf').replace('%STRIPE%', b64(A('ui/stripe.png'))).replace('%DUSK%', b64(A('ui/dusk.png'))).replace('%SEA%', b64(A('ui/sea.png'))).replace('%SCAN%', b64(A('ui/scan-party.png')))
def tile(name, html): return f'<div class="tile"><div class="lbl">{name}</div>{html}</div>'
sheets = {
 'sheet1': [('waiting', waiting()), ('bag', bag_screen()), ('map · town', map_screen()), ('map · world', map_screen(True)), ('pokémon', party_screen()), ('trainer', opt_screen()), ('settings', set_screen())],
 'sheet2': [('detail · info', detail_screen('INFO', info())), ('detail · skills', detail_screen('SKILLS', skills())), ('detail · moves', detail_screen('MOVES', moves())), ('detail · contest', detail_screen('CONTEST', contest())), ('pokédex', dex_screen()), ('battle', battle_screen()), ('battle · moves', battle_detail())],
}
for n, tiles in sheets.items():
    open(f'{HERE}/{n}.html', 'w').write(f'<!doctype html><meta charset=utf-8><style>{css}</style><div class="sheet">' + ''.join(tile(a, b) for a, b in tiles) + '</div>')
    out = f'{HERE}/{n}.png'
    subprocess.run(['/Applications/Brave Browser.app/Contents/MacOS/Brave Browser', '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1760,1700', f'--screenshot={out}', f'file://{HERE}/{n}.html'], capture_output=True)
    print(out)
