# Mega Man Battle Network 6 pack: work notes

ROM: Cybeast Gregar (Europe), `BR5P`, rev 0. The only save we have is a **Falzar** save with a Gregar file name.
For address work only, a scratch copy was re-signed (`save+0x1c76 = 'G'`, checksum = sum + 0x72). The player's file
is untouched. In that copy the Library shows 0, Key Item and SubChip screens look empty.

Design: mockup approved with **Folder A** (game folder tabs) and the PET rail nav. One change from the mockup: the
MegaMan page's right panel shows the game's own second status page (FOLDER: Reg.Mem, MegaChip, GigaChip), not a
Cross list: no Cross ownership flag is mapped.

## Save block pointers (EWRAM, table at 0x020093B0)

| +off | points to | how checked |
|---|---|---|
| 0x3C | player: +0x5C zenny u32, +0x60 bugfrags u32 | 97120 / 81 match the PET screen |
| 0x48 | folders: 3 x 30 x u16 (id \| code << 9) | Destryer / TnguStrm / SoulFldr contents match |
| 0x4C | Chip Pack: 12 bytes a chip, first 4 = count per code | Cannon A x3, Vulcan3 A x5 match |
| 0x50 | item counts, u8 by item id | HP Memry 45, RegUP, key items decode |
| 0x58 | NaviCust grid, 7 x 7, part number 1.. ; map at rows / cols 1.., size by ExpMemry (item 113): 0 = 4 x 4, 1 = 5 x 4, 2 = 5 x 5; the rest is the ring parts hang into | game screen at 0, 1, 2 with the guard rebuilt |
| 0x5C | NaviCust parts, 8 bytes: +0 id*4+variant, +3 x, +4 y, +5 rot | |
| 0x74 | navi: +0x40 HP u16, +0x42 max u16 | 1500 / 1500 |

Navi struct (+0x74): +0x2D equipped folder, +0x2E..0x30 Regular chip index per folder (FF none), +0x56.. Tag
pair (two indices) per folder (FF FF none), +0x09 RegMem (50 in the save, 4 in a new game: matches both screens), +0x0A custom size (8 / 5), +0x0B MegaChip 5, +0x0C GigaChip 1,
+0x3E base HP, +1..+3 Buster Attack / Speed / Charge (shown value = byte + 1; 5/5/5 and 1/1/1 match the screens).
REG / TAG checked against the marks in FOLDER EDIT.

Delete Time: u16 frames, mine 0x02000260, total 0x020018C0; index 0 Heat, 1 Elec, 2 Slash, 3 Erase, 4 Charge,
5 Spout, 6 Tomahawk, 7 Tengu, 8 Ground, 9 Dust, 10 ProtoMan, 11 Blast, 12 Dive, 13 Circus, 14 Judge, 15 Element,
16 unknown, 17 Colonel. List order 0-4, 11-15, 16, 10, 17, 5-9. AT: ROM 0x08020E54 + 22*index + 2*tier(total);
tiers = u32 BCD table at 0x08010B2C (15/15 rows match).

NaviCust programs: ROM 0x0813B22C + 16*(id*4+variant), +1 plus part (textured), +3 colour: 1 white, 2 yellow, 3 pink, 4 red, 5 blue, 6 green.
Program names 0x0873C98C (u16 offsets, by id).

**Cross-version guard** (why the Falzar save looked empty in Gregar): items read as 0 unless
`P[0x78][id] == 0x020004E0[id] ^ 0x55` (ROM 0x08006E50), library/chip data unless
`P[0x7C][i] == 0x020008A0[i] ^ 0x17` (ROM 0x08006E84). Falzar uses another key. Rebuilding both arrays in the
scratch game's RAM made SubChips, Library (200/200) and Key Items show. A real Gregar game passes by itself.

SubChips: items 128..133 (MiniEnrg, FullEnrg, SneakRun, Untrap, LocEnemy, Unlocker), capacity = item 117
(SubMemry). Item descriptions: LZ77 0x0873BD88 (by item id), SubChips LZ77 0x086CDA7C.
Chip descriptions: 0x086E983C / 0x086EC050 (u16 offsets; skip 7 bytes when it starts E8).
E-Mail: received ids at 0x02006530 (newest first, ends at >= 0x80); sender / subject = entries 2m / 2m+1 of
LZ77 0x086D10D8, body = entry m of LZ77 0x086CE598.

Library (+0x44): three 64-byte bit arrays at +0x3C4, +0x404, +0x444, bit `0x80 >> (id & 7)`. Name shown when set in
any of them, icon only when set in the first. Checked by zeroing them (0/200, all `??`). Std list = class 0 library
numbers 1..200.

Screen state: u8 at *(table+0x00) (0x0200A480): 0x04 field and PET top, 0x28 PET sub-screens, **0x04 in battle
too**. Battle record *(table+0x18) (0x02034880) byte 0: 0 no battle yet, 4 in battle (chip select, action, result),
8 after it. USE and EQUIP need screen == 4 and record ~= 4. Checked over one won battle in PavilonComp4.
NaviCust legend: 4 x u8 colour numbers at 0x02000090.
Icons: chip +32 (16x16, palette 0x0872AED0). Elements: 0x086E1B20 + 128 * e (e 0..10), palette = the folder
screen's BG palette 10 (same bytes as BN5). Faces: table 0x08032594 (BN5 block format), MegaMan = 56.
Program descriptions LZ77 0x0873CC04 (by id, skip 5 when E8). Item descriptions skip 16 (F7) or 5 (E8).
Mail bodies start E8 xx (skip 2).

Element icon palette: LZ77 block at 0x086C79F0, 16 colours at +0x24 of the unpacked data (read live, never copied).

Faces: 40 x 48, sprite tiles in the order 32x32 (0), 32x16 below (16), 8x32 right (24), 8x16 (28): not BN5's order.
Compared with the NAVIGATOR box.

## New game and writes (checked 2026-12-24)

- No save: waiting at the title; ready from the intro on. PET in Lan's Room: LanFldr 30 chips, Reg.Mem 4MB,
  HP 100/100, Buster 1/1/1, SubChip 0/4, 12 chips in the Library, no mail, empty NaviCust, key item PET.
  Steps: `art/harness/newgame.steps`.
- `equipFolder` (navi +0x2D): the EQUIP badge moved on the game's folder screen.
- `useSub`: MiniEnrg +50 (500 -> 550 on the PET screen), count 3/8 -> 2/8 on the SubChip screen.
- In the real world (Central Hall) opening the game's SubChip screen puts HP back to max. In the net (jacked in
  from the green panel: hold up 30, R) HP stays as it was: USE 500 -> 550 shows 550/1500 and MiniEnrg 2/8 there.

## Text codes

Space 00, digits 01-0A, A-Z 0B-24, `*` 25, a-z 26-3F, punctuation 98-AC; B4 L, B5 B, B6 R, B7 A button icons (seen
in the game by writing them into an item name). E9 new line, E7 xx page end (F2 next), E4 xx two-byte glyph, `FA 00
xx 00` prints item xx's name, other `FA` forms a number (skipped; "In-Hand:" gets the item count added).

Mail bodies: `F0 00 xx` = use entry xx (mails 4, 62-75); the words start after `E8 10` (a script for the sender comes
first). Item descriptions can start with `EF 05 ff xx` before the `F7` layout block. All 77 mails of the late save
read non-empty; mails 9 and 59 were compared with the game's E-Mail screen.

## Open

- Mail 77 (NetPolice) opens a choice menu: the pack shows the intro and says to open it in the game.
- Faces on mails (no mail -> face table found): the MESSAGE box shows the sender's name only.
- The navi at record index 16 is unnamed and hidden.
- Crosses / Beast Out are not mapped. Falzar (`BR6P`) is not supported.
- Chip Pack shows 150 rows a page; tap the range button for the next.
- Not tried on a device.

Cost of a first update() (run.lua --ticks): mail about 800k of the 1M budget with 77 mails (about 80k without the
offline tool's own LZ77), pack 280k, the rest under 200k. probe() accepts this ROM.

Render: `python3 art/render.py OUTDIR FIELD.bin TITLE.bin` (FIELD / TITLE = play.py `dump:` of a playing game and of
the title). The preview kit builds inside the app repo, so it waits while another pack is rendering.

Folder names are RAM text, 2 bytes a letter (char, 0xE5), at 0x02001850 / 70 / 90 (same address on a second boot and
in a new game).

## ROM (BR5P)

| Address | What |
|---|---|
| 0x08021DA8 | chips, 44 bytes: +0 codes, +5 stars-1, +6 element, +7 class, +8 MB, +26 attack, +28 library no, +32 icon, +36 art, +40 art palette (same layout as BN5) |
| 0x086E88D0, 0x086E92D8 | chip names (ids 0-255, 256+), u16 offsets |
| 0x086CD430 | preset folder names, u16 offsets |
| 0x0873B938 | item names, u16 offsets |
| 0x08010B2C | Delete Time tiers (also the probe's check) |

Charset as BN5: 00 space, 01-0A digits, 0B-24 A-Z, 25 *, 26-3F a-z.
