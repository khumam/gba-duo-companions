#!/bin/bash
# usage: sheet.sh outdir names...
O=$1; shift; cd /tmp/mk/$O; args=(); for n in "$@"; do args+=($n.png); done
python3 -I /Users/khoerulumam/Documents/Project/Roomativ/gbaduo-companions/skill/tools/harness/sheet.py sheet.png "${args[@]}" --cols 3 --scale 1 | tail -1
