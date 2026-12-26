# Final Fantasy I & II: Dawn of Souls companion: notes

v0.1.0 built 2026-12-01/02. **Not device-tested.** Checked offline (run.lua on harness dumps) and with writes replayed in
the harness on the game's own screens.

ROMs: `BFFE` (USA, Australia), `BFFP` (Europe, En/Fr/De/Es/It). One ROM holds both games; the pack shows whichever is
running, picked by which save block holds a valid party (the two blocks don't overlap; at the title both are invalid and
the waiting screen shows).

## Saves / harness

- The player's save (`ROMs/Final Fantasy I & II - Dawn of Souls.sav`) is a **Europe** save: the USA ROM shows only
  New Game with it. FF1 file 1 is a Game Clear file (Lv 67-68, 999,999 gil): loading it starts a new game. FF2 file 2
  (Coliseum, 8:36) loads normally.
- `art/harness/ff2-base.steps`: Europe ROM, FF2 file 2, on the map in the Coliseum town.
- `art/harness/ff1-base.steps`: Europe ROM, FF1 new game (auto names), then the clear file's party / inventory / gil
  copied into RAM (`inject.steps`, save offset + 0x020039D4). The first Start after the intro is eaten.
- Dumps (not kept in the repo): run either base with `st w120 dump:menu` (menu open) and pass the .bin to run.lua.
- USA: new games of both (no USA save) showed the same layouts at **Europe - 0x1354** for both games.

## RAM (Europe; USA = -0x1354)

FF1, record 0x48 per member at 0x02003A20: name SJIS +0 (12), class +0x0D, level +0x0F, EXP u32 +0x10, HP/max +0x14/+0x16,
MP/max +0x18/+0x1A, magic level +0x1C, STR AGL INT STA LCK +0x1D..+0x21, (+0x22 / +0x24 / +0x26 base accuracy / evasion /
magic defence, not shown), equipment +0x28 weapon id, +0x29 shield, +0x2A helm, +0x2B armour, +0x2C gloves (armour ids),
spells +0x2D: 24 slots, 3 per spell level (ids 1-32 white, 33-64 black; level = ((id-1) % 32) / 4 + 1).
Inventory 0x02003B40: 202 slots of (type 1 item / 2 weapon / 3 armour, id, count, unrelated byte); empty slots are 0 and
may sit between used ones. Gil 0x02003E08, play time (s) 0x02003E0C.
Derived ATK / ACC / DEF / EVA are not kept in RAM (searched the status screen): not shown.

FF2, record 0x80 per member at 0x02003284: hero id +0 (portrait index), name +2, HP/max +0x12/+0x14, MP/max +0x16/+0x18,
base stats +0x1A..+0x1F, stats shown (with gear) +0x2A..+0x2F (Str Agi Sta Int Spi Mag), accuracy % +0x21, attack +0x22,
equipment R +0x23 L +0x24 head +0x25 body +0x26 hands +0x27 (item ids), accuracy x +0x20, defence +0x33, evasion x/% +0x34/
+0x35, magic def x/% +0x36/+0x37, spells +0x3A (16 ids, spell = tome item 0x97 + id), weapon skills +0x4A (exp, level) x8,
spell levels +0x5A (exp, level) x16. Skill order as the Status screen's icons: Fist, Knife, Sword, Staff, Axe, Spear, Bow,
Shield (Staff/Axe/Spear order inferred from Guy's mace + axe levels: check on a save that trains spears).
Inventory: ids 0x02003494[k], counts 0x02003557[k] (proved by the game's item swap moving both). Steps 0x02003484, gil
0x02003488, play time (s) 0x0200348C. Keywords learned 0x02003728: id + 1, newest first, 0 ends.

## ROM (pointer = USA string; Europe = pointer to 5 language pointers, English first)

| | USA | Europe |
|---|---|---|
| FF1 key / items / weapons / armour (name, short, desc; Europe name, desc) | 0x19E650 / 0x19E80C / 0x19EA1C / 0x19ED28, stride 12 | 0x1AF1EC / 0x1AF314 / 0x1AF474 / 0x1AF67C, stride 8 |
| FF1 spells (name, desc) | 0x1A1650 | 0x1B69FC |
| FF1 classes | 0x1DA938 | 0x1B7C74 |
| FF1 EXP to reach level n+1 (u32[n]) | 0x1BE3B4 | 0x1E4500 |
| FF1 class battle sprites (LZ77 sheet + palette block, 8-byte headers) | 0x1E056C | 0x2006AC |
| FF2 items (one pointer per id) | 0x1A3E84 | 0x1D1E90 |
| FF2 keyword descriptions | 0x1A4D0C | 0x1D44F4 |
| FF2 portraits (8 pointers per hero: LZ77 tiles, -, palette block, ...) | 0x2388D8 | 0x2931EC |

Text: ASCII plus Shift-JIS full-width letters / digits / punctuation; 0x87xx = item icon glyphs (dropped).
**Shipped text:** the 15 FF2 keyword names are not stored as text anywhere (searched SJIS, ASCII, UTF-16 and LZ77 in
both ROMs); they were read off the game's Keywords screen after writing every id into the list, and live in main.lua.
FF2 item descriptions also aren't plain text; the pack shows a short generic line per group instead.

## Writes (memory-write, behind GAME CHANGES)

- FF1 Use: Potion +50 HP, Hi-Potion +150, X-Potion full, Ether +50 MP, Turbo Ether +150, Dry Ether full, Elixir full,
  Megalixir / Cottage whole party full (each item's own description). Potion checked in the harness: HP 100 -> 150,
  count 99 -> 98. KO'd members are skipped.
- FF2 Use: Cottage only (whole party full HP/MP): checked outdoors in the harness (5 -> 4). FF2's potions heal a random
  amount (Hi-Potion gave +312), so they are not offered. The game allows Cottages outdoors only; the pack doesn't check.

## Open

- Device test (both regions), USA dumps of a late game.
- Item icons (font glyphs 0x87xx) not drawn.
- FF1 key items (Lute, Crown, ...) and the orbs not read; FF1 location name; FF1 derived ATK/ACC/DEF/EVA.
- FF2: Gordon's portrait uses a second palette for its bottom strip in the game; the pack uses the first one.
- FF2 item / spell descriptions.
