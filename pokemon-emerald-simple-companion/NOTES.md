# Pokemon Emerald Game Menu (0.1.3)

A simple companion: the second screen shows the game's own menus, with the game's layout, colours, fonts and
sprites, all drawn from the player's ROM at run time. No art is shipped. The only thing added is the tab row
(one game window with the game's cursor). US / Europe Emerald (BPEE) only. **0.1.2 (battle command screen) not yet played on a device.**

The older `pokemon-emerald-companion` pack is separate and untouched.

## Pages

| Tab | Game screen it copies | Taps |
|---|---|---|
| POKéMON | party menu, then SUMMARY (INFO / SKILLS / BATTLE MOVES / CONTEST MOVES) | slot -> menu -> SUMMARY / SWITCH; page dots; a move; picture = next Pokemon; A CANCEL |
| BAG | BAG, five pockets | pocket arrows, rows, up / down arrows, CLOSE BAG -> party |
| POKéDEX | list and entry | rows, pictures, arrows; entry: CANCEL, picture = next seen |
| CARD | Trainer Card, front and back | tap turns it over |
| MAP | POKéNAV Hoenn map, full view | a place names it |
| OPTION | OPTION | values write when GAME CHANGES is on; FRAME steps through 1-20; WIDE VIEW OFF / ON / XL |
| BATTLE | none: a command screen in the game's windows (in a battle only; CARD and MAP make room for it) | FIGHT / BAG / POKéMON / RUN, the four moves, BACK, POKé BALL (opens the bag on its balls); a card opens that Pokemon's summary |

The player's window frame (OPTION > FRAME) is used by every window the pack draws.

## Battle screen

Layout asked for by the player (a 3DS-style command screen), drawn only from the game: the OPTION / menu window, the
battle's red message box, menu icons, type icons, HP bar, status badges, the party-status balls, the BERRY POUCH
icon for BAG and the trainer running for RUN. 240 x 176 (BATTLE and OPTION are taller than the other pages).

- Two cards, foe left, own right: icon, name, gender, level, types, HP bar and numbers, EXP (own), ability, held
  item (own), ATK / DEF / SPA / SPD / SPE. A raised stat is red with `+n`, a lowered one blue with `-n`;
  accuracy / evasion stages show beside the ability. A caught ball on a wild foe.
- Double battle: each card splits in two (icon, name, level, HP, status, stages only).
- Commands: FIGHT and POKé BALL, then BAG / POKéMON / RUN; after FIGHT the four moves (type, PP, power,
  effectiveness) and BACK; at any other time the game's message.
- POKé BALL shows the count of all balls and is grey in trainer, link and double battles or with no ball.

## Files

`main.lua` (pages, taps), one module per screen (`party`, `summary`, `bag`, `dex`, `card`, `map`, `option`,
`battle`), `game.lua` + `entities.lua` (Wide view, taken from `pokemon-emerald-companion` without its Ambient look),
`window.lua` (game windows), `gfx.lua` (ROM fonts, canvas, sprites), `data.lua` (party, save blocks, SWITCH).
`art/layout.py` writes `layout.json`; `art/style.src.css` -> `style.css` (`skills/tools/packkit/css.py`).
`art/harness/newgame.steps` boots a new game with no save.

## RAM

| Address | What |
|---|---|
| `0x03005D8C` / `0x03005D90` | pointers to save block 1 / 2 (move around: read them every tick) |
| `0x020244E9`, `0x020244EC` | party count, party (6 x 0x64) |
| `0x02037350` bit 0 | player object exists (part of "the game is being played") |
| `0x02037318` | map header of the current map (+0x14 map section, +0x17 map type) |
| `0x030022C0` +4, +0x439 | main callback (`0x08085E5D` = overworld), in-battle bit: SWITCH only on the field |
| SB1 `+0x490` | money (XOR key at SB2 `+0xAC`) |
| SB1 `+0x560 / 0x5D8 / 0x650 / 0x690 / 0x790` | pockets Items / Key / Balls / TM-HM / Berries (quantity XOR low half of the key) |
| SB1 `+0x1270` | flags (0x861 Pokedex, 0x867-0x86E badges, 0x8A8 Battle Frontier, 0x8A9 Southern Island) |
| SB1 `+0x159C` | game stats (XOR key): 1 first Hall of Fame time, 10 entered the Hall of Fame |
| SB2 `+0x00, +0x08, +0x0A, +0x0E` | name, gender, trainer id, play time |
| SB2 `+0x13, +0x14` | button mode; options (bits 0-2 text speed, 3-7 frame, 8 sound, 9 battle style, 10 scene off) |
| SB2 `+0x1A` | 0xDA once the national Pokedex is had |
| `0x030022C0` +0x439 bit 1, `0x02022FEC` | in a battle, battle type (no page in the Safari Zone or Wally's lesson) |
| `0x02024084` (4 x 0x58), `0x0202406C`, `0x0202406E` | battling Pokemon, how many, which party slot each is |
| `0x02024744` | the foe's party |
| `0x0203CE5D` | the bag's open pocket (gBagPosition + 5; 1 = POKé BALLS) |
| `0x02024068`, `0x03005D60`, `0x020244AC`, `0x020244B0`, `0x02023064` / `0x02023864` | controller busy flags, functions, action / move cursor, buffers |
| ROM `0x08057504` | PlayerBufferRunCommand (checked by its bytes; else learned from an idle controller) |

ROM tables are listed at the top of each module.

## Live, not save-gated

`ready` = both save pointers in EWRAM, the player object exists, a name, a map header, party count <= 6.
Checked with no `.sav`: title, name entry and the intro speech show the waiting screen; from mom in the house
on, all pages show (0 Pokemon: empty party, empty bag with CLOSE BAG, empty Pokedex). OPEN on the waiting screen
shows the party page before that.

## Writes (`memory-write`)

| Tap | Write | Checked |
|---|---|---|
| SWITCH | two party entries swapped (100 bytes each, 64-byte chunks), on the field only | harness |
| OPTION value / FRAME | the u16 at SB2 `+0x14`, or the byte at `+0x13` | game's OPTION screen shows the same bytes written by hand |

| Battle action / move | cursor, then what the A button would do: the answer in buffer B, controller handed back, busy bit cleared | harness (FIGHT, ICE BEAM, RUN, SURF) |
| POKé BALL | bag pocket = balls, then the BAG action | harness: the game's bag opens on POKé BALLS, B returns to the menu |
| BACK | the answer the B button gives in the move menu | harness: back to FIGHT / BAG, the game carries on |

A battle tap writes only while the game is asking for that choice; in a link battle nothing, in a double battle only
the cursor (press A in the game).

SOUND is read-only. The game's own OPTION screen keeps its own copy while open and writes it back on exit, so
a tap made while it is open is lost.

## Checked

- Game screen next to pack picture in the harness: party, summary (4 pages), bag, Pokedex list and entry, Trainer
  Card (boy, girl, back, star colours), map, OPTION. Differences: animation phase and the items under "not copied".
- App's real script engine (`-O2`): 31 page states on each of 129 memory dumps, 3999 ticks, no script errors, every
  tick under the 1,000,000 instruction budget (largest 744k), slowest 9.3 ms. One earlier run with the Mac's load
  at 11 had ticks over the 25 ms limit; it did not repeat.
- Battle: page beside the game's own screen (status, HP, types, moves); taps replayed in the game. Stat stages,
  status, low HP, trainer and double states only on hand-edited dumps.
- Wide view: `game.lua` in the app's engine and painter on a harness dump indoors; the margin continues the game's
  picture (seam match 0.95). Outdoors and map crossings not run for this pack (same script as the older pack).
- That run can lose a still picture in the tick that returns it (script.c's picture cache is first in, first out).
  The app keeps a bitmap per key once fetched, so the worst case is a picture blank for one tick (250 ms);
  not checked on a device.
- App's preview renderer (`skills/preview-pack.sh`): 21 states and OPTION with WIDE VIEW XL, no warnings.
- Sheet: `../overview/pokemon-emerald-simple-companion-overview.png`.

## Not copied / not done

- Animation: Pokedex dial and arrow bobbing are still.
- Drawn but dead: START MENU, SELECT SEARCH, entry AREA / CRY / SIZE (no area map, cry or size page).
- Map: no zoom view, A / B hints left out.
- Trainer Card: link records on the back are empty; museum and Frontier stars are not counted.
- Pokedex entry of a Pokemon seen but not caught shows `?????`, as the game does.
- PC boxes, mart: no page.
- Battle: no battle scene (the top screen has it); no animations except the runner and the icons. Instant ball
  throw (without the bag) is not done. In a double battle a tap only moves the cursor.
- Wide view: no Ambient look (the older pack has one).
- Not tested on the Thor: OPTION's first open (its pictures are the heaviest against the 25 ms limit), speed on a release build, touch sizes (the tab row and OPTION rows are 16-24 game pixels
  high; BACK is 32 wide), and the GAME CHANGES ON / OFF switch against the real app.

## Preview

`preview-data.json` holds the party page's state plus the other pages' pictures (ROM pictures in `assets/_preview`;
leave that and `art/` out of a release zip):

```sh
skills/preview-pack.sh pokemon-emerald-simple-companion --nav nav
```

That only renders the party page faithfully: on the other tabs the tab row and the background colour stay the
party's, and SUMMARY / entry are not reached. The overview sheet was made with one data file per page (the app's
`--pages`), generated from memory dumps.

## 0.1.3

`init()` returns early on a ROM that is not Emerald (the app runs it before `probe()`, so a wrong ROM showed an
`lz77` error instead of the pack's message). Checked in the script engine; not released, not device-tested.
