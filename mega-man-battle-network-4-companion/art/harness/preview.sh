#!/bin/zsh
# usage (from the pack folder): [VRAM=PREFIX] art/harness/preview.sh ROM DUMP OUTDIR  -> one render per page, each from its own data
# VRAM = play.py vram:NAME prefix (NAME.vram/.pal/.io) of the same moment: the Map page and the More tile draw from it
set -e
ROM=$1; DUMP=$2; OUT=$3; mkdir -p "$OUT/shots"
vr=(); [[ -n "$VRAM" ]] && vr=(--vram "$VRAM")
for spec in folder: pack: library: megaman: navicust: records: mail: items: "keys:items:itemTab=key" more: map: settings:; do
  name=${spec%%:*}; rest=${spec#*:}; page=${rest%%:*}; ui=${rest#*:}
  [[ "$rest" == "" ]] && { page=$name; ui=""; }
  echo "[{\"page\":\"$page\"}]" > "$OUT/state.json"
  lua ../skill/tools/packkit/run.lua "$ROM" "$DUMP" --preview preview-data.json --states "$OUT/state.json" "${vr[@]}" ${ui:+--ui} $ui >/dev/null
  /usr/bin/python3 -c 'import json;p="preview-data.json";d=json.load(open(p));d.pop("ui",None);d["_writePermLabel"]="OFF";json.dump(d,open(p,"w"))'
  /usr/bin/python3 ../skill/tools/packkit/gfxmock.py "$ROM" preview-data.json --ram "$DUMP" "${vr[@]}" >/dev/null
  ../skill/preview-pack.sh . --pages $page --no-tall --nav tabbar --out "$OUT/$name" >/dev/null 2>&1
  cp "$OUT/$name/screen-$page.png" "$OUT/shots/$name.png"
  grep WARN "$OUT/$name/report.txt" | sort -u || true
done
