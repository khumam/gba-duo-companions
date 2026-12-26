"""Screenshots the 19 Scrapbook pages with every photo unlocked ("all") and with none ("none").
    /usr/bin/python3 art/harness/scrap.py HARNESS OUT_DIR NEWGAME_TO_MAP_STEPS"""
import subprocess, sys
from pathlib import Path
from PIL import Image

PACK = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PACK / "art"))
from pages_def import page_is  # noqa: E402

HARNESS, OUT, BASE = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]).read_text()
REFS = Image.open(PACK / "art/harness/pagenums.png").convert("RGB")
for name, value in (("all", "FF"), ("none", "00")):
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    w = " ".join("wr:%08X=%s" % (0x03001174 + i, value) for i in range(16))
    (d / "s.steps").write_text(BASE + f"\nw200 st w150 x1r {w} a w300 " + " ".join(f"shot:p{p:02d} r w180" for p in range(19)) + "\n")
    subprocess.run(["python3", "-I", str(PACK.parent / "skills/tools/harness/play.py"), "--harness", HARNESS, "--rom",
                    str(PACK.parent / "ROMs/Donkey Kong Country (USA).gba"), "--out", str(d), f"@{d}/s.steps"],
                   stdout=subprocess.DEVNULL, check=True)
    for p in range(19):
        assert page_is(Image.open(d / f"p{p:02d}.png").convert("RGB").resize((240, 160), Image.NEAREST), p, REFS), (name, p)
