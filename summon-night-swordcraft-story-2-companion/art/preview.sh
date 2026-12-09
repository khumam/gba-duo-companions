#!/bin/sh
# art/preview.sh ROM DUMP OUTDIR [page ...]  (from the pack folder). One data file and render per page, so only the open
# tab is lit; pages with a chosen row take it from the case list below.
set -e
rom="$1"; dump="$2"; out="$3"; shift 3
pages="${*:-status equip support item weapon more settings}"
mkdir -p "$out"
for p in $pages; do
  case $p in
    support) st='{"page":"support","magic":"1"}' ;;
    item) st='{"page":"item","item":"1"}' ;;
    weapon) st='{"page":"weapon","wslot":"1"}' ;;
    more) st='{"page":"more","row":"0"}' ;;
    *) st="{\"page\":\"$p\"}" ;;
  esac
  echo "[ $st ]" > "$out/states-$p.json"
  lua ../skill/tools/packkit/run.lua "$rom" "$dump" --preview preview-data.json --states "$out/states-$p.json" >/dev/null
  /usr/bin/python3 -c 'import json;d=json.load(open("preview-data.json"));d.pop("ui",None);d.setdefault("_writePermLabel","OFF");json.dump(d,open("preview-data.json","w"),indent=1)'
  /usr/bin/python3 ../skill/tools/packkit/gfxmock.py "$rom" preview-data.json >/dev/null
  GBADUO_APP_DIR="${GBADUO_APP_DIR:-$PWD/../../gbaduo}" ../skill/preview-pack.sh . --data "$PWD/preview-data.json" \
    --pages "$p" --no-tall --nav ready --out "$out/r-$p" >/dev/null 2>&1
  cp "$out/r-$p/screen-$p.png" "$out/$p.png"
  grep -E "WARN" "$out/r-$p/report.txt" || true
done
