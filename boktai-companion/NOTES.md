# Boktai: The Sun Is in Your Hand — companion pack notes

v0.1.0 built 2026-12-21, NOT device-tested, not released (nothing committed). US ROM `U3IE` (BOKTAI), EU ROM `U3IP`. Save in `ROMs/` is a US *sample* save (Django, 1:54, Byroad of the Beasts).
Harness steps: `art/harness/base.steps` boots to the field (US + sample save); `art/harness/p.sh ROM SAVE|- OUT steps...` wraps play.py.
Reference shots of the game's menus: `art/ref/` (pause, item, weapon + sub tabs, map, hud, file select).

## Game menu structure (what the pack copies)

- START = pause (SAVE / SLEEP / OPTIONS / CANCEL), yellow box on the field.
- SELECT = menu `L [ITEM] R` -> `L [WEAPON] R` -> `L [MAP] R`. Cream background (dither), salmon panels, maroon text, yellow selected row with a red rim.
- ITEM: left column = item icon box, description box, clock `HH:MM`, Life bar, solar/energy gauge. Right = list of 8 rows (icon + name + count).
- WEAPON: tab wheel LENS / FRAME / BATTERY / GRENADE (up/down/left/right), list with `E` mark on the equipped one, gun picture, description.
- MAP: dungeon map, footer = area name.

## RAM (US, `U3IE`), EWRAM. The block at 0x0203D800..0x0203E000 is the *live* game state (0x0203E000.. is a save-buffer copy; writing it does nothing)

| Address | Type | Meaning | How verified |
|---|---|---|---|
| 0x0203D828 | ascii | player name `Django` (0-terminated) | seen in dump |
| 0x0203D840 | u16 | Life now | wrote 0x100 -> bar empty, 0x9C4 -> half |
| 0x0203D8FA | u16 | Life max (bar length scales with it) | wrote 0x9C4/0x2710 -> bar shorter/longer |
| 0x0203D848 | u32 | gun energy (zeroing it -> OVERHEAT); 1 500 000 in the sample | zero test; bar did not move on other values (display scale unknown) |
| 0x0203D88C | u8 | equipped lens id (0 SOL I .. 23 STAR III) | equipped FROST I: 8 -> 9 |
| 0x0203D88E | u8 | equipped frame id (0 FIGHTER, 1 KNIGHT .. 23 BEATMANIA) | equipped BEATMANIA: 1 -> 23 |
| 0x0203D890 | u8 | equipped grenade (0 none, 1 BOMB) | equipped BOMB |
| 0x0203D892 | u8 | equipped battery (0 SINGLE, 1 DOUBLE ..) | list showed DOUBLE with E, value 1 |
| 0x0203DCC4 | u32 | lens owned mask (24 bits) | sample = 0xFFFFFF, all 24 listed |
| 0x0203DCC8 | u32 | frame owned mask | sample 0x800003 = FIGHTER, KNIGHT, BEATMANIA; wrote 0x800007 -> CRUSADER appeared |
| 0x0203DCD0 | u32 | battery owned mask | wrote 7 -> TRIPLE appeared |
| 0x0203D802.. | u16[] | grenade counts (BOMB remaining = 0x0203D80A, sample 4) | wrote 7 -> "Remaining: 7" |
| 0x0203DC18 | u16 | number of owned item rows N (12 in the sample) | wrote ids list |
| 0x0203DC1A | u16[N] | item ids in list order (sorted by id) | wrote ids 0..41, menu showed each name |
| 0x0203DC6E | u16[N] | count for row i (same index) | filled with hex values, counts followed |
| 0x0203F000 | u16 x3 | RTC clock hour, minute, second; 0x0203F00C year u16, 0x0203F00E month, 0x0203F010 day | compared with menu clock |

`wr:` in play.py takes HEX; counts shown in the menu are decimal (write 12 -> shows 18).

## Item ids (menu order = id order), names from the ROM `Got [NAME]` messages
0 GREEN APPLE .. 29 DARK CARD from message index 58+id (ROM 0xE215AC..); 30 SILVER COIN; 31-34 KEYs (circle, triangle, square, cross icon glyph); 35 SOL EMBLEM, 36 LUNA, 37 FLAME, 38 FROST, 39 CLOUD, 40 EARTH, 41 DARK EMBLEM. Ids above 41 show garbage.
Item description for id n = n-th NUL-terminated string starting at ROM 0xE1BE1B (US). Lens id n description = string 50+n, frame id n = 74+n.

## Fonts / graphics
- Menu uppercase font is in ROM at 0xD58xxx: 8x16 glyphs, top halves 32 B per tile, bottom half 0x200 further, 16 glyphs per 0x400 row: `ABCDEFGHIJKLMNO` / `PQRSTUVWXYZ[]&?`. Description font (lowercase) is rendered from another (compressed) sheet, not found yet.
- Weapon tab labels (BATTERY / GRENADE / FRAME / LENS) and the HUD digits are pre-drawn tiles in ROM near 0xDC2E1C.

## Open
- solar gauge.

## What v0.1.0 contains

- Pages: ITEM (list of 10 rows, big icon, description, the equipped lens + frame), WEAPON (LENS / FRAME / BATTERY / GRENADE wheel, 5 rows), MAP (the game's own map, see "Map" below) and OPTIONS. GAME CHANGES (reserved `writePermission`) lives on the OPTIONS page, not in the nav. 248 x 216 grid, 1 ap = 1 game pixel.
- Pictures of the game are read from the player's ROM at runtime ("ROM art" below); the PNGs in `assets/ui` are flat shapes drawn by `art/ui.py` (windows, plates, tabs). Menu lettering is `art/gameglyphs.py`, drawn by hand to look like the game's (not copied out of the ROM), built into `BokMenu.ttf`.
- Names + descriptions are read from the player's ROM at start (`ROMTEXT` in main.lua, US + EU English). Item descs = index id; lens = 50+id; frame = 74+id (verified: BEATMANIA = "Charms enemy with music"); grenade = 100+id; battery = 108+id.
- EU (U3IP): EWRAM addresses and the IWRAM scene byte 0x03002A9E are the same as US (checked on a new game; equip writes verified on EU too: wrote lens 9 / frame 17 / battery 1 + owned masks, the game's WEAPON menu showed FROST I with the E tag); only the ROM text blocks moved (five languages in the ROM: English item descs at 0xE00E63 idx 0-49, the rest at 0xE0286A idx 50+; "Got [..]" names per group, see ROMTEXT). EU item descs end with a flavour word ("Sour!"), the US ROM hides it in `<UVMOJI>`. Not checked what the EU game shows there.
- Equip: tapping the selected weapon row (or a row twice) writes u16 to 0x0203D88C / 88E / 890 / 892. Verified in the real game by writing the same values: LENS FROST I, FRAME BEATMANIA, GRENADE BOMB, BATTERY SINGLE -> the game's list moves its E tag and the gun picture changes (art/harness/equip-check.steps). The tap path ran in run.lua: `--act 'pickItem(1) or update({})' --act 'setCat("lens")' --act 'pickWeapon(3)' (twice)` records `wr:0203D88C=2:2` (frame: `wr:0203D88E=0:2`). Acts run without update(), so call update first. Write permission is the app's.

## Ready gate / new game

`SCENE = 0x03002A9E` (IWRAM u8): 0 at boot / title, 6 (US) or 4 (EU) on file / name / difficulty screens and the black intro text, 255 once a map is up (new game: from the first map with dialogue on; with the sample save: the field and the SELECT menu). `update()` waits for 255 once, then stays live until the byte is 0 (the title) again, because the game's own MAP tab drops it to 6 (found 2026-12-24); it then checks life <= max (100..60000). `0x03002A96` was tried first and rejected: on EU it drops to 3 during the intro dialogue while 9E stays 255. At the title, boot values equal a new game's (life 5000, 3 items, default name "Django"), so the scene byte is the only gate.
Checked (dumps, run.lua, no save, `art/harness/newgame.steps`): US title / setup / intro text -> waiting; first map, field, SELECT menu -> ready. EU: title, name, difficulty -> waiting; every map frame of the intro (dialogue + field) -> ready. Not checked: battles, other areas, going back to the title.

## Open / not done

- Energy bar: 1 500 000 = full is the sample's value only (0x0203D848); the grey cells and other batteries' capacity are unresolved. The bar may be wrong with other batteries.
- Solar gauge, play time, difficulty not found. The clock is the RTC copy (host clock in the harness).
- Grenade ownership: BOMB row shows when bit 0 of 0x0203DCCC is set or its count > 0; other grenade ids and their count addresses unknown.
- Keys are named CIRCLE / TRIANGLE / SQUARE / HEART KEY instead of the game's symbols. Count hidden for cards, keys, emblems (as in the sample screen).
- Item writes (use / add) not offered. Description wrapping differs from the game (line breaks become spaces).
- Live alert: `Found <name>!` banner when an item or weapon part appears (more than 3 new at once = save load, ignored). Tested by writing an item id in run.lua; not seen in the real game. No other alerts (level-up, low life, ...).
- Not device-tested. Preview only (`skills/preview-pack.sh`, no warnings) and `run.lua` on US sample-save, US new-game and EU new-game dumps.
- Item list default selection is the first row; the game's cursor starts at the last row.

## Layout and nav (2026-12-22, mockup "B")
The first layout read as stretched: rows of the 5 x 7 face doubled but not its columns, a big nav over an empty band, gun and wheel images scaled by a non-whole factor, and two different `WHEEL` tables. Now:

- `art/geometry.py` holds every position that `ui.py` and `layout.py` share (columns 4..105 and 108..243, content to row 188, the wheel, the nav). Every image is drawn at its box size.
- Nav: "solar tabs", icon beside a four-cell gauge, 70 x 18 plates and an 18 x 18 gear, tapped over 26 rows. The open page fills orange with a yellow gauge.
- Messages show in a banner over the three tabs, leaving the gear visible (`hasMsg`); taps pass through it.
- ITEM's lower left window lists the equipped lens and frame; a tap opens that WEAPON tab.
- Text `y` is 5 rows above the capitals' top (the font's line box).
- Checked: app-engine renders of the four pages, a long-text ITEM state and a long-text WEAPON state, no warnings; `run.lua` on the US sample-save dump (same equip write, ~7k instructions a tick); every ROM description and name of both regions has glyphs and fits its window. Not checked: device, taps on screen, EU on screen.

## Map (2026-12-24)

Rebuilt from the ROM like the game does, 248 x 176 game px around the player (`drawMap` in main.lua, `gfx.tilemap` from byte strings, rebuilt only when area / floor / room / flags change; first build ~150k instructions, then ~8k a tick).

| US | EU | What |
|---|---|---|
| 0x085B5A50 | 0x08574108 | 256 4bpp tiles |
| 0x085B7A50 | 0x08576108 | metatiles, 4 u16 (TL TR BL BR) |
| 0x085B554C | 0x08573C04 | map file: +0x18 size entries of 12 bytes {u16 w, u16 h (metatiles), u32 attr offset, u32 grid offset}; offsets from the file start. Grid = chunks of 16 x 16 u16, row by row. Entries 0..3 = the four road maps, 4.. = dungeon floors |
| 0x0858664E | 0x08564CD2 | u16[34] first map page per dungeon area (0..32) |
| 0x08587250 | 0x085658D4 | 8 bytes per page: s16 floor (-1 = B1), u8 rooms, u8 size entry, u32 room list. A room = rects (x, y, w, h in metatiles) ended by a byte >= 128 |
| 0x08586554 | 0x08564BD8 | u16 x, y (map px) of road area 33..65 |
| 0x085865D8 / 0x08586644 | 0x08564C5C / 0x08564CC8 | road places {x, y in tiles, kind} and their range per road map |
| 0x08970154 (+0x20 = 0x08971E8C bank 15) | 0x08937AE0 / 0x08939818 | palette bank 14 (dungeons), bank 15 (roads) |

- Area < 33 = dungeon: page = first[area] + floor (u32 0x0203DAE0); room Django is in u32 0x0203DAE4; rooms entered u32 0x0203D92C + page*4 (one bit per room). Unentered rooms are filled with the first cell of size entry 4. Player = centre of the room's bounding box.
- Area 33..65 = road: map 0 for areas <= 38, 1 <= 53, 2 <= 60, else 3. Marked places: u32 0x0203D928, place i = bit i+6; drawn as 2x2 tiles (base+8, +9, +0x18, +0x19, base 6 if kind else 2, bank 15) at (x-1, y-1). Palette bank 13 = blank cells outside the drawing; the camera clamps to the drawn part.
- Floor labels checked in the game: B1, 1F, 20F, 21F, 50F, 99F (s16 -1 = B1, n = nF).
- Checked against the game's MAP screen: US road map 1 (sample save), Fire Tower 1F, Bloodrust Mansion 1F; EU new game, ROAD OF ENCOUNTER (road map 0). Dungeon states were forced by writing area / floor / rooms (write after the SELECT dialogue, then reopen the menu). Road maps 2 and 3 compared with their landmarks (below). EU dungeon rendered with a US RAM dump only.
- Story landmarks on the road maps (added 2026-12-24) are sprites placed by code (0x08043260..0x080439E8), flags forced by writing RAM, not reached by playing. Compared with the game on US: A and B of road maps 0 and 1, the tree (stages 0, 2, 3), maps 2 and 3 lit and dark, the "?" of maps 0 and 1 (two of map 1's three). Not compared: map 2's "?". Run in the app's real script.c on the Mac: no errors, first tick about 170k.
  - Flags u16 0x0203DAF0. Road map 0: place A (bit 6), B (bit 7). Map 1: A (bit 8), B (bit 9), the tree (stage s16 0x0203D8AC 0..3). Map 2: only with bit 4: A (bit 10) + the shadow under it. Map 3: only with bit 5: A (bit 11) + shadow. Flag bit set = coloured, clear = dark.
  - "?" road ends (16 x 16) until the flag is set: map 0 bit 1 at (272,128); map 1 bit 2 at (312,24) (344,56) (440,152); map 2 bit 3 at (240,32).
  - Frames {u16 size, x, y (map px, top left), attr (tile | palette << 12)}: US 0x08DE3598, EU 0x08DBDB18 (offsets in SPRITES / PLACES). Sheet 16 tiles wide: US 0x08DE3678, EU 0x08DBDBF8. Palettes US 0x08E0D484, EU 0x08DE2938. "?" tile: US 106, EU 224.
  - EU: data compared byte for byte with US; one EU game screen (new game) compared; the EU "?" only rendered from the ROM. Animated frames (the young tree) show their first frame.
- Also not done: the game's scroll (arrows / d-pad), floor switching, its second marker (state +0x2E8 / +0x2EC), the special cases of road places 12 and 18. The player marker shows one of the game's frames (facing up).

## ROM art (2026-12-24)
Gun, item picture, list glyph and map marker are composed with `gfx.sprite` from the player's ROM (`ART`, `GUN_*`, `ITEM_ART` in main.lua: offsets and positions only, no pixels).
- How found: the game's OAM / VRAM / palette on ITEM, WEAPON and MAP for every lens (24), frame (24), grenade, batteries and all 42 items, matched back to the ROM. The menu loads the gun only when it opens (write the ids, then open it).
- Gun = frame parts, grenade parts, lens parts, grip (earlier drawn on top); battery 0 = one grip palette, any other = the second. Sheets are 16 tiles wide.
- EU: fixed shifts per block (see `ART`); the STAR lens antenna sits in a block with its own shift (`gunHi`).
- Checked in the app's real script.c (US) against the game: 55 gun combinations, 42 item pictures and the marker, 0 differing pixels; EU output identical to US using the US RAM dump. The list glyph was only checked by eye. Not on a device.
