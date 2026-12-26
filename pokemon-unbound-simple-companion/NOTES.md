# Pokemon Unbound Game Menu (0.1.0)

A simple companion: the second screen shows Pokemon Unbound's own menus, with the game's layout, colours, fonts and
sprites, all drawn from the player's ROM at run time. No art is shipped. The only thing added is the tab row (the
game's start-menu bar). Pokemon Unbound **2.1.1** only (BPRE, CRC32 `d8900587`, a FireRed 1.0 hack on CFRU); other
versions get the pack's "wrong version" message (`R.check()` compares six header pointers).
**Not yet played on a device.**

The older `pokemon-unbound-companion` pack is separate and untouched.

## Pages

| Tab | Game screen it copies | Taps |
|---|---|---|
| POKéMON | party menu (the Unbound grid), then SUMMARY (INFO / SKILLS / MOVES / detail) | slot -> menu -> SUMMARY / SWITCH; page dots; a move; picture = next Pokemon |
| BAG | the Cube: Items / Key Items / Balls pockets; TM Case | pocket, rows, list arrows; the Cube's own TM Case row opens it |
| CARD | Trainer Card (front, back) | tap turns it over |
| MAP | the Town Map | a place names it |
| OPTION | Game Settings: General, Battle, Audio, plus the pack's own Companion page | values write when GAME CHANGES is on; Companion holds GAME CHANGES and WIDE VIEW (under the game-change list) |
| POKéDEX | "Pokémon List" and the entry page | rows, page arrows, footer-left switches Borrius / National; entry: picture or NEXT DATA = next seen Pokemon |
| BATTLE | none: a command centre in the game's windows (in a battle only) | FIGHT / CUBE / POKéMON / RUN, the moves, BACK, POKé BALL |

## Dex screens (pixel checked)

The list and the entry page are pixel-identical to the game's own screens at 3x, apart from the one footer hint
the pack adds (`SELECT Borrius / National`): compared against harness screenshots in `art/ref/dex-*.png`, in the
Borrius list (also scrolled, with the up and down arrows), the National list, a list with unseen / seen-only /
owned rows and the entry of Snorunt.

- Not copied: the table of contents (Numerical Mode, Habitats, Seen / Owned counts) in `art/ref/dex-contents.png`.
  The tab opens the list; the footer-left hint switches Borrius / National instead.
- The entry's A button is "Next Data" in the game (the AREA / SIZE pages); here it moves to the next Pokemon seen.
  The footer keeps the game's words, the tap does the pack's own thing.
- Borrius order: a ROM table of 498 u16 species ids at `0x09A3F398` (equal to the game's in-RAM list at
  `0x02003404`, 8-byte entries `{species, 3, name pointer}`). National: first species of each national number.
- **Species ids are 1-based**: the national-number table `0x09A41FEC` (u16 each) is indexed by `species - 1`.
  Species go to 1293 (forms). Seen / caught bit sets (`0x0202583C`, `0x020258B9`, 104 bytes) are by national number,
  bit `n - 1`. Writing the bytes cleared the ball / chips / name of a row in the game, as the pack draws it.
- Entries: `0x09A357CC`, 36 bytes each, indexed by national number: category (12), height u16 dm @12, weight u16 hg
  @14, text pointer u32 @16. Checked: Snorunt "Snow Hat" 2'04" 37.0 lbs.
- Backdrop tiles: LZ at `0x08440274` (FireRed's tiles 1..13); **tile 14, the paper, is drawn by the game at run
  time** (rows of colour 5 / 4: white and `#eef6f6`), the pack builds it. Palettes sit 0x218 above FireRed's:
  list / frame `0x084406E0`, bars `0x084408C0` (colour 15 is the purple `#a44aa4`), ball `0x08E95D9C` (BG bank 1),
  type chips `0x08B21264` (the summary's, bank 6).
- Footer button pictures: the keypad sheet `0x081EA710` (A 0, B 1, L 2-3, R 4-5, START 6-8, SELECT 9-11, D-pad 12;
  the D-pad's red dots are colour 4 of the sheet, upper half from tile 12 and lower half from 12's next row).

## Battle page

A DS-style command screen in the game's colours. Two cards (own mon left, foe right): icon, name, level, types,
HP bar and numbers, ability, held item, ATK / DEF / SPA / SPD / SPE with the live stat stage (`+n` red, `-n` blue).
Under them FIGHT (the four moves after a tap), CUBE (opens the bag), POKéMON, RUN and the POKé BALL window.
Checked in the harness: the RAM below holds in Unbound; ATK `+2` after Swords Dance written into a move slot and used;
a ball tap opens the Cube's ball pocket; a move tap executes (Fire Punch turned into its Z-move "Inferno Overdrive").
Not supported: Z-moves and Mega Evolution buttons, double-battle targeting beyond the cursor, Dynamax-style forms.

## RAM (same as FireRed's)

| Address | What |
|---|---|
| `0x03005008` / `0x0300500C` | save block 1 / 2 pointers (read each tick) |
| `0x02024029`, `0x02024284` | party count, party (6 x 0x64) |
| `0x02023BE4` (x 0x58), `0x02023BCC`, `0x02023BCE` | battlers, how many, which party slot |
| `0x02022B4C` | battle type |
| `0x02023BC8`, `0x03004FE0`, `0x02022BC4` / `0x020233C4` | controller busy flags, functions, buffers |
| `0x02023FF8`, `0x02023FFC` | action cursor, move cursor |
| `0x0203AD02` | the Cube's open pocket (0 items, 1 key, 2 balls) |
| `0x0203BB20` (450), `0x0203C228` (75), `0x0203C354` (50), `0x0203C41C` (128), `0x0203C61C` (75) | bag pockets: items, key, balls, TMs, berries (moved out of the save block) |
| `0x0203B174`, `0x0203B374` | extended flags, extended vars |
| `0x0202298C` | battle message |

## Settings: where each value lives

Rows read the save and write only where the storage was found (everything else is read-only on the page); the full
table is `option.lua`'s `rows` (`flagRow` / `varRow` / `byteRow` / `bitRow` per row). General page, in the game's
order: R-Button Mode = var `0x506D`, L-Button Mode = SB2 `+0x13`, Save Prompts = flag `0x901`, Skip Cutscenes = var
`0x5045`, Puzzle Difficulty = none found, Auto Item Sort = var `0x50E4`. Battle and Audio rows use SB2 `+0x15` bits,
flags `0x2F6 / 0x16EB / 0x1703 / 0x1705 / 0x902-0x905` and vars `0x50E3 / 0x50E5 / 0x50E6`. Frame is SB2 `+0x14`
bits 3-7 like FireRed. The game's own flags and vars are in save block 1 (flag id < `0x900` at SB1 `+0xEE0 + id / 8`,
so `0x2F6` is there; var id < `0x5000` at SB1 `+0x1000`); the hack's extra ones are outside it: flags from `0x900` at
`0x0203B174 + (id - 0x900) / 8`, vars from `0x5000` at `0x0203B374 + (id - 0x5000) * 2`. `data.lua` `flagAt` has both.
Replayed in the harness: R-Button Mode (`Dexnav Scan` -> `View Party`), L-Button Mode, Save Prompts On -> Off showed in
the game's own Game Settings. Open: **Puzzle Difficulty** has no storage found (the pack shows `-`); the audio
rows that pick a song are read-only. Settings are kept in the game's save, so a tap made while the game's own
Settings screen is open is lost when it closes.

## Live, not save-gated

`ready` = save pointers in EWRAM, a player object, a name, a map header, party count <= 6. Checked with no `.sav`:
title (waiting), the welcome / lore screens and the jacket colour / name screens (ready, pages show the empty party:
"Choose a Pokémon.", empty Cube, empty dex, trainer card, map). `art/harness/newgame.steps` run as one sequence (about
41 s) ends inside the intro cutscene dialogue (`ready` true, every page drawn clean through the app's script engine);
a few dozen more A presses are needed to reach the lab room. The Map page puts the player's head wherever the game's
own placing routine says for that intro map (it showed Frozen Heights); not checked further.

## Checked

- App's real script engine (`app/src/main/cpp/script.c` built for the desktop with the app's `fake_bus.c`, `-O2`,
  pixels charged like the app does) over harness dumps of the field, a battle menu, the Pokédex and the end of
  `newgame.steps`: every page, the party menu / swap / note states, summary tabs, bag pockets, dex Borrius / National
  lists and entries, card flip, map spot and OPTION pages. No script error anywhere. First-tick cost against the 1M
  call limit: party 728k (then 160-270k for five ticks while the grid fills in, then 25k), OPTION 560k (page 1: 567k),
  summary 410k (move page 536k), bag 408k, case 390k, dex 470k (National 499k), entry 413-477k, battle 518k, trainer
  card 341k then 100-235k, map 390k then 75-155k. Loading (top level + `init()`) 532k of the 5M limit. The
  party grid (one sixth a tick) and the OPTION window (whole tiles) were rewritten to get under the limit; both end
  pixel-identical to the first versions. The packkit `run.lua` counts less (no pixel work): use the real engine for
  budgets. Layers the engine draws equal the preview mock's pixel for pixel apart from 5-bit colour rounding (<= 7
  per channel) and the two animation frames; the dex list and entry equal the game's screenshots (entry exactly, list
  but for the SELECT hint).
- Taps through the real `gbaduo_script_action` (writes allowed), each on the dump it belongs to, none returned an
  error and all stayed under 75k: `slot` (open menu 0 writes; swap writes 64 + 36 bytes per Pokémon, 200 in all),
  `switch`, `next`, `pocket`, `bagRow`, `bagScroll`, `caseScroll`, `caseRow`, `spot`, `flip`, `optionPage`,
  `optionRow` (0 writes), `option` rows R-Button (2 bytes at `0x0203B44E`), L-Button (1 at `0x0202459B`), Save Prompts
  (1 at `0x0203B174`), Skip Cutscenes (2 at `0x0203B3FE`), Puzzle Difficulty (0), Auto Item Sort (2 at
  `0x0203B53C`), `dexRow` / `dexJump` / `dexNext` / `dexMode` (0 writes, Borrius and National), battle `setAction`
  0-3 and `setMove` (13 bytes each: one choice byte and the three controller words), `ball` (14), `back` (12 in the
  move menu, 0 elsewhere), `peek` own / foe. `setAction` is refused (0 writes, logged) when it is not the player's
  turn, `setMove` outside the move menu.
- Battle on the real engine: the command screen, the FIGHT move list, the foe's summary (all three tabs) and the
  player's summary from a battle, all equal the preview mock layer for layer (<= 7 colour rounding, no alpha
  mismatch). Every picture key `update()` returns on any page and state above (46, incl. `party.list` with the
  SUMMARY / SWITCH / CANCEL window open and the FIGHT layers) is bound in `layout.json`; `map.dotsDim` and `$wait`
  are bound but only appear in states not driven.
- Time (host only, M-series, `-O2`; the app stops a call at 25 ms wall clock): first ticks 13 ms (party, OPTION),
  12 ms (summary move tab, battle moves), 7-9 ms (card, entry, dex), later ticks under 6 ms, taps under 2 ms. The
  old `pokemon-unbound-companion` pack, which runs on the Thor, takes 19-23 ms for its first tick on the same host
  and dump, so this pack has more margin than it. Not measured on the device.
- Real engine (`skills/preview-pack.sh`): all pages, no layout / CSS warnings (the `'set' must be an object` line is
  the preview data's empty `ui`). Sheet: `../overview/pokemon-unbound-simple-companion-overview.png`.
- Not verified: Kind-3 outfit dye var `0x50F9` on the trainer card, summary star states, shiny / Gigantamax /
  ailment / Unown / female variants, idle and double battles (single battle checked), speed on a release build,
  touch sizes and GAME CHANGES against the real app on the Thor.

## Not copied / not done

- Dex table of contents and habitats; AREA / SIZE pages; the cry (START).
- Animation: arrows do not bob.
- PC boxes, mart, DexNav page, quests, Mission Log: no page.
- Wide view: `game.lua` / `entities.lua` are byte-identical to the old `pokemon-unbound-companion` pack's Wide view
  (same ROM, same RAM); not re-run on the Thor.
