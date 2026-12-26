"""Overview renderer: python3 art/render.py  (JAVA_HOME = JDK 17)

KH_ROM      USA ROM (default /tmp/h/kh.gba)
KH_DUMP     RAM dump in the field, art/load-us.steps + dump:field (default /tmp/h/kh/field.bin)
KH_BATTLE   optional prefix of a battle capture (dump:NAME -> NAME.bin, vram:NAME -> NAME.vram/.pal/.oam/.io);
            without it the battle page shows sample values
KH_OUT      where the engine renders go (default /tmp/kh/ov)"""
import json, os, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); PACK = os.path.dirname(HERE); REPO = os.path.dirname(PACK)
ROM = os.environ.get("KH_ROM", "/tmp/h/kh.gba")
DUMP = os.environ.get("KH_DUMP", "/tmp/h/kh/field.bin")
BATTLE = os.environ.get("KH_BATTLE")
# tile name -> the page it shows and the UI keys it starts with
STATES = {
    "waiting": {"page": "status"}, "status": {"page": "status"}, "sleight": {"page": "status", "sleight": 51},
    "decks": {"page": "decks"}, "map": {"page": "map"}, "world": {"page": "world"},
    "floors": {"page": "floors", "floor": 7}, "floor-card": {"page": "floors", "floorOpen": 1},
    "journal": {"page": "journal"}, "journal-locked": {"page": "journal", "jcat": 6}, "journal-entry": {"page": "journal", "jcat": 2, "jentry": 2}, "journal-story": {"page": "journal", "jcat": 1, "jentry": 2},
    "battle": {"page": "battle"},
}
PAGES = list(STATES)
# Sample states one save cannot show: bytes poked into a copy of the USA field dump.
PLAYER, CAMPAIGN = 0x02039CA8, 0x02039BB0
FIXTURES = {
    "floors": {**{PLAYER + 0x8E + 4 * i: i + 1 for i in range(10)}, CAMPAIGN + 0xE: 4},
    "journal-locked": {PLAYER + 0x3C + i: 0x25 for i in range(32)},
}
out = os.environ.get("KH_OUT", "/tmp/kh/ov"); shutil.rmtree(out, ignore_errors=True); os.makedirs(out + "/s")
for name in PAGES:
    page = STATES[name]["page"]
    json.dump([STATES[name]], open(f"{out}/st.json", "w"))
    d = f"{PACK}/_pd_{name}.json"
    live = name == "battle" and BATTLE
    dump = BATTLE + ".bin" if live else DUMP
    if name in FIXTURES:
        ram = bytearray(open(DUMP, "rb").read())
        for address, value in FIXTURES[name].items():
            ram[address - 0x02000000 + 0x8000] = value
        dump = f"{out}/{name}.bin"
        open(dump, "wb").write(ram)
    run = ["lua", f"{REPO}/skills/tools/packkit/run.lua", ROM, dump, "--preview", d, "--states", f"{out}/st.json"]
    mock = ["python3", f"{REPO}/skills/tools/packkit/gfxmock.py", ROM, d]
    if live:
        run += ["--vram", BATTLE]
        mock += ["--ram", dump, "--vram", BATTLE]
    for cmd in (run, mock):
        r = subprocess.run(cmd, cwd=PACK, capture_output=True, text=True)
        if r.returncode: print(name, r.stderr[-800:])
    data = json.load(open(d))
    for k in [k for k in data if k.startswith("nav_")]: del data[k]
    data.pop("ui", None)
    if name == "waiting": data.update(waiting=True, ready=False)
    if name == "battle" and not BATTLE:
        data.update(sora=json.load(open(f"{PACK}/_pd_status.json")).get("sora"))  # no live fight in the field dump: sample values
        data.update(ready=True, battlePage=True, activeBattle=True, battleInactive=False, statusPage=False, hasCurrent=True, hasUpcoming=True,
                    hasRemaining=True, hasBattleCards=True, waitBattleCards=False, battleHpWidth="100%",
                    battle={"hp": 80, "maxHp": 80, "current": 4, "upcoming": 5, "remaining": 22, "cards": data.get("sora")})  # stand-in art
    json.dump(data, open(d, "w"))
    r = subprocess.run([f"{REPO}/skills/preview-pack.sh", PACK, "--app", os.path.join(os.path.dirname(REPO), "gbaduo"),
                        "--out", f"{out}/r_{name}", "--no-tall", "--data", d, "--pages", page], capture_output=True, text=True)
    for ln in r.stdout.splitlines():
        if "WARN" in ln.upper() or "ERROR" in ln.upper(): print(name, ln)
    if r.returncode: print(name, r.stdout[-1500:], r.stderr[-1500:])
    shutil.copy(f"{out}/r_{name}/screen-{page}.png", f"{out}/s/{name}.png")
for f in os.listdir(PACK):
    if f.startswith("_pd_"): os.remove(os.path.join(PACK, f))
shutil.rmtree(PACK + "/assets/_preview", ignore_errors=True)
subprocess.run(["python3", f"{REPO}/skills/overview-sheet.py", f"{out}/s", "--out", f"{REPO}/overview/kingdom-hearts-com-companion-overview.png", "--order", ",".join(PAGES)])
print("done")
