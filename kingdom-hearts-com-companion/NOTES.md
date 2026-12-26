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

## Sleights, friends, World Cards and Journal

`P` is the player block (`02039CA8` USA, `0203A2B8` Europe). Offsets are the same on both releases.

| Data | Source |
| --- | --- |
| Sleights learned / still NEW | 16-byte bit fields at `P+14` and `P+24`. `tables.lua` maps bit to sleight id. |
| Sleight names | Pre-drawn sprites: three sheets, `game_data.lua` `sleightSheets`; palette `sleightPalette`. |
| Sleight description and requirement | USA table `0903BD0C`, Europe `090D15C8` (other order, see `textSlot`). |
| Friend cards held | Byte at `P+84`: Goofy, Donald, Aladdin, Ariel, Jack, Peter Pan, Beast, Pluto. |
| CARDS IN USE | `u16` list from `P+3D8` to `P+C18`. |
| World card per floor | `P+8E + 4 * (floor - 1)`, floors 1-12. Current floor is campaign `+E`, plus 1. |
| World name, art, description | 0x34-byte records at `09EF90CC` / `09F849CC`. |
| Journal unlocked / new | 32-byte bit fields at `P+3C` and `P+5C`; 238 entries over 11 categories. |
| Journal records | USA `0815574C` (56 bytes each), Europe `0887B200` (52 bytes, English is language 0). |

Checked in the harness against the game: the sleight bit order (one bit at a time), the NEW bits, friend bits,
CARDS IN USE, the floor stride, journal bit order. World Cards with several floors written into RAM gives the
grid order, the red chip for the floor Sora is on, the yellow rim for the cursor and the green path between two
neighbouring floors that both have a world; the pack follows all four. USA and Europe ROM tables hold the same
journal titles and lines, and all 73 sleight texts match between the two. A Europe new game played into Traverse Town has the same learned bits as the USA one at the same moment.
The Europe ROM rejects the USA save, so late-game Europe values were not seen live.

## Redesign 2026-12-12: the game's own menu windows

Every page copies the matching pause-menu screen (references in `art/ref/`), one art pixel per game pixel on a
248 x 216 grid.

- `art/ui.py` draws the window art (arrow title plates, rails, teal windows, deck windows, card trays with their
  filter tabs, description windows, HUD pieces, pointed tabs) into `assets/ui/`.
- `art/glyphs.py` + `art/font.py` make `KHMenu.ttf` / `KHMenuBold.ttf` (original pixel font, 7 px caps).
- `art/layout.py` places everything with absolute positions that match `ui.py`. `art/style.src.css` becomes
  `style.css` with `python3 ../skills/tools/packkit/css.py .`.
- Review Decks and Map Cards tabs filter the tray (card type / room colour); arrows page it, 12 at a time.
- The deck tray draws the game's own crown-shaped mini cards (card record `+4` tiles, `+8` palette, 16 x 32).
- Card stack capture now skips OBJ palettes 0 and 1: Sora's sprite and shadow were caught in the tutorial fight.
  Seen only in tutorial captures; check that no card piece goes missing in later fights.
- Status has the game's sleight list (type tabs, NEW stickers, the description window with its R key), the
  FRIENDS window and the padded numbers; Review Decks has CARDS IN USE; World Map links to World Cards; Status
  links to the Journal.
- Journal: the game's three menus are flattened into one list of 11 categories. Entries head with STORY / CARDS /
  CHARACTERS and page with the PAGE L / R plate, as in the game. Entries not found stay `?????????`. Card
  pictures get a drawn crown frame. Not copied: Jiminy Cricket, the character portraits on name plates, the
  Mickey-head completion marks and the World Cards backdrop painting.
- Not device-tested. Pages rendered in the engine from USA dumps; Europe's mini cards decode the same from its ROM.

Rebuild: `python3 art/ui.py && python3 art/font.py && python3 art/layout.py && python3 ../skills/tools/packkit/css.py .`
Overview: `python3 art/render.py` (needs `JAVA_HOME` JDK 17; see the script's header for `KH_ROM`, `KH_DUMP`,
`KH_BATTLE`). The `floors` and `journal-locked` tiles poke sample bytes into a copy of the dump. `tables.lua` holds the bit-to-id and category tables and is read by `game_data.lua`. The supplied save is modified: HP 999, 90 of most room cards.
