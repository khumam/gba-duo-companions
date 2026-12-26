#!/usr/bin/env python3
"""Records one game screen (a harness `vram:` capture) as a scene the pack replays from the player's ROM.

    python3 -I snap.py ROM CAPTURE.vram SCENE_NAME [--bg 0,1,2,3] [--lzidx FILE] >> scenes_xxx.lua

A scene holds, per background layer, the visible 32 x 20 tilemap (entries as the game wrote them: tile, flips, palette
bank), and, per character base, where in the ROM each tile the layers use comes from (raw or LZ77 block + tile index:
runs of consecutive tiles). Tiles the game draws itself at run time (text windows, bars) have no source: they are
recorded as plain fills of their background colour and the pack draws its own text over them. The palettes are copied
as colours. No pixel art is stored: the pack reads it from the player's ROM at run time.

The LZ77 index (all blocks in the ROM) is built once and cached in --lzidx.
"""
import argparse, collections, os, pickle, struct, sys

sys.path.insert(0, os.path.join(os.path.expanduser('~'), '.claude/skills/gbaduo-companion-pack-design/tools/harness'))
from lz77 import lz77  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument('rom'); ap.add_argument('cap'); ap.add_argument('name')
ap.add_argument('--bg', default='0,1,2,3')
ap.add_argument('--obj', action='store_true', help='also record the sprites (OAM) and their ROM-sourced tiles')
ap.add_argument('--lzidx', default='lzidx.pkl')
ap.add_argument('--rows', default='', help='backgrounds whose dynamic tiles keep each pixel row\'s own background colour (text colours removed)')
ap.add_argument('--textcols', default='2,3,9,10,11,12,13,14,15', help='palette indexes the game draws its live text and bars with')
ap.add_argument('--dyn', default='', help='tile ranges to treat as dynamic whatever the ROM holds: BG:LO-HI,BG:LO-HI')
a = ap.parse_args()

cap = a.cap[:-5] if a.cap.endswith('.vram') else a.cap
rom = open(a.rom, 'rb').read()
v = open(cap + '.vram', 'rb').read(); io = open(cap + '.io', 'rb').read(); pal = open(cap + '.pal', 'rb').read()

if os.path.exists(a.lzidx):
    blocks = pickle.load(open(a.lzidx, 'rb'))
else:
    blocks = {}
    for off in range(0, len(rom) - 4, 4):
        if rom[off] != 0x10: continue
        sz = rom[off + 1] | (rom[off + 2] << 8) | (rom[off + 3] << 16)
        if sz < 0x40 or sz > 0x20000 or sz % 32: continue
        d = lz77(rom, off, 0x20000)
        if d and len(d) == sz: blocks[off] = d
    pickle.dump(blocks, open(a.lzidx, 'wb'))
lzt = {}
for off, d in blocks.items():
    for i in range(0, len(d), 32):
        t = d[i:i + 32]
        if len(set(t)) >= 2: lzt.setdefault(t, []).append((off, i // 32))


def u16(o): return struct.unpack_from('<H', io, o)[0]


dc = u16(0)


def lua_str(b):
    s = []
    for c in b:
        if 32 <= c < 127 and c not in (34, 92) and not (s and s[-1].startswith('\\') and chr(c).isdigit()):
            s.append(chr(c))
        else:
            s.append('\\%03d' % c)
    return '"' + ''.join(s) + '"'


raw_cache = {}


def raw_find(t):
    r = raw_cache.get(t)
    if r is None:
        r = rom.find(t)
        while r >= 0 and r % 4:
            r = rom.find(t, r + 1)
        raw_cache[t] = r
    return r


def sources(tb):
    """[(('lz'|'raw', ROM offset), tile index)] candidates for a 32-byte tile."""
    c = [(('lz', off), i) for off, i in lzt.get(tb, [])]
    r = raw_find(tb)
    if r >= 0: c.append((('raw', r), 0))
    return c


extra = collections.defaultdict(list)
for part in filter(None, a.dyn.split(',')):
    b, rng = part.split(':'); lo, hi = rng.split('-'); extra[int(b)].append((int(lo), int(hi)))

bgs = [int(x) for x in a.bg.split(',')]
rowbgs = set(int(x) for x in a.rows.split(',') if x)
textcols = set(int(x) for x in a.textcols.split(','))
bg_out = []
runs_by_cb = collections.defaultdict(dict)   # cb -> {vt: run}
dyn_report = {}
for b in bgs:
    if not (dc >> (8 + b)) & 1: continue
    cnt = u16(8 + b * 2); cb = (cnt >> 2) & 3; sb = (cnt >> 8) & 31; prio = cnt & 3; sz = (cnt >> 14) & 3
    sx = u16(0x10 + b * 4) & 511; sy = u16(0x12 + b * 4) & 511
    w = 64 if sz & 1 else 32; h = 64 if sz & 2 else 32
    m = bytearray()
    used = set()
    for ty in range(20):
        for tx in range(32):
            if tx >= 30:
                m += b'\0\0'; continue
            mx = (tx + sx // 8) % w; my = (ty + sy // 8) % h
            blk = (mx // 32) + (my // 32) * (2 if sz & 1 else 1) if sz else 0
            e = struct.unpack_from('<H', v, sb * 0x800 + blk * 0x800 + ((my % 32) * 32 + (mx % 32)) * 2)[0]
            m += struct.pack('<H', e)
            used.add(e & 0x3ff)
    base = cb * 0x4000
    runs = []; dyn = []; prev = None
    for t in sorted(used):
        tb = v[base + t * 32: base + t * 32 + 32]
        if len(tb) < 32 or not any(tb): prev = None; continue
        forced = any(lo <= t <= hi for lo, hi in extra[b])
        if len(set(tb)) == 1:
            runs.append({'vt': t, 'n': 1, 'fill': tb[0]}); prev = None; continue
        c = [] if forced else sources(tb)
        if not c:
            # the game's own text window: fill with the colour most of the tile has (the letters are a few pixels)
            top = collections.Counter()
            for x in range(64): top[(tb[x // 2] >> ((x & 1) * 4)) & 15] += 1
            col = top.most_common(1)[0][0]
            dyn.append(t)
            if b in rowbgs:
                # row by row: the commonest colour of the row that is not one of the live text / bar colours
                rows = []
                for y in range(8):
                    cnt = collections.Counter()
                    for x in range(8):
                        px = (tb[y * 4 + x // 2] >> ((x & 1) * 4)) & 15
                        if px not in textcols: cnt[px] += 1
                    rows.append(cnt.most_common(1)[0][0] if cnt else None)
                for y in range(8):
                    if rows[y] is None:
                        near = [rows[k] for k in sorted(range(8), key=lambda k: abs(k - y)) if rows[k] is not None]
                        rows[y] = near[0] if near else 0
                structured = False
                for y in range(8):
                    s = set((tb[y * 4 + x // 2] >> ((x & 1) * 4)) & 15 for x in range(8))
                    s -= textcols
                    if len(s) > 1: structured = True
                if structured:
                    # border pieces: keep the pixels, with each live-text pixel replaced by its nearest plain neighbour in the row
                    cleaned = bytearray(32)
                    for y in range(8):
                        row = [(tb[y * 4 + x // 2] >> ((x & 1) * 4)) & 15 for x in range(8)]
                        for x in range(8):
                            if row[x] in textcols:
                                best = None
                                for d in range(1, 8):
                                    for xx in (x - d, x + d):
                                        if 0 <= xx < 8 and row[xx] not in textcols and best is None: best = row[xx]
                                    if best is not None: break
                                row[x] = best if best is not None else rows[y]
                        for x in range(0, 8, 2): cleaned[y * 4 + x // 2] = row[x] | (row[x + 1] << 4)
                    runs.append({'vt': t, 'n': 1, 'pix': bytes(cleaned), 'dyn': True})
                    prev = None; continue
                if len(set(rows)) == 1:
                    if rows[0]: runs.append({'vt': t, 'n': 1, 'fill': rows[0] * 17, 'dyn': True})
                else:
                    runs.append({'vt': t, 'n': 1, 'rows': sum(rows[y] << (4 * y) for y in range(8)), 'dyn': True})
                prev = None; continue
            if col: runs.append({'vt': t, 'n': 1, 'fill': col * 17, 'dyn': True})
            prev = None; continue
        joined = False
        if prev and 'src' in prev and prev['vt'] + prev['n'] == t:
            kind, off = prev['src']
            for (k2, o2), i in c:
                if kind == 'lz' and k2 == 'lz' and o2 == off and i == prev['si'] + prev['n']: joined = True
                if kind == 'raw' and k2 == 'raw' and o2 == off + 32 * prev['n']: joined = True
        if joined:
            prev['n'] += 1
        else:
            src, i = c[0]
            prev = {'vt': t, 'n': 1, 'src': src, 'si': i}
            runs.append(prev)
    for r in runs:
        runs_by_cb[cb][r['vt']] = r
    dyn_report[b] = dyn
    bg_out.append((b, cb, prio, bytes(m)))

# ---- sprites (OBJ): positions from the OAM, tile data matched in the ROM like the backgrounds --------------------------
SHAPES = {(0, 0): (8, 8), (0, 1): (16, 16), (0, 2): (32, 32), (0, 3): (64, 64), (1, 0): (16, 8), (1, 1): (32, 8),
          (1, 2): (32, 16), (1, 3): (64, 32), (2, 0): (8, 16), (2, 1): (8, 32), (2, 2): (16, 32), (2, 3): (32, 64)}
sprites = []; oruns = []
if a.obj and (dc >> 12) & 1:
    oam = open(cap + '.oam', 'rb').read()
    obase = 0x10000
    seen = {}
    prev = None
    for i in range(128):
        a0, a1, a2 = struct.unpack_from('<HHH', oam, i * 8)
        if (a0 >> 8) & 3 == 2 or (a0 >> 13) & 1: continue
        y = a0 & 255; x = a1 & 511
        if x >= 256: x -= 512
        if y >= 160: y -= 256
        w, h = SHAPES[((a0 >> 14) & 3, (a1 >> 14) & 3)]
        if (a0 >> 8) & 3 == 3: x += w // 2; y += h // 2  # double-size affine: the picture sits in the middle of a 2x box
        if x + w <= 0 or x >= 240 or y + h <= 0 or y >= 160: continue
        tile = a2 & 0x3ff; n = (w // 8) * (h // 8)
        spr = {'x': x, 'y': y, 'w': w, 'h': h, 'tile': tile, 'pal': a2 >> 12, 'hf': (a1 >> 12) & 1, 'vf': (a1 >> 13) & 1,
               'prio': (a2 >> 10) & 3, 'dyn': False, 'i': i}
        for t in range(tile, tile + n):
            if t in seen:
                if seen[t] == 'dyn': spr['dyn'] = True
                continue
            tb = v[obase + t * 32: obase + t * 32 + 32]
            if len(tb) < 32 or not any(tb): seen[t] = 'blank'; continue
            if len(set(tb)) == 1:
                seen[t] = {'vt': t, 'n': 1, 'fill': tb[0]}; continue
            c = sources(tb)
            if not c: seen[t] = 'dyn'; spr['dyn'] = True; continue
            seen[t] = {'vt': t, 'n': 1, 'src': c[0][0], 'si': c[0][1], 'cands': c}
        sprites.append(spr)
    # only the tiles of sprites that come from the ROM (a Pokemon icon's tiles are drawn by the game and may match by chance)
    keep = set()
    for s in sprites:
        if not s['dyn']: keep.update(range(s['tile'], s['tile'] + (s['w'] // 8) * (s['h'] // 8)))
    # merge consecutive tiles of the same source into runs
    for t in sorted(k for k, r in seen.items() if isinstance(r, dict) and k in keep):
        r = seen[t]
        if prev and 'src' in r and 'src' in prev:
            kind, off = prev['src']
            ok = False
            for (k2, o2), i2 in r['cands']:
                if kind == 'lz' and k2 == 'lz' and o2 == off and i2 == prev['si'] + prev['n']: ok = True
                if kind == 'raw' and k2 == 'raw' and o2 == off + 32 * prev['n']: ok = True
            if ok and prev['vt'] + prev['n'] == t:
                prev['n'] += 1; continue
        run = {k: r[k] for k in ('vt', 'n', 'fill', 'src', 'si') if k in r}
        oruns.append(run); prev = run if 'src' in run else None

out = []
out.append('  %s = {' % a.name)
out.append('    pal = %s,' % lua_str(pal[:512]))
out.append('    obj = %s,' % lua_str(pal[512:1024]))
out.append('    bg = {')
for b, cb, prio, m in bg_out:
    out.append('      [%d] = { cb = %d, prio = %d, map = %s },' % (b, cb, prio, lua_str(m)))
out.append('    },')
out.append('    runs = {')
for cb, rs in sorted(runs_by_cb.items()):
    out.append('      [%d] = {' % cb)
    for vt in sorted(rs):
        r = rs[vt]
        if 'fill' in r:
            out.append('        { vt = %d, n = 1, fill = %d },' % (r['vt'], r['fill']))
        elif 'rows' in r:
            out.append('        { vt = %d, n = 1, rows = 0x%08X },' % (r['vt'], r['rows']))
        elif 'pix' in r:
            out.append('        { vt = %d, n = 1, pix = %s },' % (r['vt'], lua_str(r['pix'])))
        else:
            kind, off = r['src']
            if kind == 'lz':
                out.append('        { vt = %d, n = %d, lz = 0x%08X, si = %d },' % (r['vt'], r['n'], 0x08000000 + off, r['si']))
            else:
                out.append('        { vt = %d, n = %d, raw = 0x%08X },' % (r['vt'], r['n'], 0x08000000 + off))
    out.append('      },')
out.append('    },')
if a.obj:
    out.append('    sprites = {')
    for s in sprites:
        out.append('      { x = %d, y = %d, w = %d, h = %d, tile = %d, pal = %d, hf = %d, vf = %d, prio = %d%s },' % (
            s['x'], s['y'], s['w'], s['h'], s['tile'], s['pal'], s['hf'], s['vf'], s['prio'], ', dyn = true' if s['dyn'] else ''))
    out.append('    },')
    out.append('    oruns = {')
    for r in oruns:
        if 'fill' in r:
            out.append('      { vt = %d, n = 1, fill = %d },' % (r['vt'], r['fill']))
        else:
            kind, off = r['src']
            if kind == 'lz':
                out.append('      { vt = %d, n = %d, lz = 0x%08X, si = %d },' % (r['vt'], r['n'], 0x08000000 + off, r['si']))
            else:
                out.append('      { vt = %d, n = %d, raw = 0x%08X },' % (r['vt'], r['n'], 0x08000000 + off))
    out.append('    },')
out.append('  },')
print('\n'.join(out))
for b, d in dyn_report.items():
    print('-- %s BG%d: %d dynamic tiles' % (a.name, b, len(d)), file=sys.stderr)
