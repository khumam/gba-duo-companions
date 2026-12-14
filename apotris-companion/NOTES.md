# Apotris companion

For **Apotris v3.4.5** (`2ATE`, akouzoukos, GPL-3.0). Look: the game's own option window, 1 game pixel = 1 ap, in the
player's own backdrop, frame and light / dark colours. Built 2026-12-14. **Not tested on a device.**

## Pages

| Page | From the game's | Shows | Taps |
|---|---|---|---|
| Stats | pause "Press L for Stats" sheet + in-game HUD | score (or time), level, lines, goal slider, the sheet, hold, next | a stat shows what it counts |
| Records | each mode's option window | the five places per mode / type / goal, gap to 1st | mode, type, goal, place |
| Profile | settings "Playtime" + save | playtime, games / won / lost, name, best per mode | a best opens that board |
| Settings | Graphics and Audio rows | 10 options the game reads live | change (needs Game Changes) |

Settings changed here are kept only when the game saves (its Settings, SAVE); B in the game's own settings menu puts
them back. Frame Color redraws on the game's next screen, music volume on the next song.

## Addresses

RAM (IWRAM unless said):

| What | Address |
|---|---|
| `Tetris::Game *game` (kept after quitting) | `0x0300159C` |
| `Save *savefile` (EWRAM) | `0x03001A98` |
| `Scene *scene`; vtable `0x08076650` = in a game | `0x03001A6C` |
| 0 while paused or on the result screen | `0x03001A68` |
| Piece sprites: 16 tiles each, I J L O S T Z | OBJ VRAM `0x06010000`, palettes `0x05000200` |
| ROM `palette[2][16][16]` (frame colours at +2 / +4 / +6 of the bank) | `0x0807EB5C` |
| ROM `masterGrades` pointers | `0x082671B4` |
| Version string `v3.4.5` (probe) | `0x0825598C` |

Game object: board size +380 / +384, next queue (`std::list`) +392 with size +400, held +688, lines +696, level +700,
score +704, lost +728, mode +732, timer +860, won +868, goal +872, finesse +876, garbage cleared +880, lines sent +900,
pieces +908, start level +984, stat counters +1012..+1048, sub mode +1052, in-game timer +1140.

Save: settings +4, latest name +628, record boards from +640 (80 bytes each: 5 x {name[9], int at +12}; Master 88
with a grade per place), totals +7296 {frames played, games started, completed, lost}. "Completed" counts every
result screen; "started" only counts the option window's START (not Play Again), so the pack shows completed.

## Fonts

`art/font.py` builds `assets/fonts/*.ttf` from the glyphs in the ROM (8x8 and 3x5). Apotris is GPL-3.0; see
`assets/fonts/LICENSE-fonts.txt`.

## Checked

In the headless harness with no save (new game), then three short games:

- waiting only for the first frames, pages from the title screen on;
- score, time, pieces, hold and next against the game's HUD and pause screen; records and totals after game over;
- every Settings write against the game's Graphics and Audio screens;
- every mode started once (titles, goals, queue length, Classic without hold);
- light mode and another frame colour against the game's screen (`art/ref/light-option.png`, `light-menu.png`):
  selected / active text is black and titles / unselected words are white, so they are faint on the panel in the
  game too. Writing only the light-mode flag is not enough in the harness: enter Settings > Graphics once so the game
  reloads its text palette;
- Classic stats against the game's pause sheet (`art/ref/classic-stats.png`): same rows and order, the game also
  shows Times Held there;
- the small font is the game's own 3x5, where 8 and 0 differ by one pixel;
- every page rendered with the app's engine, no warnings.

## Not done / not checked

- No device test; taps were not exercised on real hardware.
- 2P Battle and Training were not started.
- Zone type, Master grades and time-mode records were read from the source layout, not seen with real entries.
- Level up / Quad / T-Spin / Perfect Clear alerts were checked with poked values, not by playing them.
- No Wide view.

## Build

    python3 art/layout.py
    python3 ../skills/tools/packkit/css.py .
    python3 -I art/font.py        # fonts, needs the ROM
