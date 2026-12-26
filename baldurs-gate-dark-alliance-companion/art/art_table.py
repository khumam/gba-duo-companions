"""Writes the ART table into main.lua: where each sprite's run-length stream and palette sit in the ROM.
    python3 art/art_table.py art.json      (art.json comes from art/harness, see NOTES.md; numbers only, no art)"""
import json, re, sys
from pathlib import Path

art = json.load(open(sys.argv[1]))
rows = []
for name in sorted(art):
    num = lambda v: "{%s}" % ",".join(map(str, v)) if isinstance(v, list) else str(v)
    parts = ", ".join("{%s}" % ",".join(map(num, p)) for p in art[name])
    rows.append("  %s = { %s }," % (name, parts))
src = Path(__file__).resolve().parents[1] / "main.lua"
text = ("-- name = parts { ROM offset of the run, bytes to skip in it, palette offset (or the offsets of its 3-colour pieces), width, height, x, y, hflip }; skip -1 = uncompressed\n"
        "local ART = {\n" + "\n".join(rows) + "\n}\n")
src.write_text(re.sub(r"(-- ART-BEGIN\n).*?(-- ART-END)", lambda m: m.group(1) + text + m.group(2), src.read_text(), flags=re.S))
print(len(rows), "assets")
