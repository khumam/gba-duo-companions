# Mega Man Battle Network 4 companion: Red Sun and Blue Moon (0.1.0, 2026-12-07)

Red Sun USA `B4WE` / Europe `B4WP`, Blue Moon USA `B4BE` / Europe `B4BP`. Not released, not device-tested.

## Build

    /usr/bin/python3 art/ui.py && /usr/bin/python3 art/layout.py
    /usr/bin/python3 ../skill/tools/packkit/css.py . && /usr/bin/python3 ../skill/tools/packkit/readability.py .
    art/harness/preview.sh ROM DUMP OUTDIR      # one render per page (merged data lights every tab)

`assets/_preview` and `preview-data.json` stay out of a release zip.

## RAM (same on all four ROMs)

Toolkit `0x02009E70`, pointers at +0x40 on. Save data moves, so always go through the pointers.

| Pointer | Holds |
|---|---|
| +0x40 | stats: +2 equipped folder (0-2), +4 area, +5 sub-area, +0x18 RegMem base, +0x1D / +0x1E REG position of Fldr1 / Fldr2, +0x20 HP, +0x22 max HP, +0x74 zenny, +0x78 BugFrag |
| +0x48 | +0x2D8 library seen bits, MSB first by chip id |
| +0x4C | 3 folders x 30 u16 (id \| code << 9), 0x3C apart |
| +0x50 | 12 bytes per chip id, **320 records only**; +0..3 = copies owned per code slot, **including copies in folders** |
| +0x54 | item counts by id (starts right after the chip table) |
| +0x5C | NaviCust 5 x 5 grid (record + 1) |
| +0x60 | 25 x 8 byte part records, +0 = program id * 4 + variant |
| +0x78 | navi stats: +5/6/7 buster levels (0-based), +0x0A charge kind, +0x11 RegMem add, +0x13 Mega, +0x14 Giga |

- The game's Pack list = owned minus the copies in all three folders (Atk+10 *: owned 7, two in each folder, shows 1).
- `u8[u32[0x02009E70]]`: 4 field / PET first screen, 0x1C PET sub-screen, 8 battle.
- Mail ids `0x02006EC0` (0x80 ends). Delete times: yours u16 `0x02007230 + 2k`, the version column (RS / BM RECORD)
  `0x02001610 + 2k`. These three stay put while the toolkit pointers move (u32 `0x02001550` is the shift).
- Items: SubChips 176-181, HPMemory 160, RegUP 162-164, SubMemry 165 (the game shows count - 4).
- Folder storage keeps the REG chip at entry 0; the screen order puts it back at its REG position. The game rotates
  RAM only while the folder screen is open.
- zenny and BugFrag are read only (the game checks them).

## ROM: Red Sun (USA [Europe])

| What | Address |
|---|---|
| Chip table, 44 B | `0x080197EC` [`0x080197E4`]: +0 codes x4, +5 rarity, +6 MB, +8 class, +9 flags (bit 2 = attack), +26 attack, +28 library no, +32 icon, +36 picture 56x48, +40 palette |
| Icon palette | `0x086FA36C` [`0x086FA34C`] (the +0x20 one is the greyed copy) |
| Chip names (256 + 133) | `0x087481D8`, `0x08748C14` [`0x087481B8`, `0x08748BF4`] |
| Chip descriptions | `0x0874CBE0`, `0x0874F03C` [`0x0874CBC0`, `0x0874F01C`] |
| Item names | `0x087571A0` [`0x08757180`] |
| SubChip descriptions | `0x086DEFFC` (index id - 136) |
| Key item display order, 150 B | `0x08032CDC` [`0x08032CE4`] |
| Key item descriptions (LZ77) | `0x086E601C` [`0x086E5FFC`] |
| Mail headers / bodies (LZ77) | `0x086E42B8` / `0x086E4570` [`0x086E4298` / `0x086E4550`] |
| NaviCust names / descriptions | `0x086E7FC8` / `0x086E81A4` [`0x086E7FA8` / `0x086E8184`] |
| NaviCust colour | `0x0804563F` [`0x08045647`] + 16 * record byte |
| Place names, index tables | `0x086E8770`, `0x0802DEF4` / `0x0802DF00` [`0x086E8750`, `0x0802DEFC` / `0x0802DF08`] |
| Enemy names | `0x0874A780` [`0x0874A760`] |
| Charge kind / text | `0x0803433C` / `0x08034358` [`0x08034344` / `0x08034360`] |
| Delete time tiers, navi attack | `0x080194F0`, `0x08018B48` [`0x080194E8`, `0x08018B40`] |

## ROM: Blue Moon (USA [Europe])

| What | Address |
|---|---|
| Chip table | `0x080197EC` [`0x080197E4`] |
| Icon palette | `0x086F9EC0` [`0x086F9EA0`] |
| Chip names | `0x08747CCC`, `0x08748708` [`0x08747CAC`, `0x087486E8`] |
| Chip descriptions | `0x0874C670`, `0x0874EACC` [`0x0874C650`, `0x0874EAAC`] |
| Item names | `0x08756C30` [`0x08756C10`] |
| SubChip descriptions | `0x086DEAF0` |
| Key item order / descriptions | `0x08032CE0` [`0x08032CE8`] / `0x086E5B10` [`0x086E5AF0`] |
| Mail headers / bodies | `0x086E3DAC` / `0x086E4064` [`0x086E3D8C` / `0x086E4044`] |
| NaviCust names / descriptions / colour | `0x086E7ABC` / `0x086E7C98` / `0x08045647` [`0x086E7A9C` / `0x086E7C78` / `0x0804564F`] |
| Place names, index tables | `0x086E8264`, `0x0802DEF8` / `0x0802DF04` [`0x086E8244`, `0x0802DF00` / `0x0802DF0C`] |
| Enemy names | `0x0874A274` [`0x0874A254`] |
| Charge kind / text | `0x08034340` / `0x0803435C` [`0x08034348` / `0x08034364`] |
| Delete time tiers, navi attack | `0x080194F0`, `0x08018B48` [`0x080194E8`, `0x08018B40`] |

## What differs between the versions

- Library: both ROMs number the same chips. Red Sun Mega = 201-236 + 255-278, Giga 281-285, Secret 151-200 + 237-254
  + 279-280. Blue Moon Mega = 201-218 + 237-278, Giga 286-290, Secret 151-200 + 219-236 + 279-280.
- Look: main.lua returns `bm`; the root gets class `bm` (purple tokens, `grid-bm.png`), `emblem-bm.png`, the title
  and the "BM RECORD" header. Layout is the same.

## Writes (GAME CHANGES, only on the field / PET first screen)

Each was applied with the pack's own action output and read on the game's screen (USA):

| Action | Seen in game |
|---|---|
| `useSub(177)` FullEnrg | HP 859/859, count 7 -> 6 |
| `equipFolder(2)` | Fldr2 shows EQUIPPED |
| `setReg(1, 6)` | Sword gets the REG frame, order unchanged |

Offline only: moving REG back keeps the order; a chip over RegMem and an unowned SubChip write nothing.
`useSub(176)` MiniEnrg was never used in game (none owned).

The same three actions on Blue Moon USA: FullEnrg from HP 100 gave 859/859 and 7 -> 6, Fldr2 showed EQUIPPED,
Sword got the REG frame.

## Checks

- Save: the .sav named "Red Sun (USA)" is a Blue Moon save and loads on Blue Moon as is; for Red Sun a scratch copy was
  converted with `gbaduo/.idea/plans/2026-12-07-bn-mockups/bn4_bluemoon_to_redsun.py`. The .sav named "Blue Moon
  (USA)" did not load on Blue Moon (title offers NEW GAME only). Blue Moon ROMs are zipped in `ROMs/`.
- Blue Moon (USA) against the game's screens: Library tabs 150/150, 60/60, 5/5, 3 with their first rows; Pack in ID
  order (first 21 rows and the 7 GigaChips); Delete Time all rows, and each column proven by writing different
  times; NaviCust grid colours; folder lists.
- Blue Moon Europe: booted with the save and as a new game; every page's data equals the USA run.
- Blue Moon new game, no save, USA and Europe: waiting on the title and NEW GAME, ready from the first intro screen.
- Red Sun after the Blue Moon work: update() output of every page (USA, Europe) equal to before, apart from the new
  `bm` / `title` / `recHead` / `emblem` keys and the icon palette fix.
- Pack page: 28 rows read off the game's Pack screen match (its saved order and ABCDE), and the first 7 rows of
  its ID sort match the pack's ID order (library number). The other five sorts were not compared.
- Delete Time: all five rows (both times and attack) match the game's screen. Times are seconds:hundredths.
- New game, no save (`art/harness/newgame.steps`): waiting on the title and NEW GAME, ready from the first intro
  screen (HP 100/100), Pack empty, no mail, no records.
- Red Sun Europe: same RAM dump gives the same text on every page; chip graphics bytes are identical. Not booted.
- Ticks: worst first tick about 370k instructions (mail), later ticks under 150k (Pack).

## Left out / open

- Blue Moon is not device-tested. Blue Moon Europe was compared on data only, not against its own game screens.
- Delete Time navi names are checked only for the five navis this save has; the other name indices are unverified.
- Pack sorts other than ID were not compared on Blue Moon.
- Map page: added 2026-12-12, needs app 1.0.7 (`gfx.tilemap` `bpp = 8`); see "Map" below. On an older app the page says to update.
- Comm. and Save menus.
- No character art; an original emblem fills those slots.
- NaviCust bug state is not mapped (the page explains the command line instead).
- SP / DS chips with attack 1000 or more show no number. No element icons.
- Xfolder has no REG; SET REG allows standard chips with MB <= RegMem only (stricter than the game may be).
- Pack list shows 150 rows; sort to reach the rest.

## Map (2026-12-12, needs app 1.0.7)

Same field engine as Battle Network 1-3, but the area is two 256-colour backgrounds.

| Address | What |
|---|---|
| `0x0200D8E0` | map struct (same on Red Sun and Blue Moon, USA and Europe; found by reading the literal in the area-loader routine, RS US `0x08026144`, then checked in all four ROMs): u8 width, u8 height (tiles), +4 / +6 s16 camera tile relative to the area's middle, +0xC pointer to the tilemap block |
| block `0x02014000` | header +0 is a total size (not a layer), +4 = `0xC` -> tilemap 1, +8 = `0xC + w*h*2` -> tilemap 2: only two u16 tilemaps, width x height each |
| BG1 / BG2 control | `1d83` / `3e82` (priority 3 / 2), bit 7 set = 256 colours, char base 0: tiles at VRAM `0x06000000`, 64 bytes each, BG palette RAM; the pack reads bpp and char base from the registers each tick |
| BG3 | the net's / room's backdrop, a separate layer (cyber `3f0b` 4bpp, real world `3f8d` 8bpp, off in the real world): left out, the backdrop colour (palette entry 0) fills the rest |
| IWRAM `0x03000800` | BG1's 32 x 32 buffer: a window onto tilemap 1 (its origin is offset, not map % 32) |

- Seen: BlackEarth2 (cyber, 160 x 114, camera -26 / 27 then moving) and the NAXA observatory (real world, new game, 84 x 64, camera -13 / -6), on Red Sun US, Blue Moon US (save), Blue Moon EU and Red Sun EU (new game; same picture).
- Field gate: scene byte 4, BG1 and BG2 both 256-colour, and a 16-byte piece of BG1's IWRAM buffer (with 3 or more distinct tiles) found at an even offset in tilemap 1. The PET's sub-screens and battles fail it, the page keeps the last map with a "PET open" tag.
- Marker = camera middle ((camX + w/2) x 8, (camY + h/2) x 8). Against the screenshot the true screen centre is within about 8 px (cyber) / 4-6 px (real world) of it, invisible at map scale.
- Drawn with `gfx.tilemap{ layers = {...bpp = 8}, scale = n }`, scale = smallest that fits 512 px. Old apps ignore `bpp` and would draw garbage, so the pack asks once `pcall(gfx.tilemap, {bpp = 7 ...})`: the new app throws ("bpp must be 4 or 8"), the old one answers; then the page shows "Update GBA Duo (1.0.7 or newer)" (checked with the app's script.c from before the change: probe answers, no picture, `mapFailed`). `minAppVersion` is NOT raised (an old app would refuse the whole pack).
- Cost: ~58k instructions on the cyber page (160 x 114), ~19k real world.
- More page: MAP tile with the picture next to NAVI CUST; DELETE TIME and the wallet moved to a row below.
- Not done: cyberworld areas other than BlackEarth2, BG2 content check (its buffer was empty there), device test.

## Nav (2026-12-22)
The tab bar is now the PET's icon rail (user's choice, N1 mockup, replacing the BN1-style word bar): a strip in `--edge` (red or purple per variant) with one light plate per page (icons `assets/ui/tab-*.png`, 16 x 16 drawn in `art/ui.py`, shown at 32 px) and the gear at the right; the open page's plate turns cream with a blue frame. Icon-only: the page name is the page head. The overview PNG still shows the old word bar (the dumps for Red Sun / Blue Moon and the VRAM for the map were not at hand); rebuild it with `art/harness/preview.sh`.
