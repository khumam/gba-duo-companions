"""overview/<id>-overview.png: the five pages plus the popups and the waiting screen.
    /usr/bin/python3 art/overview.py RAM_DUMP OUT_DIR      (RAM_DUMP: a harness dump: of a game in progress)"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

PACK = Path(__file__).resolve().parents[1]
ROOT = PACK.parent
dump, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
shots = out / "shots"
shots.mkdir(parents=True, exist_ok=True)
rom = str(ROOT / "ROMs/Donkey Kong Country 2 (USA).gba")


def data(name, ui):
    path = out / f"{name}.json"
    subprocess.run(["lua", str(ROOT / "skills/tools/packkit/run.lua"), rom, str(dump), "--preview", str(path),
                    "--states", str(out / f"{name}.states.json"), *(["--ui", ui] if ui else [])], cwd=PACK, check=True,
                   stdout=subprocess.DEVNULL)
    return path


def render(name, page, patch=None, ui=None):
    (out / f"{name}.states.json").write_text(json.dumps([{"page": page, "set": {"pv": 1}}]))
    path = data(name, ui)
    d = json.loads(path.read_text())
    if not d.get("ui", {}).get("set"):
        d.pop("ui", None)
    d.update(patch or {})
    path.write_text(json.dumps(d))
    cmd = [str(ROOT / "skills/preview-pack.sh"), str(PACK), "--app", str(ROOT.parent / "gbaduo"), "--out",
           str(out / "r"), "--no-tall", "--data", str(path), "--pages", page]
    png = out / "r" / f"screen-{page}.png"
    for _ in range(5):      # gradle now and then fails to write its test report: try again
        png.unlink(missing_ok=True)
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if png.exists():
            break
    else:
        sys.exit(f"render failed: {name}")
    shutil.copyfile(png, shots / f"{name}.png")
    report = (out / "r/report.txt").read_text()
    print(name, [l for l in report.splitlines() if "WARN" in l][:5])


perm = {"_writePerm": 1, "_writePermLabel": "ALLOWED"}
render("status", "status")
render("levels", "levels")
render("level-popup", "levels", ui="pvLevel=2")
render("island", "island")
render("scrapbook", "scrap")
render("scrapbook-pair", "scrap", ui="pvPage=8")
render("photo-popup", "scrap", ui="pvPage=15,pvPhoto=39")
render("options", "set", perm)
render("waiting", "status", {"waiting": True, "ready": False})
order = "status,levels,level-popup,island,scrapbook,scrapbook-pair,photo-popup,options,waiting"
subprocess.run(["python3", str(ROOT / "skills/overview-sheet.py"), str(shots), "--order", order, "--out",
                str(ROOT / "overview/donkey-kong-country-2-companion-overview.png")], check=True)
