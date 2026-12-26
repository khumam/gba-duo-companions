# 0.3.0 (2026-11-24): the game's own intel screens, re-laid for touch
Design: `.idea/plans/aw-design2/aw-*.png` in the app repo; references in its `ref/` were captured from a Vs. Mode battle (the Field Training
tutorial locks the menus; harness recipe: intro, mode select, `u u` to Vs. Mode, then `a` x5 = Brace Range). Source: `art/layout.py`,
`art/style.src.css` (ap units, `python3 art/layout.py && python3 ../skill/tools/packkit/css.py .`); the 0.2 source is in `art/v2/`.
- Peach paper windows (row bands, ink line on the grey-green bevel, the caption on the top edge), the game's map menu as the nav on the
  right edge (glove on the open page), the DAY plate under it (day, funds, income). INTEL = Battle Intel (one row per army: units,
  army value, bases; the glove on whose turn) + Deployment tug bars; UNIT = the Unit table (two columns: sprite, name, cost, owned) +
  a unit dossier (cost, move, vision, fuel, ammo, range, yellow damage bars); TERRAIN = the tiles + the field's dark info panel (DEF
  stars, move cost per unit kind); MAP = the live minimap + one row per army.
- Readability: captions Silkscreen 7 ap / 0.8 ap tracking on an ink tab; names Jersey 12-16 ap with 0.3-0.5 ap tracking; small labels
  Jersey 10-11 ap in a muted brown; table headers are the game's own icons; taps 20 ap or more.
- `main.lua`: tiles carry `name`, `cost`, `ownedTxt`; chips carry `name`, `value`, `valueTxt`, `turn`; the minimap fits 336 x 270 dp.
- `assets/icons/ui/menu-intel-c.png`, `menu-unit-c.png`: the menu icons without the cursor sliver the first cut had.
- Not device-tested. (Funds were Orange-only in 0.3.x until 0.3.7: see "Verification 2026-12-12" below.)

# Advance Wars companion 0.2.0 (design: field console)

Art: unit sprites, coin, army crates, the DEF label and 8 terrain tiles are the game's own; the DAY plate and panels are CSS in the game's colours.

Redesigned from the game's own look (see `.idea/plans/aw-design/` in the app repo: real ROM captures, palette, concept renders).
Peach folder (dialog paper) on a slate table (menu panels), four icon-only edge tabs (FIELD, UNITS, TERRAIN, MAP), dark unit-info panel for
inspectors, ONE accent = the army whose turn it is (`--acc`, `--pill`, `--foe` set from Lua on `#screen`).
Old 0.1.x layout, style and tests: `art/orig/`.

## Read from the ROM at run time (USA Rev 1, AWRE) - verified against known Advance Wars values
| What | Where |
|---|---|
| Damage, main gun | `0x08283B48`, rows of 24 bytes by attacker unit id (row for id 1 first), column = defender id - 1 |
| Damage, machine gun | `0x08283D88`, same shape. Damage shown = max(main, MG) at full HP (the game uses the main gun while it has ammo and the value is not 0) |
| Defence stars x 10 | `0x08284314` + terrain id |
| Move cost | rows of 0x14 bytes at `0x08284328` (0.3.7; before that the unit record at +0x4C, whose Recon row is wrong on wood): row 0 foot, 1 mech, 2 tread, 3 tires, 4 air, 5 sea, index = terrain id; 255 = cannot enter |
| Terrain ids | all proved in game (2026-12-12, see below): 1 plain, 2 river, 3 mountain, 4 wood, 5 road, 6 city, 7 sea, 8 HQ, 10 airport, 11 port, 12 bridge, 13 shoal, 14 base, 19 reef |

Checked: Tank vs inf 75 / tank 55 / md tank 15 / artillery 70, Md Tank 105 / 85 / 55, Sub vs ships 55, mountain 4 stars, wood 2, reef 1, tank blocked on river and mountain.

## Other addresses: day `0x03004420`, turn `0x03004424`, player records `0x0201AB9C` + 0x68 x slot (funds, income, properties, army: see below), unit records `0x02019F40`, map dims `0x030036E0`, terrain codes `0x02016C2A`.

## Not verified / open
- The "top screen" box on MAP reads BG3 scroll (`0x0400001C/1E`); the Field Training map fits the screen, so a scrolling map is untested.
- CO identity (`+0x1D`: Andy 1, Max 2, Olaf 3 seen) is in the player record but the pack doesn't show it; the power meter is not mapped (the +0x20 area stayed 0 in every test).
- Terrain tiles: plain, road, wood, mountain, river, bridge, city and HQ are the game's own, cut from screenshots of the Field Training maps
  (`assets/terrain/`; plain from the map's VRAM, via the ROM metatile table). Sea, reef, shoal, port, airport and base are still stand-in art drawn in
  code (`art/ui.py`): no lesson map shows them. The DEF number uses the game's own "Def" label (it has no stars: it prints a number).
- Not device-tested. Preview data (`preview-data.json`) is a mid-game mock built from the real ROM output plus made-up counts; `assets/_preview/` is preview-only (keep out of the zip).

## Rebuild
`python3 art/ui.py` (assets), `python3 art/layout.py` (layout.json), `python3 ../skill/tools/packkit/css.py .` (style.css from `art/style.src.css`).

## Europe (AWRP) support (2026-11-30, not device-tested)
- "Advance Wars (Europe) (En,Fr,De,Es)". The USA save (ADVWARSE.SAV) loads in it; on the same battle map the armies,
  map grid, terrain codes and day held identical RAM.
- Unit records differ: 0x6C bytes from 0x082FD5EC, opening with three u16 text ids instead of three name pointers, so the
  stat fields sit 6 bytes earlier and the move-cost table 4 (MOVE_OFF 0x48). Text is interleaved by language: the English
  string for text id n is the u32 at 0x08412C58 + 16 n, after one control byte (str() skips it). All 672 fields the pack
  reads match the USA ones for every unit.
- Other tables moved: map metatiles 0x080F2C84, damage 0x082FE078 / 0x082FE2B8, defence stars 0x082FE9AC (byte-equal).
- Offline with the save on a battle map: identical output on Field, Map, Terrain and Units. probe() accepts USA Rev 1,
  the USA Virtual Console dump and Europe.

## Verification 2026-12-12 (values vs memory, US Rev 1 + EU, headless harness)
Method: Versus battles on 17 maps (fog off, funds per base 2500 / 1000), the game's own panels (cursor info, build menu, Intel > Status)
read next to the RAM / ROM numbers; writes to RAM to see the game's panel change. Version 0.3.7.

| Value | Address | How proved | Result |
|---|---|---|---|
| Day | `0x03004420` u32 | constant through the other army's turn, +1 when Orange's turn starts | OK |
| Turn | `0x03004424` = 0x20 << slot | 0x20 on Orange's turn, 0x40 on Blue's | OK |
| Funds rule (funds per property) | `0x03004338` u32 | 1000 / 2500 set on the Rules screen | OK (not used by the pack) |
| Player record | `0x0201AB9C` + 0x68 x slot: +0 funds u32, +4 spent on units, +8 income u32, +0x10 properties u8, +0x1A army id (1 OS, 2 BM, 3 GE, 4 YC), +0x1B team, +0x1D CO id | funds equal the game's Intel "Available Funds" (19500 Orange after 2 units; Blue 23500 after 4 infantry); income = properties x rule on all 17 maps x 2 slots (0 mismatches); "Incoming Funds" 27500 = 11 x 2500 | OK |
| Unit records | `0x02019F40` + 0x300 x slot, 12 bytes: id, -, x, y (0-based), hp & 0x7F (bit 7 = moved), +5 ?, +6 fuel | built units at known tiles; wrote hp 0x2d -> panel HP 5, fuel 0x10 -> panel 16 | OK (+5 = ammo-like, not read) |
| Map size / codes | `0x030036E0` u8 w, h; `0x02016C2A` kind = code & 0x1F, owner = code >> 5 | properties counted from the codes = record +0x10 on every map | OK |
| Terrain ids | see Read-from-ROM table | cursor panel / build menu names: airport = air build list, port = ship list, base = ground list, "Brdg", "Shoal", "Reef" panels | OK, all proved. Id 9 passes only air (not seen on a map); 15-18 unknown |
| Unit stats (move, ammo, vision, range, fuel, cost) | `0x08283058` + 0x70 x id | all 18 unit types against the game's panels and the known AW1 data | OK |
| Damage tables main / MG | `0x08283B48`, `0x08283D88` | spot-checked Inf, Tank, Md Tank, Mech, Bomber, Fighter, A-Air, Missiles, Battleship, Cruiser, Sub against the known chart | OK |
| Defence stars, move costs | `0x08284314`; costs: rows of 0x14 bytes at `0x08284328` (row 0 foot, 1 mech, 2 tread, 3 tires, 4 air, 5 sea; index = terrain id) | stars on the cursor panel. Recon on wood: built a Recon beside a wood tile and wrote its fuel: fuel 2 cannot enter, fuel 3 can, so the cost is 3; the unit record's copy (+0x4C) says 4 and patching that ROM byte to 9 changed nothing (the game doesn't read it) | pack read the unit record (Recon wood shown 4, **wrong**); 0.3.7 reads the rows. Rows equal the records everywhere else for terrain ids 1-8, 10-14, 19 |
| EU (AWRP) | same RAM | the same Versus steps, byte-compare of day, turn, player records, unit records, map size, codes, grid | identical; EU unit table 0x082FD5EC, size 0x6C (see Europe section) |

Bugs found and fixed in 0.3.7 (all in `main.lua`):
1. Income was `properties x 1000`: wrong whenever the funds rule isn't 1000 (showed 11000 where the game says 27500). Now the record's income (+8).
2. Funds read only Orange's record (`0x0201AB9C`): wrong on Blue's turn. Now the record of the army whose turn it is.
3. Day-1 battles have no units yet: the pack showed the waiting screen. A slot now counts when it has units or properties.
4. Move cost of Recon on wood showed 4, the game uses 3 (see table): costs now come from the game's rows.
5. Army colour came from the slot number; it is now the army id (+0x1A), so a Campaign mission (slot 1 = army 2 with CO Olaf in mission 1) and Vs agree.
Properties on the map minimap rows are counted from the record (+0x10) instead of scanning the map. Offline check with run.lua on day-1 (no units), day-2, Blue's turn, Campaign (US) and an EU battle dump: no errors, funds 27500 on Blue's turn at rule 2500.
Still unverified: the power meter and CO name; fog-of-war maps (fog was off in every test).
