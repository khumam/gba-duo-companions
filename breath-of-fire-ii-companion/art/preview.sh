#!/bin/sh
# art/preview.sh ROM DUMP WAITDUMP SOLODUMP OUTDIR   (from the pack folder). Renders every page from real RAM dumps
# (skill/tools/harness/play.py dump:NAME; DUMP = on the field, WAITDUMP = title) and tiles them into
# ../overview/breath-of-fire-ii-companion-overview.png. One data file per page, so only the open tab is lit.
# (art/mockup/ holds the first mockup's invented numbers; nothing here uses it.)
set -e
rom="$1"; dump="$2"; wait="$3"; solo="$4"; out="$5"
mkdir -p "$out/s"
for p in party party-solo party-alert status status-pick items spells form form-swap settings waiting; do
  page="${p%%-*}"; d="$dump"; st="{\"page\":\"$page\"}"
  case $p in
    status-pick) st='{"page":"status","pick":"wpn"}' ;;
    items) st='{"page":"items","item":"2"}' ;;
    spells) st='{"page":"spells","spell":"5"}' ;;
    form-swap) st='{"page":"form","swap":"1"}' ;;
    party-solo) d="$solo" ;;
    waiting) page=party; d="$wait"; st='{"page":"party"}' ;;
  esac
  echo "[ $st ]" > "$out/states-$p.json"
  lua ../skill/tools/packkit/run.lua "$rom" "$d" --preview preview-data.json --states "$out/states-$p.json" >/dev/null
  P="$p" /usr/bin/python3 - <<'PY'
import json, os
d = json.load(open("preview-data.json"))
d.pop("ui", None)
d.update(_writePermLabel="ALLOWED", _writePerm=1, _ambientLabel="ON", _ambient=1)
if os.environ["P"] == "party-alert":
    d.update(hasAlert=True, alertText=d["party"][1]["name"] + " reached Lv " + str(d["party"][1]["lv"]))
json.dump(d, open("preview-data.json", "w"), indent=1)
PY
  /usr/bin/python3 ../skill/tools/packkit/gfxmock.py "$rom" preview-data.json >/dev/null
  GBADUO_APP_DIR="${GBADUO_APP_DIR:-$PWD/../../gbaduo}" ../skill/preview-pack.sh . --data "$PWD/preview-data.json" \
    --pages "$page" --no-tall --nav ready --out "$out/r-$p" >/dev/null 2>&1
  cp "$out/r-$p/screen-$page.png" "$out/s/$p.png"
  grep -E "WARN" "$out/r-$p/report.txt" || true
  [ "$p" = party ] && cp preview-data.json "$out/preview-party.json"
done
cp "$out/preview-party.json" preview-data.json
/usr/bin/python3 ../skill/overview-sheet.py "$out/s" --out ../overview/breath-of-fire-ii-companion-overview.png \
  --order party,party-solo,party-alert,status,status-pick,items,spells,form,form-swap,settings,waiting
