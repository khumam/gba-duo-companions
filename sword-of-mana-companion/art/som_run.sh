#!/bin/bash
# usage: som_run.sh STEPS...  (runs from base, fresh save)
cd /Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/sword-of-mana-companion
cp ../ROMs/sword-of-mana.12667.sav /tmp/h/som.sav
python3 -I ../skill/tools/harness/play.py --harness /tmp/h/gba-harness --rom /tmp/h/som.gba --save /tmp/h/som.sav --out /tmp/h/som --base /tmp/h/som.base "$@"
