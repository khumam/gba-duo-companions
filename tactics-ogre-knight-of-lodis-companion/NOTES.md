# Tactics Ogre: The Knight of Lodis companion: notes

v0.1.0, 2026-12-01. USA only (ATOE). Built from the player's ROM + save (`ROMs/Tactics Ogre - The Knight of Lodis (USA)`,
slot 1: Oru Taru Lv 20, Ostorea, Fogo 13, 29 units, cheat-level stock: 99 of everything, 99,981,699 goth).
**Not device-tested.** Read-only (no memory writes, so no Settings gear).

Build: `python3 art/ui.py && python3 art/layout.py && python3 ../skill/tools/packkit/css.py . && python3 ../skill/tools/packkit/readability.py .`
Style reference: `art/ref/` (game screens + `STYLE.md` + `palette.png`).

## Harness recipe

```
play.py --rom to.gba --save to.sav  w600 st w120 a w300 a w300 a w400 l w60 l w60 a w500 a w200   # -> world map, slot 1
```
Title: START, then CONTINUE needs a long wait before each A (presses during fades are dropped). The slot screen starts
on the last-used slot; `l` moves left. "Saving won't be possible until castle is conquered" -> A on No.
World map: `R` opens the ring menu (Organize / System), `A` Organize. In Organize: d-pad moves, `A` = unit Data screen,
`START` toggles HP/MP, `R` ring menu (Item, Spell, Class, Dismiss, Sort, Expendables). Item lists: `r` next tab, `R` page down.

## RAM (EWRAM)

| Address | What | Proven by |
|---|---|---|
| `0x02000000` | "TOGQST02" magic (save block) | present after load |
| `0x02000014`.. | save header: leader name, Lv, place, month, day, time (last save only) | slot 1 vs slot 3 |
| `0x02000060` | roster, 0x68 per unit, 30 slots scanned | names / HP match Organize |
| +0x00 | name, 16 bytes (A=0x00, a=0x1A, space 0x89, 0xFF end) | |
| +0x10/12/14/16 | HP, max HP, MP, max MP (u16) | |
| +0x18/1A/1C | base STR / INT / AGI (u16) | wrote STR 100 -> screen 261 (=100+161) |
| +0x1E | portrait id | write 7 -> Shiven's face |
| +0x1F | class id (CLASSES); 0x40 for the hero -> use +0x20 | write 3 -> "Ninja" |
| +0x21 | "No." on the Data screen | write -> No. changes |
| +0x22 / +0x23 | Lv / EXP | write -> Lv changes |
| +0x24 | element 1 Wind 2 Fire 3 Earth 4 Water (5 Holy 6 Dark assumed) | 4 units vs icons |
| +0x25 | alignment 1 L 2 N 3 C | 4 units |
| +0x30..33 | equipment item ids (u8) | 4 units |
| +0x34..37 | talents / spells (spell ids, 0xFF empty) | 4 units |
| `0x02000D30` | named weapons (ids 0xC8+): 28 bytes, name 16, STR/INT/AGI u16 at +0x10, base item at +0x18 | Exalibur STR+161 INT+104 AGI+56 = screen; ROM getter 0x081437AC |
| `0x02000DA0` | equipment stock, 4 bytes (id, count, u16 equipped), 164 entries | Freude Helm 1/99 etc. |
| `0x02001040` | spellbooks, same layout | Thunderbird 3/99 |
| `0x02001118` | supplies, same layout | Wisdom Fruit 99, Healing Seed 3 |
| `0x02001184` | war funds u32 | 99,981,699 |
| `0x0200118B/C` | month (1-based, name 415 + m - 1), day | Fogo 13 / Vento 5 |
| `0x0200118D/E/F` | play time h / m / s | ticks |
| `0x02001197` | map node; place name = 432 + node | Ostorea 15, Scabellum 2 |

## ROM

| Address | What |
|---|---|
| `0x08623678` | 489 name pointers (classes 9-47, items 48-, spells 231-, months 415-, places 432-) |
| `0x086254D8` | 830 character-name pointers (not used yet) |
| `0x08616F60` | items: 36 bytes per id 0x00-0xBF; +0 name, +2 price, +6 kind (1-10 weapons, 11 shield, 12 armour, 13 garb, 14 head, 15 feet, 16 accessory, 17 supply), +7 element, +12 PHYSICAL, +13 MAGICAL, +19/+20/+21 STR/INT/AGI (s8) |
| `0x08615228` | classes: 88 bytes; +0 name; +24 bit 7 = SP instead of MP (fairy classes) |
| `0x0861A8F0` | spells / talents: 0x40 bytes per id; +0 name, +8 element, +0x22 POW |
| `0x0860D088` / `0x086A2AB0` | long names: a name of `0x81 nn` is picture nn: u16 first tile, u16 width in 8x16 columns (two tiles each) |
| `0x0861DFE8` | text palette (1 ink, 2 shade) |
| `0x087243A8` | item icons, 16x16, id * 128 |
| `0x0861E288` | icon palettes 0 and 1; which one per id: `ICON_BANK` in main.lua, read off OAM while paging every Item / Expendables list |

Stat totals on the Data screen = base + sum of the four items (verified 4/4 units: Oru 290/211/201, Shiven 55/57/77,
Cybil 32/80/47, Lubina 21/42/60), named weapons from their RAM record.

## Not done / open

- Portraits (`0x086C052C` archive, custom decompressor at `0x08004E2C`) and the Organize unit sprites (raw tiles,
  no class -> sprite table found): the roster shows the weapon icon instead.
- Item descriptions: plain text at `~0x08750000`, but reached through the script system (no pointer table found).
- Element ids 5/6 (Holy / Dark) assumed from the order of the game's element labels; spell element (+8) assumed.
- Europe / Japan builds: not checked (only USA ROM here); `probe()` refuses other codes and changed name tables.
- Emblems page of the Data screen, class change requirements, battle view.
- Device test on the Thor.

## Map (2026-12-01, needs app 1.0.5)

MAP page: the world map of Lodis as the game draws it, every town / castle the army can reach (the game's own node
sprites; the army's node lit in OBJ palette 1 as in the game), tap a node for its name, HERE on the army's place,
pinch / zoom 1-3x. Drawn 1:1 (224 x 160 ap, the parchment's 16 px left strip cropped).

- The map art is packed with the game's own compression (only 93 of its 447 tiles exist raw in the ROM, no LZ77 block):
  the pack copies it off the screen. Whenever the world map is up (BG0-3 control `0f03 0e02 2d08 2c09` and >= 3 node
  sprites in OAM) it keeps, as Lua strings, BG tiles 0x06000000 (32 KB) and 0x06008000 (16 KB), screenblocks 15
  (parchment, BG0), 14 (land, BG1), 12 (roads, BG3: entries on palette bank 3 = War Funds box + lion dropped), BG
  palette, OBJ tiles 537 (castle) / 538 (town) and OBJ palette banks 0-1, plus the node sprites' positions; refreshed
  every 20 ticks while the map is up. Drawn with gfx.tilemap layers + gfx.sprite from those bytes on any screen.
- Until the world map has been on screen once since the game started the page says so (a save loads onto it).
- Node table: ROM `0x0862122D`, 44 bytes per node (24), +12 / +13 tile x / y of the node sprite; place name = name
  432 + node (Ostorea 15 at 23, 3; all 19 shown nodes matched).
- Cost (run.lua --ticks): first map tick ~0.15M instructions (copy), then ~0.05M; first draw 224 x 160 x 3 charged by the app.
- Not done: battle maps (isometric, not looked at), node unlock flags (the copy shows what the game shows), Thor test.
