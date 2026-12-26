# Drill Dozer companion: notes

v0.1.0, 2026-12-01. USA (V49E) only: the Europe ROM (V49P, 5 languages) has different text and tables and its .sav in
ROMs is empty. Built from `ROMs/Drill Dozer (USA).sav` (File 1: complete, in the trailer; File 2: Hard, Area 1, in a
stage). **Not device-tested.** No memory writes (no game-offered action to mirror), so no Settings gear.

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`
Style reference: `art/ref/`.

## Harness

`play.py --rom us.gba --save us.sav  w600 st w200 a w200 a w200 a w300` -> File 1 in the trailer. File select is after
the second `a`; `d w60 a` picks File 2. Trailer menu: `r` cycles Map / Equipment / Treasures / Save, `a` opens.

## RAM

| Address | What | Proven by |
|---|---|---|
| `0x03003D52` | 1 while a file is played, 0 on title / file select | title, file select, trailer, stage dumps |
| `0x03006ADD` | 2 trailer, 1 stage | same |
| `0x02034614` | the played file, laid out like a save slot (the Equipment / Treasures screens read it) | writing chips here changed the screen; the IWRAM copy at 0x030012B0 (File 1's) didn't |
| +0x27 | drill bit 0 Normal / 1 Hard Bit / 2 Mega Bit | wrote 1 -> "Hard Bit", 0 -> "Normal" |
| +0x28 | energy tanks; max = 100 + 100 x tanks | wrote 3 -> "/400"; zeroing -> "/100" |
| +0x4B / +0x4C | secret areas (6 bits) / main stages (18 bits) cleared | File 1 all set, File 2 none; **bit order assumed** (the game's area order) |
| +0x54 | treasures found, bit 0 = No. 01 | 0x7FFFFFFA -> No. 01 and 03 show `???`, 29/31 |
| +0x5C | chips (low 16 bits; the upper half is not chips, a new file has 0x2CA100AA) | zeroing -> 00000 |
| +0xA8 | current energy (u16) | wrote 300 -> 300/700 |

## ROM

| Address | What |
|---|---|
| `0x083E75D0` | treasures, 20 bytes: name ptr, text ptr, picture (64x64 raw tiles), palette, number |
| `0x08376E9C` | stage names, 24 in a row (0xFF ends each; secret / bonus ones say so) |
| `0x0831F474` | pointers: Normal / Hard Bit / Mega Bit, Normal / Aqua / Air, 1st / 2nd / 3rd Gear, Broken |
| `0x0831BD84` + pal `0x0831BB64` | Jill, 64x64 (Equipment screen) |
| `0x083197E4..0x08319BE4` + pal `0x0831BB04` | Equipment icons (bit, type, gear, energy, chips), 16x16 |
| text | space 00, A-Z BB-D4, a-z D5-EE, digits A1+n, FE line, FF end, AB !, AC/AD ., AE -, B4 ', B8 , |

## Interactive

Equipment rows tap -> the message window (drill bits owned with the current one lit, energy + tanks, chips + secret
areas); the Treasures / Stages counters open those pages. Treasures: tap a tile -> big picture, name, text. Map: tap a
stage -> its name. Alerts: banner for a new treasure (tap -> that treasure) or a cleared stage.

## Not done / open

- Drill Type and Gear (names are in ROM; their RAM bytes weren't found), live in-stage energy / gear (the file block is
  stale during a mission), stage clear-bit order (needs a partial save), best times / ranks, Europe, device test.
