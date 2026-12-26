# Baldur's Gate: Dark Alliance companion (USA, BGDE) - v0.1.0

Built 2026-12-23. **Not device-tested.** Checked offline with `packkit/run.lua`, the app engine preview and the
headless harness.

## Look
The game's pause menu (design B: tabs at the bottom): marble, gold lines, bracket cursor, pillar window, the seven
tab icons, its font and item icons.

## Art: all drawn from the player's ROM (nothing from the game is in this folder's tracked files)
`main.lua` builds every picture at run time. `tickHz` is 30 so this takes about 4 s with a hero loaded (130 ticks);
the waiting words show from the first tick, the title picture follows. A tick the app cuts short is redone.
- Menu and title backgrounds: baseline JPEGs at 0x268270 / 0x265B60, decoded in Lua a few blocks a tick.
- Sprites (item icons, brackets, pips, gem, feat icons, key): the game's RLE (bit 7 literal, bit 6 zeros), often
  starting in the middle of a run. `ART` holds only offsets.
- Font: one RLE stream at 0x3C0D16, 8x8 4bpp tiles in character order (digits 51.., A = 74, no letter O).
  Colour 2 is ink, 3 the darker corner shade. Only the comma is drawn by the pack.
- Regenerate `ART` (from a folder with bg.gba and the harness dumps): `harvest.py`, capture cap/ch, capf/feats, capw/ch (wizard), capa/ch (archer),
  cap/quest with `vram:`, `gen_art.py`, `cc -O2 rlefind.c -o rlefind`, `locate.py`, then `art/art_table.py art.json`.
- Hero on the pillar: nine sprites per class, mostly RLE (one part stored raw, skip -1); class palettes are put
  together from 3-colour pieces in the ROM.
- `art/references/` (screenshots, preview sheet) is gitignored.
- Needs app 1.0.7 (8bpp `gfx.tilemap`). Checked in the app's `script.c` on the host: no errors, at most 734k of
  the 1M instructions a tick.

## RAM (IWRAM)
| Address | What | Checked |
|---|---|---|
| 0x0300157C (&15) | class: 0 archer, 1 fighter, 2 wizard, 3 ? | ROM code + 3 classes |
| 0x03000ACC | screen: 0x83 class/skills, 0x84 title, 0x06 boot; 0 / 0x80 / 3 / 4 in play | dumps |
| 0x03000B50 | u32 XP; +4 HP, +6 energy, +8 carry capacity (u16) | written, read on the game screen |
| 0x03000B5A | damage min, max, armor, level, STR DEX INT WIS CON CHA (u8) | written / compared |
| 0x03000B71 | up to 25 feat slots, `feat<<3 \| rank`; an entry counts only if the map points back at it | 3 classes (16 / 19 / 12 feats), not write-tested |
| 0x03000B8A | 31 bytes: global feat -> slot | 3 classes |
| 0x0300098C | 64-bit equipped mask, bit = bag slot | equip in game |
| 0x03000994 / 998 | u32 gold / weight in hundredths | written |
| 0x030007B0 | bag: 64 x {u16 item, u16 qty} | written, read in game |
| 0x030008B0 | quest items: {u16 id, u16 qty}, index = id | key pickup |

## ROM
- Strings: table 0x0866CE54, `off = u16(T + 2*id + 2)`. Quest item names: same layout at 0x0867BB84.
- Item word: `base = w>>5`, `variant = w&31`, category `base//100` (1 weapon, 2 armor, 3 boots, 4 gloves, 5 helmet,
  6 shield, 7 ring, 8 amulet, 9 arrows, 10 potions; subs 4-6 are gems).
  Tabs seen in the game: weapons and arrows; armor, boots, gloves, helmets, shields; potions, rings and amulets.
  Gems are on no tab. Name id = `u16(0x087F0E92 + 2*(i+sub-1)) + variant + 75`,
  `i` = index of `u16(0x087F0E7C + 2*(cat-1))` in that list.
- Feat records 11 bytes at 0x087EE174: byte 4 active flag, byte 5 max rank, byte 10 point cost. Bytes 0-3 unknown.
- Feat texts: six strings per feat (ranks 1-5, general), contiguous from the address in `FEAT_TEXT`, each `\x04`-led.
  The general one is what SELECT: INFO shows.

## Formulas (from ROM code at 0x6846D0 / 0x684758, matched against the game's screens)
- max HP = L*(12 + max(0,(CON-10)/2)) + 3*Toughness
- max energy = 6*L + floor(7*max(0, 5*INT - X)/2) + 5*Willpower; X = 50 fighter, 77 wizard, 53 archer
- next level = 500*L*(L+1); damage shown = stored + STR modifier
- base attack = L (wizard L/2) + STR modifier; wizard checked at levels 1 and 4

## The one game write
Options > Refill: current HP and energy to the computed max (needs GAME CHANGES). Replayed in the game: 3/13 and
5/41 became 13/13 and 41/41.

## New game
No .sav: waiting on title, class and skill screens; ready from the first scene. After Quit: waiting. Continue: ready.

## Item numbers, feat points, gate (2026-12-24)
- Price, weight and damage/armor of all 497 non-gem item words: `STATS` in main.lua, read off the game's own list
  with `art/harness/words.lua` + `stats.py` + `ocr.py` (no RAM copy exists, the game computes them while drawing).
- Shown price = raw x (100 + 5 x max(0, CHA - 13)) // 300 (code at 0x6854F0). STATS holds the raw value, read at
  CHA 53 where the list shows it unchanged; raw // 3 equals the price read at CHA 8 for all 497.
- Feat points to spend: u8 0x03000BA9 (wrote 7, the Feats screen showed 7).
- Gate latches: once in play only screen 0x84 (title) brings the waiting screen back.
- Equip writes by the game: mask 0x0300098C, derived bytes at 0x03000B5A-B67 and picture state around 0x03000AA0-AE4.

## Open
- Not device-tested. Death / game over, shop and level-up screens not seen.
- Feat energy use is not decoded. Equipping stays read-only: the game rebuilds stats and the hero picture itself.
- Skin, clothes, the first helmet, recall potions and gems have no icon (the game list shows none).
- Names checked on the game screen for weapons, armor, potions, ring, amulet; the rest use the same ROM routine.
- Class 3 ("ELVEN FIGHTER") is a guess and uses the fighter picture. The pillar hero shows the starting outfit.
- Only the USA ROM.
- No `scenarios.yaml`: addresses were found by hand (see above).

## Rebuild
    python3 art/layout.py && python3 ../skills/tools/packkit/css.py .
    sh art/preview.sh ROM DUMP OUTDIR
