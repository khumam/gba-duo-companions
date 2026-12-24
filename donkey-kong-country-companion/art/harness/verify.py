"""Checks main.lua's photo rules against the game: random bit patterns, every page screenshotted.
    /usr/bin/python3 art/harness/verify.py HARNESS OUT_DIR NEWGAME_TO_MAP_STEPS"""
import random, re, subprocess, sys
from pathlib import Path
from PIL import Image

PACK = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PACK / "art"))
from pages_def import RECTS, page_is  # noqa: E402

HARNESS, OUT, BASE = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]).read_text()
ROOT = PACK.parent
PUZZLE = {40: 72, 41: 78}
rules = []
for any_, all_ in re.findall(r"any=\{([\d,]*)\},all=\{([\d,]*)\}", (PACK / "main.lua").read_text()):
    rules.append(([int(v) for v in any_.split(",") if v], [int(v) for v in all_.split(",") if v]))


def want(rule, on):
    any_, all_ = rule
    return any(b in on for b in any_) if any_ else bool(all_) and all(b in on for b in all_)


REFS = Image.open(PACK / "art/harness/pagenums.png").convert("RGB")
bad = {}
for run, density in enumerate((0.25, 0.5, 0.5, 0.75, 0.9)):
    rng = random.Random(run)
    on = {b for b in range(128) if rng.random() < density}
    w = " ".join("wr:%08X=%02X" % (0x03001174 + i // 8, sum((i + j in on) << j for j in range(8))) for i in range(0, 128, 8))
    d = OUT / f"v{run}"
    d.mkdir(parents=True, exist_ok=True)
    (d / "s.steps").write_text(BASE + f"\nw200 st w150 x1r {w} a w200 " + " ".join(f"shot:p{p:02d} r w180" for p in range(19)) + "\n")
    subprocess.run(["python3", "-I", str(ROOT / "skills/tools/harness/play.py"), "--harness", HARNESS, "--rom",
                    str(ROOT / "ROMs/Donkey Kong Country (USA).gba"), "--out", str(d), f"@{d}/s.steps"],
                   stdout=subprocess.DEVNULL, check=True)
    n = 0
    for p, rects in enumerate(RECTS):
        im = Image.open(d / f"p{p:02d}.png").convert("RGB").resize((240, 160), Image.NEAREST)
        assert page_is(im, p, REFS), f"run {run}: shot {p} is not page {p + 1}"
        for r in rects:
            x = im.crop(r)
            lit = sum(1 for q in x.getdata() if sum(q) > 60) > x.width * x.height * 0.2
            if n in PUZZLE:
                for i in range(6):
                    cx, cy = (20, 92, 156)[i % 3], (8, 82)[i // 3]
                    part = im.crop((cx + 4, cy + 4, cx + 60, cy + 66))
                    got = sum(1 for q in part.getdata() if sum(q) > 60) > part.width * part.height * 0.5
                    if got != (PUZZLE[n] + i in on):
                        bad.setdefault(n, []).append((run, i))
            elif lit != want(rules[n], on):
                bad.setdefault(n, []).append((run, "lit" if lit else "dark"))
            n += 1
print(len(rules), "photos,", len(bad), "wrong:", bad)
