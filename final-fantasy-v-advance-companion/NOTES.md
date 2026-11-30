# Final Fantasy V Advance companion 0.1.0 (2026-11-27)

USA (BZ5E, CRC32 7A24AB0C) and Europe (BZ5P, CRC32 7197117E). Not device-tested. No save from the player: everything was checked
in the headless harness on a new game (Bartz on the world map after the intro, `art/harness/us-field.steps`) with a later-game
state written into RAM (`late-state.steps`), and rendered with the real engine (`overview/final-fantasy-v-advance-companion-overview.png`).

## Pages
Party (4 members, job, LV, HP / MP bars, job level + ABP; tap = Status), Status (stats), Equip (5 slots + 4 commands), Job (26 jobs,
level per job for the picked member; locked jobs are `?????`), Ability (learned, the equipped ones with the glove, passives in blue),
Magic (8 schools with learned / total, learned spells only), Item (inventory, tap to select). Name tabs pick the member. Left / right
plates cycle the pages like the FFVI pack. Look: the game's window (white, grey, dark, steel-blue frame around the #3939de -> #000063
gradient) in CSS, the glove cut from the menu (`art/ui.py`). Source: `art/layout.py`, `art/style.src.css`, `art/names.py` (-> `names.lua`).

## RAM (US; Europe = US - 0x24C for all of it)
From samurai goroh's FFVA RAM guide v2.3 (erick.guillen.com.mx/Codes), each checked in the harness as noted.
| What | Address | Checked |
|---|---|---|
| Party records | `0x0200DABC` + 0x64 x n: +0 flags (low 3 bits Bartz 0 / Lenna 1 / Galuf 2 / Faris 3 / Krile 4, 0x40 not in party, 0x80 back row), +1 job, +2 level, +4 EXP u32, +8 HP, +A max HP, +C MP, +E max MP, +10 head, +12 body, +14 accessory, +16 / +18 right / left shield, +1A / +1C right / left weapon (u16 item ids; armour empty = 0x80), +20..23 commands, +2D weight, +2E base / +32 current Str Agi Sta Mag, +36 evasion, defense, magic evasion, magic defense, +44 job level, +46 ABP, +4F attack (odd: read bytes) | menu, Status, Equip screens (writes) |
| Inventory | ids u16 `0x0200DC4C` + 2 x slot, qty `0x0200DE6C` + slot, 256 slots | Item screen (every id 0-255 written and read) |
| Jobs unlocked | `0x0200DF7C` u32 bit per job | guide only (the Job menu is locked in a new game) |
| Job level / ABP per job | `0x0200DF80` + 0x34 x member + 2 x job: level << 12 / ABP & 0xFFF | guide only; the current job's are in the record |
| Learned abilities | `0x0200E054` + 0x20 x member: 256 bits, bit n = ability id n | guide only |
| Gil / time / battles | `0x0200E0D4` u32 / `0x0200E0D8` frames / `0x0200E154` u16 | menu |
| Magic | words `0x0200E0DE` .. `0x0200E0FC` (bit order in names.lua) | guide only |
| Bartz's name | `0x0200E124`, 6 bytes, A = 0 (`?` = 0x3F when unnamed) | |

## ROM
- Text: Data Crystal BZ5E table (frequency-sorted, 0x0D ends a string). Name runs are id-ordered: items from 0x3AA9A1 (id 0), jobs 0x3ABC62,
  passive abilities 0x3A5B4D (ids 105-143). Command / magic-level ability names follow the guide's bit table. English only (the EU
  ROM's other languages use another table).
- EXP: total EXP for level n+1, u32 at US 0x08145A30 / EU 0x08147920 + 8 x (n - 1) (Lv 24 -> 39890, matches the Status screen).

## Open
- GBA-only job abilities (Oracle, Cannoneer, Gladiator, Necromancer) are not named in the guide: they show as "Ability <id>".
- ABP needed for the next job level is not shown (table not found; the game shows it).
- No character art (the menu shows the job sprite, 26 x 5 combinations).
- Job, Ability and Magic pages rely on the guide's addresses: not checked on the game's own screens.
- probe() checks the US text bytes; Europe passes on the game code only.
