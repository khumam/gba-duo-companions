"""The preview states share one RAM dump and are merged: drop the per-tab marks (the pager sets the open page) and
the empty "ui" block (python3 art/preview_patch.py [preview-data.json])."""
import json
import sys

p = sys.argv[1] if len(sys.argv) > 1 else "preview-data.json"
d = json.load(open(p))
for k in [k for k in d if k.startswith("nav_")]:
    del d[k]
d.pop("ui", None)
d["gearIdle"] = True
d.setdefault("_writePermLabel", "OFF")
json.dump(d, open(p, "w"), indent=1)
