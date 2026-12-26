# Pokemon FireRed Game Menu (0.1.2)

A simple companion: the second screen shows the game's own menus, with the game's layout, colours, fonts and
sprites, all drawn from the player's ROM at run time. No art is shipped. The only thing added is the tab row
(one game window with the game's cursor). US / Europe FireRed (BPRE), both 1.0 and Rev 1.
**Not yet played on a device.**

The older `pokemon-firered-companion` pack is separate and untouched.

## Pages

| Tab | Game screen it copies | Taps |
|---|---|---|
| POKéMON | party menu, then SUMMARY (INFO / SKILLS / KNOWN MOVES) | slot -> menu -> SUMMARY / SWITCH; page dots; a move; picture = next Pokemon; CANCEL |
| BAG | BAG, three pockets; TM CASE and BERRY POUCH | pocket name, arrows, the bag; rows; list arrows; a second tap on TM CASE / BERRY POUCH opens it |
| POKéDEX | list and entry | rows, page arrows; entry: picture or NEXT DATA = next seen, CANCEL |
| CARD | Trainer Card, front and back | tap turns it over |
| MAP | TOWN MAP | a place names it |
| OPTION | OPTION | values write when GAME CHANGES is on; WIDE VIEW OFF / ON / XL |
| BATTLE | none: a command screen in the game's windows (in a battle only; CARD and MAP make room for it) | FIGHT / BAG / POKéMON / RUN, the four moves, BACK, POKé BALL (opens the bag on its balls); a card opens that Pokemon's summary |

The player's window frame (OPTION > FRAME) is used by the windows the pack draws.

## Battle screen

Same command-screen layout as `pokemon-emerald-simple-companion`, drawn from FireRed's own pieces. 240 x 176
(BATTLE and OPTION are taller than the other pages).

- Two cards, foe left, own right: icon, name, gender, level, types, HP bar and numbers, EXP (own), ability, held
  item (own), ATK / DEF / SPA / SPD / SPE. A raised stat is red with `+n`, a lowered one blue with `-n`;
  accuracy / evasion stages show beside the ability. A caught ball on a wild foe.
- Double battle: each card splits in two (icon, name, level, HP, status, stages only).
- Commands: FIGHT and POKé BALL, then BAG / POKéMON / RUN; after FIGHT the four moves (type, PP, power,
  effectiveness) and BACK; at any other time the game's message.
- POKé BALL shows the count of all balls and is grey in trainer, link and double battles or with no ball.
- Pokemon Tower ghost without the SILPH SCOPE: the card says GHOST / ????? and has no summary.
- No battle page in the Safari Zone, the old man's lesson or the POKé DUDE's.
- The foe's exact HP, stats, ability and a move's effectiveness are more than the game's screen tells.

## Files

`main.lua` (pages, taps), one module per screen (`party`, `summary`, `bag`, `case`, `dex`, `card`, `map`,
`option`, `battle`), `game.lua` + `entities.lua` (Wide view, taken from `pokemon-firered-companion` without its
Ambient look), `rom.lua` (every address, both releases), `window.lua` (game windows), `gfx.lua` (ROM fonts,
canvas, sprites), `data.lua` (party, save blocks, SWITCH). `art/layout.py` writes `layout.json`;
`art/style.src.css` -> `style.css` (`skills/tools/packkit/css.py`). `art/ref/` has the game's screens the pages
copy. `art/harness/newgame.steps` boots a new game with no save.

## Two releases

RAM is the same in 1.0 and Rev 1; ROM tables and code moved. `rom.lua` holds a pair per address. The pairs were
cross-checked by comparing the bytes (or what the pointers lead to) in both ROMs, which caught two wrong 1.0
addresses (ability descriptions, map section names). The pairs that still differ byte for byte are code, object
graphics the two releases draw differently, or tables whose own bytes were checked separately.

## RAM

| Address | What |
|---|---|
| `0x03005008` / `0x0300500C` | pointers to save block 1 / 2 (move around: read them every tick) |
| `0x02024029`, `0x02024284` | party count, party (6 x 0x64) |
| `0x02036E38` bit 0, `0x02036DFC` | player object exists, map header of the current map |
| `0x030030F0` +4, +0x439 | main callback (overworld), in-battle bit: SWITCH only on the field |
| SB1 `+0x290`, `+0x0EE0`, `+0x1200` | money (XOR key at SB2 `+0xF20`), flags, game stats |
| SB1 bag pockets | quantities XOR the low half of the key |
| SB2 `+0x00, +0x08, +0x0A, +0x0E` | name, gender, trainer id, play time |
| SB2 `+0x13, +0x14` | button mode; options (bits 0-2 text speed, 3-7 frame, 8 sound, 9 battle style, 10 scene off) |
| SB2 `+0x28`, `+0x5C` | Pokedex owned, seen |
| `0x02023BE4` (x 0x58), `0x02023BCC`, `0x02023BCE` | battling Pokemon, how many, which party slot each is |
| `0x02022B4C` | battle type |
| `0x02023BC8`, `0x03004FE0`, `0x02022BC4` / `0x020233C4` | controller busy flags, functions, buffers |
| `0x02023FF8`, `0x02023FFC` | action cursor, move cursor |
| `0x0203AD02` | the bag's open pocket (2 = POKé BALLS) |
| `0x0202298C` | the battle message |

## Live, not save-gated

`ready` = both save pointers in EWRAM, the player object exists, a name, a map header, party count <= 6.
Checked with no `.sav` on both releases: title and intro show the waiting screen; from the bedroom on, the pages
show (0 Pokemon: empty party). OPEN on the waiting screen shows the party page before that.

## Writes (`memory-write`)

Every row was tapped in the app's script engine and the changed bytes put into the running game, on both releases.

| Tap | Write | The game showed |
|---|---|---|
| SWITCH | two party entries swapped, on the field only | the new order in its party menu |
| OPTION value | the u16 at SB2 `+0x14`, or the byte at `+0x13` | the new values on its OPTION screen (FRAME included) |
| FIGHT / BAG / POKéMON / RUN | cursor, then what the A button would do | move menu / bag / party / "Got away safely!" |
| a move | the move cursor and the answer for it | the move used |
| BACK | the answer the B button gives | FIGHT / BAG again |
| POKé BALL | bag pocket = balls, then the BAG action | the bag open on POKé BALLS |

A battle tap writes only while the game is asking for that choice; in a link battle nothing, in a double battle
only the cursor (press A in the game). SOUND is read-only. The game's own OPTION screen keeps its own copy while
open and writes it back on exit, so a tap made while it is open is lost.

## Checked

- App's script engine (`-O2`) on harness dumps of both releases: every page and tap, no script errors, every tick
  under the 1,000,000 instruction budget (largest 741k, the first OPTION open).
- Test data (party, bag, dex, badges) was written into a new game's RAM; there is no FireRed `.sav` here.
- A stat drop made in the game (LEER, Rev 1) shows as DEF `-1` in blue.
- Ghost battle, egg, the other stat stages, trainer and double battles only on hand-edited dumps.
- App's preview renderer (`skills/preview-pack.sh`): 11 page states plus the party menu, no warnings.
  Sheet: `../overview/pokemon-firered-simple-companion-overview.png`.
- 0.1.1: the party's SUMMARY / SWITCH / CANCEL window was never shown (`$party.list` had no node in the layout),
  so there seemed to be no way to a Pokemon's details. Taps on the slot, SWITCH and SUMMARY were then run through
  the app's Compose screen. After editing the layout, check that every picture `update()` returns is bound in
  `layout.json`, with each menu and popup open: a picture nobody binds is silently not drawn.

- 0.1.2: a Pokedex description is centred by its longest line, as the game does (long lines were clipped on the
  right), and `init()` returns early on an unsupported ROM (the app runs it before `probe()`, so a wrong ROM showed
  an `lz77` error instead of the pack's message). Checked in the script engine; not released, not device-tested.

## Not copied / not done

- Animation: arrows do not bob.
- Summary of an EGG shows the first page on every tab.
- Pokedex: no table of contents, habitats, AREA or SIZE pages.
- PC boxes, mart, Fame Checker, VS Seeker: no page.
- Battle: no battle scene (the top screen has it). Instant ball throw (without the bag) is not done.
- Wide view: `game.lua` is the older pack's without its Ambient look; not re-run for this pack.
- Not tested on the Thor: OPTION's first open against the 25 ms limit, speed on a release build, touch sizes, and
  the GAME CHANGES ON / OFF switch against the real app.
