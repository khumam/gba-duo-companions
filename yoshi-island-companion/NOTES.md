# Yoshi's Island Companion

## Supported cartridge

- USA Super Mario Advance 3: Yoshi's Island, code `A3AE`, version 0 (US v1.0).
- `probe()` also checks a short ROM-code signature. Other regions, revisions and ROM hacks are rejected.
- ROM CRC32 in the research run: `40a48276` (harness copy). Not used as sole identity check.
- Source: https://datacrystal.tcrf.net/wiki/Yoshi%27s_Island:_Super_Mario_Advance_3/RAM_map

## Memory map (USA; harness-confirmed)

| Address | Type | Meaning | Evidence |
|---|---:|---|---|
| `0x03006ACE` | u16 | Current star points, stored as points × 10; HUD shows `/10`, max 30 | Wrote `0x012C`; in-game HUD displayed 30 |
| `0x03006AD6` | u8 | Current red-coin count; max 20 | Data Crystal; counter tested in memory |
| `0x03006A9A` | u8 | Current flower count; max 5 | Data Crystal; score formula corroborated |
| `0x0300627E` | u8 | Lives | Data Crystal; read from initial 3-life save |
| `0x0300628A..92` | 9×u8 | Special item IDs (0 empty; 1–9) | Data Crystal item table; live IDs not all verified on HUD |
| `0x03006B08..` | u8 | Per-level high scores, 12 bytes per world; 10 slots/world | ROM disassembly of score total (`0x080F9B0A`) and display indexing (`0x0800FB20`); wrote varied values and verified on SCORE screen |
| `0x03006B6D..` | u8 | Clear flags, 12 bytes per world; bit 0 indicates cleared; other bits carry medal state | ROM disassembly (`0x0800847A`, `0x080044F4`); flags also documented by Data Crystal at `0x03006B6E` (one-byte discrepancy; pack uses observed base `0x03006B6D`) |
| `0x0300633C` | u16 | Current world index × 2 | Harness: World 2 gave 2; World 3 gave 4 |
| `0x0300633E` | u16 | Current level index × 2 | Harness: 1-2=2; 1-3=4 |
| `0x03007240` | u32 | Field-state pointer; equals `0x0300220C` while playing a level | Captured in field vs map RAM dumps |
| `0x03006D70` | u32 | Map-state pointer; equals `0x0300220C` on world map | Captured in field vs map RAM dumps |

Score formula in RAM (`0x080F9B0A`): sum ten byte scores per world; game labels a score of 100 as PERFECT. Score book slots 0–7 are 1–8, slot 8 is EXTRA, slot 9 is BONUS; worlds stride 12.

## Pages

- Collection: in a level, LIVE score estimate plus stars / red coins / flowers; on the world map, the BEST saved score of the level under the cursor (`0x03006B08 + w*12 + l`, gated by its clear flag). Milestone alerts while level counters increase.
- Score Book: six worlds, clear state, high scores, selected level detail, perfect / total summary.
- Item Box: nine slots and names, read-only. Special item use is deliberately not exposed until every item's runtime semantics are verified.

Items and score/clear flags are readable; no memory writes are included. This avoids corrupting scores or consuming items without in-game verification.

## ROM graphics (drawn at runtime, nothing shipped)

Found 2026-11-30 in the harness: Select during a level opens the game's status screen (STARS / COINS / FLOWERS + item bar).

| What | Source | Draw |
|---|---|---|
| Status icons (star, red coin, smiley flower) | BG3 sheet, LZ77 `0x0826DC84` (128 tiles), palette `0x082D57FC`. Tiles: star 48,49 / 08,18; coin 4C,4D / 2F,3F; flower 4A,4B / 25,35 | `gfx.decode` 128x64; layout crops 4 tiles (`.gi`, offsets in CSS). Colour 4 is opaque black, so they sit in black panels |
| HUD smiling star | OBJ sheet, LZ77 `0x082AF690` (256x256, 2D), palette `0x082D289C` (level OBJ bank 2), at (80,80) | `gfx.decode` 256x256; `.oc` window |
| Item icons 1-9 | Raw OBJ at `0x0827D87C`, 16 tiles per row; item k = column c, top tiles 2c (item 2 reuses column 0's top), bottom 16+2c. Column/palette per id: 0/2, 1/2, 2/0, 3/0, 4/0, 5/0, 6/0, 7/0, 6/1; palettes bank0 `0x082D437C`, bank1 `0x082D419C`, bank2 `0x082D41BC` | `gfx.sprite`, two 16x8 parts. Checked against the item bar with every id written to `0x0300628A` |

The status bar's own coin / star / Yoshi (LZ77 `0x082718B8`) sit on opaque white, so they aren't used. `assets/_preview/` holds
Python renders of the same args for `preview-pack.sh` only: keep it out of the release zip. Drawn PNGs in `assets/ui/` stay
as fallbacks when `gfx` fails. Not device-tested.

## Verification

- Headless mGBA harness, US ROM only; screenshots: `art/ref/`.
- Read-only score writes were tested in a disposable harness run and matched the game's SCORE screen.
- `lua test.lua`: self-check passes for ROM probe, title wait, level/map gating, score fields, selected world/level/item, alert, and bounds.
- 2026-11-30 polish pass (ui-principle): sources regenerated (layout.json / style.css were older than art/), book frame redrawn at its CSS size (234 x 180 ap), duplicate headings and the read-only sentence removed, status chips instead of captions, bevelled wells, perfect-star badges on score tiles, empty item slots as bare wells.
- `preview-pack.sh`: all three pages rendered with no warnings; overview in `../overview/yoshi-island-companion-overview.png`.
- Not device-tested. Score changes are estimates while in a level; the saved best score updates only after game completion.

## Limits / next

- No player save was present. Harness reached 1-1; later screen captures were produced by writing clear flags into a disposable RAM snapshot, not by playing the levels.
- Item IDs and names follow Data Crystal's USA RAM map; effects need live inventory verification. Icons are drawn from the ROM at runtime (see ROM graphics).
- Multi-region support is not implemented. Add a separate address table and prove it against each region/revision before adding match codes.
