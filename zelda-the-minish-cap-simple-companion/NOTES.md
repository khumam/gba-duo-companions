# The Minish Cap, pause-menu companion (simple)

Second Minish Cap pack. Copies the game's own pause screens, one GBA pixel = 1 ap, so the second screen
reads like a 3DS bottom screen. The full pack (`zelda-the-minish-cap-companion`) is separate and untouched.

Pages: **MAP** (main) · **GEAR** (the game's QUEST STATUS) · **ITEMS**.
Reference screens from the emulator: `art/ref/` (`rNN` = world map with region NN selected, `zNN` = its close-up).

## ROM graphics, Europe (BZMP)

All raw (not compressed). Palettes are dimmed a little by the game on load.

| Screen | Layer, bottom first | Tiles | Tilemap |
|---|---|---|---|
| all | pattern (BG3) | 0x088FC530 | 0x088FE750 |
| ITEMS | frame (BG2) | 0x08906D30 | 0x08909370 |
| QUEST STATUS | frame (BG2) | 0x0890CA70 | 0x0890FD70 |
| world map | frame (BG2) | 0x088FC530 | 0x089362B0 |
| world map | terrain (BG1) | 0x08931DB0 | 0x08935DB0 |
| dungeon map | frame (BG2) | 0x089284B0 | 0x0892A4B0 |

BG palettes: banks 13-14 at 0x085B38B0; world map banks 6-12 at 0x085B39D0. World map layers sit 4 px lower.

Palette file base (`gPalette_0`): 0x085A23D0 (= OBJ bank 0). Palette group table 0x080FED88
(entries `u16 id, u8 destBank, u8 count|0x80 more`; address = base + id*32). Graphics group table 0x08100204
(entries `u32 src (top byte: flags, low 24: offset from base), u32 dest, u32 size`; low nibble of the flag byte:
7 always, 2-6 one language each, 2 = English).

### Region close-up (17 regions, 0-16)

- Graphics group `0x5F + i` = tiles (to VRAM 0x06000000), frame map (BG1, 32 x 20), terrain map (BG2, 32 x 32).
  The frame map uses the pattern tiles (0x088FC530).
- Palette group `0xBA + i`.
- Offsets table 0x081285CC, 8 bytes per region: [2] = max scroll, [4] = window height, [5] = frame y offset,
  [6] = terrain y offset, [3]/[7] = marker offset y/x. The terrain shows only between y = 8 and [5] + [4].
- Regions 9, 11, 14 have flag-dependent variants in the game (groups 0x70-0x74). The pack shows the base one.

### World map regions

Table 0x08128520, 8 bytes per region: neighbours (4 x 5-bit) then x at [6], y at [7]. Cursor / cover frames of
OBJ sprite 0x1FA: cursor `0x26 + 3i`, cover (region not revealed) `0x28 + 3i`. Link head: frame 0x59
(0x5A without the cap). Link position:
`x = overworld_map_x * 160 / 0xF90 + 40`, `y = overworld_map_y * 128 / 0xC60 + 12`.

Names, 0-16: Mt. Crenel, Mt. Crenel's Base, Castor Wilds, Wind Ruins, Royal Valley, Trilby Highlands,
Western Wood, Hyrule Castle Garden, North Hyrule Field, Hyrule Town, South Hyrule Field, Veil Falls,
Lon Lon Ranch, Eastern Hills, Cloud Tops, Lake Hylia, Minish Woods.

### OBJ sprites (tile data)

| What | Address | Size, screen position |
|---|---|---|
| title ITEMS | 0x0890A270 | two 64x32 at 0,0; OBJ bank 5 (palette 0x085B3910) |
| title QUEST STATUS | 0x089121F0 | same |
| title MAP | 0x0892C5B0 | same |
| L button | 0x088FF550 | 32x32 at 0,56; bank 5 |
| R button | 0x088FF350 | 32x32 at 208,56; bank 5 |
| cursor corner, orange | 0x088FF310 | 8x8, flipped per corner; OBJ bank 0 |
| cursor corner, green | 0x088FF330 | 8x8; OBJ bank 2 |

OBJ banks 0-4 = palette 0x085A23D0 + 32n.

ITEMS slots (icon top-left): x 58, 94, 130, 166; y 38, 62, 86; bottles x 58, 82, 106, 130 at y 110.
Equipped icons top right at 175,3 (A) and 200,3 (B).

## USA (BZME)

The tables above are Europe. `art/gen_addr.py` finds every block in the USA ROM by content and writes both sets
into `addr.lua` (never edit that file by hand). `probe()` checks three fingerprints per release, so any other ROM
is turned down with a message.

## RAM (same on USA and Europe)

Save block 0x02002A40.

| What | Address |
|---|---|
| revealed regions, u32, bit i = region i (the game ORs 0x10780 in when it opens the map) | save + 0x40 |
| heart pieces / health / max health / bombs / arrows | save + 0xA9 / 0xAA / 0xAB / 0xAC / 0xAD |
| item on A / on B, then 4 bottle contents | save + 0xB4 / 0xB5 / 0xB6 |
| rupees / shells (u16) | save + 0xC0 / 0xC2 |
| inventory, 2 bits per item id | save + 0xF2 |
| global flags | save + 0x25C |
| dungeon keys / dungeon items (map, compass, big key) | save + 0x45C / 0x46C |
| area flags / dungeon index of the area | 0x02033A90 / 0x02033A93 |
| player status: dungeon map y (+0x12, >> 11 = floor row), overworld x / y (+0x14 / +0x16) | 0x030010AC |

The only game write: SET A / SET B writes save + 0xB4 / 0xB5, swapping when the item is on the other button.

## Interactions

- Map: tap a region = cursor + name; tap it again (or ZOOM) = its close-up, UP / DOWN scroll it.
  Covered regions show `?????????` and do not open (the button reads LOCKED). LINK picks Link's region, DUNGEON
  (only inside one) goes back to the dungeon. In a dungeon the page opens on the dungeon map: tap a floor, or UP / DOWN.
- Gear: tap anything = name + one line; unowned shows `?????????` / "Not found yet."
- Items: tap a slot, then SET B / SET A. RUPEES jumps to Gear.
- L / R plates and the picture tabs change pages; the cog holds WIDE VIEW, COLOR, GAME CHANGES.

## The row under the screen

One row, as wide as the name bar (x 16..232 ap; the player picked it from four mockups, 2026-12-11): the page's
buttons on the left, four picture tabs on the right (dungeon map, heart, Smith's Sword, cog: nothing that spoils).
The Gear text box is 126 x 20 ap, two lines at most: all 78 texts it can show were wrapped in the font and fit.

## Checked (2026-12-11), emulator and the app's engine on the Mac. Not tested on a device.

- All 17 close-ups side by side with the game's screens (the pack uses the ROM's colours, which the game dims).
- All pictures drawn from the USA ROM equal the Europe ones pixel for pixel (1153 compared).
- SET B (Gust Jar) and the A / B swap replayed in the Europe game: HUD and ITEMS screen follow.
  SET B (Smith's Sword) replayed in the USA game.
- Covered regions: with the windcrest word written to 0 the game shows only regions 7-10 and 16, as the pack does.
- New game, no save (`art/harness/newgame.steps`): waiting at the title and file select; ready as soon as Link
  plays (3 hearts, empty bag, 5 regions open). The map starts on South Hyrule Field while there is no position.
  USA: waiting at the title, ready in the first room.
- A different game's ROM is turned down by `probe()`.
- `main.lua` run in the app's real `script.c` (built for the Mac, every view): no failed tick, at most 59 pictures
  a tick (cache holds 96), none missing, 280k of the 1M budget on the first tick. 1120 pictures drawn by that C
  code match the preview's.

## Harness

`art/harness/base.steps` loads file 1 of the late-game save (Europe ROM; the save is not accepted by the USA ROM)
in English. `wr:02033A90=01 st w120 R w90 R w90` opens the world map even when the save is in a dungeon.

`skill/tools/packkit/gfxmock.py` was fixed along the way: in `gfx.sprite` an earlier part covers a later one, as
in the app (the shield lost its emblem in previews).

## Dungeon map (0.1.1)

The game's own dungeon screen: floor column, map / big key / compass, and the floor's 128 x 128 map at (80, 16).
`dmap.lua` builds it from the room pictures in the ROM; room list, floors and chests are in `dungeon_data.lua`
(from the full pack's automap by [Sauce4117](https://github.com/Sauce4117), pull request 17). Room colours: BG bank 12 at 0x085B3D70 (Europe).
Marks (Link, chest, boss skull): 0x0892B1D0. Both found again in the USA ROM by `art/gen_addr.py`.
The small-key count under the R button is the pack's addition. Paused, the game reads area 0, so the pack lights the
last dungeon room it saw; opened for the first time while paused, that room keeps the visited colour.

Checked against the game's screen (Dark Hyrule Castle 1F, late save): everything visited, and visit flags cleared
with map only, compass only and both. Flags and items were set by hand. All 23
floors in the app's `script.c` with both ROMs (same pictures, worst tick 340k of 1M). Not tested on a device,
and not while walking through a dungeon.

## Not in this version

Map-hint / kinstone markers, flag variants of regions 9 / 11 / 14,
kinstones, Ezlo hints, SAVE / SLEEP. Not added to `companions.json` or the README yet (release step).
