# The Eternal Duelist Soul Companion

Supported ROM: USA (AY5E, CRC32 DFD07A36). Requires GBADuo 1.0.5 (pictures made from byte strings). The pack
requests no memory-write permissions: taps only browse.

## Screens

Every page is one of the game's own screens, drawn from the running ROM. Only the Jersey 10 font ships with the
pack (search box and waiting notices). See `art/DESIGN.md`.

| Page | Taps |
| --- | --- |
| Deck Edit | list row selects, art or info opens the card view, `<` `>` pages, Trunk / MainDeck / SideDeck / FUSION filter the list, search box |
| Battle | hand card selects, the lower half opens the card view. Opens by itself when a duel starts |
| Record | the Duel Score list, scrolls |
| Calendar | a day selects it, arrows change month, the month name jumps back to today |
| Card view | scrolls the card text, tap anywhere else to close |

Files: `art.lua` (ROM graphics primitives), `screens.lua` (one function per page), `main.lua` (live data),
`game_data.lua`, `card_art.lua`, `calendar.lua`. `python3 art/layout.py` rewrites `layout.json`. Positions are game
pixels on a 248 x 216 canvas with the game's 240 px screen at x + 4.

## Memory and ROM map: data

| Source | Values |
| --- | --- |
| EWRAM `02011C20 + 8 + id × 4` | Packed counts per printing. The low 10 bits hold Trunk copies. The next three two-bit fields are Main, Side and Fusion. |
| EWRAM `02013CF4` | Packed duel results. The low 11 bits hold wins, the next 11 hold losses, and the remaining 10 hold draws. The Record screen sets the opponent order. Later opponents appear after a duel has been recorded. |
| EWRAM `02013D70`, `02013D7E–02013D80` | Campaign day counter (day 0 = January 1, 2001) and the result gates of the calendar's events. |
| EWRAM `020192E4` and `0201A048` | Player and opponent Life Points (16 bit), then hand size and draw pile count (one byte each). |
| EWRAM `02019968 + slot × 4` | Player hand entries with a card ID in the low 11 bits. The opponent's hidden cards are never read. |
| I/O `04000000` and `0400000A` | The duel field uses mode 0, 1D OBJ mapping and BG1 configuration `8106`. The post-duel dialogue can keep BG1, so both registers are checked. |
| ROM `0822C720`, `082461A0`, `08621DE0` | Card name, rules text and packed card metadata indexed by card ID. Metadata bits 20–24 (21 Trap, 22 Magic) and 18–19 (monster subtype) pick the list's card back. |
| ROM `082A6500`, `08608360` | Tiled 6-bit card artwork and per-card BGR555 palettes. |
| ROM `08198468`, `081980D4` | Duelist names, calendar event names. |

## ROM map: graphics

| Address | Picture |
| --- | --- |
| `08229F00`, `08229500`, `08228D00` | The game's fonts: names (12 px cells, 6 px advance), card text (10, 5), small (8, 4) |
| `086E3030`, `086E93B0`; `086ED190`, `086ED030`, `086ED050` | Deck Edit stone wall and bottom panel tiles; their palettes |
| `086E5030`, `086E7030`, `086E9030`, `086EB030`; `086ED1B0 + n × 32` | Deck Edit sprite sheet (four blocks); sprite palettes |
| `08625460`, `08627AF8`, `0862A190`, `0862C828`, `0862EEC0`, `08631558` | Card view frames: monster, effect, fusion, ritual, magic, trap |
| `08636828…`, `08636CD8`, `08636DA0` | Attribute icons (7), trap, magic |
| `08636F30…`, `08637474…` | Subtype icons (6), type icons (20) |
| `0863CA1C`, `0871CA54`, `08704EC8` (palette `08704EE8`) | Sword and shield, ATK / DEF digits, level star |
| `0867CC0C`, `0867BB7C` | Duel field sand and boxes (tilemaps) |
| `0867E6BC` (palette `0867E4BC`), `0867EE5C` (palette `0867EE3C`) | Life Point digits, the "LP" label |
| `08677A1C` (palette `0867793C`) | Finger cursor |
| `087E35B8`, `087E4280`, `087E52A4`, `087E6610…` | Duel Score paper, frame, score panel, name plates |
| `087E795C + (i − 1) × 0x1E8`; `087E3478` (palette `087E3278`) | Duelist portraits (tilemaps); score digits |
| `087EA718` (palette `087F3D18`) | Calendar board, 240 × 160 8bpp |
| `087F5DF8`, `087F4118`, `087F4518`, `087F4918` | Month names; day digits (weekday, Sunday, Saturday) |
| `087F4FD8` + `087F50D8` | Calendar cursor: striped edge over its fill |
| `087F4DD8`, `087F4E58` | Calendar marks: duel, other event |

## Drawing cost

The app stops a script at 5,000,000 instructions while loading and 1,000,000 a tick.

- `init()` draws the Deck Edit wall and the calendar board (about 3.4M).
- New list rows are paced, 16 a tick (Record: 10), counted against what `art.lua`'s caches still hold, so rows are
  paced again after a cache clears. No new rows while the card view is open.
- Run in the `script.c` of releases 1.0.5 and 1.0.6 with page revisits, many card views and a duel: no budget
  errors, load under 30 ms and ticks under 9 ms on a Mac.
- The calendar board needs that `init()` preload: built on a tick it overruns, and the page would stay blank. Every
  release the manifest allows (1.0.5 on) calls `init()` with the load budget. Slice the board across ticks before
  adding anything heavier to `init()`.

## Verification

- Data (from the reference USA save, a scratch copy): Deck Edit showed 40 Main, 15 Side, 3 Fusion. Moving one
  7 Colored Fish to Main in the game gave Trunk 3, Main 1, total 41. A played duel moved LP from 8000 to 7100 and the
  deck from 35 to 33. All 24 recorded opponents matched the game's Duel Score pages. The artwork decoder reproduced
  4,723,200 pixels across 820 ROM slots. Calendar events for November 4, 6 and 10, 2001 matched the game
  (`art/calendar-reference.png`).
- New game, no save (`art/newgame.steps`): the title and Tea's introduction give the waiting screen; from the starter
  deck on, `ready=true` with 40 Main cards, an empty Trunk, and the calendar at January 2001.
- Looks: each page was compared with the same screen of the game in mGBA and rendered with the app's engine
  (`overview/yu-gi-oh-eds-companion-overview.png`). Tap areas were checked by drawing them over the renders.
- `art/deck.steps` and `art/duel.steps` replay the game's screens with the reference save through
  `skills/tools/harness/play.py`.

Not tested: a physical device (no real taps), and the unsupported-ROM notice was not rendered.

## Behaviour

- The pack keeps the last coherent inventory during brief empty reads and drops it if the game stays uninitialized.
- Battle opens on entering a duel, its tab is enabled while the duel lasts, and leaving it during a duel is respected.
  When the arena is gone the pack returns to the page you were browsing. The game's full-screen card view does not
  count as leaving the duel.
- If an update fails or a picture can't be drawn, the screen keeps its last complete state.
