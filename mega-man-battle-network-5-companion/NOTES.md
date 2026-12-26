# Mega Man Battle Network 5 companion (0.1.0)

Team Colonel (`BRKE`) and Team ProtoMan (`BRBE`), both USA. Not device-tested, not in `companions.json`, not released.

## Build

    python3 art/font.py && python3 art/ui.py && python3 art/preview.py && python3 art/layout.py
    python3 ../skills/tools/packkit/css.py .
    python3 art/render.py OUTDIR FIELD.bin TITLE.bin      # every page from real game data
    python3 ../skills/overview-sheet.py OUTDIR/shots --out ../overview/mega-man-battle-network-5-companion-overview.png \
        --order folder,pack,library,megaman,navicust,records,mail,items,settings,banner,waiting --cols 4

ProtoMan: `art/render.py OUTDIR FIELD.bin TITLE.bin --protoman`, overview `...-companion-protoman-overview.png`; its
save is `ROMs/Megaman Battle Network 5 Team Protoman.sav`, reached with `w600 st w120 st w120 a w120 a w120 a w200`.

## Design (approved mockup: Folder version B)

Tabs Folder, Library, MegaMan, E-Mail, Items + gear. Sub pages: Chip Pack (Folder), NaviCust and Records (MegaMan).
Frame, windows, chip card and rail icons are redrawn in `art/ui.py` in the game's colours (`art/ref/`). Fonts are
hand drawn (`art/gameglyphs.py`, from the Boktai pack): 1 px stems (BnThin), 2 px (BnBold), 7 row figures (BnSmall).

## RAM

Read through the game's pointer table (same offsets as BN4): the pointer for `+0x40` is at `0x0200A47C`, so
`ptr(off) = u32(0x0200A47C + off - 0x40)`. Same values on every boot, at the title and in a new game.

| Off | What | Fields (proven = written, then seen on the game's screen) |
|---|---|---|
| +0x40 | stats | +0x5C zenny, +0x60 bugfrags (both mirrored elsewhere; the pack only reads them) |
| +0x48 | library | +0x2D0 seen bits by chip id, MSB first |
| +0x4C | folders | 3 x 30 x u16 (id \| code << 9), 0x3C apart, in screen order |
| +0x50 | chip counts | 12 B a chip id, +0..3 one count per code slot, folder copies included |
| +0x54 | item counts | u8 by item id; SubChips 112..117; 101 = how many of each SubChip can be held (4 in a new game) |
| +0x5C | NaviCust grid | 25 B, part record index + 1, 0 empty; row 2 is the command line |
| +0x60 | NaviCust parts | 8 B a record, +0 = program id * 4 + variant, 0 empty |
| +0x78 | navi | +1..+3 buster attack / speed / charge, 0 based (read only); +0x2D equipped folder 0..2; +0x40 HP, +0x42 max HP |

Fixed addresses (both versions):

- `0x020001E8`: u8 x4, the colour numbers of the legend over the NaviCust grid (0 in a new game).
- `0x020026A0`: u8 per folder, low nibble = its name in the ROM's folder name list (Folder1, Folder2, BnusFldr,
  MrFolder, ...).
- `0x02007320`: mail ids u8, newest first, ends `0x80`.
- Delete times, 18 u16 slots of frames: My Record `0x02000ED2 + 2k`, Total Record `0x02002672 + 2k`, `0xFFFF` or 0 none.
- `0x0200B160`: screen state, 4 on the field and the PET's first screen, 0x28 in PET sub screens.

The chip count table holds ids 0..319; the item counts follow it.

New game, no save: title has HP 0/0 (waiting); the intro has HP 100/100, mail ids all `0x80`, times `0xFFFF`.

## ROM, checked against the game's screens

The two ROMs hold the same tables at different places (`VERSIONS` in `main.lua`).

| What | Colonel | ProtoMan |
|---|---|---|
| Chip table, 44 B a chip: +0 codes x4 (0 = A, 26 = *, 255 none), +5 stars - 1, +6 element, +7 class (0 std, 1 mega, 2 giga, 4 PA), +8 MB, +26 attack, +28 library no, +32 icon, +36 picture 56x48, +40 its palette | `0x0801E210` | `0x0801E214` |
| Chip icon palette | `0x0874BDBC` | `0x0874AAB8` |
| Element icons, 13 of 4bpp 16x16 (BG palette 10, same in both) | `0x086FA788` | `0x086F94CC` |
| Their palette (folder screen BG 10): LZ77 block, 16 colours at +0x24 of the unpacked data | `0x086E82D0` | `0x086E700C` |
| Chip names, ids 0..255 / 256.. | `0x08736084` / `0x08736AB8` | `0x08734DC8` / `0x087357FC` |
| Chip descriptions | `0x08737018` / `0x08739744` | `0x08735D5C` / `0x08738488` |
| Item names | `0x08759B0C` | `0x08758808` |
| SubChip descriptions, LZ77, entries 0..5 = ids 112..117 | `0x086EB548` | `0x086EA290` |
| NaviCust names / descriptions (LZ77) | `0x0875A6BC` / `0x0875A8A0` | `0x087593B8` / `0x0875959C` |
| Key item descriptions, LZ77, 16 bytes of layout codes in front | `0x08759E6C` | `0x08758B68` |
| Mail header (sender 2n, subject 2n+1) / body (n), LZ77 | `0x086ED954` / `0x086EBEAC` | `0x086EC69C` / `0x086EABF4` |
| Mail id -> face, u8, 255 none, mails 0..37 only | `0x0812FCCA` | `0x0812FBE2` |
| Faces, 92 pointers (MegaMan 48) | `0x08032EFC` | `0x08032EF8` |
| Delete time tiers, 10 x u32, BCD seconds * 256 + centiseconds | `0x0800E934` | `0x0800E93C` |
| Navi attack, `+ 22 * slot + 2 * tier`, 11 tiers, from the **Total** record; no record = tier 10 | `0x0801D290` | `0x0801D294` |
| NaviCust parts, 16 B a (program * 4 + variant): +1 = 1 plus part (textured), +3 colour (1 white, 2 yellow, 3 pink, 4 red, 5 blue, 6 green) | `0x0813D628` | `0x0813D540` |
| Folder names, u16 offset table | `0x086EAB5C` | `0x086E98A4` |

A face is a sprite archive: at +4, offsets (from +4) of tiles, palettes, the next block; 40 x 48 in four parts; a
palette block with two palettes is drawn with the second.

Text: BN charset (`95` =, `A0` &, `A9` /), `E9` newline, `E6` end, `E7 xx F2` next page, `E4 2E` ellipsis, `EB` / `EC`
4-byte commands inside a text, `EA xx xx xx` a flag check in front, `ef 05 ff NN` = Team Colonel reads entry NN, Team ProtoMan skips these 4 bytes and reads on.

Delete time slots: 0..5 = ProtoMan, GyroMan, SerchMan, NapalmMn, MagnetMn, Meddy; 6..11 = Colonel, ShadoMan, NumbrMan,
TmhwkMan, KnightMn, ToadMan; 12..17 = ShadeMan, BlizMan, CloudMan, CosmoMan, LarkMan, GridMan. Each game lists its
own team, then BlizMan, ShadeMan (only once it has a time), CloudMan .. GridMan. Time shown m:ss:cc,
cc = frames % 60 * 100 // 60.

Library tabs: Std = library no 1-180. Mega: Colonel 181-201 + 220-258, ProtoMan 181-219 + 238-258 (60 each; 202-219
are ProtoMan's team chips, 220-237 Colonel's). Giga: Colonel 268-273, ProtoMan 262-267.

## Theme

ProtoMan's PET is the same screens in gold and teal. `art/ui.py` `PROTOMAN` holds the colour pairs (taken pixel by
pixel from the two games' screens) and writes `assets/ui/pm/`; `.pm` in `style.src.css` covers the CSS colours; Lua
sends the picture paths (`art.*`) and `pm`.

## Checked (2026-12-23, harness)

The pack's values against the game's screens:

- Both saves: folders 1-3 (names and rows), Chip Pack counts, Library Std / Mega / Giga, NaviCust grid (colours,
  textures, legend), MegaMan status, Delete Time, mail list and faces, SubChips. Colonel's pass ran before the
  NaviCust colour and folder name fixes; those two were re-checked against its screens after them.
- Key Items: list compared on ProtoMan.
- Mail bodies: Colonel mail 17 and ProtoMan mail 17 read against the game; the other ProtoMan mails decode to
  ProtoMan's own text.
- Writes, replayed in the game on both versions: `useSub(112)` HP 500 to 550; MiniEnrg 8 to 7 (on screen on
  ProtoMan); `equipFolder(2)` moved the EQUIP mark to Folder2.
- In the real world the game refills HP when a PET sub screen opens (both saves stand there); **a heal in cyberworld
  is not tested**. No writes happen in a PET sub screen (`0x0200B160` != 4).
- New game without a save (`art/harness/newgame.steps`, ProtoMan `newgame-protoman.steps`): waiting at the title,
  ready in the intro, on both versions.
- Neither `.sav` was changed. Renders use the app's engine; **not tested on a device**.

## Item counts written from outside

Both games accept a **lower** item count than their own and ignore a higher one (there is a second record, not found).
Seen: Colonel 8 -> 9 ignored, 8 -> 2 shown; ProtoMan PET (key item 0) set to 0 disappears from the Key Item screen.
The capacity (item 101) never shows below 4. `useSub` only lowers a count, so it is safe; do not add a write that
raises one.

## Open

- Records: a navi without a time shows as `????????` (the game itself prints its name).
- MegaMan's status sprite changes with his Soul and is not mapped: the box shows his face. The charge shot name
  ("Pwr ...") is not mapped either.
- Mails 38 and up show no face.
- Chip Pack lists the first 150 rows of the chosen sort and says "150 of N" (more would pass the per-tick budget).
- The magazine mail (a menu with three topics) shows its cover and menu only.
