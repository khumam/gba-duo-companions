"""Renders every page from real game data with the app's engine: main.lua runs on RAM dumps (packkit/run.lua), the
ROM pictures are drawn (packkit/gfxmock.py), then each page is rendered (skills/preview-pack.sh).

    python3 art/render.py OUTDIR FIELD.bin TITLE.bin [--protoman] [APP_REPO]

FIELD / TITLE are play.py dump:NAME files (a playing game, and the title screen); see NOTES.md. Needs lua, Pillow,
JDK 17 and the GBA Duo app repo. PNGs land in OUTDIR/shots for skills/overview-sheet.py."""
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

PACK = Path(__file__).resolve().parents[1]
SKILLS = PACK.parent / "skills"
TEAM = "Protoman" if "--protoman" in sys.argv else "Colonel"
if TEAM == "Protoman":
    sys.argv.remove("--protoman")
ROM = str(PACK.parent / f"ROMs/Mega Man Battle Network 5 - Team {TEAM} (USA).gba")
OUT = Path(sys.argv[1]).resolve()
FIELD, TITLE = (str(Path(p).resolve()) for p in sys.argv[2:4])
APP = sys.argv[4] if len(sys.argv) > 4 else str(PACK.parent.parent / "gbaduo")
ENV = dict(os.environ, JAVA_HOME=os.environ.get("JAVA_HOME") or "/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home")
PAGES = ("folder", "pack", "library", "megaman", "navicust", "records", "mail", "items", "settings")


def update(dump, page):
    r = subprocess.run(["lua", str(SKILLS / "tools/packkit/run.lua"), ROM, dump, "--page", page], check=True,
                       capture_output=True, text=True, cwd=PACK)
    d = json.loads(r.stdout)
    d["_writePermLabel"] = "OFF"   # the app fills it in
    return d


def render(name, page, data, warnings):
    # gfxmock puts the PNGs next to the data file, under assets/_preview: it has to sit in the pack folder
    tmp = PACK / "preview-data.json"
    tmp.write_text(json.dumps(data))
    subprocess.run([sys.executable, "-I", str(SKILLS / "tools/packkit/gfxmock.py"), ROM, str(tmp)], check=True,
                   capture_output=True)
    f = OUT / f"{name}.json"
    shutil.move(tmp, f)
    subprocess.run([str(SKILLS / "preview-pack.sh"), str(PACK), "--app", APP, "--out", str(OUT / name), "--no-tall",
                    "--data", str(f), "--pages", page], env=ENV, check=True, capture_output=True)
    shutil.copy(OUT / name / f"screen-{page}.png", OUT / "shots" / f"{name}.png")
    warnings.update(l for l in (OUT / name / "report.txt").read_text().splitlines() if "WARN" in l)
    print(name, flush=True)


(OUT / "shots").mkdir(parents=True, exist_ok=True)
warnings = set()
for page in PAGES:
    render(page, page, update(FIELD, page), warnings)
sender = update(FIELD, "mail")["mail"]["sender"]
render("banner", "folder", dict(update(FIELD, "folder"), alertMail=True, alertText=f"New mail from {sender}!"), warnings)
render("waiting", "folder", update(TITLE, "folder"), warnings)
print("warnings:", sorted(warnings) or "none")
