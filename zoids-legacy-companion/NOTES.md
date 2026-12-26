# Zoids Legacy Companion

Supports Zoids Legacy (USA), game code `AZ2E`, CRC32 `302E75F3`. Import the pack with GBADuo's companion pack importer. The pack reads the running emulator. A save file is optional. Settings controls the formation shortcuts on Zoids Status for the current companion session. Game Changes shows and manages the GBADuo write permission for gameplay actions such as item use. The Items page reads live stock and uses verified consumables with that permission.

The [mockup](art/mockup.png) was made before implementation using the game's Status window as a reference. It captures the pale green panels, graphite outlines, purple headings, and a flat teal background. The updated layout follows the Zoids and Pilot tabs in the native Status menu. The [Thor upper-screen capture](art/ref/thor-upper-zoids-list.png) and the native menu captures in the same folder are design references.

## Memory map

| Address or record offset | Meaning |
| --- | --- |
| `03000B5C` | Story task pointer. Zero at the title and name confirmation. Points to `03000054` after accepting the pilot name and after Resume. |
| `020281F0` | Six live formation positions, with one-based roster indices and zero for empty slots. |
| `02021958`, stride `70` hex | Zoid roster. The starter in a fresh game occupies roster record 1 and formation position 2. |
| `+00`, `+02` | Model ID (u16), assigned pilot roster index (u8). |
| `+06`, `+3A`, `+3E` | Current roster HP, maximum HP, EP. |
| `+0A`, `+0E`, `+10` | IV, current CP, TP. |
| `+38`, `+39` | Size and CLV, one byte each. |
| `+3C`, `+40`–`+4C` | DCP, GEP, SP, MM, DF, AM, SR, max CP in that order. |
| `02027378`, stride `40` hex | Pilot records indexed by the assigned slot, with a one-based character ID at offset zero. |
| `02021774` | Player name, up to eight full-width Shift JIS characters. |
| `020282E8` | Gold (u32). |
| `087EDD58`, `087EDFB8` | Model and pilot name pointer tables. |
| `087AA710` | Model OBJ graphics pointer table. Sprites decode from LZ77 4bpp tiles and the first palette in each model block. |

## Verification

- New Game without a save stays on Waiting at the title and name confirmation. Status becomes available once the name is accepted. The native Status screen after the tutorial shows Saberlion at 135 / 135 HP, 20 EP, size S, and 2,000 G.
- Resume with the supplied save exposes the six BerserkFury Z entries in the same order as the native Status menu. Pilot names agree across all six entries. First entry shows Leena, 2098 / 2098 HP, 56 EP, and size L. Extended values in the native detail screen agree with the pack.
- Formation order was also tested by moving the starter from position 2 to position 1 in live RAM and checking the native Status menu. The HP and gold offsets were tested by changing scratch RAM and opening the native menu.
- Saberlion and BerserkFury Z graphics and palettes match their captured OBJ tiles and palette RAM. All 151 model blocks have the expected tile and palette headers.
- Status and Team use roster values and the stock model palette. The Weapons view under Status → Zoids shows all eight native slots and the selected weapon’s Attack or Assist panel. Values follow the hangar menu and include the equipped Zoid’s upgrades, assigned pilot, load, and level. Battle-only modifiers are outside the Status readout.

## Items

The nine entries in the native Item-List are read from one-byte counts at `020217F4 + ID` and named from the ROM pointer table at `087EEE10 + ID × 4`. Empty counts are omitted. The pack also shows the empty inventory from a fresh New Game.

Use CA Ion S, M, L, and ZC Promo from the companion while the game's main START menu is open. Select an active formation member as the target. Each successful tap consumes one item and applies the native amount, capped by maximum HP. The action rechecks the scene, target identity, live inventory, and game write permission. Full HP leaves stock unchanged. CA Ion can be used at zero HP, as verified in the native menu.

| Item | ID | Effect |
| --- | --- | --- |
| CA Ion S | 3 | 50 HP |
| CA Ion M | 2 | 150 HP |
| CA Ion L | 1 | 300 HP |
| ZC Promo | 4 | Half of maximum HP, rounded down |

React U., ShockWav, CCleaner, Evactn U, and RTans U use native menu confirmation. Choose the item and target from the game's battle item menu, or open the game's Yes/No travel prompt after choosing the destination. The companion identifies the native item, then **Confirm in game (A)** sends one normal A-button press through `input.confirm()`. Game Changes permission and an engine build with the new API are required. The game validates the target or destination, applies the effect, and spends the item. The companion reads the updated stock.

The battle selection is checked using the native target selector's callbacks, cursor at `03001154`, and live item IDs at `020322A8`. Travel confirmation is checked using the native dialog handler and mode. A mismatched item, an invalid return prompt, or a missing count cannot queue a confirmation.

The native menu was checked with nine distinct stock counts to verify slot order. Native use was checked with CA Ion S/M/L and ZC Promo, including an odd maximum HP, healing at zero HP, and capping recovery. The companion action was replayed through mGBA and the game showed one remaining CA Ion S and 1050 HP. Scratch tests also covered full HP, empty stock, a stale target, a native submenu, and a denied write.


The companion Lua and native scripting engine were run together on desktop mGBA. In scratch battle fixtures, React U. (Freeze), ShockWav (Confusion), and CCleaner (pilot inactivity) each went from 2 to 1 after a successful native confirmation. Targets without the relevant effect kept their stock of 2. Evactn U and RTans U went from 99 to 98 on successful travel and return. A denied permission, a mismatched item, selecting No, and trying RTans U without a saved point preserved stock. Battle ailments were seeded only in the scratch harness.

Waiting has no navigation. The overview was rendered with the GBADuo Compose UI engine at the Thor viewport size. The upper-screen screenshot was captured on the Thor. The expanded companion was verified in the desktop emulator and UI render harness.

## Expanded menu mapping

| Address or record offset | Source |
| --- | --- |
| Zoid `+52 + 4 × slot` and ROM `087EE170` | Eight equipped weapon IDs and their name pointers. |
| Pilot `+04`, `+30`–`+32`, `+34`–`+3C` | EXP, level, Organoid, growth type, and signed correction percentages for HP, MM, SR, HR, DCP. |
| Pilot `+08`–`+11`, `+12 + 2 × slot` | Ten skill IDs and their amounts. |
| `087B77C8`, `087A1F30`, `087EF2D0`, `087EF370` | EXP thresholds, growth type names, skill names and skill descriptions. |
| `087ADBB8`, stride `40` hex | Native pilot portrait tile and palette pointers. Each face uses four 1D OBJ blocks. |
| `02021858`, `087B1E04`, stride `0C` hex | Acquired ZI Data bits and manufacturing recipes. Recipe offsets 0–2 are base and parts, offset 4 is cost. |
| `020217FE + ID`, `087EEE60`, `087EEFC8` | Part stock (IDs 1–89), names and descriptions. |
| `020281F6`, `020282E0`, `087EF130`, `087EF200` | Ten deck slots, unlocked command bits, command names and descriptions. |
| `020217B4`, `020217C8` | Discovered Zoid and character bits. |
| `087A3A64`, `087A3D24` | Native database model families and character series order. |
| `087F26C8`, `087A3660`, `087F2928`, `087A38C0` | Zoid profile and lore, character profile and biography pointer tables. |

Compared the native menus with snapshots from the supplied save and from New Game without a save. Leena's level, EXP, five corrections, and five skills agree with the native reader. New Game reports one Saberlion in position 2 and 150 EXP to the pilot's next level. The supplied save reports 106/151 Zoids and 74/75 characters. Changing an individual recipe bit, part stock byte, deck slot, or database discovery flag in isolated scratch RAM updates its corresponding page. The added views read state and change the companion selection only.

## Weapon details

The eight live slot IDs are read from `02021958 + (roster slot − 1) × 70h + 52h + (weapon slot − 1) × 4`. The name pointers start at `087EE170`. Each weapon record at `087B2524 + ID × 18h` holds the native type flags, attributes, target range and mode, stats, costs, and optional effect. The panel follows the native Status calculation at `080E59BC`, including upgrade AT, excess CP, pilot level and hit corrections, accuracy caps, and EP reduction skills. Assist records use their own stat labels, target, costs, and active/passive mode.

Verified against ten records captured at the native weapon renderer in mGBA. This includes Armor Plus and Full Armor, 12-Missile, Diffuse P., and S Lsr Claw, with a second scratch fixture that changes pilot skills, level, and CP. Smoke Unit was checked from New Game without a save. All modifications to live game memory for verification occurred only in the scratch emulator. The companion's Weapons view reads and calculates data locally.

## Wide view

Settings → WIDE VIEW cycles OFF, ON, and XL. The read-only game script uses the full terrain metatile grid and actual BG0 camera, so the map edge stays fixed when the viewport reaches it. The field renderer at `0809D5F4` reads the grid pointer at `02032E88`, metatile definitions at `02032E90`, and dimensions in 8-pixel tiles at `020324A4`. The camera origin is held in 24.8 fixed-point pixels at `03000054` and `03000058`. BG0 scroll resolves frame lag and nine-bit wrapping. The extension draws field terrain in compatible towns and interiors. The overworld uses additional scrolling layers and stays in the original viewport. The native picture continues to show characters, battle, and UI in its original viewport.

The native GBADuo renderer was checked against mGBA frames from a fresh town and from the sample save in a lab and a second town. The XL seam matched 99.9–100% on these exploration frames. The hook returned no world for the overworld, pause menu, and battle fixtures.

## Pane weights (ui-principle 7c, 2026-12-06)

List | detail panes no longer read 1:1. Each `catalog status-pair` carries a weight class (style.css, end of file):
`w23` list 2 : detail 3 (Status Zoids, ZI Data Data, Dbase Zoids Data), `w32` 3 : 2 (Status Weapons, ZI Data Parts,
Commands Deck), `w12` 1 : 2 (Status Pilot, Dbase Characters). Items is 3 : 2 (`.inventory` / `.item-inspector`).
Rendered with the real engine for the default tab of each page and for Items; the tab variants Pilot, Weapons, Parts,
Command List and Characters were not rendered (the preview kit did not apply the tab state). The Team page keeps its
six equal cards (repeated components).

## Redesign 2026-12-06 (art/mockup-v2.png, applied)
- Nav: STATUS / TEAM / ITEMS / PILOT / MORE + gear. MORE is a new page of launcher tiles (ZI DATA, WEAPONS, COMMANDS, DATABASE, PARTS, PILOTS); those pages keep their old list + inspector layout (restyled by the shared CSS only).
- Status (zoid) and Pilot are bento pages with a < > pager over every owned Zoid / pilot (`zoidSlot` / `pilotSlot`); Weapons view keeps the old weapon panel with a "< STATS" button. Team is a 3x2 formation grid (tap opens that Zoid's Status) with the selected pilot's portrait. Team strip default is now OFF (the pager replaces it).
- layout.json is generated: `python3 art/layout.py` (reads art/layout.base.json, the pre-redesign layout). Overview: `python3 art/render.py` (needs /tmp/zl/zl.gba and /tmp/zl/c/*.bin from art/harness/continue.steps).
- Not device-tested. Mockup swap/set formation buttons were NOT built (no verified formation write). MORE icons are drawn originals (assets/ui/i-*.png). Zi Data / Commands / Database restyled too (layout.py catalog(): segmented tabs, accent-fill list, hero + facts + description windows); Lua data untouched except UI flags hasFacts/hasExtra.
