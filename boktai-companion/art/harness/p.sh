#!/bin/sh
# usage: p.sh ROM SAVE|- OUT steps...
rom=$1; sav=$2; out=$3; shift 3
if [ "$sav" = "-" ]; then sv=""; else sv="--save $sav"; fi
exec python3 -I /Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/skills/tools/harness/play.py --harness /tmp/h/gba-harness --rom $rom $sv --out $out "$@"
