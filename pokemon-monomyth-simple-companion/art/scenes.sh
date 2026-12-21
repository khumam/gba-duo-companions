#!/bin/bash
# usage: scenes.sh OUT.lua ROM NAME=CAPTURE[:flags] ...   (captures are harness vram: basenames)
OUT=$1; ROM=$2; shift 2
D="$(cd "$(dirname "$0")" && pwd)"
echo "-- Recorded by art/snap.py from the game's own screens (tilemaps and palettes only; the pixels come from the ROM)." > $OUT
echo "return {" >> $OUT
for spec in "$@"; do
  name=${spec%%=*}; rest=${spec#*=}; cap=${rest%%:*}; flags=""; [ "$rest" != "$cap" ] && flags=${rest#*:}
  python3 -I $D/snap.py --lzidx $D/lzidx.pkl $ROM $cap $name $flags >> $OUT
done
echo "}" >> $OUT
