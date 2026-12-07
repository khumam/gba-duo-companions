"""Renders the overview: one run.lua state per tile (the states keep clashing flags apart).
   python3 art/render.py   (needs JAVA_HOME = JDK 17, /tmp/zl/zl.gba and /tmp/zl/c/*.bin from art/harness/continue.steps)"""
import json, os, subprocess, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); PACK = os.path.dirname(HERE); REPO = os.path.dirname(PACK)
ROM, DUMP, NEW = "/tmp/zl/zl.gba", "/tmp/zl/c/sRoster.bin", "/tmp/zl/c/sTitle.bin"
TILES = [("waiting", "status", {}, NEW), ("status", "status", {"statusTab": "zoids"}, DUMP),
         ("weapons", "status", {"statusTab": "zoids", "zoidView": "weapons"}, DUMP),
         ("pilot", "status", {"statusTab": "pilot"}, DUMP), ("team", "team", {}, DUMP), ("items", "items", {}, DUMP),
         ("more", "more", {}, DUMP), ("zi", "zi", {}, DUMP), ("commands", "commands", {}, DUMP),
         ("database", "database", {}, DUMP), ("settings", "settings", {}, DUMP)]
out = "/tmp/zl/ov"; shutil.rmtree(out, ignore_errors=True); os.makedirs(out + "/s")
for name, page, ui, dump in TILES:
    st = dict(ui); st["page"] = page
    json.dump([st], open(f"{out}/st.json", "w"))
    d = f"{PACK}/_pd_{name}.json"
    subprocess.run(["lua", f"{REPO}/skill/tools/packkit/run.lua", ROM, dump, "--preview", d, "--states", f"{out}/st.json"],
                   cwd=PACK, capture_output=True)
    subprocess.run(["python3", f"{REPO}/skill/tools/packkit/gfxmock.py", ROM, d], cwd=PACK, capture_output=True)
    data = json.load(open(d))
    for k in [k for k in data if k.startswith("nav_")]: del data[k]
    data.pop("ui", None)
    json.dump(data, open(d, "w"))
    r = subprocess.run([f"{REPO}/skill/preview-pack.sh", PACK, "--app", os.path.join(os.path.dirname(REPO), "gbaduo"),
                        "--out", f"{out}/r_{name}", "--no-tall", "--data", d, "--pages", page], capture_output=True, text=True)
    for ln in r.stdout.splitlines():
        if "WARN" in ln.upper() or "ERROR" in ln.upper(): print(name, ln)
    shutil.copy(f"{out}/r_{name}/screen-{page}.png", f"{out}/s/{name}.png")
for f in os.listdir(PACK):
    if f.startswith("_pd_"): os.remove(os.path.join(PACK, f))
shutil.rmtree(PACK + "/assets/_preview", ignore_errors=True)
order = ",".join(t[0] for t in TILES)
subprocess.run(["python3", f"{REPO}/skill/overview-sheet.py", f"{out}/s", "--out", f"{REPO}/overview/zoids-legacy-companion-overview.png", "--order", order])
print("done")
