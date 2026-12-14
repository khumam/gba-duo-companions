# Zelda: Oracle of Seasons & Ages Pause Menu (v0.1.0)

One pack for both Oracle games, drawn like the game's own pause menu. MAP is the main page, then ITEMS and GEAR,
plus a small settings page. Every picture is cut from the game by `art/capture.py` and shipped as PNG
(the app has no `gfx.*` drawing for GB / GBC games).

## Pages

| Page | Shows | Taps |
|---|---|---|
| MAP | The overworld, rooms visited so far, where Link is | Holodrum / Subrosia, or Present / Past. The second world is `?????????` until a room there was visited |
| ITEMS | The 16 bag slots and the status bar (B, A, rupees, hearts) | Tap an item to read it, then PUT ON B / PUT ON A. B and A in the status bar are slots too |
| GEAR: key items | The 15 key item places and the ring box | Tap to read. Tap a ring twice to wear or take off |
| GEAR: essences | 8 essences, heart pieces, the season (Seasons) | Tap to read. SAVE only says to use the game's menu |

## ROMs

| Game code | ROM | What was checked |
|---|---|---|
| `CGB-AZ7E` | Seasons (USA, Australia) | Late save and a new game, in the emulator |
| `CGB-AZ7P` | Seasons (Europe) | Late USA save and a new game, in the emulator. Pack text is English whatever the game's language |
| `CGB-AZ8E` | Ages (USA, Australia) | New game; items, rings and map rooms written into RAM |
| `CGB-AZ8P` | Ages (Europe) | **Not checked** (no ROM here). Assumes the USA addresses, as the older Ages pack does |

Anything else is turned down by `probe()`.

## RAM

From the oracles-disasm `include/wram.s`. Compared with the game's own screen on the late Seasons save: B, A,
rupees, hearts, rings, key items and the season. The B / A swap, ring and redraw writes were replayed in the
emulator (below). The others were not each compared one by one.

| What | Ages | Seasons |
|---|---|---|
| B / A item | `C688` / `C689` | `C680` / `C681` |
| Bag (16 slots) | `C68A` | `C682` |
| Treasure flags (16 bytes) | `C69A` | `C692` |
| Health / max, in quarter hearts | `C6AA` / `C6AB` | `C6A2` / `C6A3` |
| Heart pieces | `C6AC` | `C6A4` |
| Rupees, BCD, 2 bytes at an odd address: read singly | `C6AD` | `C6A5` |
| Shield level / bombs / sword level | `C6AF` / `C6B0` / `C6B2` | `C6A9` / `C6AA` / `C6AC` |
| Bombchus / flute picture | `C6B3` / `C6B5` | `C6AD` / `C6AF` |
| Hook level / harp song / bracelet level | `C6B6` / `C6B7` / `C6B8` | - |
| Boomerang / magnet / slingshot / feather | - | `C6B1` / `C6B2` / `C6B3` / `C6B4` |
| Seed counts | `C6B9` | `C6B5` |
| Gasha seeds / essences / trade item | `C6BE` / `C6BF` / `C6C0` | `C6BA` / `C6BB` / `C6BC` |
| Satchel seed / shooter seed | `C6C4` / `C6C5` | `C6BE` / `C6BF` |
| Ring box / worn ring / box level | `C6C6` / `C6CB` / `C6CC` | `C6C0` / `C6C5` / `C6C6` |
| Game menu open (not 0) | `CBCB` | `CBCB` |
| Redraw the status bar (set bit 0) | `CBE9` | `CBEA` |
| Current group / room | `CC2D` / `CC30` | `CC49` / `CC4C` |
| Past (bit 7) / season | `CC34` | `CC4E` |
| Last overworld group / room | `C63A` / `C63B` | `C63A` / `C63B` |
| Room flags, bit 4 = visited | `C700` / `C800` | `C700` / `C800` |

Where several treasures share one key item place, the order was measured in the game's menu pair by pair
(`WINS` in `main.lua`); only the bomb flower and the four jewels are drawn as pieces on top of each other.

A game counts as running when max health is 12 to 64 in steps of 4 and health is not above it.

## Game writes (`memory-write`)

| Tap | Writes |
|---|---|
| PUT ON B / A | Swaps the button byte with the slot, then sets bit 0 of the redraw flag |
| Ring, second tap | The worn ring byte (`FF` = none) |

Refused with a line on screen when: the game's menu is open, the big sword is involved (it takes both buttons),
or GAME CHANGES is off.

## Checked

- Every page rendered with the app's engine (`skill/preview-pack.sh`), no warnings:
  `overview/zelda-oracle-simple-companion-overview.png`. The Ages pages there use a new game with things
  written into RAM, not a real save.
- Emulator, Seasons USA late save: swap feather / boomerang (status bar updates, B throws, the game's menu
  agrees), change the worn ring (badge moves in the game's menu).
- Emulator, Ages USA: sword to B (swings, the game's menu shows the slot empty).
- Emulator, Seasons Europe: a copy of the late USA save loads, and the pack's whole output is identical to the
  USA ROM's. `CBCB` reads 1 in the pause menu, 2 on the map, 0 in play. In a new game, a sword written to B shows
  in the status bar and swings.
- New game with no `.sav`, Ages USA and Seasons USA: waiting from boot to name entry, ready from the moment the
  file is created. Seasons Europe: waiting at the title, ready in the field. OPEN gets past the waiting screen.
  - New game input, USA: START at the title, A, A, A for a name, START, A, then A through the talk.
    Europe: START, A (English), A, A, A, then down 5 and right 4 to OK, A.

## Not verified

- Nothing on a real device yet.
- Essence names and their order (written from memory, not read from the ROM).
- Item and ring descriptions are this pack's own words.
- More than 14 heart containers: only 14 are drawn.

## Not in 0.1.0

Dungeon maps, saving from the pack, ring appraising, secrets.

## Rebuild

```sh
skill/tools/harness/build-gbc.sh /tmp/gbch          # once, from the repo root
cd zelda-oracle-simple-companion
/usr/bin/python3 art/capture.py --harness /tmp/gbch --roms ../ROMs --work /tmp/oracle-cap
/usr/bin/python3 art/layout.py                      # layout.json
python3 ../skill/tools/packkit/css.py .             # style.css from art/style.src.css
```

`capture.py` copies the ROMs and the Seasons save into the work folder; the originals are not written.
Leave `art/` and this file out of a release zip.
