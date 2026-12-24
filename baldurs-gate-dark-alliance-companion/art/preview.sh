#!/bin/sh
# Renders every page from one RAM dump with the app's engine: sh art/preview.sh ROM DUMP OUTDIR (from the pack root)
ROM="$1"; DUMP="$2"; OUT="$3"; mkdir -p "$OUT/shots"
for s in char:char weapons:weapons armor:armor potions:potions feats:feats quest:quest options:options \
         pop-item:weapons:pvPop=item,pvSlot=63 pop-feat:feats:pvPop=feat,pvId=12; do
  n=${s%%:*}; rest=${s#*:}; pg=${rest%%:*}; ui=${rest#"$pg"}; ui=${ui#:}
  echo "[{\"page\":\"$pg\"}]" > "$OUT/states.json"
  lua ../skills/tools/packkit/run.lua "$ROM" "$DUMP" --preview _pv.json --states "$OUT/states.json" --ticks 130 ${ui:+--ui "$ui"} >/dev/null || exit 1
  python3 -I ../skills/tools/packkit/gfxmock.py "$ROM" _pv.json >/dev/null
  ../skills/preview-pack.sh . --data "$PWD/_pv.json" --pages $pg --out "$OUT/$n" --no-tall >"$OUT/$n.log" 2>&1
  cp "$OUT/$n/screen-$pg.png" "$OUT/shots/$n.png" || echo FAIL $n
  grep WARN "$OUT/$n/report.txt" | grep -v "'set'" | head -3
done
rm -rf _pv.json assets
