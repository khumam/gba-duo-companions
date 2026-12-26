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

## Map page (2026-12-02, uncommitted, not device-tested, USA only)
Page `map` behind More (MAP tile): World 1 / 2 / 3 as a 256 x 256 picture (one pixel per world tile), a red dot for the party, pinch / drag and - / + zoom (app 1.0.3+; the picture
needs `gfx.decode` byte strings, app 1.0.5+, else the page says so). `worldmap.lua` builds it over ~16 ticks (peak 456k instructions of 1M), caches it per world, keeps it in towns / battles.
Only BZ5E: the ROM addresses below are USA; the Europe ROM shows "made for the USA version" (RAM would be US - 0x24C, ROM block addresses not looked up).

| What | Address (USA) | Notes |
|---|---|---|
| Video | mode 2, BG2 = 8bpp affine 64 x 64 tiles at screenblock 28 (VRAM 0xE000), char base 0, wrap | the window: 32 x 32 metatiles of 2 x 2 tiles |
| World blocks | ROM pointer table `0x0812935C` (indexed by map): `0x08279BAC`, `0x08280EA8`, `0x0828760C` = the three worlds (entries 3, 4 are other maps) | 257 u16 row offsets from the block start, then per row (id, last column) pairs: the run of `id` goes up to and including column `last` (cumulative). Every row = 256 cells |
| Row decoder | Thumb `0x0802DA1C`; writes rows into the band | the band = EWRAM `0x02009700`, 32 rows x 256 bytes (row & 31), rotated horizontally (band column i = world column (i + 218) mod 256 in the test) |
| Patches | ROM `0x08127BAC` + 2 x idx = record count (u16); record pointers in EWRAM `0x020008CC` + 4 x idx; 8-byte records: row, x, count, event flag (+0xD0), ROM pointer to ids | gated by event flags; **not applied** by the pack (a few cells) |
| Metatile sheet | EWRAM `0x0200FE0C`, 32 u16 per row, 2 KB: id n at column n & 15, row n >> 4, entries TL TR (row 2k), BL BR (+32 u16) | expander at Thumb `0x0802DB4C` (stores `0x0802DBAC`..). Checked: all 68 ids of the window match. EWRAM `0x0200F12C` is only the row staging buffer the expander writes |
| Party tile | bytes `0x0200E2B2` (x), `0x0200E2B3` (y) | x moved 157 -> 160 -> 163 by walking right; y 150 (blocked down) |
| Which world | not found in RAM: the pack compares the band row of the party's row with each world's decoded row (rotation 218 first, then all) | |

Colours: average of 16 sample pixels per tile from VRAM + palette, median cut to 15, like the FFVI pack. Needs the party to be on the overworld once per app session.
Not verified: worlds 2 and 3 (only World 1 was reachable in a new game; their blocks decode to 256-cell rows and the band rotation may differ), the Europe ROM, the town fallback, vehicles,
the device. Patches and the other two block entries are not drawn. Harness: `art/harness/us-field.steps`; `art/harness/aff.py` draws the VRAM window.
