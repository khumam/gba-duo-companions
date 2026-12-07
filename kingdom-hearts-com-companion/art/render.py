"""Overview renderer: python3 art/render.py  (JAVA_HOME = JDK 17; /tmp/h/kh.gba + /tmp/h/kh/field.bin from art/load-us.steps + dump:field)"""
import json, os, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); PACK = os.path.dirname(HERE); REPO = os.path.dirname(PACK)
ROM, DUMP = "/tmp/h/kh.gba", "/tmp/h/kh/field.bin"
PAGES = ["waiting", "status", "decks", "map", "world", "battle"]
out = "/tmp/kh/ov"; shutil.rmtree(out, ignore_errors=True); os.makedirs(out + "/s")
for name in PAGES:
    page = "status" if name == "waiting" else name
    json.dump([{"page": page}], open(f"{out}/st.json", "w"))
    d = f"{PACK}/_pd_{name}.json"
    subprocess.run(["lua", f"{REPO}/skill/tools/packkit/run.lua", ROM, DUMP, "--preview", d, "--states", f"{out}/st.json"], cwd=PACK, capture_output=True)
    subprocess.run(["python3", f"{REPO}/skill/tools/packkit/gfxmock.py", ROM, d], cwd=PACK, capture_output=True)
    data = json.load(open(d))
    for k in [k for k in data if k.startswith("nav_")]: del data[k]
    data.pop("ui", None)
    if name == "waiting": data.update(waiting=True, ready=False)
    if name == "battle":
        data.update(sora=json.load(open(f"{PACK}/_pd_status.json")).get("sora"))  # no live fight in the field dump: sample values
        data.update(ready=True, battlePage=True, activeBattle=True, battleInactive=False, statusPage=False, hasCurrent=True, hasUpcoming=True,
                    hasRemaining=True, hasBattleCards=True, waitBattleCards=False, battleHpWidth="100%",
                    battle={"hp": 80, "maxHp": 80, "current": 4, "upcoming": 5, "remaining": 22, "cards": data.get("sora")})  # stand-in art: a live fight is not in the field dump
    json.dump(data, open(d, "w"))
    r = subprocess.run([f"{REPO}/skill/preview-pack.sh", PACK, "--app", os.path.join(os.path.dirname(REPO), "gbaduo"),
                        "--out", f"{out}/r_{name}", "--no-tall", "--data", d, "--pages", page], capture_output=True, text=True)
    for ln in r.stdout.splitlines():
        if "WARN" in ln.upper() or "ERROR" in ln.upper(): print(name, ln)
    shutil.copy(f"{out}/r_{name}/screen-{page}.png", f"{out}/s/{name}.png")
for f in os.listdir(PACK):
    if f.startswith("_pd_"): os.remove(os.path.join(PACK, f))
shutil.rmtree(PACK + "/assets/_preview", ignore_errors=True)
subprocess.run(["python3", f"{REPO}/skill/overview-sheet.py", f"{out}/s", "--out", f"{REPO}/overview/kingdom-hearts-com-companion-overview.png", "--order", ",".join(PAGES)])
print("done")
