# Pokemon LeafGreen Game Menu (0.1.0)

A simple companion: the second screen shows the game's own menus, with the game's layout, colours, fonts and
sprites, all drawn from the player's ROM at run time. No art is shipped. US / Europe LeafGreen (BPGE) **Rev 1
only** (header version byte 1). **Not yet played on a device.**

The older `pokemon-leafgreen-companion` pack is separate and untouched.

## Pages, taps, writes, battle screen

The same as `pokemon-firered-simple-companion` (see its NOTES.md): every module, `layout.json` and `style.css` are
that pack's. Only these differ:

| File | Difference |
|---|---|
| `rom.lua` | every ROM address, and `check()` |
| `entities.lua` | the two object graphics tables (they equal the older LeafGreen pack's) |
| `main.lua` | `init()` returns early when `check()` fails: the app runs `init()` before `probe()` |
| `dex.lua` | the description on an entry is centred by its longest line, as the game does it (FireRed pack 0.1.2 does the same) |
| `manifest.json` | id, name, game code, version |

A fix in one of the two packs should be copied to the other. FireRed pack 0.1.2 has the `main.lua` and
`dex.lua` changes too.

## Addresses

Each FireRed Rev 1 address was looked up in LeafGreen Rev 1 by its bytes, or by what its pointers lead to. Tables
were then compared entry by entry (species, moves, items, icons, front pictures, palettes, descriptions, natures,
map names, frames, object graphics). The only differences are the Pokedex texts, which LeafGreen words differently,
and Deoxys' front picture. Offsets from FireRed move by region (`0x24`, `0x20`, `0x1C4`, `0x5D0`, `0x714`, `0`,
`-0x80`), so 1.0 addresses cannot be guessed from them.

RAM is FireRed's (see that NOTES.md): 23 of the 25 addresses are referenced equally often by both games' code, the
other two (the EWRAM base and `gSprites`) differ by one or two references.

## Checked

- Harness, new game with no `.sav`: title and intro show the waiting screen, the bedroom on shows the pages.
- Test data (party, bag, dex, badges) written into that new game; there is no LeafGreen `.sav` here.
- App's script engine (`-O2`): every page, no errors or missing pictures, largest tick 741k of 1,000,000
  instructions.
- Taps run in the script engine and the changed bytes put into the running game: SWITCH, the OPTION values, FIGHT,
  BAG, POKéMON, RUN, a move, BACK, POKé BALL. The game showed each one.
- App's preview renderer: 13 page states, no warnings, compared with the game's own screens in `art/ref/`.
  Sheet: `../overview/pokemon-leafgreen-simple-companion-overview.png`.
- Wide view: the app's `wide.c` painted this pack's `wide()` around harness frames of the new game, on 1F of the
  house and in PALLET TOWN. The frame edges matched 1.000, the margins continued the map, and the two NPC sprites in
  range drew in the right colours. Walking between maps with Wide view on was not tested.
- FireRed ROMs, and this ROM with its version byte set to 0: `probe()` says no and the pack loads without an error.

## Not copied / not done

- LeafGreen 1.0: no ROM of it here. The pack says it reads Rev 1 only.
- Everything under "Not copied / not done" in the FireRed NOTES.md.
- Deoxys is drawn with the first frame of its picture (Normal forme), not LeafGreen's Defense forme.
- Ghost, double and trainer battles, egg and Safari Zone were not run again on LeafGreen.
- Not tested on the Thor.
