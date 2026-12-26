# Harvest Moon: Friends of Mineral Town companion

The pack matches the USA ROM (A4NE, CRC32 8E923168) and the European ROM (A4NP, CRC32 F50F82AD). Both use the same RAM structures. The fingerprints in `main.lua` cover the tool, food, article, fish-name and Town Map tables, whose ROM addresses differ between builds. The ROM icon bank shifts by 0x5C in A4NP.

## Live data

`save.lua` walks the native EWRAM heap from `0x02001F10` and validates the allocated `GameStateSaveImage` before reading it. A new game in the harness uses `0x020025D8`; the loaded Kakari save uses `0x02004E0C`. Released heap blocks and title screens show the waiting state. Open lets you view the pack pages while waiting.

| UI | Save-relative fields |
|---|---|
| Clock | Weather at `0x08`, encoded year at `0x10`, packed season/day at `0x11`, packed hour/minute at `0x12`. The Sunday-based weekday uses 30-day seasons. |
| Farm, wallet and family | Farm at `0x14`, horse flag at `0x24`, horse at `0x28`, wallet at `0x1AA8`, farmer at `0x1BD8`, power berries in the farmer's word at `+0x44`, dog at `0x1C70`, and spouse state at `0x1CD4` plus the bachelorette's offset. |
| Rucksack | Equipped tool at farmer `+0x5C`, rucksack at `+0x60`. Stack bytes are tool ID and quantity. Item bit 0 identifies an article, bit 1 identifies a wrapped gift. Slot counts are stored separately for tools and items. |
| Livestock | Coop at `0x410`, barn at `0x5F0`. Read occupancy and species from the slot header. Affection is the actor word at `+0x18`, bits 13–20. Health uses bits 6–7 at actor `+0x1C`. |
| Harvest Sprites | Seven records from `0x1CD4 + 0x33C` with a stride of `0x24`. Read friendship, three work experience values, active task and days remaining. |
| Memo | Product totals from `0x58`. The 59 fishing records begin at `0x2C80` and store count and largest size in centimetres. The first eight entries have no fish length. Minigame scores are packed in the first word and the Frisbee distance is in the dog record at `+0x2C`. Income and expense maxima combine the latest daily or seasonal entry with the stored maximum. |
| Maps | Read live map IDs and Q16 coordinates from the world's player/dog/horse entities. When the game switches to a menu, fall back to the locations saved by those entities. The Town Map uses the ROM's native area table. The Farm Map draws native soil, crops, buildings and exterior styles from the current field and farmhouse records. The player, dog and horse markers share its zoom transform. |

The original Memo screen repeats the Harvest score under Animal Husbandry on both ROMs. The companion reads the distinct Animal Husbandry record. The Frisbee result is formatted as decimal metres.

Cure clears only the sick flag and days-sick counter. Max Hearts changes only the affection field, up to 250 points. Both actions address the physical slot, including when earlier slots are empty.

## Dynamic Farm Map

The farm view builds the game's 64 × 44 map cells at runtime by unpacking the player's ROM archives and overlaying the 43 × 25 plots at save offset `0x9DC`. It selects the native winter tiles and palette, the current farmhouse, coop and barn upgrades, and the window, mailbox and doghouse styles. The original Farm Map uses the same icon for several crop stages. The pack follows that behavior and preserves the full 512 × 352 image for zoom. A previously captured map is available as the fallback on app builds without layered tilemap rendering.

For A4NE and A4NP, the three reconstructed tilemaps and their tile graphics matched native VRAM byte for byte in four harness scenarios: the original save, changed soil and crop cells, winter with different exterior styles, and upgraded buildings. The pack generated the same images from RAM dumps taken before and after opening the original Farm Map. New Game also produced a map.

## Verification

Use `skill/tools/harness/play.py` with the ROM and a copy of `harvest-moon-friends-of-mineral-town.3592.sav`. The existing `art/base.steps` loads Data 1 into the farmhouse. START opens the diary. Right twice opens the Town Map tab and Right five times opens the Memo tab. Inside Memo, Right advances from Shipped to Fishing to Other. The original screens are in `art/ref/`.

The harness verifies new and loaded games on both ROMs and compares the original Town Map and Memo with the memory readers. A changed date and weather rendered as Summer 12, Sunday, 1:40 PM and rain in both original menus. The original fixture shows Jack on Kakari Farm, 617271G, an Invitation and eight animals in each housing. Scratch replays verified the fishing size, sparse livestock slots, unaffected neighbouring bits after Cure and Max Hearts, and the new gold balance. The GBADuo renderer checked the pages, both zoom controls and the action dispatch paths on the desktop.

The structural reference is the [matching Friends of Mineral Town decompilation](https://github.com/mineraltown/fomt/tree/multi-language), particularly `game_state_types.hh`, `heap.cc`, `animal.hh`, `town_map.cc` and `records_screen.cc`.

## Game icons from the ROM (2026-11-22)
All icons are drawn at run time with `gfx.decode` from the player's ROM (A4NE and A4NP; unindexed icons use the drawn PNGs in assets/ui). Nothing of the game's art is shipped
except the two map pictures (see above). `icons.lua` holds only ROM offsets (tile data + 16-colour palette), found by driving the game:
- tools: id 0x100-0x150, shown in the Rucksack BG1 tilemap (2x2 tiles, palette bank per slot) -> `art/tools/iconscan.py tools`
- items: id 0-170, 16x16 OBJ sprites in the Rucksack items panel -> `iconscan.py items`
- shipped list (Memo): the same icon bank, one run per entry with only that entry unlocked -> `shipscan.py`
- portraits: Earnings pages (Jack, Popuri, Spunky, Speedy, chicken, cow, sheep, sprites), heart (8x8 BG tile) and berry; map markers from the World Map OAM -> `pagespr.py`
No pointer table into the icon bank exists in the ROM (searched as absolute, relative and by item-table field), so the offsets are a lookup table of observed values; the item table's
third / tool table's middle field increases with the icon address but is not an index.
Still drawn by hand: crown, gift fallback, fish, nav-bar icons, empty heart (recoloured from the real heart). `art/build-overview.sh` rebuilds the overview (preview data uses `gfxmock`; keep `assets/_preview` out of the zip).

The Rucksack displays the active tool separately. Equipping verifies the selected slot and commits the exchange with one permission-checked write while preserving all intervening bytes.

## Redesign 2026-12-06 (mockup `art/mockup-v2.png`)

Style + layout only. The Lua files are unchanged: same addresses, same snapshot fields.

- Paper look kept. Bento windows with big values (`tag` labels, `focal` numbers), bigger nav and pills.
- Farm: gold + clock windows, a row of family cells (portrait, name, hearts), strip of Animals / Shipped (/ Sick). The `where` field only exists on the Maps page, so it is not on Farm.
- Rucksack: tool and item grids, "Equipped" strip (the tool the game has equipped; taps still open the equip / tool sheets).
- Barn: pills + list + side windows (count, SICK). Hidden on the Sprites tab.
- Maps: legend is now a window; zoom keys unchanged.
- Memo: KINDS / TOTAL window beside the Shipped list (`memo-sum`).
- Waiting: two centred lines, no box.
- Build: `art/build-overview.sh` (needs `/tmp/hm/hm.gba` + `/tmp/hm/run/itd.bin`, JDK 17). Backups: `art/layout.base.py`, `art/layout.base.json`, `art/style.base.css`. Builder of the mockup: `art/mock/build.py`.
- Not device-tested. Not committed.
