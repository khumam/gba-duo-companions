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

CO ids (checked: Andy 1, Max 2, Sami 4, Flak 11): name = ROM CO name text [id + 1] (US 0x08613294 + 4 x id). The rest of the
order (Nell 0, Olaf 3, Grit 5, Kanbei 6, Sonja 7, Eagle 8, Drake 9, Sturm 10, Lash 12, Adder 13, Hawke 14, Hachi 15, Colin 16,
Jess 17, Sensei 18) follows that text table but is **not verified** in game. Power: Andy took 60 + 40 HP of tank damage: meter
5600 -> 8400, Max (dealt it) 2800 -> 4200. Stars per CO and 9000 per star are from the game's known values, **not verified**
(the meter never filled a star in the harness); the game adds 20% per power use, the pack doesn't.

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
