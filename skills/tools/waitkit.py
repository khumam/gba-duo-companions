#!/usr/bin/env python3
"""Rewrite a pack's Waiting screen to the ui-principle layout (2026-12-06).

  python3 waitkit.py PACK_DIR --name "POKEMON EMERALD VERSION" [--box] \
      [--title-from .boot-title] [--sub-from .boot-sub] [--title-color C] [--sub-color C] \
      [--box-bg C] [--box-border C] [--wide 0.6] [--dry]

Two centred lines: the game name in capitals, then "GBA Duo companion pack".
Solid background -> no box. Textured background (--box) -> one palette box.
The old waiting content is replaced; the OPEN button (class wait-open) is kept.
CSS rules that only styled the old content are removed, new rules are appended.
"""
import argparse, copy, json, re, sys

def find_waiting(n):
    if isinstance(n, dict):
        if 'waiting' in n.get('class', '').split(): return n
        for v in n.values():
            r = find_waiting(v)
            if r: return r
    elif isinstance(n, list):
        for v in n:
            r = find_waiting(v)
            if r: return r

def walk(n, f):
    if isinstance(n, dict):
        f(n)
        for v in n.values(): walk(v, f)
    elif isinstance(n, list):
        for v in n: walk(v, f)

def node_classes(n):
    o = set()
    walk(n, lambda x: o.update(x.get('class', '').split()) if isinstance(x.get('class', ''), str) else None)
    def ci(x):
        for k in (x.get('classIf') or {}): o.add(k)
    walk(n, ci)
    return o

def find_open(n):
    r = []
    def f(x):
        if 'wait-open' in str(x.get('class', '')).split() and x.get('type') == 'button': r.append(x)
    walk(n, f)
    return r[0] if r else None

def rule_decls(css, sel):
    """merged declarations of every rule whose selector list contains exactly sel"""
    out = {}
    for s, b in re.findall(r'([^{}]+)\{([^{}]*)\}', css):
        s = re.sub(r'/\*.*?\*/', '', s, flags=re.S)
        if sel in [x.strip() for x in s.split(',')]:
            for d in b.split(';'):
                if ':' in d:
                    k, v = d.split(':', 1); out[k.strip()] = v.strip()
    return out

def root_vars(css):
    v = {}
    for s_, b in re.findall(r'([^{}]+)\{([^{}]*)\}', css):
        if ':root' in s_:
            for d in b.split(';'):
                if ':' in d:
                    k, x = d.split(':', 1)
                    if k.strip().startswith('--'): v[k.strip()] = x.strip()
    return v

def first_color(val, vs, depth=0):
    if val is None or depth > 6: return None
    for m in re.finditer(r'var\((--[\w-]+)\)|#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b|rgba?\(([^)]*)\)', val):
        if m.group(1):
            c = first_color(vs.get(m.group(1)), vs, depth + 1)
            if c: return c
        elif m.group(2):
            h = m.group(2)
            if len(h) == 3: h = ''.join(c * 2 for c in h)
            return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
        else:
            n = [float(x) for x in re.findall(r'[\d.]+', m.group(3))[:3]]
            if len(n) == 3: return tuple(int(x) for x in n)
    return None

def lum(c):
    def f(x):
        x /= 255
        return x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])

def contrast(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)

def hexc(c): return '#%02x%02x%02x' % c

def page_bg(css, vs, classes):
    for sel in [*('.' + c for c in classes), '.waiting', '.page', '.root', '.screen', '.main', '.stage', 'body', ':root']:
        r = rule_decls(css, sel)
        for k in ('background-color', 'background'):
            if k in r:
                c = first_color(r[k], vs)
                if c: return c
    return (0, 0, 0)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('pack'); ap.add_argument('--name', required=True)
    ap.add_argument('--box', action='store_true')
    ap.add_argument('--title-from'); ap.add_argument('--sub-from')
    ap.add_argument('--title-font'); ap.add_argument('--sub-font')
    ap.add_argument('--title-color'); ap.add_argument('--sub-color')
    ap.add_argument('--title-shadow')
    ap.add_argument('--box-from'); ap.add_argument('--box-bg'); ap.add_argument('--box-border')
    ap.add_argument('--box-extra', default='')
    ap.add_argument('--wide', type=float, default=1.0, help='font-size factor for wide pixel fonts')
    ap.add_argument('--size', type=float)
    ap.add_argument('--sub-size', type=float); ap.add_argument('--surface', help='force the colour the text sits on')
    ap.add_argument('--keep', default='', help='extra classes to keep rules for')
    ap.add_argument('--dry', action='store_true')
    a = ap.parse_args()
    lp, cp = a.pack + '/layout.json', a.pack + '/style.css'
    raw = open(lp).read(); d = json.loads(raw); css = open(cp).read()
    w = find_waiting(d)
    if not w: sys.exit('no waiting node')
    # wrapper: descend through a lone page-like child
    wrap = w
    while True:
        kids = [k for k in wrap.get('children', []) if isinstance(k, dict)]
        if len(kids) == 1 and kids[0].get('type') in ('box', 'column') and 'page' in kids[0].get('class', '').split():
            wrap = kids[0]
        else: break
    old = node_classes(wrap) - node_classes({k: v for k, v in wrap.items() if k != 'children'})
    op = find_open(wrap)
    keep = set(a.keep.split()) | (node_classes(op) if op else set()) | {'waiting', 'page', 'wait-open', 'wait-open-t'}
    # classes used outside the waiting block
    outside = set()
    root_copy = copy.deepcopy(d)
    ow = find_waiting(root_copy); ow.clear(); ow['class'] = ''
    outside = node_classes(root_copy)
    excl = old - keep - outside
    # new nodes
    name = a.name
    title = {'type': 'text', 'class': 'wt-title', 'text': name}
    sub = {'type': 'text', 'class': 'wt-sub', 'text': 'GBA Duo companion pack'}
    inner = [title, sub]
    if op and a.box: inner.append(op)
    kids = [{'type': 'box', 'class': 'wt-box', 'children': inner}] if a.box else list(inner)
    if op and not a.box: kids.append(op)
    wrap['children'] = [{'type': 'box', 'class': 'wt', 'children': kids}]
    # css: drop old rules
    def drop(m):
        sel = re.sub(r'/\*.*?\*/', '', m.group(1), flags=re.S)
        classes = set(re.findall(r'\.([A-Za-z_][\w-]*)', sel))
        if 'page-waiting' in classes: return ''
        if classes & excl: return ''
        return m.group(0)
    css2 = re.sub(r'([^{}]+)\{[^{}]*\}', drop, css)
    css2 = re.sub(r'\n{3,}', '\n\n', css2)
    # derive styles
    def pick(sel, keys):
        r = rule_decls(css, sel) if sel else {}
        return {k: r[k] for k in keys if k in r}
    ts = pick(a.title_from, ['font-family', 'color', 'letter-spacing', 'text-shadow'])
    ss = pick(a.sub_from, ['font-family', 'color', 'letter-spacing'])
    if a.title_font: ts['font-family'] = a.title_font
    if a.sub_font: ss['font-family'] = a.sub_font
    if a.title_color: ts['color'] = a.title_color
    if a.sub_color: ss['color'] = a.sub_color
    if a.title_shadow: ts['text-shadow'] = a.title_shadow
    bx = pick(a.box_from, ['background-color', 'background', 'border', 'border-radius', 'box-shadow']) if a.box_from else {}
    if a.box_bg: bx['background-color'] = a.box_bg; bx.pop('background', None)
    if a.box_border: bx['border'] = a.box_border
    vs = root_vars(css)
    wclasses = (wrap.get('class', '') + ' ' + w.get('class', '')).split()
    surface = first_color(a.surface, vs) if a.surface else first_color(bx.get('background-color') or bx.get('background'), vs) if a.box else page_bg(css, vs, wclasses)
    if surface is None: surface = page_bg(css, vs, wclasses)
    def fix(cur, need, prefer):
        c = first_color(cur, vs) if cur else None
        if c and contrast(c, surface) >= need: return cur
        for x in prefer:
            if contrast(x, surface) >= need: return hexc(x)
        return '#ffffff' if lum(surface) < 0.4 else '#1a1a1a'
    n = len(name)
    size = a.size or 28   # one size for every pack (ui-principle)
    ssize = a.sub_size or 18
    L = ['', '/* ---- waiting: ui-principle "Waiting and first launch" (waitkit.py) ---- */',
         '.wt { width: 100%; height: 100%; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px; }']
    if a.box:
        L.append('.wt-box { display: flex; flex-direction: column; align-items: center; gap: 8px; width: 86%; padding: 26px 18px; ' + (a.box_extra or '') + ' }')
        for k, v in bx.items(): L.append('.wt-box { %s: %s; }' % (k, v))
    else:
        L.append('.wt-title, .wt-sub { max-width: 92%; }')
    ts['color'] = fix(ts.get('color'), 4.5, [(255,255,255),(26,26,26)])
    ss['color'] = fix(ss.get('color'), 3.5, [(255,255,255),(26,26,26)])
    tl = ' '.join('%s: %s;' % kv for kv in ts.items())
    sl = ' '.join('%s: %s;' % kv for kv in ss.items())
    L.append('.wt-title { font-size: %spx; line-height: %spx; text-align: center; white-space: normal; width: 100%%; %s }' % (size, round(size * 1.08, 1), tl))
    L.append('.wt-sub { font-size: %spx; text-align: center; white-space: normal; width: 100%%; %s }' % (ssize, sl))
    if op:
        L.append('.wt .wait-open { background-color: transparent; border: 2px solid %s; box-shadow: none; }' % ts['color'])
        L.append('.wt .wait-open .wait-open-t, .wt .wait-open-t { color: %s; }' % ts['color'])
    css2 = css2.rstrip() + '\n' + '\n'.join(L) + '\n'
    if a.dry:
        print('excl', sorted(excl)); print('\n'.join(L)); return
    json.dump(d, open(lp, 'w'), indent=2, ensure_ascii=False); open(lp, 'a').write('\n')
    open(cp, 'w').write(css2)
    print('ok', a.pack, 'dropped classes:', len(excl))

main()
