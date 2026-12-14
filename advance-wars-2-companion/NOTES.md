# Advance Wars 2: Black Hole Rising companion 0.1.0 (2026-11-27)

USA (AW2E, CRC32 5AD0E571) and Europe (AW2P, CRC32 5A09AAE6). Not device-tested: everything was checked in the headless harness
(Versus mode battles, both ROMs) and rendered with the real engine (`overview/advance-wars-2-companion-overview.png`).

## Design
Built like the game's own screens (`art/ref/`, harness captures of the US ROM): the cyan world-map backdrop of the CO / Rules
screens, windows framed in the turn army's colour (black line, thick army band, white line, pale pink paper, cell bands, header
band like Status), the map menu (CO / Intel / Unit / Terrain / Map with the yellow arrow cursor) as the nav, the HUD's "G." funds
plate. Pages: CO (each army's CO on the game's lime name plate + power meter, small stars = CO Power, big = Super), INTEL (the
Status table + deployment tug bars), UNIT (Build list + unit panel with damage bars), TERRAIN (tiles, defence, move cost per
mover), MAP (live terrain from the ROM, properties, units, the top screen's box, pinch / - + zoom).

Sources: `art/art.py` (images), `art/layout.py` (layout.json), `art/style.src.css` (`python3 ../skill/tools/packkit/css.py .`,
then `readability.py .`). Manifest stays formatVersion 3 with a gameCode list so it loads on app 1.0.3; the script picks ROM
tables by the header code (`ROMS` in main.lua). `probe()` (newer apps) checks 3 x 8 ROM bytes per region.

## Art
- Unit icons: the game's Build list (ground units, `art/ref/build-*.png`); air / sea icons from the AW1 pack (same sprites) snapped
  to AW2's Orange Star palette. All recoloured per army with the ROM's unit palettes (US 0x0810E6E0: OS, BM, GE, YC, Black Hole,
  32 bytes apart).
- Terrain tiles: ROM metatiles (US 0x080BFBC4) over a VRAM capture (`art/ref/field.*`); city / HQ / base cut from the Crater Isle
  screenshot; airport and port are the AW1 pack's stand-ins (no Versus map with them was captured).
- Menu icons + arrow cut from the map menu / Intel sub-menu. Army crates, coin, unit-count glyph, map tab from the AW1 pack; the
  Black Hole crate is the orange one recoloured. Stars drawn in code.

## RAM (same in both regions)
| What | Where |
|---|---|
| Day | `0x03004080` u32 |
| Turn | `0x03004084`: 0x20 << player slot (0x20 OS, 0x40 BM seen) |
| Units | `0x02022690` + 0x300 x slot, 64 records of 12 bytes: id, -, x, y (0-based), hp & 0x7F (bit 7 = moved), -, fuel |
| Player record | `0x020232C0` + 0x3C x slot: +0 funds, +4 spent(?), +8 income, +0x11 properties, +0x1A army (1 OS .. 5 BH), +0x1B team, +0x1D CO id, +0x20 u16 power meter |
| Map name | `0x0202266A` ASCII |
| Map size | `0x0201E450` u16 width, `0x0201E452` u16 height (checked on 5 maps incl. Ball Islands 42 x 15) |
| Metatile grid | `0x0201EE72` u16 per cell, stride = width |
| Terrain codes | `0x0201F882` u8 per cell: kind (6 city, 8 HQ, 10 airport, 11 port, 14 base) | owner << 5 |

CO ids: name = ROM CO name text (US pointer table 0x08613294 + 4 x id, same order as the text). See "Verification 2026-12-12" for what
is proved. Power: Andy took 60 + 40 HP of tank damage: meter 5600 -> 8400, Max (dealt it) 2800 -> 4200; the game adds 20% per power
use, the pack doesn't.

## ROM (US / EU = US + 0x82698 except the metatiles)
| What | US | EU |
|---|---|---|
| Unit types, 0x58 bytes by id: move, ammo, vision, -, min / max range, fuel, ..., cost/10 at +0x0C, move cost by terrain at +0x40 | 0x085C3CF4 | 0x0864638C |
| Damage main gun, 24 x 24 (row attacker id - 1) | 0x085C458C | 0x08646C24 |
| Damage MG | 0x085C47CC | 0x08646E64 |
| Defence x 10 by terrain id | 0x085C4C18 | 0x086472B0 |
| Metatiles (4 u16 per id) | 0x080BFBC4 | 0x080C0750 |

Checked: Tank vs inf 75 / tank 55 / md 15 / neo 15, Neotank 125 / 105 / 75, Rockets range 3-5, mountain 4 stars, foot 2 on
mountain, air 1, Status screen funds / income / bases equal the pack's numbers (day 8). Terrain id 9 (= Pipe in the pack) blocks
every ground and sea mover and lets air pass; that it is the pipe is inferred.

## Open
- No CO portraits (not found in ROM in the time spent; they are OBJ tiles, LZ77 search found only the BG world map).
- "Lost" column of the game's Status: address unknown; the pack counts living units (the game's Units also counted a destroyed
  tank's record).
- Unit names are English in every language of the EU ROM (kept in main.lua).
- Never device-tested; no save from the player (all data from fresh Versus battles).

## Harness
`art/harness/us-versus.steps` (title -> Versus -> Bean Island, fog off, 9500 funds per base) and `eu-versus.steps` (language
select first); `days.steps` builds a tank + md tank and ends 3 days (AI builds ~28 units by day 8); `end-day.steps` ends one more.
`metasheet.py` draws every metatile, `preview_map.py` puts a dump's map into a preview data file.

## Verification 2026-12-12 (values vs memory, US + EU, headless harness)
Version 0.1.5. Two code fixes (power meter read as u32, move costs from the game's rows); every other value it reads checked out, except the CO ids 10 and 12-18, which stay unproved.

| Value | Address | How proved | Result |
|---|---|---|---|
| Funds, income, properties, army | player record `0x020232C0` + 0x3C x slot (+0, +8, +0x11, +0x1A) | funds 104500 = the HUD's "G. 104500"; 11 properties = 6 cities + HQ + 4 bases counted from the map codes; income 104500 = 11 x 9500 (the rule set on the Rules screen); day 1 -> 2 -> 3 funds 104500 -> 209000 -> 313500 | OK |
| Day / turn | `0x03004080` / `0x03004084` | day 1, turn 0x20; day counts up after End; Blue is the CP so its turn is not observable | OK |
| Map | name `0x0202266A`, size `0x0201E450` (16 x 15 Bean Island), codes `0x0201F882` | codes drawn as text match the map picture (HQ on the left / right, 4 bases each, 6 cities each, 99 sea) | OK |
| Unit stats | ROM `0x085C3CF4` + 0x58 x id | all 19 unit types: move, ammo, vision, range, fuel, cost against the Build list panel and the known AW2 values (Neotank 22000, Md Tank 16000, ...) | OK |
| Damage main / MG | `0x085C458C`, `0x085C47CC` | Inf, Tank, Md Tank, Neotank, Mech, Artillery, Rockets, Bomber, Fighter, Missiles, A-Air, Battleship against the known chart | OK |
| Defence stars | `0x085C4C18` | same table as AW1, 3 stars city / base / airport / port, 4 HQ / mountain, 2 wood, 1 plain | OK |
| Move costs | rows of 0x14 bytes right after the defence table (US `0x085C4C2C`, EU `0x086472C4`; row 0 foot, 1 mech, 2 tread, 3 tires, 4 air, 5 sea; index = terrain id) | foot / tread / air / sea match AW2 (mountain 2 foot, 1 mech, blocked treads). Recon on wood: unit record (+0x40) says 4, the rows say 3; the AW1 game test (same table layout) showed 3 | fixed in 0.1.5: read from the rows; AW2 itself not tested in game for this cell |
| Power meter | player record +0x20, **u32** (a u16 read wrapped at 65535: Sami's Super 72000 and Eagle's 81000 only worked as u32; the pack read u16 before 0.1.5) | wrote n x 9000, opened the field menu, looked for "Power" / "Super": Andy exactly 27000 (not 26999) and 54000 | OK: **9000 per star** |
| CO ids and stars | player record +0x1D | wrote the id, opened the CO screen (name) and swept the meter (stars) | see below |
| EU (AW2P) | same RAM | same Versus steps: ready, funds, income, props, Tank panel and damage row identical to US; ROM tables compared byte by byte: damage, MG, defence, metatiles equal; unit table equal except bytes +20..21 (not read) | OK |

CO ids by the game's own CO screen (ids 13 and above: the CO screen falls back to Nell with a garbled portrait or hangs the emulator, so they are
not reachable by writing the id):
| id | CO screen | COP / SCOP stars measured (field menu "Power" / "Super") | pack table |
|---|---|---|---|
| 0 | Nell | 3 / 6 | 3 / 6 OK |
| 1 | Andy | 3 / 6 | OK |
| 2 | Max | 3 / 6 | OK |
| 3 | Olaf | 3 / 7 | OK |
| 4 | Sami | 3 / 8 (meter written as u32) | OK |
| 5 | Grit | 3 / 6 | OK |
| 6 | Kanbei | 4 / 7 | OK |
| 7 | Sonja | 3 / 5 | OK |
| 8 | Eagle | 3 / 9 (u32) | OK |
| 9 | Drake | 4 / 7 | OK |
| 10 | **Colin** on the CO screen (pack: Sturm 6 / 10) | **never shows Power**, even at 99000 (u32) | unresolved: name and stars unproved |
| 11 | Flak (also its portrait on the Teams screen) | 3 / 6 | OK |
| 12 | **Sensei** on the CO screen (pack: Lash 4 / 7) | 4 / 7 | the stars agree with the ROM name table (Lash 4 / 7), not with Sensei; the CO screen shows another name / portrait for 10 and 12, cause unknown: keep the table |
| 13-18 | not reachable | - | Adder, Hawke, Hachi, Colin, Jess, Sensei in the pack: **unverified** (the ROM name table has Colin at 16 and Sensei at 18; the CO screen shows them at 10 and 12, cause unknown) |
In Versus only Andy, Flak, Sami and Max are selectable on a fresh game (the cycle on the Teams screen), so real battles in the harness only
ever used those ids. To settle 10 and 12-18, load a save with the other COs or play the Campaign.
