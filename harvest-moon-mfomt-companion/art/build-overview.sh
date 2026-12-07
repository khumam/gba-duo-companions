#!/bin/bash
# Re-renders the pack's pages with the real engine and builds overview/<pack>-overview.png.
# needs: ROM (ROM) + RAM dump of a new farm (DUMP, see art/harness/newgame.steps), JDK 17, the app repo
set -e
cd "$(dirname "$0")/../.."
P=harvest-moon-mfomt-companion; ROM=${ROM:-/tmp/hm/mf.gba}; DUMP=${DUMP:-/tmp/hm/mrun/ng.bin}; S=${S:-/tmp/hm/mshots}; T=/tmp/hm/mt
mkdir -p $T
python3 $P/art/layout.py
( cd $P && lua ../skill/tools/packkit/run.lua $ROM $DUMP --preview preview-data.json --states art/states.json --ticks 12 >/dev/null 2>&1 && python3 -I ../skill/tools/packkit/gfxmock.py $ROM preview-data.json >/dev/null )
python3 - <<PY
import json
d=json.load(open('$P/preview-data.json')); d['ui']={'set':{}}; json.dump(d,open('$P/preview-data.json','w'),indent=1)
base=dict(tbChickens=False,tbCattle=False,tbSheep=False,tbSprites=False,tmDegree=False,tmShip=False,tmFish=False,tmRec=False,mpTown=False,mpFarm=False)
def var(n,ui,fl):
    e=dict(d); e.update(fl); e['ui']={'set':ui}; json.dump(e,open('$T/pv-%s.json'%n,'w'))
var('sprites',{'barnTab':'sprites'},{**base,'tbSprites':True})
var('farmmap',{'mapTab':'farm'},{**base,'mpFarm':True})
var('degree',{'memoTab':'degree'},{**base,'tmDegree':True})
var('ship',{'memoTab':'ship'},{**base,'tmShip':True})
var('fish',{'memoTab':'fish'},{**base,'tmFish':True})
var('rec',{'memoTab':'rec'},{**base,'tmRec':True})
var('waiting',{},{'waiting':True,'ready':False})
PY
rm -rf $S; mkdir -p $S
skill/preview-pack.sh $P --no-tall --pages farm,ruck,barn,maps --out $T/prev >/dev/null 2>&1
for p in farm ruck barn maps; do cp $T/prev/screen-$p.png $S/$p.png; done
r() { skill/preview-pack.sh $P --no-tall --pages $2 --data $T/pv-$1.json --out $T/prev_$1 >/dev/null 2>&1; cp $T/prev_$1/screen-$2.png $S/$2-$1.png; }
r waiting farm; r sprites barn; r farmmap maps; r degree memo; r ship memo; r fish memo; r rec memo
python3 skill/overview-sheet.py $S --order farm-waiting,farm,ruck,barn,barn-sprites,maps,maps-farmmap,memo-degree,memo-ship,memo-fish,memo-rec --cols 4 --out overview/$P-overview.png
