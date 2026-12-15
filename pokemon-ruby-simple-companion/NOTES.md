# Pokemon Ruby Game Menu (0.1.0)

A simple companion: the second screen shows the game's own menus, with the game's layout, colours, fonts and
sprites, all drawn from the player's ROM at run time. No art is shipped. The only thing added is the tab row
(one game window with the game's cursor). US / Europe Ruby 1.0 (AXVE, first release) only.
**Not yet played on a device.**

The older `pokemon-ruby-companion` pack is separate and untouched. `pokemon-sapphire-simple-companion` is this pack
with its own `manifest.json`; every other file is the same, so change both together.

## Pages

| Tab | Game screen it copies | Taps |
|---|---|---|
| POKéMON | party menu, then SUMMARY (INFO / SKILLS / BATTLE MOVES / CONTEST MOVES) | slot -> menu -> SUMMARY / SWITCH; page dots; a move; picture = next Pokemon; A CANCEL |
| BAG | BAG, five pockets | pocket arrows, rows, up / down arrows, CLOSE BAG -> party |
| POKéDEX | list and entry | rows, pictures, arrows; entry: CANCEL, PAGE, picture = next seen |
| CARD | Trainer Card, front and back | tap turns it over |
| MAP | POKéNAV Hoenn map, full view | a place names it |
| OPTION | OPTION | values write when GAME CHANGES is on; FRAME steps through 1-20; WIDE VIEW OFF / ON / XL |
| BATTLE | none: a command screen in the game's windows (in a battle only; CARD and MAP make room for it) | FIGHT / BAG / POKéMON / RUN, the four moves, BACK, POKé BALL (opens the bag on its balls); a card opens that Pokemon's summary |

The player's window frame (OPTION > FRAME) is used by every window the pack draws. Ruby / Sapphire frames are 8 px thick,
so the BATTLE page is laid out around that.

## Files

`main.lua` (pages, taps), one module per screen (`party`, `summary`, `bag`, `dex`, `card`, `map`, `option`,
`battle`), `game.lua` + `entities.lua` (Wide view, taken from `pokemon-ruby-companion` without its Ambient look),
`window.lua` (game windows), `gfx.lua` (ROM fonts, canvas, sprites), `data.lua` (party, save blocks, SWITCH),
`rom.lua` (every ROM address, for Ruby and Sapphire; the other modules are the same in both packs).
`art/layout.py` writes `layout.json`; `art/style.src.css` -> `style.css` (`skills/tools/packkit/css.py`).
`art/harness/newgame.steps` boots a new game with no save.

## RAM

The save blocks do not move and nothing is encrypted in Ruby / Sapphire.

| Address | What |
|---|---|
| `0x02025734` / `0x02024EA4` | save block 1 / 2 |
| `0x03004350`, `0x03004360` | party count, party (6 x 0x64), in IWRAM |
| `0x0202E858` +5, `0x030048A0` | player's object id, object events (part of "the game is being played") |
| `0x0202E828` | map header of the current map |
| `0x03001770` +4, +0x43D | main callback (`0x080543A5` = overworld), in-battle bit: SWITCH only on the field |
| SB1 `+0x560` ... | bag pockets (`bag.lua`); SB1 `+0x496` item on SELECT |
| SB1 `+0x1220` | flags |
| SB2 `+0x00, +0x08, +0x0A` | name, gender, trainer id |
| SB2 `+0x13, +0x14` | button mode; options (bits 0-2 text speed, 3-7 frame, 8 sound, 9 battle style, 10 scene off) |
| SB2 `+0x1A`, `+0x28` | 0xDA once the national Pokedex is had; caught flags |
| `0x02024A80` (4 x 0x58), `0x02024A68`, `0x02024A6A` | battling Pokemon, how many, which party slot each is |
| `0x020239F8`, `0x020238CC` | battle type, the game's battle message |
| `0x02023A60`, `0x02024260`, `0x02024A64`, `0x03004330` | controller buffers A / B, busy flags, functions |
| `0x02024E60`, `0x02024E64` | action cursor, move cursor |
| `0x02038559` | the bag's open pocket (1 = POKé BALLS) |
| `0x0203A3D0`, `0x02020004` | the menu cursor's two sprite ids, gSprites (hidden after a battle tap) |
| ROM `0x0802C014` | PlayerBufferRunCommand (its literals name the busy flags, buffer and command table) |

ROM tables are all in `rom.lua`.

## Live, not save-gated

`ready` = the player object exists, a name, a map header, party count <= 6. Checked with no `.sav`: title, the
intro speech and naming show the waiting screen; from the truck on the pages show (0 Pokemon: empty party, bag
and Pokedex). OPEN on the waiting screen shows the party page before that.

## Writes (`memory-write`)

| Tap | Write | Checked in the harness |
|---|---|---|
| SWITCH | two party entries swapped, on the field only | the game's party menu shows the new order |
| OPTION value / FRAME | the u16 at SB2 `+0x14`, or the byte at `+0x13` | the game's OPTION screen: SLOW, OFF, SET, LR, TYPE8 |
| Battle FIGHT / BAG / POKéMON / RUN, a move, BACK | cursor, then what the A or B button would do: the answer in buffer B, controller handed back, busy bit cleared, the menu cursor hidden | the game carries on: move menu, bag, party menu, "Got away safely!", SURF used |
| POKé BALL | bag pocket = balls, then the BAG action | the game's bag opens on POKé BALLS |

A battle tap writes only while the game is asking for that choice; in a link battle nothing, in a double battle
only the cursor (press A in the game). SOUND is read-only. The game's own OPTION screen keeps its own copy while
open and writes it back on exit, so a tap made while it is open is lost.

## Checked

- Game screen next to pack picture in the harness: summary, Pokedex list and entry, Trainer Card (front, back,
  girl, no Pokedex), map, bag, OPTION, party. Differences: animation phase and the items under "not copied".
- Battle: from dumps of a wild fight set up in the harness (Route 101 grass written over an indoor map). Values
  match the game's (HP, PP, levels). Doubles, trainer battles, status badges and stat stages were not run.
- Wide view: `game.lua` in the app's painter on a Slateport City frame; the margins continue the picture
  (seam match 0.96) with the townspeople. Map crossings not run for this pack (same script as the older pack).
- App's preview renderer (`skills/preview-pack.sh`): every page and the waiting screen, no warnings.
- Instructions per tick: every page's first tick under the 1,000,000 budget (largest 822k, OPTION).
- Sheet: `../overview/pokemon-ruby-simple-companion-overview.png`.

## Not copied / not done

- Animation: Pokedex dial and arrow bobbing are still, bag side arrows do not move, the list's rotating ring
  effect is left out.
- Drawn but dead: START MENU, SELECT SEARCH, entry AREA / CRY / SIZE (no area map, cry or size page).
- SKILLS keeps the "A CANCEL" back button; a picked move shows "CANCEL" where the game shows "SWITCH".
- OPTION: the CANCEL row is GAME CHANGES, and WIDE VIEW is added (the page is 176 high).
- Map: no zoom view.
- Trainer Card: the museum painting star is not counted.
- Battle: no battle scene (the top screen has it). No BAG icon (Ruby and Sapphire have none). Instant ball throw (without the
  bag) is not done. In a double battle a tap only moves the cursor.
- PC boxes, mart: no page.
- Not tested on the Thor: speed on a release build, touch sizes, and the GAME CHANGES ON / OFF switch against
  the real app.

## Preview

`preview-data.json` holds the party page's state plus the other pages' pictures (ROM pictures in `assets/_preview`;
leave that and `art/` out of a release zip):

```sh
skills/preview-pack.sh pokemon-ruby-simple-companion --nav nav
```

That only renders the party page faithfully. The overview sheet was made with one data file per page (the app's
`--pages`), generated from memory dumps.
