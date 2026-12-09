#!/bin/bash
# Real-engine renders of every page and state, tiled into overview/<pack-id>-overview.png.
#   art/preview.sh ROM FIELD_DUMP OUT_DIR        (a dump from the field: play.py ... dump:field)
set -euo pipefail
PACK="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(dirname "$PACK")"
ROM="$1"; DUMP="$2"; OUT="$3"
APP="${GBADUO_APP_DIR:-$REPO/../gbaduo}"
export JAVA_HOME="${JAVA_HOME:-/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home}"
mkdir -p "$OUT/s"
rm -f "$PACK"/assets/_preview/*.png

shot() {   # name page states-json [tab]
  local name="$1" page="$2" tab="${4:-$2}"
  echo "$3" > "$OUT/$name.states.json"
  local data="$OUT/$name.json"
  (cd "$PACK" && lua ../skill/tools/packkit/run.lua "$ROM" "$DUMP" --preview "$data" --states "$OUT/$name.states.json" \
      --ticks 16 >/dev/null 2>&1)
  python3 -I "$PACK/art/preview_patch.py" "$data"
  python3 - "$data" "$tab" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
d["nav_" + sys.argv[2]] = True
d["gearIdle"] = sys.argv[2] != "settings"
json.dump(d, open(sys.argv[1], "w"))
PY
  # gfxmock writes next to the data file: draw into the pack's assets
  cp "$data" "$PACK/preview-$name.json"
  python3 -I "$REPO/skill/tools/packkit/gfxmock.py" "$ROM" "$PACK/preview-$name.json" >/dev/null
  mv "$PACK/preview-$name.json" "$data"
  "$REPO/skill/preview-pack.sh" "$PACK" --app "$APP" --out "$OUT/r-$name" --no-tall --data "$data" --pages "$page" \
      | grep -E "WARN" || true
  cp "$OUT/r-$name/screen-$page.png" "$OUT/s/$name.png"
}

shot status status '[{"page":"status"}]'
shot equip equip '[{"page":"equip","pick":27}]' status
shot items items '[{"page":"items","cat":1}]'
shot cards cards '[{"page":"cards"}]'
shot card card '[{"page":"card","card":1}]' cards
shot creatures creatures '[{"page":"creatures"}]'
shot seen creatures '[{"page":"creatures","creature":1}]'
shot settings settings '[{"page":"settings"}]'

# states the pack reaches by itself: edit the status snapshot
state() {   # name json-edit
  python3 - "$OUT/status.json" "$OUT/$1.json" "$2" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
d.update(json.loads(sys.argv[3]))
json.dump(d, open(sys.argv[2], "w"))
PY
  cp "$OUT/$1.json" "$PACK/preview-$1.json"
  python3 -I "$REPO/skill/tools/packkit/gfxmock.py" "$ROM" "$PACK/preview-$1.json" >/dev/null
  mv "$PACK/preview-$1.json" "$OUT/$1.json"
  "$REPO/skill/preview-pack.sh" "$PACK" --app "$APP" --out "$OUT/r-$1" --no-tall --data "$OUT/$1.json" --pages status \
      | grep -E "WARN" || true
  cp "$OUT/r-$1/screen-status.png" "$OUT/s/$1.png"
}
state alert '{"hasAlert": true, "hasObjective": false, "alert": {"tag": "NEW CARD", "text": "Beatrix Bloxam", "value": 1, "id": "NEW CARD1", "isCard": true}}'
state waiting '{"waiting": true, "ready": false}'
cp "$OUT/status.json" "$PACK/preview-data.json"
python3 "$REPO/skill/overview-sheet.py" "$OUT/s" --out "$REPO/overview/harry-potter-prisoner-of-azkaban-companion-overview.png" \
    --order status,equip,items,cards,card,creatures,seen,alert,settings,waiting
