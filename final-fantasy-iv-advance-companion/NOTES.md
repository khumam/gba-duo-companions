# Final Fantasy IV Advance companion 0.1.0 (2026-11-27)

USA only (BZ4E, CRC32 FEEEBDE4: the only ROM provided). Not device-tested; no save from the player. Everything was found in the
headless harness on a new game (Cecil in Baron Castle after the intro, `art/harness/us-field.steps`), proved by writing RAM and
reading the game's own menus, and rendered with the real engine (`overview/final-fantasy-iv-advance-companion-overview.png`).
No public FFIV Advance RAM map exists (Data Crystal's has ROM addresses only).

## Pages
Party (formation order, the game's portrait, class, Lv, HP / MP bars; tap = Status), Status (Str / Agi / Sta / Int / Spi, attack
and defense multipliers, precision, evasion, magic defense / evasion, EXP), Equipment (5 slots; arrows / shuriken show their count),
Items (48 slots). Same blue-window shell as the FFV pack; portraits are the game's (cut from the party screen, `art/ui.py`).

## RAM (US)
| What | Address | Checked |
|---|---|---|
| Formation | `0x020069E6`, 5 bytes: record index, 0xFF empty | menu (slots written) |
| Character records | `0x020069F4` + 0x48 x index, 12 records (Cecil .. FuSoYa): +4 HP, +6 max HP, +8 MP, +A max MP, +E character id (12 Paladin Cecil, 13 adult Rydia, 14 Golbez: class and portrait follow it), +F level, +10 base / +18 current Str Agi Sta Int Spi, +1D attack x / +1E attack, +1F precision %, +20 defense x / +21 defense, +22 evasion %, +23 magic defense x / +24 magic defense, +25 magic evasion %, +28 right hand (u16 id, u16 count), +2C left hand (id, count), +30 head, +32 body, +34 arms, +44 EXP u32 | Status (all stats written and read), Equipment (Cecil, Tellah) |
| Names | `0x02006D58` + 8 x slot (Cecil, Kain, Rosa, Rydia, Cid, Tellah, Edward, Yang, Palom, Porom, Edge, FuSoYa, Golbez); A = 0xA3, a = 0xBD, 0xFF ends | decoded |
| Inventory | `0x02006EE4`, 48 x (u16 id, u16 count) | Item screen |
| Gil | `0x020072BC` u32 | menu (found by writing a unique value into every zero word of EWRAM) |

Item names 0-324: read off the game's Item screen (ids written in batches of 48), in `names.lua`. The ROM text is not plain.
Classes: by character id, as the menu shows them.

## Open
- Magic (learned spells per character): lists near `0x02006DDC` not decoded, no page yet.
- EXP to next level: per-character level tables exist in ROM (Cecil's Lv 10 row at `0x080E783C`: stats, then 3334 EXP for Lv 11) but the
  pointer per character was not found.
- Play time: no counter found that ticks on the field.
- Europe / Japan ROMs: not provided, not supported (probe() turns them down).
