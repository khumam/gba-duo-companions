# Mega Man Battle Network (USA, AREE) companion: notes

v0.1.0, started 2026-11-22. Built with the skill's harness from `~/Downloads/rom/Mega Man Battle Network (USA).gba` and a late save (LV 100, 30-chip folder).
**Not device-tested** (previews with the real engine, and writes replayed in the headless harness only).

Pages follow the PET menu: Folder, Library, MegaMan, Email, Items, Network (`art/ref/menu*.png` are the reference screens; Save and Return are not pages). Look: slate title bar, parchment list with
stripes, orange note frame, green cursor, `#4A5A63 / #313939 / #FFF7CE / #EF8452 / #21AD10` sampled from the game.

## RAM (EWRAM)
| What | Address | Notes |
|---|---|---|
| Zenny | `0x02000284` u32 | |
| Folder | `0x020001C0`, 30 x (id u8, code u8) | code 0 = A ... 25 = Z |
| Library / sack | `0x020002CF + id` u8 | `0xFF` = never seen (Library lists the others; count = sack copies). Checked: Library #61 = Drain2 |
| MegaMan HP | `0x0200022C` u16 | what the MegaMan page shows |
| ATTACK / RAPID / CHARGE | `0x02000224..226` u8, 0-4 (5 pips) | writes checked on the game's screen |
| Armor | `0x02000227` u8 | 0 none, 2 Heat, 3 Aqua, 4 Wood (1 and 5 draw garbage) |
| Received mail order | `0x02001FA0` u8 ids, oldest first, `0x40` = empty (the Email list shows it newest first) | ids 0-32 |
| Key items | `0x020002D0 + id` u8 count (1 = owned, charge items hold their charges: IceBlock 4) | ids 0-63 are the Items screen; ids 64+ are HP memories / armors, not listed |
| Battles W / L | `0x020003E6` / `0x020003E4` u16 | link battles only, found by filling bytes and reading the Network screen |
| Network "Chips" | not stored: sum over 200 sack records at `0x020004B0 + 16 k` of `id + 5 counts` (bytes 0-5) | matches 7820 on the save; checked per record by zeroing it |
| LV (display) | not stored | the game shows `64 + 3 x (attack + rapid + charge)` capped at 100 in every test; HP did not change it. Base 64 may depend on something not found |

## ROM
| What | Address |
|---|---|
| Chip names | u16 offsets at `0x0869D57C` (256, offset from the table), `0xE7` ends a name |
| Descriptions | same shape at `0x0869E310`; `0xE8` = line break, `0xE5 xx` = punctuation (00 `!`, 02 `?`, 09 `&`, 0A `'`, 12/16 `:`, 14 `,`, 18 `/`, 1D `(`, 1E `)`, 3D `=`) |
| Charset | space 00, digits 01-0A, `A` 5F...`Z` 78, `a` 79...`z` 92, `-` 5E |
| Chip data | `0x08007D7C + 28 x id`: +0 u16 attack, +4 icon ptr (16x16 4bpp), +8 picture ptr (64x56, 8x7 tiles), +12 palette ptr, +16..20 five codes |
| Library order | the Library screen builds it in RAM at `0x02015000` (177 ids); copied into `main.lua` (`ORDER`); its source in the ROM not found (probably LZ77) |
| Mail | header table u16 at ROM `0x087A7F48` ("Sender    Subject", sender 10 chars), bodies at `0x087A83C8` (u16 offsets, ids 0-32 align). Body = script: `F2 xx` starts text, `EB` ends a page, `E9` 2 / `ED` 3 / `F3` `FA` 1 argument bytes, `FB 00 00 00` = player name, other `E4-FF` pages (rewards) are skipped |
| Key item text | names u16 table at ROM `0x0869FD50`, descriptions at `0x086A0118` (prefix `FC 0C F5 00 EC 00 00 F2 02`, ends `EA FF`); `E5 2C` = `@`, `E5 0B`/`0C` = `(` `)`; charge items end `(charges left:N)` with a live N |
| Punctuation fixed | `E5 16` is `.` (not `:`), `E5 36` is `:`, `E5 03` is a quote mark; checked against the Email and Items screens |

## Interactive
Tap a Folder row: card with picture, attack, description. Tap a **code pill** to change that slot's code (only the chip's own five codes). Tap a Library row for its card and sack count.
Email: tap a mail, flip its pages with the arrow buttons (the game shows 3 lines per page). Items: tap an item for its text. Network: Trade / Battle rows need a link cable, tapping one only shows the game's purpose; Chips and the W/L record are live.
MegaMan page: tap a pip to set ATTACK / RAPID / CHARGE, tap an armor to wear it. All writes go through `memory-write`.

## Open
- Stars after names in the Library (rarity), chip element icon.
- Mail read marks (not shown by the game), writing key items (counts) and the W/L record (not offered: story flags).
- Real max HP (the page shows current HP), HP memories.
- Folder editing from the sack (code of sack chips not known), battle page.
- LV formula, see above.

## Europe (AREP) support (2026-11-30, not device-tested)
- "Mega Man Battle Network (Europe)", CRC32 1A7FB4FA. All ROM tables at the USA addresses except the chip records,
  12 bytes further on (CHIPS_BY, picked in init()).
- The Europe ROM refuses the USA save (only NEW GAME), so RAM was checked by starting a new game in both and stepping
  them identically: folder, pack, HP, stats, zenny, mail order, key items and win/loss counts held identical values.
- probe() fingerprints both. Offline: identical output on every page from those new-game dumps; chip names/stats read right.

## Map (2026-12-01, needs app 1.0.5)

A MAP page: the whole area Lan / MegaMan is in, from the game's own map data, the GBA screen's frame and a marker,
pinch / - + zoom (1-4x). Battle Network's field engine (same code in BN1-3, traced in the harness: the routine that
fills BG2's buffer at IWRAM 0x03001000 reads the whole area from EWRAM):

| Address | What |
|---|---|
| `0x02009A50` | map struct: u8 width, u8 height (tiles), +4 / +6 s16 camera tile relative to the area's middle, +8 ROM pointer (per area), +0xC pointer to the tilemap block |
| block +4 / +8 / +0xC | u32 offsets of three u16 tilemaps, width x height each (entries exactly as the BG wants them) |
| BG1-3 control | `1d03 3e02 3f05` in the field (char base from each), tiles in VRAM, BG palette RAM |

- Area seen: 204 x 112 (ACDC Town); three tilemaps -> BG1, BG2, BG3. Camera middle in map pixels = ((camX + width / 2) x 8, (camY + height / 2) x 8); the
  camera follows Lan / MegaMan, so that is the marker (the frame is the 240 x 160 screen around it).
- Drawn with `gfx.tilemap{ layers = ..., scale = n }` (app change 2026-12-01: layered + shrunk tilemaps, up to 512 px
  out), scale = the smallest that fits 512. Only while BG2's IWRAM buffer holds a piece of the area's BG2 tilemap: the
  PET's menu overlay passes (field tiles stay), its sub-screens (Folder...) and battles don't, and the page keeps the last
  map with a "PET open" tag.
- Cost (run.lua --ticks): ~0.13M instructions a tick on the page (reading the BG2 tilemap for the check); first draw +
  ~0.37M charged by the app.
- Regions: USA (save); Europe: the code holds the same struct / block addresses (not run, no Europe save).
- Place names: no place-name table in the ROM (names exist only inside dialogue).
- Not device-tested; areas checked: the one the save stands in, plus a PET overlay and the Folder screen.

## Redesign 2026-12-06 (mockup: art/mockup-v2.png)
- `layout.json` now comes from `python3 art/redesign.py` (reads `art/layout.base.json`, the layout before the redesign). `art/layout.py` is stale (no map / waiting), do not use it.
- `style.css` has a "redesign 2026-12-06" block at the end; `art/style.base.css` is the old file.
- Look: cream windows (orange frame), slate windows (grey frame), tab bar slate with orange top edge, yellow open tab. Map pointer is a plain circle (no white box).
- Data: no address changed. `main.lua` only adds `icon` to library rows and `libCodeList`.
- Gaps: library rows have no rarity stars (no rarity data). Not device-tested.

### Map check 2026-12-12 (BN1-4 pass)

- Struct literal `0x02009A50` sits once in the US and the EU ROM (US 0x4b0, EU 0x4b4), so the address is the same in both.
- Drawn through the app's real `gfx.tilemap` and compared with the harness screenshot: ACDC Town 204 x 112 and Lan's room 56 x 40 (US new game / save). All three tilemaps (BG1-3) are drawn, bottom first, as in the game. BG control `1d03 3e02 3f05` held in the real-world areas seen; no cyberworld capture exists for this pack (jack-in not reached), so the field gate is unverified there. The BN3 net-backdrop guard (`backdropOnly()`, skips a full-fill BG1 tilemap) is copied here too; the areas seen render byte-identical with and without it.
