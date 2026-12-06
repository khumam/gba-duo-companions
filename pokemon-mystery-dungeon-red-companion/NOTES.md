# Pokémon Mystery Dungeon: Red Rescue Team companion: notes

0.1.0, built 2026-12-01. **Europe (B24P) only.** The player's save (`ROMs/Pokémon Mystery Dungeon Red Rescue Team [save
file].sav`, team Leoni, 102 h, Rango Lucario, game set to Italian) loads only on the European ROM; the US ROM (B24E) shows
New Game. US addresses are not mapped. **Not device-tested.**

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`

## Harness

`base.steps`: `w200 a w200 st w300 st w300 a w300 a w400 a w400 a w400 st w200 a w600 u w80 a w1800` (Continua, Sì,
base). B = base menu: Strumenti / Squadra / Missioni / Altro. The game drops presses during fades: wait 300+ frames.

## RAM (B24P)

| Address | What | Proven by |
|---|---|---|
| `0x0203D240` | u32 language 0 EN 1 DE 2 FR 3 IT 4 ES | the ROM's language getter (`0x080125DC`) reads it; 3 with the Italian save |
| `0x0203D704` | u32 pointer to the recruits, `0x02031480`, 413 x 0x58 | |
| recruit +0 | u16 flags: bit0 used, bit1 in the team | the leader 0x03, others 0x01 |
| +2 / +3 | leader / level | Giallo Lv 30 |
| +8 | u16 species (= Latios 409) | |
| +0x14 | u16 IQ | 400 written -> more IQ skills in Controlla QI |
| +0x16 .. +0x1B | max HP, Atk, Sp.Atk, Def, Sp.Def | 125, 60/42, 59/44 on Identikit |
| +0x1C | u32 Exp (278264) | |
| +0x28 | held item id | Semebase written -> "Strumento: Semebase" |
| +0x2C | 4 moves x 8: u16 flags (bit0 used, bit2 linked to the next), u16 id | Mosse di Giallo |
| +0x4C | name, 10 bytes ASCII | |
| `0x0203AA20` | Toolbox: 20 x {flags, qty, id, 0} | written items show in Strumenti |
| `0x0203AA70` | Storage: 240 x u16 count per item id | layout follows the Toolbox like the decomp's TeamInventory; the take / store writes were replayed, **Kangaskhan's own screen not seen** |
| `0x0203AC80` / `84` | u32 money / Felicity Bank | money written -> "Soldi"; bank not seen in game |
| `0x0203AC88` | team name | |
| `0x0203AC94` | u32 rescue points (16025) | base menu |
| `0x0203ACF0` | play time u16 h, u8 m, u8 s | ticks; matches Continua summary |
| `0x0203B7EC` | u32 missions done (694) | Continua summary |

## ROM (B24P)

| Address | What |
|---|---|
| `0x082101C8` | species names: 5 languages x 0x6A0 (424 pointers each) |
| `0x085FAC7C` | monster table, 0x48 a species; +0x13 / +0x14 types |
| `0x08565CA8` / `CBC` | item names / descriptions: a pointer per language to 240 string pointers |
| `0x08565CF0` / `D18` | move names / descriptions: the same for 413 moves |
| `0x08243B2C` | rank points 50 500 1500 3000 7500 15000 (Normal .. Lucario) |

Text codes: `#cX` colour, `#r` reset, `#n` new line, `~XX` hex char, `0x87 X` icon in front of orbs / TMs; Latin-1.
Rank and type names are in the pack (the ROM keeps them inside script text without a pointer table).

## Interactive

TEAM: member chips, tap a move for its text. FRIENDS: 73 recruits, team first then by level; tap -> TEAM. ITEMS: tap
an item for its text; TAKE (storage -> toolbox) and STORE (toolbox -> storage, the toolbox closes the gap) behind GAME
CHANGES, thrown items (ids 1-9, they carry a quantity) refused. BASE: rank, points to the next rank, money, bank, jobs,
play time. Alerts: rank up, new friend, level up.

## Open

- US (B24E) addresses; a US save.
- Missions (job list), friend areas (bytes from `0x0203ACA0`?), IQ skill names, move PP (the team copy at `0x0203A278` has it).
- Inside a dungeon the recruit records may lag the live fight (the dungeon has its own entities); not checked.

## The game's art (2026-12-01, needs app 1.0.5)

ROM file table `0x08800018`, 497 x {name ptr, data ptr} (B24P): `ax001`..`ax423` dungeon sprites, `kao<species>` 73
portraits, `palet` sprite palettes. Files start "SIRO" + u32 header pointer.

- **Sprites** (every species): header +0 frame pointers, +12 image pointers. A frame is 10-byte records {u16 image,
  u16 ?, attr0, attr1, attr2} (OAM-style: shape / size, y = attr0 & 0xFF signed, x = (attr1 & 0x1FF) - 256, attr1
  bit 12/13 flips, **bit 11 = last piece**). An image is {u32 ptr, u32 len} chunks of raw 4bpp tiles until {0, 0}
  (ptr 0 = zeros). Palette: `palet` + 64 x monster table byte +8, 16 x {r, g, b, 0x80}.
- **Portraits**: header = {palette ptr (RGBA), AT4PX ptr} per emotion; AT4PX 40 x 40 (800 bytes). The pattern
  case that decodes cleanly: all four nibbles = c, then flag 1-4 sets nibble i-1 to c-1, flag 5-8 sets i-5 to c+1.
- Unpacked in main.lua and drawn with `gfx.decode` / `gfx.sprite` taking byte strings, a feature added to the app for
  this (script.c, uncommitted; native tests 312/312). At most 6 new images a tick, so the 73 friend sprites fill in
  over ~3 s without passing the 1M-instruction budget. Older apps: `pcall` fails, the pages show no art.
- Where: TEAM portrait (sprite when the species has no portrait), FRIENDS = sprite tiles, Kangaskhan on Storage,
  the team on the BASE rank window. Release: `"recommendedAppVersion": "1.0.5"` in companions.json.

## MAP (2026-12-01, needs app 1.0.5 for the pictures)

One page, two pictures, switched by the World / Dungeon pills (default: Dungeon inside a dungeon, World elsewhere);
pinch or - / + zoom (1-4x). Addresses for B24P, struct layouts from the pret/pmd-red decomp (US) and checked here.

| Address | What | Proven by |
|---|---|---|
| `0x0203D580` | u32 gDungeon, 0 outside a dungeon | 0 at the base, 0x02003AF4 in Monte Tuono |
| gDungeon +0x644 / +0x645 | dungeon id / floor | 5 (Mt. Thunder), 1 |
| +0x3A18 | 56 x 32 tiles x 0x18: +0 terrain (bits 0-1 wall/floor/water/chasm, 0x200 stairs), +4 visibility (bit 0 mapped, bit 1 visited), +9 room (0xFF corridor) | the drawn floor matched the game's minimap; all tiles mapped = the whole floor |
| +0x1357C / +0x1358C / +0x1361C / +0x1371C | 4 team / 16 wild / 64 item / 64 trap entity pointers; entity +0 type (1 mon, 2 trap, 3 item), +4/+6 s16 x/y, +0x20 visible | positions = the game's minimap dots |
| `0x02000A88` | gScriptVarBuffer: +150 RESCUE_SCENARIO_JOB_LIST, +158 CONQUEST_LIST (bit per rescue dungeon) | 29 cleared + 11 jobs; dots land on the game's own world-map dots |
| ROM `0x0862D344` / `0x086330AC` / `0x0863461C` | wmp2font (AT4P, 1024 tiles), wmp2mcc (AT4P, 2 x 64x64 u16 maps: land, overlay), wmp2pal (256 RGBA) | decoded = the game's world map |
| ROM `0x080C4E0C` EN, `0x08119704` DE, `0x080EDE84` FR, `0x081441FC` IT, `0x0816E7C0` ES | dungeon names: records {u16 size in halfwords, text}, two per dungeon id, no pointer table | names in order of the decomp's DungeonID |

- World: the map is unpacked in Lua 6000 bytes a tick (~2.5 s the first time the page opens) and drawn as 4 quarters x
  2 layers with `gfx.tilemap` byte strings (app change, script.c, native tests 321/321). Dots: one per rescue dungeon
  open (job taken: cyan) or cleared (yellow); red = the selected one / where the team is. Coordinates = the decomp's
  gDungeonCoordinates; the leader's sprite stands on the dungeon being explored, else at home (OUT_ON_RESCUE 192,183,
  where the game's red cursor starts). Tap a dot for its name and state.
- Dungeon: the floor is drawn as the game's map does (decomp dungeon_map.c): tiles with a visibility bit, stairs once
  mapped, items on visited tiles, traps with their visible flag, foes in the leader's room or within 2 tiles (the game
  uses line of sight), the team as white dots, the leader as its sprite. Picture rebuilt only when the tiles change.
- Cost (run.lua --ticks): first tick of the page ~0.5-0.6M instructions (name caches), unpacking ticks ~0.23M, then
  ~0.1M (world) / ~0.2M (dungeon).
- Not checked: a second floor (harness fights kept blocking the walk), a Luminous Orb in the game (simulated by setting
  the mapped bit), blinded / hallucinating states (the game hides the map then; the pack doesn't), US ROM.

## Language (2026-12-01)

The pack is always in English (the player's wish): main.lua reads every ROM table with language 0 and uses the pack's
English words, whatever the game is set to (the player's save is Italian; the European game picks its language once,
no menu changes it). The language u32 at 0x0203D240 only serves as a "save loaded" check now. The other languages'
words stay in main.lua (L / MW) in case a setting is wanted later. Nicknames and the team name are the player's own.
