# Lufia: The Ruins of Lore companion (USA, AGDE) 0.1.0

Built 2026-12-23 from the approved mockup (gbaduo/.idea/plans/lufia-design, nav A: command window).
Not device-tested. Not in companions.json.

## RAM
| What | Address | Format |
|---|---|---|
| Characters | 0x0203D198 + i * 0xC8 (0 hero, player-named, default Eldin; 1 Torma, 2 Rami, 3 Bau, 4 Dekar) | name at +0 |
| Level | +0x12 | u8 |
| HP / max, AP / max | +0x14 / +0x18, +0x1A / +0x1E | u16, game shows max 999 |
| IP | +0x20 | u16, 255 assumed full (bar is approximate) |
| ATK DEF AGL INT MGR | +0x26 +0x2A +0x2C +0x2E +0x36 | u16, recomputed when the game opens Status / Equip |
| WPN ARM SHD HLM ACC | +0x38..+0x40 | u16 item id * 2 |
| EXP / NEXT | +0x48 / +0x4C | u32 |
| Skills | +0xA0 | bitfield, bit n = skill id n |
| Party count, roster (1-based) | 0x0203BC9F, 0x0203BCA0 | u8 |
| Gold | 0x0203BC98 | u32 |
| Play time | u32 0x0203BC94 + u32 0x03005970 | frames |
| Inventory | 0x0203E110 + id * 4 | u32 count * 2 + 1, 0 = none |
| Monster book | 0x0203E848 | bitfield, bit n = No n |
| Game state (also gates writes) | 0x03005974 | 0x08030211 field (ready latches), 0x0807CD49 / 0x0807AA31 title |

## ROM
| Table | Address | Record |
|---|---|---|
| Every item id (the inventory is indexed the same way) | 0x086FDEE8 + id * 232 | name, desc +22 (one string, literal \n), slot +0x8C, wearer bits +0x9A (hero 1, Torma 2, Rami 4, Dekar 8, Bau 16) |
| - ids | | 0-307 equipment, 308-390 items, 391-401 discs, 403+ key items |
| Skills | 0x086EC50C + id * 156 | name, desc +22 (two 34-byte lines), AP cost +92 |
| Monsters 1-198 | 0x086D7490 + n * 292 | name |

## Checked in the game (headless harness, 100% save)
- Items screen scrolled from Potion through the discs into the weapons: same names, order and counts as the pack.
- Equip write (slot + both counts): game shows the new weapon and recomputes stats on Status.
- Potion and Ex-Potion writes (HP + count): game's Items screen shows both.
- Monster Book: names match, the list wraps after No198.
- New game (no .sav): waiting on the title, live in the prologue. Renamed hero stays live.

## Not done
- Portraits, walking sprites, books and frames are PNGs cut from the game (art/src): the graphics are compressed
  in a format the pack can't decode yet. Dekar and guests show no portrait.
- Location name, job name, Monster slot, key items (the game's Special page), Change menu: addresses not found.
- IP full value is a guess (255).
- Party order after Change, battle, world map and Dekar not checked. Item use and equip are refused unless the
  field state is up (0x08030211); if the world map uses another state, taps there say "Do this while walking around".
- Equipment books use "owned, worn now or once held"; the game's own compendium flags weren't located.

## Build
    /usr/bin/python3 art/ui.py && python3 art/layout.py && python3 ../skills/tools/packkit/css.py .
