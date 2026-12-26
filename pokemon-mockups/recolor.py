#!/usr/bin/env python3
"""Emerald layout, one palette per Pokemon pack: copies pokemon-emerald-companion into /tmp/pm/<game>, shifts every teal/green
UI colour in style.css and assets/ui/*.png to the game's hue, renders the 9 pages with the real engine, tiles them.
    python3 pokemon-mockups/recolor.py [game ...]        (from gbaduo-companions)
Sprites (items, pokemon, types, badges, maps) are never touched."""
import colorsys, os, re, shutil, subprocess, sys, glob
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "pokemon-emerald-companion")
OUT = os.path.join(ROOT, "pokemon-mockups")
# game: (target hue deg, saturation x, lightness x, note)
GAMES = {
    "ruby":           (356, 1.05, 1.00, "Groudon crimson"),
    "sapphire":       (218, 0.90, 1.00, "Kyogre blue"),
    "firered":        (14,  1.05, 1.00, "Charizard orange-red"),
    "leafgreen":      (100, 0.95, 1.00, "Venusaur leaf green"),
    "light-platinum": (222, 0.28, 0.92, "steel slate"),
    "monomyth":       (38,  0.95, 1.00, "amber gold (guess)"),
    "unbound":        (228, 0.30, 0.52, "night slate"),
}
BASE_H = 172.0

def shift(r, g, b, game):
    th, sx, lx, _ = GAMES[game]
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    hd = h * 360
    teal = 150 <= hd <= 195 and s > 0.18
    sage = 90 <= hd < 150 and s < 0.30 and s > 0.08 and l > 0.5      # muted sage panels, not the HP-bar green
    if not (teal or sage):
        return r, g, b
    nh = ((hd - (BASE_H if teal else 109) + th) % 360) / 360
    ns = min(1.0, s * sx)
    nl = l * lx if l < 0.5 else l          # only darken the dark colours: light panels keep their lightness so ink text stays readable
    r2, g2, b2 = colorsys.hls_to_rgb(nh, nl, ns)
    return round(r2 * 255), round(g2 * 255), round(b2 * 255)

def css_hex(css, game):
    def rep(m):
        t = m.group(1)
        if len(t) == 3: t = "".join(c * 2 for c in t)
        r, g, b = shift(int(t[0:2], 16), int(t[2:4], 16), int(t[4:6], 16), game)
        return "#%02x%02x%02x" % (r, g, b)
    css = re.sub(r"#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b", rep, css)
    def rgba(m):
        r, g, b = shift(int(m.group(1)), int(m.group(2)), int(m.group(3)), game)
        return "rgba(%d, %d, %d," % (r, g, b)
    return re.sub(r"rgba\((\d+),\s*(\d+),\s*(\d+),", rgba, css)

def _lum(h):
    f = lambda c: c / 12.92 if c <= .03928 else ((c + .055) / 1.055) ** 2.4
    r, g, b = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return .2126 * f(r) + .7152 * f(g) + .0722 * f(b)
def _cr(a, b):
    x, y = sorted([_lum(a), _lum(b)], reverse=True); return (x + .05) / (y + .05)

def fix_contrast(css):
    """a rule with both a text and a background colour must reach 4.5:1: swap the text to ink or white, whichever is better"""
    vars_ = dict(re.findall(r"(--[\w-]+):\s*(#[0-9a-f]{6})", css))
    def rule(m):
        sel, body = m.group(1), m.group(2)
        def val(prop):
            mm = re.search(r"(?<![-\w])%s:\s*([^;]+)" % prop, body)
            if not mm: return None
            v = mm.group(1).strip(); mv = re.match(r"var\((--[\w-]+)\)", v)
            if mv: v = vars_.get(mv.group(1), v)
            return v if re.fullmatch(r"#[0-9a-f]{6}", v) else None
        c, b = val("color"), val("background-color")
        if c and b and not sel.strip().startswith("#screen") and _cr(c, b) < 4.5:
            best = max(["#182020", "#f8f8f8"], key=lambda t: _cr(t, b))
            body = re.sub(r"(?<![-\w])color:\s*[^;]+", "color: " + best, body, count=1)
        return sel + "{" + body + "}"
    return re.sub(r"([^{}]+)\{([^{}]*)\}", rule, css)

def png(path, game):
    im = Image.open(path)
    if im.mode == "P":
        pal = im.getpalette()
        for i in range(0, len(pal) - 2, 3):
            pal[i:i + 3] = shift(pal[i], pal[i + 1], pal[i + 2], game)
        im.putpalette(pal); im.save(path); return
    im = im.convert("RGBA"); px = im.load(); cache = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            k = (r, g, b)
            if k not in cache: cache[k] = shift(r, g, b, game)
            px[x, y] = cache[k] + (a,)
    im.save(path)

def build(game):
    d = "/tmp/pm/" + game
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(SRC, d, ignore=shutil.ignore_patterns("art", "preview", "overview", "node_modules"))
    shutil.copytree(os.path.join(SRC, "art"), d + "/art", ignore=shutil.ignore_patterns("mock", "*.png"))
    for f in ("style.css", "readability.css"):
        p = os.path.join(d, f)
        if os.path.exists(p):
            t = css_hex(open(p).read(), game)
            if f == "style.css": t = fix_contrast(t)
            open(p, "w").write(t)
    for p in glob.glob(d + "/assets/ui/*.png"):
        n = os.path.basename(p)
        if n.startswith(("badge", "gear", "map", "sea", "hoenn", "gloss")) and not n.startswith("gloss"):
            continue
        png(p, game)
    return d

if __name__ == "__main__":
    games = sys.argv[1:] or list(GAMES)
    env = dict(os.environ, JAVA_HOME="/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home")
    pages = "bag,map,party,detail,dex,options,settings,battle,battle-detail"
    for g in games:
        d = build(g)
        shots = "/tmp/pm/%s-shots" % g
        shutil.rmtree(shots, ignore_errors=True); os.makedirs(shots)
        subprocess.run([ROOT + "/skill/preview-pack.sh", d, "--out", "/tmp/pm/%s-out" % g, "--no-tall", "--pages", pages],
                       env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for p in pages.split(","): shutil.copy("/tmp/pm/%s-out/screen-%s.png" % (g, p), "%s/%s.png" % (shots, p))
        subprocess.run(["python3", ROOT + "/skill/overview-sheet.py", shots, "--out", "%s/%s.png" % (OUT, g), "--order", pages,
                        "--cols", "3", "--tile", "520x452"], check=True, stdout=subprocess.DEVNULL)
        print("done", g, flush=True)
