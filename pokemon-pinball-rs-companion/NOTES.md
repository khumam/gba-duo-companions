# Pokémon Pinball: Ruby & Sapphire companion — notes

Sources: pret/pokepinballrs decomp (struct names only; read, not copied) plus checks in the headless harness
with the player's USA ROM and save. **Not device-tested.**

## ROMs

| Region | Code | Size |
|---|---|---|
| USA | BPPE | 8 MB |
| Europe (En,Fr,De,Es,It) | BPPP | 16 MB |

`probe()` checks "TREECKO" in the species table and two entries of the area table, so other builds are refused.

## Pages

Look copied from the game's own windows (Pokédex frame, Options window, Hi-Score board), all drawn from the
player's ROM with `gfx.*`. Canvas 240 x 216: 192 rows of page, 24 of tabs.

| Page | Game screen it copies | Shows | Taps |
|---|---|---|---|
| Table | Pokédex info window, board colour (red / blue) | last catch, score, balls, coins, caught, ball, GET / EVO arrows, current area's wild list | board title, portrait, area arrows, arrow tier, a species (opens its entry) |
| Pokédex | Pokédex | entry, height / weight, where to get it (area, egg, evolution), list, seen / own | list rows, page arrows, portrait or name (description) |
| Hi-Score | Hi-Score board | 8 rows per board | RUBY / SAPPHIRE |
| Options | Options | GAME CHANGES, WIDE VIEW (off / on / extra), button config | all three |

Plus the waiting screen and a "GOTCHA!" banner when a flag turns to caught. Outside a table the Table page says
NOT PLAYING and shows the hi-score and seen / caught totals.

Like the game: an unseen species is dashes and the unseen icon; a seen one is a silhouette with dashes for
height / weight and no description.

Only game write: **TYPE A-D** (buttonConfigType + the 10 u16 of buttonConfigs), checked in the harness against the
game's Options screen. Refused while that screen is open.

## New game (no save)

Waiting only during the intro (mainState 0). From the title on (title, menu, field select, table) the pack is
ready: the game has its default save data in RAM by then (rank 1 = 100,000,000, 10 coins). OPEN opens the pages
early. Steps: `art/harness/newgame.steps`.

## RAM

| What | USA | Europe |
|---|---|---|
| running table struct (gPinballGameState) | 0x02000000 | same |
| gMain: +2 mainState (2 table, 4 options, 5 Pokédex, 8/9 hi-scores, 10 field select), +4 selectedField (0 Ruby, 1 Sapphire), +6 bonus field, +0x60 buttonConfigs u16[5][2] | 0x0200B0C0 | same |
| pokedexFlags u8[205] (0 unseen, 1-3 seen, 4 caught) | 0x0200B134 | same |
| buttonConfigType u8 | 0x0200B203 | 0x0200B204 |
| highScores [2][8], 0x18 each (u32 name[4], u32 hi, u32 lo) | 0x0200B218 | 0x0200B21C |

In the table struct: score lo / hi at +0x44 / +0x48 (hi * 100000000 + lo), balls u8 +0x30, area +0x35,
current species +0x598, capture state +0x5A4, caught this game u16 +0x5F0, ball upgrade type / timer +0x5F6 / +0x5F8,
end-of-ball multiplier +0x62F, saver time u16 +0x724, evo arrows +0x72E, catch arrows +0x72F,
**coins u8 +0x192** (max 99; reading it as u16 gives rubbish).

## ROM tables

| Table | USA | Europe | Layout |
|---|---|---|---|
| species info | 0x6A3700 | 0x935100 | 205 entries: stride 24 / 44, EN name +7, evolution target +21 / +41 |
| Pokédex entries | 0x05C8B4 | 0x063910 | stride 0x23C / 0xAAC, height, weight, category, description |
| wild species | 0x055A84 | 0x05CAE0 | [14 areas][2 (2 / 3 arrows)][8] u16 |
| travel areas | 0x055A68 | 0x05CAC4 | [2 boards][7] u16 |
| egg species | 0x6A4A38 | 0x93743C | [2 boards][13] u16 |

Graphics addresses are in `art.lua`. Portrait palette index = species + species // 15 (16 palettes a row, the
16th unused).

## Extra wide (game.lua)

- DISPCNT 0x1F40. BG0 HUD (cnt 0x8404: screen 0x2000, char 0x4000), BG1/BG2 foreground copies of the structures
  (so the ball goes under them), BG3 (cnt 0x804B: screen 0x0000, char 0x8000) holds the **whole table picture**.
- BG3 map in ROM, 32 x 64 entries: USA Ruby 0x1C08E4, Sapphire 0x26EE10; EU 0x328D5C / 0x40B484.
  Map row r uses tile slot (r + 10) % 22.
- The game keeps every row's tiles (1 KB a row) decompressed in EWRAM and streams them into the 22 VRAM slots:
  rows 0-31 at 0x0200FBB0 + 0x400 r, rows 32-55 at 0x020030A0 + 0x400 (r - 32).
- 4 direct 4bpp layers: map rows 0-12, 12-32, 32-34, 34-56 (world y 0-448).
- **Needs the app's 4-layer cap** (`WIDE_MAX_LAYERS` 3 → 4 and `game.wideLayers`, changed in the app repo with this
  pack). On an older app the script uses 3 layers and the top 12 rows stay black. XL itself (`extra`,
  `wideTileGrid`) is already in app 1.0.5 and 1.0.6. Frame rate with the 4th layer is not measured.
- Table is x 0-256, the frame 240: plain Wide adds only black sides, XL adds rows above and below.
- Outside a table (menus, Pokédex, bonus stages) there are no margins.

## Checks

- `tools/packkit/run.lua`: the four pages, first tick 200-390k of the 1M budget, then under 30k.
- The app's own `script.c` over ROM + RAM dumps (USA: menu, table, seen-only, title, field select, new table;
  EU: table): all four pages and every tap action, no draw errors. This caught a missing `bank` on sprite parts
  that run.lua and preview-pack.sh both accept. The catch banner was drawn there too.
- Tick time (the app stops a tick at 25 ms): at most 7 ms built with -O2 on a Mac; built with -O0 (like a debug
  app build) a page's first tick can run out and succeeds on the next, so a draw error message only shows after
  three failures in a row.
- `preview-pack.sh`: no warnings. Overview: `../overview/pokemon-pinball-rs-companion-overview.png`.
- game.lua in the app's `wide.c` at XL (426 x 240): USA Ruby and Sapphire, EU Ruby.

## Not done

- No device test.
- Bonus stages: never played through in the harness. game.lua skips them (their BG3 map is not the board's).
- No companions.json / README entry or release zip (leave `art/`, `NOTES.md`, `preview-data.json` and
  `assets/_preview/` out of the zip).
