# Magical Vacation (Japan, AMVJ v0)

Pages: PARTY, STATUS (stats / armour / magic / magic levels), ITEMS (4 categories), SPIRITS (16), FORMATION (tap a
member, then a cell: the two trade places), SETTINGS (GAME CHANGES). Nav = the game's left menu rail.
Not tested on a device. probe() refuses the English patch (same game code, text moved).

## RAM

| What | Address |
|---|---|
| Character structs | 0x0202A060 + id*0x110 (ids 0..15; 0 boy hero, 1 girl hero) |
| level / HP / max HP / MP / max MP | bit fields: (45,7) (55,10) (69,10) (83,10) (97,10) |
| armour (5 u16, item id+1) | +0x20 |
| magic level per element (16 u16) | +0x4C |
| magic set (8 u16, spell id+1) | +0xCC |
| formation: 6 cells, u16 = character id+1 (0 empty) | 0x0202D7A0 (this is also the party list) |
| formation, menu working copy (6 u8) | 0x0203BB36 |
| money u32 / play time in frames u32 | 0x0202D7AC / 0x0203BB5C |
| item counts (u16 by item id, 0..254) | 0x0202D7B2 |
| spirit counts (16 u16) | 0x0202D9B0 |
| hero name (u16 BE font codes, FFFF end) | 0x0202D9D0 |
| party pointers / derived STR DEF SPD SPI MP% (stride 0x1C) | 0x0203B6D0 / 0x0203B6E8, filled by the START menu only |

Cells: 0 top, 1 upper middle, 2 left, 3 right, 4 lower middle, 5 bottom.

## ROM

Font 0x086035AB + code*32 (12 x 16, 1bpp, row = b[y] | b[y+16]<<8). Names are 16 bytes (8 codes): items 0x0822731C
(id), spells 0x08228454 (id), characters 0x0822A1EC (id-1, ids 2+), spirits 0x0822A454 (element).
Portraits 0x086146AC + id*0x200 (4bpp 32x32), palettes 0x08625E2C + id*0x20. Digits 8x16: top 0x0879AA14 + d*32,
bottom 0x0879AE14 + d*32.

## Text

The pack's own words are drawn with the ROM font (`CODE` table in main.lua: codes of the kana / capital runs of the font
sheet). The money sign is two sprite halves: 0x086299AC/EC and 0x086299CC/0x08629A0C.

## Item categories (checked by scrolling the game's four lists)

Recovery 24-33; gear 50-99 and 134-208 (134-149 are the seals); MD parts 100-133; everything else (keys, books,
bombs 34-49, coins, dolls) is "other". The pack lists by item id; the game keeps its own order.

## Item popup (measured by using each item in the game)

| Items | Pack offers |
|---|---|
| 24 / 25 / 26 gummies | +30 / +120 / +500 HP, or discard |
| 27 / 28 gummies | +50 / +200 MP, or discard |
| other ids >= 24 | discard (the game offers only that in the field; gear can also be equipped in game) |
| ids 0..23 | nothing ("use it in the game"): books and maps open game screens |

Use refuses a full or knocked-out member and takes nothing then, like the game. Keys are protected by the id < 24
rule, which may also block discarding a few non-key items the game would let go.

## Art

`art/ui.py` cuts menu art from the game screens in `art/ref`; `art/sprites.py` renders the formation sprites from the
game's sprite memory (ids 0..15). Spirit pictures and good-at / weak-to rows are cut from the spirit screens.
Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skills/tools/packkit/css.py .`

## Checked (offline: run.lua + the app's preview renderer; harness for writes)

- New game (no save): waiting at the title, ready once the party exists (hero only, one spirit, empty bag).
- Continue with the menu never opened: ready, derived stats show "-".
- Formation swap writes replayed in the game, from the field and with the formation page open: the game shows the swap.
- Popup writes (two gummies, discard 3) replayed in the game: HP 999/999, MP 200/999, counts 92 / 77 / 44, level kept.

## Open

- Not tested on a device.
- Derived stats show "-" until the START menu has been opened once (the game computes them only there). After an
  armour or level change they show "-" again until the game recomputes them.
- Battle not checked (no fight reached from the save's area): whether HP / MP move in the structs during a fight and
  whether the formation block stays valid.
- Not in the pack, though the game (or the mockup) has it: equipping from the item list, EXP bar, profile tab, sex / race line,
  spirit descriptions.
