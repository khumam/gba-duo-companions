"""run.lua's states share one RAM dump, so the live-race values are patched in for the preview (python3 art/preview_patch.py)."""
import json
p = "preview-data.json"
d = json.load(open(p))
for k in [k for k in d if k.startswith("nav_")]:
    del d[k]
d.update(pos="3RD", posSub="LAP 2 OF 3", time="0'41\"27", coins="12", raceSub="RACE 1 OF 4", courseName="PEACH CIRCUIT", cupName="MUSHROOM CUP")
d.pop("ui", None)
json.dump(d, open(p, "w"), indent=1)
