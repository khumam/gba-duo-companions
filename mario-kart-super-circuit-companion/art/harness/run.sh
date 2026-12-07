#!/bin/bash
# usage: run.sh outdir steps...
O=$1; shift
python3 -I /Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/skill/tools/harness/play.py --harness /tmp/h/gba-harness --rom /tmp/mk/mk.gba --out /tmp/mk/$O "$@" 2>&1 | tail -3
