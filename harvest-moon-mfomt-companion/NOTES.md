# Harvest Moon: More Friends of Mineral Town companion

The pack matches **USA BFGE v0, CRC32 1736B957** and uses GBADuo 1.0.5 or newer. The [Friends of Mineral Town pack](../harvest-moon-fomt-companion/NOTES.md) provided the starting layout and the structure of the live readers. The BFGE naming screen, Diary, Rucksack, World Map, Farm Map, Earnings and Memo supplied the paper texture, window colors, icon placements and content order. The pack draws portraits, item sprites and maps from the running ROM.

## Live addresses

The active scene pointer at `0x0300040C` identifies the BFGE scene through vtable `0x080EE138`. Scene offset `+0x358` holds the active farm model. The reader validates the EWRAM bounds, allocated heap block, model size and live bag metadata. The model began at `0x020025D8` in a fresh farm and `0x02004E0C` after loading Diary Data 1.

| Screen | BFGE addresses |
|---|---|
| Waiting / Farm | Model name at `+0x14`, farmer at `+0x1BE8`, wallet at `+0x1AB8`, clock at `+0x08` and `+0x10..0x13`. Power Berries are in farmer `+0x44`. Dog at `+0x1C80`. Horse presence uses bit 10 at `+0x24` and the horse model starts at `+0x28`. |
| Rucksack | Active tool at farmer `+0x5C`, bag at `+0x60`. Tool, food and article names come from ROM tables `0x080F305C`, `0x080F6228` and `0x080F8648`. The 106 article icon entries were matched individually to BFGE Rucksack OBJ tiles and palettes. |
| Livestock | Coop at `+0x420`, barn at `+0x600`. The 0x30/0x3C slot records carry occupancy and barn species. Affection is actor `+0x18`, bits 13–20, and health is actor `+0x1C`, bits 6–7. |
| Harvest Sprites | Seven 0x24-byte records starting at `+0x2028`. Friendship at actor `+0x08`, work experience at `+0x14..0x16`, task/remaining days at `+0x1A`. |
| Maps | World vtable `0x080EE404`, player actor vtable `0x080EEB98`, native map marker area table `0x08106028`. The live world actor provides map and Q16 coordinates. The saved model location supplies coordinates when the field world is suspended by a menu. Farm Map reads the 43 × 25 plot model at `+0x9EC`, house styles at `+0x1F4` and the coop/barn upgrade flags. |
| Memo | Shipments at `+0x58`. Fishing at `+0x2CBC` with 59 eight-byte records and names from `0x0810C6F0`. Records use the packed first model word, dog `+0x2C` and wallet history/maxima. |
| Farm Degree | Ten native BFGE scoring routines selected by the Memo dispatcher at `0x080CDE54`. The game adds the individual displayed scores at `0x08075B96` and displays that sum as Total. |

Game Changes in Settings controls permission to swap the equipped tool with a Rucksack slot. Family displays the farmer and pets. Dog Disk uses a decimal-metre value from the distance field.

Farm Degree evaluates the score routines from the matched ROM against an immutable copy of the live farm model. The evaluator has a private stack and a fixed per-tick instruction allowance. It publishes the categories and sum together after a complete pass. It never opens the game's Memo or writes to game memory. A first visit displays a calculation message while the initial snapshot is processed.

Each Farm Degree category uses the 16 × 16 OBJ tiles and palette matched against BFGE Memo VRAM and OAM. Total follows the native text-only row.

## Verification

- `art/harness/newgame.steps` starts a farm with no save. Cold boot and the naming screen showed the waiting panel. At the farmhouse, the model showed AA, A Farm, 500G, and Spring 2, Monday, 6:00 AM. A Diary save created from that run also reopened into the live panel at its relocated heap address.
- Scratch emulator RAM replays matched the native Silver Sickle, Hoe, Pink Cat Flower and Turnip slots, a modified wallet of 1234567G, livestock occupancy and affection, and Memo values of 112 Turnips, five Pirate Fortunes and nine Rock Trout with a 36 cm maximum.
- Compared every Farm Degree row in the native menu against the companion on three BFGE scenarios. New Game reached 11 points without a save. A progression fixture reached 240 points, including 16 Shipment, 23 Fishing, 42 Animals, 50 Building, 71 Tools, 33 Letters, 2 Events and 3 Heroine. A separate fixture reached 41 points with 20 People and 10 Cooking. Reloading the new farm from Diary Data 1 also returned 11 points.
- All three Farm Map tilemaps and their tiles matched native VRAM for a fresh farm, modified field cells and a winter farm with upgraded buildings. The World Map uses the corresponding BFGE ROM layers and draws markers separately.
- The GBADuo Lua sandbox and Robolectric renderer were exercised on desktop. The screenshots cover the Thor layout and a 360 dp-wide layout. A physical device was not used.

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
- Degree: 2-column grid of windows (icon, name, pts); the Total row is the last cell. Shipped shows KINDS only (no total / seen fields in this pack's Lua).
- No OPEN button on the waiting screen: this pack has no `openEarly` flag.
- Build: `art/build-overview.sh` (new-game dump, see `art/harness/newgame.steps`: `/tmp/hm/mf.gba`, `/tmp/hm/mrun/ng.bin`). Overview is a new farm, so lists are mostly empty. Backups: `art/layout.base.py`, `art/layout.base.json`, `art/style.base.css`. The mockup (`art/mockup-v2.png`) is made by `../harvest-moon-fomt-companion/art/mock/build.py`.
- Not device-tested. Not committed.
