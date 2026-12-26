# Donkey Kong Country Companion

GBA version, USA (`A5NE`) only. **Not device-tested.** Look: the map START menu (leaf window, parchment
banner, blue icon tiles); font built from the game's own glyphs.

## Pages

| Page | Shows | Tap |
|---|---|---|
| Kong Status | level/world name, lives, bananas, KONG, bonus rooms | -> Level Stats |
| Level Stats | per world: bonus n/m, KONG yes/no, green = 100% | row -> popup; < > world |
| DK Island | levels / bonus / KONG totals per world | world -> Level Stats |
| Scrapbook | the game's 19 pages, locked photos black | photo -> big; < > page |
| Options | GAME CHANGES, Lives to 9 | |

No Wide view or Color (no `game.lua`).

## RAM (IWRAM, USA)

| Address | Type | Value |
|---|---|---|
| 0x03000FC0 | u32 | play time, frames |
| 0x03000FC4 | 3 chars + NUL | file name |
| 0x03000FC8 | u8 | lives, shown as is (written by "Lives to 9") |
| 0x03000FDC | u16 | bananas |
| 0x03001018 | u8 | 0 on title and file select, non-zero in a game: the waiting-screen gate (with time > 0) |
| 0x0300101C | bits | bonus rooms found (bit numbers per level in main.lua) |
| 0x03001036 | 2 bits x slot | level state, slot = world*7 + position; 1 = not finished |
| 0x03001174 | bits | Scrapbook: one bit per photo (rules in main.lua PAGES); bits 72-77 and 78-83 are the two 6-piece puzzles |
| 0x030011FC | u32 + bit | KONG collected, bit = level index 0..32 |
| 0x030064F0 | ASCII | name on the map banner (0 inside a level: the pack keeps the last one) |

Found by writing bits and screenshotting the game's Level Stats and Scrapbook screens. Scrapbook checked with
`art/harness/verify.py` (5 random patterns, 42 photos, 0 wrong). Bits 82-83 were only checked by that run.

Also checked in the harness: inside a level (dump), save from the map menu then Continue, lives write.
"Level finished" means the state is not 1; entering a level leaves it at 1, a real clear was not played.

New game, no save (`art/harness/newgame.steps`): title, file select (also with a save present) and name entry stay on the waiting
screen; ready once the map is up (name, lives, play time). Levels 0/33, bonus 0.

If the pack starts while the player is already inside a level (a save state), it shows "Kongo Jungle"
until the map is shown again.

## Not mapped

- KONG letters held inside the current level (only "all four collected" is read).
- The game's completion percentage (not shown).
- Europe ROM: addresses not checked, so it is not matched.

## Build

    /usr/bin/python3 art/ui.py                 # art and font from art/src
    /usr/bin/python3 art/harness/scrap.py HARNESS RUNS art/harness/newgame.steps
    /usr/bin/python3 art/photos.py RUNS        # photo crops from those screenshots
    /usr/bin/python3 art/build.py              # main.lua, layout.json, style.css
    /usr/bin/python3 art/overview.py DUMP OUT  # overview sheet
