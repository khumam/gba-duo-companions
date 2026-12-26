# Pokemon Monomyth Game Menu (0.1.0)

A simple companion: the second screen shows Monomyth's own menus (party, summary, bag, trainer card, options) with the
game's layout, colours and fonts, and a battle command screen in the game's windows. The menu art is drawn from the
player's ROM at run time (recorded tilemaps replayed from ROM tiles, ROM fonts). Only the Pokemon front pictures and the
trainer portraits ship as PNGs (the game keeps them in a custom codec the app cannot read). MONE only (CRC32 8441C61B,
`probe()` checks the game code). **Not played on a device.** Everything below was checked in the harness
(`gba-harness` on a copy of the ROM) and in the app's own `script.c` through the offline `drive` host.

**Listed in `companions.json` as 0.1.0 (release prep 2026-12-21).** Monomyth's developers ask people not to datamine it
or share what is found (message in the ROM at offset 0x128); the player chose to copy everything for own use and to
release this pack. The older `pokemon-monomyth-companion` pack, with the same 405 front pictures, was already listed
(v3.7.5). The older pack is separate and untouched (its battle addresses are
stale and its type chart is Gen III's, which is wrong here).

## Pages

| Tab | Game screen it copies | Taps |
|---|---|---|
| POKéMON | party menu, then SUMMARY (INFO / SKILLS / MOVES / CONTEST MOVES / RIBBONS) | slot -> menu -> SUMMARY / SWITCH; page dots; picture = next Pokemon; CANCEL |
| BAG | BAG, 8 pockets (Items, Medicine, PokéBalls, Battle Items, TMs & HMs, Berries, Key Items, Free Space) | pocket arrows, rows, scroll arrows, CLOSE BAG |
| CARD | Trainer Card, front and back (boy / girl, cap / coat) | tap turns it over |
| OPTION | OPTIONS, 2 pages of 6 rows | values write when GAME CHANGES is on; FRAME steps through the 26 frames; WIDE VIEW OFF / ON / XL |
| BATTLE | none: a command screen in the game's windows (only in a battle; it is a 5th tab then) | FIGHT / POKé BALL / BAG / POKéMON / RUN, the four moves, BACK; a card opens that Pokemon's summary |

Not built: POKéDEX and MAP (the game hides its Pokedex until a flag is set and no map screen was found; the dex data is
in the address table below, so a page can be added), the conditional PokéNav-calls / Dex-choice option rows, the SAVE
button (replaced by GAME CHANGES / WIDE VIEW), the summary's move-detail screen, the Battle Points row on the card.

## Battle screen (240 x 176, like OPTION)

- Foe cards on the left, own cards on the right (a double battle splits each in two: icon, name, level, HP, status,
  stat stages). Singles show types, HP bar and numbers, EXP (own), ability, ATK / DEF / SPA / SPD / SPE. A raised stage is
  red `+n`, a lowered one blue `-n`; ACC / EVA stages beside the ability. A caught ball on a wild foe (dex bits below).
- Commands: FIGHT and POKé BALL, then BAG / POKéMON / RUN; after FIGHT the four moves (type, PP, power) and BACK; at any
  other time the game's message (read from its string buffer). POKé BALL opens the bag on the balls pocket.
- The tab appears when a battle starts, the page follows the game's menu, and the pack returns to the page it left.
- **Left out on purpose: type effectiveness hints and the foe's held item.** The type chart was not found in the ROM
  (19 types here, Fairy = 18; Gen III's chart is wrong), and the battle struct has no item field.
- **Writes** use the game's own controller: the pack writes the command into `bufferB[b]`, points the controller function
  at `PlayerBufferRunCommand` and clears the exec bit, exactly as an A press would. Doubles: the pack only moves the
  cursor, the target is picked on the game's own screen.

## Files

`main.lua` (pages, taps), one module per screen (`party`, `summary`, `bag`, `card`, `option`, `battle`), `scene.lua` +
`scenes_*.lua` (game screens recorded by `art/snap.py`, replayed from ROM tiles), `window.lua` (game windows), `gfx.lua`
(ROM fonts, canvas, sprites), `data.lua` (party, save blocks, SWITCH), `game.lua` (Wide view, Emerald's with Monomyth's
addresses, `metatileLayers = 3`, no markers), `icons_*.lua` (menu icons by species), `party_banks.lua`.
`art/layout.py` writes `layout.json`; `art/style.src.css` -> `style.css` (`skills/tools/packkit/css.py`).
`art/harness/newgame.steps` boots a new game with no save (dumps at the title, difficulty, naming, bedroom).

New game, checked: title / difficulty choice / naming / the clock message show the waiting screen; the bedroom (party
empty) is ready, every page draws (the party page shows six empty boxes; the game never shows that screen with no
Pokemon, so its look there is the pack's own).

## RAM (Emerald's addresses do NOT apply)

| Address | What |
|---|---|
| `0x03001240` / `0x03001244` | pointers to save block 1 / 2 (the blocks MOVE on each load: read them every tick) |
| `0x02025905`, `0x02025908` | party count, party (6 x 0x64); substructs XOR key = routine at ROM `0x08056C8E` (`monKey`) |
| `0x02038280` bit 0 | player object exists; `0x02038210` map header; `0x0203823C` backup map layout (EWRAM) |
| `0x0203C18C` | gBagPockets, 8 x {slot ptr, capacity}; slot = {u16 id, u16 qty ^ (SB2+0x40 & 0xFFFF)} |
| SB2 `+0x00, +0x0A, +0x0E..0x12` | name, trainer id, play time (h u16, m, s, frames) |
| SB2 `+0x40` | XOR key of money and quantities (changes on every save) |
| SB1 `+0x494` | money (^ key) |
| SB1 `+0x19D4` / `+0x19D5` | badge 1 = bit 7 / badges 2-8 = bits 0-6; bit 4 of `+0x19D4` = coat portrait |
| SB1 `+0x37F4` / `+0x3827` | dex seen / owned bits (51 bytes), bit = regional number - 1 |
| ROM `0x084F4848` | species -> regional dex number (u16) |
| SB2 `+0x13` bits 0-1, 2, 3, 4, 5, 6-7 | button mode, bicycle music on, surf music on, Pokemon anims OFF, dex units imperial, AI difficulty (read-only) |
| SB2 `+0x14` | bits 0-2 text speed, 3-7 frame |
| SB2 `+0x15` | bit 0 stereo, bit 2 battle anims OFF, bit 4 colour variants ON |
| SB1 `+0x1CBC / 0x1D34 / 0x1C6C / 0x1C90` | card back: link trades, friend codes, Hall of Fame time, times entered (all ^ key) |

Battle (current ROM; the old pack's `0x0200013C` struct is dead):

| Address | What |
|---|---|
| `0x0202581C` | gBattleResources: EWRAM pointer inside a battle, 0 outside (the in-battle flag; the rest goes stale) |
| `0x0202541C + b * 0x58` | gBattleMons[b] (b: 0 own, 1 foe, 2 partner / own 2, 3 foe 2): PP[4] +0, stat stages[8] +4 (HP ATK DEF SPE SPA SPD ACC EVA, 6 neutral), species u16 +0xC, ability +0xE, types +0xF / +0x10, level +0x12, moves u16[4] +0x18, stats +0x22.., HP +0x2C, max HP +0x2E, status1 u32 +0x30 (poison 8), otId +0x38, personality +0x40, nickname +0x4C |
| `0x0202297C` | gBattleTypeFlags (1 = double seen; trainer 8 / link 2 not verified) |
| `0x020251B8` | gDisplayedStringBattle (the message window text, Gen III codes) |
| `0x020258EC + b * 4` | controller functions (`0x08048549` choose action, `0x08048E69` choose move) |
| `0x020253F8` | exec flags (bit b = battler b waits for input) |
| `0x02025820` / `0x02025824` | action / move cursors, per battler |
| `res + 0x280 + b * 0x200` / `res + 0xA80 + b * 0x200` | bufferA (byte 0: 0x12 actions, 0x14 moves) / bufferB (the answer) |
| `0x080484C4` | PlayerBufferRunCommand (write `0x080484C5`); bufferB = `{0x21, action, 0, 0}`, move `{0x21, 10, slot, target}`, BACK `{0x21, 10, 0xFF, 0xFF}` |
| `0x0203D839` | bag pocket the battle bag opens on (2 = PokéBalls) |
| ROM `0x084F17E1` | move data, 16 bytes (+1 power, +2 type, +4 pp, +6 target) |
| ROM `0x084F6DBC` | base stats, 24 bytes |
| ROM `0x08C8A1DC` / `0x08C8A1BC` / `0x08C8A19C` | healthbox type tiles / colours / box colours; `0x08509E80` status colours; `0x08C8AA1C` party balls |

## Checked and not checked

Checked in the harness: party, summary, bag, card, options (reads and the option-bit writes), the double wild battle
(action menu, move menu, message, stat stages, poison badge), the press-A commands for FIGHT / BAG / RUN / move / BACK,
the in-battle flag, the new-game gate, Wide view's description against a bedroom dump (x, y, grid, layers).
Every `gfx:` key and `$path` in `layout.json` is bound; update cost stays under 0.9 M instructions on the heaviest page.

Not checked: any device run; a single battle with a real single-battle state (the single layout was drawn from the
double capture with the double flag cleared); trainer and link battles (flag values 8 / 2 are guesses); the first
battle is a scripted partner double where RUN is blocked, so RUN is untested in play; the partner Pokemon (battler 2)
has no summary because it is not in the player's party; the foe has none either; Wide view markers (none); the
female-trainer bag; the card's Battle Points row (flag not found).
