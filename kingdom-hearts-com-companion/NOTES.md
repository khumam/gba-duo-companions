# Kingdom Hearts: Chain of Memories Companion

Supports the USA ROM (B8CE, CRC32 D031CE67) and the Europe ROM (B8CP, CRC32 772D97FB). Scope is Sora's campaign. The UI and built-in card text use English. The Europe release stores custom deck names as one-byte text. The USA release stores them as UTF-16. The pack reads live data and requests no memory-write permission.

## Data

| Data | Source |
| --- | --- |
| Level, max HP, CP, EXP, next-level EXP, Moogle Points, equipped deck | Live player block at `02039CA8` in USA or `0203A2B8` in Europe. Field HP is at player block minus `C6`. |
| Three deck slots | Player block plus `138`. The stride is `E0` bytes. Card IDs refer to ROM records. Uses the game's cached deck total for the CP and card count displayed in Review Decks. |
| Cards | ROM records at `08F70AC0` in USA or `08F81A98` in Europe. The data includes a native name, type, value, illustration and palette. |
| Map Cards | Per-value stock bytes at player block plus `C18`. Names, colors, descriptions and artwork come from each region's ROM tables. Room-card totals exclude story keys. |
| Battle | The battle renderer uses Mode 2 with 1D object tiles. Battle HP and maximum HP are at offsets `2C/2E` from the live HUD pointer at `02033E7C`. The live card stack combines its OAM, tile, and palette data. The visible remaining-card count and current and upcoming values are matched to ROM digit glyphs. Values can be absent during animations. |

The supplied USA save has modified stats and 1,888 ordinary room cards in RAM. The in-game stock counter displays the final two digits. This pack shows the full total and the exact per-value counts.

## Checks

- USA save replay shows Sora level 4, HP 999, and the equipped Deck 2 with 31 cards and 1,408 CP. Removing one 4-value Ultima Weapon in the game changes Deck 2 to 30 cards and 1,369 CP. The pack reads the change directly.
- Fresh USA and Europe introduces the 15-card starter deck at 261 CP from live RAM. Fresh battle replays on both releases verify the native card stack and numbers. In USA the stack moved from 23 to 22 to 19. A separate scratch RAM probe changed the actual battle HUD to 20/80 HP and the pack read the same values.
- Battle opens on entry, leaves the other tabs accessible and returns to the previous tab once the arena closes. Harness fixtures exercised both regions, including an English Europe Map Card record with injected stock in scratch RAM to check its localized ROM pointers.
- Fresh USA and Europe replays and a continuing USA replay show the first floor without opening the pause map. Moving through a door in the USA replay updates the room name and marker. Controlled RAM fixtures render all 14 Sora floors on each supported ROM.
- Rendered at the Thor display size with the Android companion renderer. Device testing is pending.

Regenerate `layout.json` with `python3 art/layout.py`. Use `art/load-us.steps` with the headless harness and a copy of the matching USA save to reach the field. Use `art/battle-new-us.steps` on a new USA game for the opening fight.


### Live startup and native sprites

The early field's display layers can identify the first room while the
scene pointer is idle. Valid Sora stats open Status there without
a save. The native sprite decoder requires an explicit palette bank
for each portrait part. Sora uses bank zero from the ROM palette;
deck and map art use their ROM descriptors, and the battle stack
uses live OAM, VRAM and OBJ palettes.


### World Map and Battle

The companion builds the current floor as soon as the game initializes a
room. It follows the native floor graph in ROM and reads the current room and
door progress from live game RAM. Room tiles and palettes come from the ROM.
The companion map updates during gameplay and supports pan and zoom.

Battle accepts its normal background configuration or a recognized
live deck-counter glyph in OAM/VRAM while the arena's HP is valid.
Automatic entry retries until the selected page reflects Battle, and
the slot remains visible and disabled outside a fight.

## Redesign 2026-12-06 (mockup `art/mockup-v2.png`)

Style + layout only. `main.lua` unchanged: same addresses, same snapshot fields.

- 5-tab nav: Status, Decks, Cards, Map, Battle (cobalt tabs, selected = cobalt fill + gold border).
- Pages built from windows (`plate`, `window`, `tag` helpers in `art/layout.py`).
  - Status: Sora hero, HP, Max CP, EXP + NEXT, Moogle pts, Equipped strip (hidden when `$equipped` is nil).
  - Cards (map cards): 4-col tray + detail with art, stock by value, description.
  - Map (world): same layout as Sword of Mana; small - / + zoom keys, room chip.
  - Battle: HUD window, card stack, CURRENT / NEXT windows.
  - Waiting: two centred lines, no box.
- Build: `python3 art/layout.py` (writes layout.json), `python3 art/render.py` (overview PNG; needs `JAVA_HOME` JDK 17, `/tmp/h/kh.gba`, `/tmp/h/kh/field.bin`).
- Backups of the pre-redesign pack: `art/layout.base.py`, `art/layout.base.json`, `art/style.base.css`.
- Preview quirks: this save has `stats.equipped` = 12 so `equipped` is nil and the Equipped window is hidden; Battle tile uses sample values and the Sora sprite as stand-in card art.
- Not device-tested. Not committed.
