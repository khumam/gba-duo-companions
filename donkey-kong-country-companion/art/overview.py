"""overview/<id>-overview.png: the five pages plus the popups and the waiting screen.
    /usr/bin/python3 art/overview.py RAM_DUMP OUT_DIR      (RAM_DUMP: a harness dump: of a game in progress)"""
import json, shutil, subprocess, sys
from pathlib import Path

PACK = Path(__file__).resolve().parents[1]
ROOT = PACK.parent
dump, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
shots = out / "shots"
shots.mkdir(parents=True, exist_ok=True)
ram = bytearray(dump.read_bytes())
ram[0x1174:0x1184] = b"\xff" * 16                       # every Scrapbook photo
(out / "full.bin").write_bytes(bytes(ram))
ram[0x1174 + 9], ram[0x1174 + 10] = 0x2D, 0x02         # a puzzle with some pieces (bits 72, 74, 75, 77, 81)
(out / "part.bin").write_bytes(bytes(ram))
rom = str(ROOT / "ROMs/Donkey Kong Country (USA).gba")


def data(name, ui, dumpname="full"):
    path = out / f"{name}.json"
    subprocess.run(["lua", str(ROOT / "skills/tools/packkit/run.lua"), rom, str(out / f"{dumpname}.bin"), "--preview", str(path),
                    "--states", str(out / f"{name}.states.json"), *(["--ui", ui] if ui else [])], cwd=PACK, check=True,
                   stdout=subprocess.DEVNULL)
    return path


def render(name, page, patch=None, ui=None, dumpname="full"):
    (out / f"{name}.states.json").write_text(json.dumps([{"page": page, "set": {"pv": 1}}]))
    path = data(name, ui, dumpname)
    if patch:
        d = json.loads(path.read_text())
        d.update(patch)
        path.write_text(json.dumps(d))
    cmd = [str(ROOT / "skills/preview-pack.sh"), str(PACK), "--app", str(ROOT.parent / "gbaduo"), "--out",
           str(out / "r"), "--no-tall", "--data", str(path), "--pages", page]
    png = out / "r" / f"screen-{page}.png"
    for attempt in range(5):      # gradle now and then fails to write its test report: try again
        png.unlink(missing_ok=True)
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if png.exists():
            break
    else:
        sys.exit(f"render failed: {name}")
    shutil.copyfile(out / "r" / f"screen-{page}.png", shots / f"{name}.png")


perm = {"_writePerm": 1, "_writePermLabel": "ALLOWED"}
render("status", "status")
render("levels", "levels")
render("level-popup", "levels", ui="pvLevel=2")
render("island", "island")
render("scrapbook", "scrap")
render("scrapbook-tall", "scrap", ui="pvPage=9")
render("photo-popup", "scrap", ui="pvPage=10,pvPhoto=30")
render("puzzle", "scrap", ui="pvPage=18", dumpname="part")
render("puzzle-popup", "scrap", ui="pvPage=18,pvPhoto=40", dumpname="part")
render("options", "set", perm)
render("waiting", "status", {"waiting": True, "ready": False})
order = "status,levels,level-popup,island,scrapbook,scrapbook-tall,photo-popup,puzzle,puzzle-popup,options,waiting"
subprocess.run(["python3", str(ROOT / "skills/overview-sheet.py"), str(shots), "--order", order, "--out",
                str(ROOT / "overview/donkey-kong-country-companion-overview.png")], check=True)
