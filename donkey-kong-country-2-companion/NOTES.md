# Donkey Kong Country 2 Companion

USA only (game code B2DE). Not device-tested. Built 2026-12-24.

## Pages
Kong Status, Level Stats, Crocodile Isle, Scrapbook, Options. Look: the game's parchment menus
(captures in art/src, art/ui.py draws the assets; art/build.py writes main.lua, layout.json, style.css).

## RAM (USA)
| Address | What | How checked |
|---|---|---|
| 0x030005D8 u32 | play time in frames | matches file select 06:36 |
| 0x030005DC 3 chars | file name | save "SGI", new game "AAA"/"DKC" |
| 0x030005E4 u8 | lives | 5 in a new game; write 7 then die shows 6; write 0 then die is Game Over |
| 0x03000050 u8 | level table id; 56 + world on the map; 0 before a game | dumps of levels 1, 7, 13 and maps |
| 0x03000024 u8 | level table id while in a level, 255 on the maps | same dumps; bonus rooms map to their level by the ROM's "BR n" / "WR" names |
| 0x03000638 u8 | world 0..7; 8 on the island overview (after Continue, Gyrocopter) and before a game | dumps |
| 0x030006BA u8 | 1 title, 2 Start menu, 29 Gyrocopter, 30 file select and most maps | only used to hide stale values after Quit Game |
| 0x03000640.. | 2 bits per level, slot = id - 1 (Krocodile Kore, id 146, = slot 46), >= 2 cleared, 1 in a new game | new game all 0x55; the slot order was tested only on Mainbrace Mayhem; 47 cleared in the 102% save |
| 0x030006E0 4 bytes | golden feathers spent, per animal | Save Game shows found minus these |
| 0x0300065A u8 | banana coins | Save Game page |
| 0x0300065B 75 bits | Kremkoins found | Save Game page / popcount |
| 0x03000665 68 bits | DK Coins; bit (n - 1) = the n-th non-boss level | map banner icon, levels 1, 2, 7, 13, 20, 27, 33 |
| 0x0300066F 40 bits | golden feathers; bit n = the n-th non-boss level | same |
| 0x03000674 40 bits | Scrapbook photos, in page order | all 40 decoded with binary patterns |

Level ids (ROM table at 0x0854632C, 100 bytes a row): 1-6 Galleon, 7-12 Cauldron, 13-19 Quay, 20-26 Kremland,
27-32 Gulch, 33-39 K. Rool's Keep, 40-41 The Flying Krock, 42-46 and 146 Lost World (47-50 are more Animal Antics
rooms). World lists checked against the Super Mario Wiki page of the GBA game.

Bonus rooms: ROM table at 0x0854E298, 0x58 rows of 40 bytes: +0 level id, +4 room id, +8 type (0, 1, 5 are not
bonus rooms), +0x1C Kremkoin bit, +0x20 DK Coin bit (used by the Lost World). Found through the flag routines at
0x0802D130 (Kremkoin bit) and 0x08030204 (row by room). Counts per level match the Super Mario Wiki; in game, the
map banner's "!" followed the bits for Pirate Panic, Hot-Head Hop, Barrel Bayou, Hornet Hole and Ghostly Grove.
Kremkoin bits 68..74 belong to no level row. The same table confirms the DK Coin order up to the Lost World (34..38).

## Not done
- Kremkoins held / spent, bananas in a level, the percent and KONG letters are not shown.
  Status shows Kremkoins found (n/75, the game's own counter shows the held ones) and feathers held.
- DK Coins count 68 bits; only the 39 level ones can be attributed to a level.
- Feather bits after Arctic Abyss follow the id order, unchecked (the DK Coin order is confirmed by the bonus table).
- On the island overview the current world is not read, so Status says Crocodile Isle.

## Tests
art/harness/newgame.steps (no --save): waiting on title, file select and name entry; ready from the intro.
With the save: waiting on title, Start menu and file select (also after Quit Game); ready on the island overview,
on a world map and in levels. Lives write checked in game.
