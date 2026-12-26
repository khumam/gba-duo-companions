#!/usr/bin/env python3
"""Raises every font-size under the ui-principle minimum (4 ap cap height) to that minimum, per font (2026-11-30).

    python3 skills/tools/packkit/minfont.py FILE.css [--base Jersey] [--scope .c-=Nunito ...] [--dry]

Works on px and ap sources. A rule's font is its own font-family, else the scope's (--scope PREFIX=FONT: selectors
starting with PREFIX), else --base. Fonts it doesn't know (map glyph fonts) are left alone. Prints every change.
"""
import argparse, re
CAP = {"silk": 0.72, "silkscreen": 0.72, "press": 0.875, "pressstart": 0.875, "jersey": 0.6, "goth": 0.7,
       "nunito": 0.7, "nunitob": 0.7, "barlow": 0.6, "barlowbold": 0.6}
AP = 2.168
ap = argparse.ArgumentParser(); ap.add_argument("css"); ap.add_argument("--base", default="Jersey")
ap.add_argument("--scope", action="append", default=[]); ap.add_argument("--dry", action="store_true")
a = ap.parse_args()
scopes = [s.split("=", 1) for s in a.scope]
src = open(a.css).read()
# the cascade: a selector that sets font-family in any rule keeps that font in its other rules too
declared = {}
for m in re.finditer(r"([^{}]+)\{([^{}]*)\}", src):
    f = re.search(r'font-family:\s*"([^"]+)"', m.group(2))
    if f:
        for one in m.group(1).split(","): declared[one.strip().split("\n")[-1].strip()] = f.group(1)
def fix(m):
    sel, body = m.group(1), m.group(2)
    fam = re.search(r'font-family:\s*"([^"]+)"', body)
    key = sel.split(",")[0].strip().split("\n")[-1].strip()
    if fam: font = fam.group(1)
    elif key in declared: font = declared[key]
    else:
        font = a.base
        for pre, f in scopes:
            if sel.strip().startswith(pre): font = f
    r = CAP.get(font.lower().replace(" ", ""))
    if r is None: return m.group(0)
    def size(fm):
        v, unit = float(fm.group(1)), fm.group(2)
        px = v * (AP if unit == "ap" else 1)
        need = 4 * AP / r
        if px + 0.05 >= need: return fm.group(0)
        nv = need / AP if unit == "ap" else need
        new = ("%.1f" % nv).rstrip("0").rstrip(".") + unit
        print(f"{sel.strip()[-40:]:40} {font:10} {fm.group(1)}{unit} -> {new}")
        return "font-size: " + new
    return sel + "{" + re.sub(r"font-size:\s*([0-9.]+)(px|ap)\b", size, body) + "}"
out = re.sub(r"([^{}]+)\{([^{}]*)\}", fix, src)
if not a.dry: open(a.css, "w").write(out)
